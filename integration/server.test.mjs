import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

async function listen(server) {
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  return server.address().port;
}

test('BFF keeps SSO browser-bound and honors the KYC upload limit', async t => {
  const standby = createServer();
  const port = await listen(standby);
  await new Promise(resolve => standby.close(resolve));
  const origin = `http://127.0.0.1:${port}`;
  let callbackCount = 0;
  let uploadBytes = 0;
  const upstream = createServer(async (req, res) => {
    const url = new URL(req.url, 'http://localhost');
    let data = {};
    let status = 200;
    if (url.pathname.endsWith('/authorize')) {
      const saml = url.pathname.includes('/company-saml/');
      const expected = origin + '/bff/sso/saml/acs';
      status = url.searchParams.get('saml_acs_url') === expected ? 200 : 400;
      data = { protocol: saml ? 'saml' : 'oidc', state: saml ? 'saml-state' : 'oidc-state',
        authorizationUrl: 'https://idp.example.test/authorize' };
    } else if (url.pathname.endsWith('/callback')) {
      callbackCount++;
      data = { accessToken: 'fixture-access', refreshToken: 'fixture-refresh', expiresIn: 600 };
    } else if (url.pathname.includes('/kyc/quarantine-upload/')) {
      for await (const chunk of req) uploadBytes += chunk.length;
      data = { scanStatus: 'clean' };
    } else if (req.method === 'PUT' && url.pathname === '/api/v1/users/usr-1/kyc/profile') {
      data = { userId: 'usr-1', kycStatus: 'Pending', hasIdentity: true };
    } else if (req.method === 'GET' && url.pathname === '/api/v1/kyc/verifications') {
      data = [{ userId: 'usr-1', kycStatus: 'Pending', hasIdentity: true }];
    } else if (url.pathname.includes('/auth/mfa/webauthn/')) {
      status = req.headers.origin === origin ? 200 : 403;
    } else {
      status = 404;
    }
    res.writeHead(status, { 'Content-Type': 'application/json', 'X-Request-Id': 'req-trace-123' }).end(JSON.stringify({ data }));
  });
  const upstreamPort = await listen(upstream);
  t.after(() => upstream.close());
  const webRoot = mkdtempSync(join(tmpdir(), 'folksart-web-'));
  writeFileSync(join(webRoot, 'index.html'), '<!doctype html><html><body>ok</body></html>');
  t.after(() => rmSync(webRoot, { recursive: true, force: true }));
  const child = spawn(process.execPath, [fileURLToPath(new URL('./server.mjs', import.meta.url))], {
    env: { ...process.env, PORT: String(port), FOLKSART_ORIGIN: origin,
      FOLKSART_WEB_ROOT: webRoot,
      IAM_API_ORIGIN: `http://127.0.0.1:${upstreamPort}` },
    stdio: 'ignore',
  });
  t.after(() => child.kill());
  const request = (path, options) => fetch(origin + path, { redirect: 'manual', ...options });
  for (let n = 0; n < 50; n++) {
    try {
      await request('/bff/v1/auth/me');
      break;
    } catch (error) {
      if (n === 49) throw error;
      await delay(40);
    }
  }
  const cookies = result => result.headers.getSetCookie().map(value => value.split(';')[0]).join('; ');
  const healthz = await request('/healthz');
  assert.equal(healthz.status, 200);
  assert.deepEqual(await healthz.json(), { status: 'ok', service: 'folksart-fe-bff' });
  const readyz = await request('/readyz');
  assert.equal(readyz.status, 200);
  assert.deepEqual(await readyz.json(), { status: 'ready', service: 'folksart-fe-bff' });
  const start = await request('/bff/sso/start?tenant=example&provider=company');
  assert.equal(start.status, 303);
  const oidcPath = '/bff/sso/callback?state=oidc-state&code=fixture';
  assert.match((await request(oidcPath)).headers.get('Location'), /sso=failed/);
  const signedIn = await request(oidcPath, { headers: { Cookie: cookies(start) } });
  assert.equal(signedIn.headers.get('Location'), '/#/dashboard');
  assert.match((await request(oidcPath, { headers: { Cookie: cookies(start) } })).headers.get('Location'), /sso=failed/);

  const browserCookies = cookies(start) + '; ' + cookies(signedIn);
  const passkey = await request('/bff/v1/auth/mfa/webauthn/authenticate/begin', {
    method: 'POST', headers: { Origin: origin, Cookie: browserCookies },
  });
  assert.equal(passkey.status, 200);

  const saml = await request('/bff/sso/start?tenant=example&provider=company-saml');
  const flowCookie = saml.headers.getSetCookie().find(value => value.startsWith('folksart_sso='));
  assert.match(flowCookie, /SameSite=None; Max-Age=300; Secure/);
  const post = { method: 'POST', body: new URLSearchParams({ RelayState: 'saml-state', SAMLResponse: 'fixture' }) };
  assert.match((await request('/bff/sso/saml/acs', post)).headers.get('Location'), /sso=failed/);
  const acs = await request('/bff/sso/saml/acs', { ...post, headers: { Cookie: flowCookie.split(';')[0] } });
  assert.equal(acs.headers.get('Location'), '/#/dashboard');
  assert.equal(callbackCount, 2);

  const upload = bytes => request('/bff/v1/kyc/quarantine-upload/fixture-token', {
    method: 'PUT', headers: { Origin: origin, 'Content-Type': 'application/pdf' },
    body: Buffer.alloc(bytes),
  });
  const twoMiB = 2 * 1024 * 1024;
  const uploadOk = await upload(twoMiB);
  assert.equal(uploadOk.status, 200);
  assert.equal(uploadOk.headers.get('x-request-id'), 'req-trace-123');
  assert.equal((await upload(10 * 1024 * 1024 + 1)).status, 413);
  assert.equal(uploadBytes, twoMiB);

  const kycProfile = await request('/bff/v1/users/usr-1/kyc/profile', {
    method: 'PUT',
    headers: { Origin: origin, Cookie: browserCookies, 'Content-Type': 'application/json' },
    body: JSON.stringify({ nik: '3174010101900001', fullName: 'Budi Santoso', acceptKycConsent: true }),
  });
  assert.equal(kycProfile.status, 200);
  assert.equal(kycProfile.headers.get('x-request-id'), 'req-trace-123');
  assert.equal((await kycProfile.json()).data.hasIdentity, true);

  const kycQueue = await request('/bff/v1/kyc/verifications?status=Pending&page=1&limit=20', {
    headers: { Cookie: browserCookies },
  });
  assert.equal(kycQueue.status, 200);
  assert.equal(kycQueue.headers.get('x-request-id'), 'req-trace-123');
  const queueJson = await kycQueue.json();
  assert.equal(Array.isArray(queueJson.data), true);
  assert.equal(queueJson.data.length, 1);
});
