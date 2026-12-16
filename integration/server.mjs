import { randomUUID } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, resolve, sep } from 'node:path';

const upstream = new URL(process.env.IAM_API_ORIGIN ?? 'http://127.0.0.1:8081');
const origin = new URL(process.env.FOLKSART_ORIGIN ?? 'http://localhost:8767');
const dev = origin.protocol === 'http:' && ['localhost', '127.0.0.1', '[::1]'].includes(origin.hostname);
if (!dev && origin.protocol !== 'https:') throw new Error('FOLKSART_ORIGIN must use HTTPS');
const webRoot = resolve(process.env.FOLKSART_WEB_ROOT ?? 'build/web');
const cookiePrefix = dev ? '' : '__Host-';
const sessionCookie = cookiePrefix + 'folksart_session';
const deviceCookie = cookiePrefix + 'folksart_device';
const ssoCookie = cookiePrefix + 'folksart_sso';
const sessions = new Map();
const limited = new Map();
const oidc = new Map();
const sessionAge = 7 * 24 * 3600;
const accessDeadline = data => Date.now() + Math.max(1, Number(data.expiresIn) || 60) * 1000;
const allowed = {
  GET: /^\/(health\/(ready|live)|auth\/(me|mfa\/methods)|sessions|roles(?:\/[\w-]+)?|permissions|policies|sod-rules(?:\/[\w-]+)?|tenants(?:\/[\w-]+(?:\/kill-switch)?)?|access-requests|access-reviews(?:\/[\w-]+)?|support\/recovery-requests(?:\/[\w-]+)?|users(?:\/[\w-]+(?:\/kyc)?)?|kyc\/verifications|documents\/[\w-]+(?:\/content)?|account\/closure-eligibility|audit-logs|notifications|notification-rules|reports\/(access-summary|risk-score-trend))$/,
  POST: /^\/(auth\/(register(?:\/verify)?|login|logout|password\/(forgot|reset|change)|mfa\/(enroll|verify|recovery-codes|webauthn\/(register|authenticate)\/(begin|finish))|contact\/change\/(request|verify))|roles(?:\/assign\/[\w-]+)?|policies(?:\/evaluate|\/[\w-]+\/validate)?|sod-rules|tenants(?:\/[\w-]+\/kill-switch)?|access-requests(?:\/[\w-]+\/(approve|reject))?|access-reviews(?:\/[\w-]+\/certify)?|support\/recovery-requests(?:\/[\w-]+\/(approve|reject))?|users(?:\/[\w-]+\/kyc(?:\/upload-url|\/escalate|\/check)?)?|account\/close|audit-logs\/sign|notification-rules)$/,
  PATCH: /^\/(roles|policies|sod-rules|tenants|users)\/[\w-]+(?:\/kyc)?$|^\/access-requests\/[\w-]+\/delegate$|^\/notifications\/[\w-]+\/read$/,
  PUT: /^\/tenants\/[\w-]+\/(security-policy|idp-configs|scim-config)$|^\/users\/[\w-]+\/kyc\/profile$|^\/kyc\/quarantine-upload\/[\w.-]+$/,
  DELETE: /^\/(sessions|roles|policies|sod-rules|tenants|users|auth\/mfa\/webauthn)\/[\w-]+$/,
};
const publicPath = /^\/(health\/(ready|live)|auth\/(register(?:\/verify)?|login|password\/(forgot|reset)))$/;
const mime = { '.html': 'text/html', '.js': 'application/javascript', '.mjs': 'application/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png',
  '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.svg': 'image/svg+xml', '.ico': 'image/x-icon',
  '.css': 'text/css', '.ttf': 'font/ttf', '.otf': 'font/otf', '.woff2': 'font/woff2' };

setInterval(() => {
  for (const records of [sessions, limited, oidc]) {
    for (const [id, entry] of records) if (Date.now() >= entry.deadline) records.delete(id);
  }
}, 60_000).unref();

function cookie(req, name) {
  return (req.headers.cookie ?? '').split(';').map(part => part.trim())
    .find(part => part.startsWith(name + '='))?.slice(name.length + 1);
}

function setCookie(res, name, value, age, crossSite = false) {
  const current = res.getHeader('Set-Cookie') ?? [];
  res.setHeader('Set-Cookie', [...current, `${name}=${value}; Path=/; HttpOnly; SameSite=${crossSite ? 'None' : 'Lax'}; Max-Age=${age}${dev && !crossSite ? '' : '; Secure'}`]);
}

function respond(res, status, body, retryAfter, idempotencyReplayed, requestId) {
  if (retryAfter) res.setHeader('Retry-After', retryAfter);
  if (idempotencyReplayed) res.setHeader('X-Idempotency-Replayed', idempotencyReplayed);
  if (requestId) res.setHeader('X-Request-Id', requestId);
  res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(body));
}

function endSession(res, id) {
  sessions.delete(id);
  setCookie(res, sessionCookie, '', 0);
}

function failure(res, status, code, message) {
  respond(res, status, { code, message });
}

async function readRawBody(req, limit = 10 * 1024 * 1024) {
  const chunks = [];
  let length = 0;
  if (Number(req.headers['content-length']) > limit) {
    req.resume();
    throw new Error('body limit');
  }
  for await (const chunk of req.iterator({ destroyOnReturn: false })) {
    length += chunk.length;
    if (length > limit) {
      req.resume();
      throw new Error('body limit');
    }
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

async function readBody(req) {
  const buf = await readRawBody(req, 256 * 1024);
  return buf.length ? JSON.parse(buf.toString()) : undefined;
}

async function call(path, method, device, { body, token, idempotency, attestation } = {}) {
  const headers = { Accept: 'application/json', 'X-Device-Id': device };
  if (token) headers.Authorization = 'Bearer ' + token;
  if (idempotency) headers['Idempotency-Key'] = idempotency;
  if (attestation) headers['X-App-Attestation'] = attestation;
  if (path.startsWith('/auth/mfa/webauthn/')) headers.Origin = origin.origin;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const response = await fetch(new URL('/api/v1' + path, upstream), {
    method, headers, redirect: 'error', signal: AbortSignal.timeout(12_000),
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const retryAfter = response.headers.get('Retry-After');
  const idempotencyReplayed = response.headers.get('X-Idempotency-Replayed');
  const requestId = response.headers.get('X-Request-Id');
  let envelope;
  try { envelope = await response.json(); }
  catch { envelope = { code: 'HTTP_' + response.status, message: 'The IAM API did not return a JSON response.' }; }
  return { status: response.status, envelope, retryAfter, idempotencyReplayed, requestId };
}

function saveSession(res, existing, device, data, attestation) {
  if (!data?.accessToken || !data.refreshToken) throw new Error('Missing tokens');
  if (existing) sessions.delete(existing);
  const id = randomUUID();
  sessions.set(id, { access: data.accessToken, refresh: data.refreshToken, attestation, device,
    deadline: Date.now() + sessionAge * 1000, accessDeadline: accessDeadline(data) });
  setCookie(res, sessionCookie, id, sessionAge);
}

async function refresh(session, expiredAccess) {
  if (session.access !== expiredAccess) return true;
  session.refreshing ??= (async () => {
    const fresh = await call('/auth/refresh', 'POST', session.device, {
      body: { refreshToken: session.refresh }, attestation: session.attestation,
    });
    if (fresh.status >= 500 || fresh.status === 429) return fresh;
    if (fresh.status !== 200 || !fresh.envelope.data?.accessToken || !fresh.envelope.data.refreshToken) return false;
    session.access = fresh.envelope.data.accessToken;
    session.refresh = fresh.envelope.data.refreshToken;
    session.accessDeadline = accessDeadline(fresh.envelope.data);
    return true;
  })().finally(() => { session.refreshing = null; });
  return session.refreshing;
}

async function readFormOrJson(req) {
  const buf = await readRawBody(req, 512 * 1024);
  if (!buf.length) return {};
  const text = buf.toString();
  if ((req.headers['content-type'] ?? '').includes('application/json')) return JSON.parse(text);
  return Object.fromEntries(new URLSearchParams(text).entries());
}

async function handleSso(req, res, url, device, sessionId) {
  const callbackPath = '/bff/sso/callback';
  const acsPath = '/bff/sso/saml/acs';
  const redirectUri = new URL(callbackPath, origin).href;
  const samlACS = new URL(acsPath, origin).href;
  const isSaml = url.pathname === acsPath;
  const callback = isSaml || url.pathname === callbackPath;
  const redirect = location => res.writeHead(303, { Location: location }).end();
  const ssoRedirect = (status, prov) => redirect(
    '/#/login?sso=' + encodeURIComponent(status)
      + (prov && /^[\w-]+$/.test(prov) ? '&provider=' + encodeURIComponent(prov) : ''),
  );
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Referrer-Policy', 'no-referrer');
  const flowId = cookie(req, ssoCookie);
  if (callback) {
    const pending = oidc.get(flowId);
    let body;
    try {
      if (isSaml) {
        const form = await readFormOrJson(req);
        body = { samlResponse: form.SAMLResponse, relayState: form.RelayState };
      } else {
        body = { state: url.searchParams.get('state'), code: url.searchParams.get('code'), redirectUri };
      }
    } catch {
      return ssoRedirect('failed', pending?.provider);
    }
    const state = isSaml ? body.relayState : body.state;
    if (!pending || state !== pending.state || pending.deadline <= Date.now()
        || pending.protocol !== (isSaml ? 'saml' : 'oidc')
        || !(isSaml ? body.samlResponse : body.code)) return ssoRedirect('failed', pending?.provider);
    oidc.delete(flowId);
    setCookie(res, ssoCookie, '', 0, isSaml);
    const query = new URLSearchParams({ tenant: pending.tenant });
    const result = await call(`/auth/sso/${pending.provider}/callback?${query}`, 'POST', pending.device, { body });
    if (result.requestId) res.setHeader('X-Request-Id', result.requestId);
    if (result.status !== 200) return ssoRedirect('failed', pending.provider);
    if (device !== pending.device) setCookie(res, deviceCookie, pending.device, 365 * 24 * 3600);
    saveSession(res, pending.sessionId, pending.device, result.envelope.data);
    return redirect('/#/dashboard');
  }

  const provider = ((url.searchParams.get('provider') ?? process.env.IAM_OIDC_PROVIDER) ?? '').trim();
  const tenant = (url.searchParams.get('tenant') ?? '').trim();
  if (!provider || !/^[\w-]+$/.test(provider) || !/^[\w-]+$/.test(tenant)) {
    return ssoRedirect('unavailable', provider);
  }
  const query = new URLSearchParams({ tenant, redirect_uri: redirectUri, saml_acs_url: samlACS });
  const result = await call(`/auth/sso/${provider}/authorize?${query}`, 'GET', device);
  if (result.requestId) res.setHeader('X-Request-Id', result.requestId);
  const data = result.envelope.data;
  if (result.status === 404 || result.status === 503) {
    return ssoRedirect('not_configured', provider);
  }
  if (result.status !== 200 || !data?.state || !(data.authorization_url ?? data.authorizationUrl)) {
    return ssoRedirect('failed', provider);
  }
  const target = new URL(data.authorization_url ?? data.authorizationUrl);
  if (target.protocol !== 'https:' && !(dev && target.protocol === 'http:' && ['127.0.0.1', 'localhost'].includes(target.hostname))) {
    return failure(res, 502, 'SSO_INVALID_URL', 'The identity provider URL is invalid.');
  }
  const protocol = data.protocol === 'saml' ? 'saml' : 'oidc';
  oidc.delete(flowId);
  const nextId = randomUUID();
  oidc.set(nextId, { state: data.state, provider, tenant, device, sessionId, protocol, deadline: Date.now() + 300_000 });
  setCookie(res, ssoCookie, nextId, 300, protocol === 'saml');
  return redirect(target.href);
}

async function handle(req, res) {
  const url = new URL(req.url, origin);
  const method = req.method;
  if (url.pathname === '/healthz') {
    if (!['GET', 'HEAD'].includes(method)) return failure(res, 405, 'METHOD_NOT_ALLOWED', 'Method not allowed.');
    res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
    if (method === 'HEAD') return res.end();
    return res.end(JSON.stringify({ status: 'ok', service: 'folksart-fe-bff' }));
  }
  if (url.pathname === '/readyz') {
    if (!['GET', 'HEAD'].includes(method)) return failure(res, 405, 'METHOD_NOT_ALLOWED', 'Method not allowed.');
    const index = await stat(resolve(webRoot, 'index.html')).catch(() => null);
    const ready = Boolean(index?.isFile());
    res.writeHead(ready ? 200 : 503, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
    if (method === 'HEAD') return res.end();
    return res.end(JSON.stringify({ status: ready ? 'ready' : 'not_ready', service: 'folksart-fe-bff' }));
  }
  if (!url.pathname.startsWith('/bff/')) {
    if (!['GET', 'HEAD'].includes(method)) return failure(res, 405, 'METHOD_NOT_ALLOWED', 'Method not allowed.');
    if (dev && url.pathname === '/flutter_service_worker.js') {
      res.writeHead(200, { 'Content-Type': 'application/javascript', 'Cache-Control': 'no-store, no-cache, must-revalidate' });
      if (method === 'HEAD') return res.end();
      res.end("self.addEventListener('install',()=>self.skipWaiting());self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(ks=>Promise.all(ks.map(k=>caches.delete(k)))).then(()=>self.registration.unregister())));");
      return;
    }
    const file = resolve(webRoot, '.' + (url.pathname === '/' ? '/index.html' : decodeURIComponent(url.pathname)));
    if (!file.startsWith(webRoot + sep)) return failure(res, 404, 'NOT_FOUND', 'Page not found.');
    const info = await stat(file).catch(() => null);
    if (!info?.isFile()) return failure(res, 404, 'NOT_FOUND', 'Page not found.');
    const ext = extname(file);
    const staticHeaders = { 'Content-Type': mime[ext] ?? 'application/octet-stream' };
    if (dev) {
      staticHeaders['Cache-Control'] = 'no-store, no-cache, must-revalidate';
    } else if (['/', '/index.html', '/flutter_bootstrap.js', '/flutter_service_worker.js', '/manifest.json', '/version.json'].includes(url.pathname)) {
      staticHeaders['Cache-Control'] = 'no-cache';
    } else if (url.pathname.startsWith('/canvaskit/') || url.pathname.startsWith('/assets/') || url.pathname.startsWith('/icons/') || ['.wasm', '.ttf', '.otf', '.woff2', '.png', '.jpg', '.jpeg', '.svg', '.ico'].includes(ext)) {
      staticHeaders['Cache-Control'] = 'public, max-age=86400, stale-while-revalidate=604800';
    } else {
      staticHeaders['Cache-Control'] = 'public, max-age=300, must-revalidate';
    }
    res.writeHead(200, staticHeaders);
    if (method === 'HEAD') return res.end();
    createReadStream(file).on('error', () => res.destroy()).pipe(res);
    return;
  }
  if (method !== 'GET' && url.pathname !== '/bff/sso/saml/acs' && req.headers.origin !== origin.origin) {
    return failure(res, 403, 'ORIGIN_REJECTED', 'This request must originate from FolksArt.');
  }
  let device = cookie(req, deviceCookie);
  if (!device || !/^[0-9a-f-]{36}$/.test(device)) {
    device = randomUUID();
    setCookie(res, deviceCookie, device, 365 * 24 * 3600);
  }
  const id = cookie(req, sessionCookie);
  if ((method === 'GET' && ['/bff/sso/start', '/bff/sso/callback'].includes(url.pathname))
      || (method === 'POST' && url.pathname === '/bff/sso/saml/acs')) {
    return handleSso(req, res, url, device, id);
  }
  if (!url.pathname.startsWith('/bff/v1/')) return failure(res, 404, 'NOT_FOUND', 'Endpoint not found.');
  const path = url.pathname.slice('/bff/v1'.length);
  if (!allowed[method]?.test(path)) return failure(res, 404, 'NOT_FOUND', 'Endpoint not found.');
  const session = sessions.get(id);
  const actor = session?.device === device && session.deadline > Date.now() ? session : null;
  const action = limited.get(device);
  const shortToken = path.startsWith('/sessions/') && method === 'DELETE'
    && req.headers['x-folksart-device-revoke'] === '1' && action?.deadline > Date.now() ? action.token : null;
  const isPublic = (method === 'GET' && /^\/health\/(ready|live)$/.test(path))
    || (method === 'POST' && publicPath.test(path))
    || (method === 'PUT' && path.startsWith('/kyc/quarantine-upload/'))
    || (method === 'GET' && /^\/documents\/[\w-]+\/content$/.test(path));
  if (!isPublic && !actor && !shortToken) return failure(res, 401, 'SESSION_EXPIRED', 'Sign in to continue.');
  if (method === 'PUT' && path.startsWith('/kyc/quarantine-upload/')) {
    let raw;
    try { raw = await readRawBody(req); }
    catch { return failure(res, 413, 'PAYLOAD_TOO_LARGE', 'File exceeds the 10 MB upload limit.'); }
    const up = await fetch(new URL('/api/v1' + path + url.search, upstream), {
      method: 'PUT',
      headers: { 'Content-Type': req.headers['content-type'] ?? 'application/octet-stream', 'X-Device-Id': device },
      body: raw,
      redirect: 'error',
      signal: AbortSignal.timeout(20_000),
    });
    let envelope;
    try { envelope = await up.json(); }
    catch { envelope = { code: 'HTTP_' + up.status, message: 'The IAM API did not return a JSON response.' }; }
    return respond(res, up.status, envelope, up.headers.get('Retry-After'), null, up.headers.get('X-Request-Id'));
  }
  if (method === 'GET' && /^\/documents\/[\w-]+\/content$/.test(path)) {
    const down = await fetch(new URL('/api/v1' + path + url.search, upstream), {
      method: 'GET',
      headers: { 'X-Device-Id': device },
      redirect: 'error',
      signal: AbortSignal.timeout(15_000),
    });
    if (down.status !== 200) {
      let envelope;
      try { envelope = await down.json(); }
      catch { envelope = { code: 'HTTP_' + down.status, message: 'Download failed.' }; }
      return respond(res, down.status, envelope, down.headers.get('Retry-After'), null, down.headers.get('X-Request-Id'));
    }
    const bytes = Buffer.from(await down.arrayBuffer());
    const downHeaders = {
      'Content-Type': down.headers.get('Content-Type') ?? 'application/octet-stream',
      'Content-Disposition': down.headers.get('Content-Disposition') ?? 'attachment',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
    };
    const downRequestId = down.headers.get('X-Request-Id');
    if (downRequestId) downHeaders['X-Request-Id'] = downRequestId;
    res.writeHead(200, downHeaders);
    res.end(bytes);
    return;
  }
  let body;
  if (['POST', 'PUT', 'PATCH'].includes(method)) {
    try { body = await readBody(req); }
    catch { return failure(res, 400, 'VALIDATION_ERROR', 'Invalid request body.'); }
  }
  const options = {
    body, token: shortToken ?? (isPublic ? null : actor?.access),
    idempotency: req.headers['idempotency-key'],
    attestation: actor && !isPublic ? actor.attestation : req.headers['x-app-attestation'],
  };
  const target = path + url.search;
  const renew = async () => {
    const outcome = await refresh(actor, options.token);
    if (outcome === false) {
      endSession(res, id);
      failure(res, 401, 'SESSION_EXPIRED', 'Your session ended. Sign in again.');
    } else if (outcome !== true) {
      respond(res, outcome.status, outcome.envelope, outcome.retryAfter, outcome.idempotencyReplayed, outcome.requestId);
    }
    return outcome === true;
  };
  const nearExpiry = !isPublic && actor && !shortToken && actor.accessDeadline < Date.now() + 5000;
  if (nearExpiry) {
    if (!await renew()) return;
    options.token = actor.access;
  }
  let result = await call(target, method, device, options);
  if (method === 'GET' && actor && !nearExpiry && result.status === 401) {
    if (!await renew()) return;
    result = await call(target, method, device, { ...options, token: actor.access });
  }
  const { envelope } = result;
  if (path === '/auth/login' && result.status === 409 && envelope.code === 'MAX_DEVICES_REACHED') {
    const data = envelope.data;
    if (data?.limited_action_token) {
      const token = data.limited_action_token;
      const seconds = Math.min(180, Math.max(0, Number(data.token_expires_in_seconds) || 180));
      limited.set(device, { token: data.limited_action_token, deadline: Date.now() + seconds * 1000 });
      delete data.limited_action_token;
      const details = await call('/sessions', 'GET', device, { token }).catch(() => null);
      if (details?.status === 200 && Array.isArray(details.envelope.data)) {
        const devices = new Map(details.envelope.data.map(item => [item.id, item]));
        for (const slot of data.active_devices ?? []) {
          slot.device_name = devices.get(slot.session_id)?.device;
        }
      }
    }
  }
  if (result.status === 200) {
    if (['/auth/login', '/auth/register/verify'].includes(path)) {
      limited.delete(device);
      saveSession(res, id, device, envelope.data, options.attestation);
      envelope.data = envelope.data.user ?? null;
    }
    if (path === '/auth/logout' || path === '/account/close') endSession(res, id);
    if (shortToken) limited.delete(device);
    if (path.endsWith('/idp-configs')) envelope.data = null;
  } else if (path === '/auth/logout' && result.status === 401) {
    endSession(res, id);
  }
  respond(res, result.status, envelope, result.retryAfter, result.idempotencyReplayed, result.requestId);
}

createServer((req, res) => {
  handle(req, res).catch(() => {
    if (!res.headersSent) failure(res, 503, 'SERVICE_UNAVAILABLE', 'The IAM service is temporarily unavailable.');
    else res.destroy();
  });
}).listen(Number(process.env.PORT ?? origin.port ?? '8767') || 8767, process.env.HOST ?? '127.0.0.1');
