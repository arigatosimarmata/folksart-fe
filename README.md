# FolksArt IAM Flutter

The project ships with a local design preview and a separate Web build that uses the Go IAM API.

## Run the API-connected web app

1. Start the [FolksArt Go backend](../../backend/folksart-be/backend-golang/README.md) with its schema migrated, seed applied, MySQL, both Redis instances, and an OTP delivery provider. Use development fixtures for local testing.
2. Build Flutter Web and start the same-origin BFF from this directory.

   ```sh
   flutter pub get
   flutter build web --dart-define=FOLKSART_API=true --no-web-resources-cdn
   IAM_API_ORIGIN=http://127.0.0.1:8081 FOLKSART_ORIGIN=http://localhost:8767 node integration/server.mjs
   ```

3. Open [FolksArt Web](http://localhost:8767). Match the exact scheme, host, and port configured in `FOLKSART_ORIGIN`. For company sign-in, set `IAM_OIDC_PROVIDER` to the default tenant provider alias. For OIDC, register `<FOLKSART_ORIGIN>/bff/sso/callback` and configure the HTTPS issuer and JWKS URL. For SAML, configure the SP entity ID in `clientId`, supply signed-response-capable IdP metadata with its public signing certificate, and register `<FOLKSART_ORIGIN>/bff/sso/saml/acs` as the HTTP-POST ACS. Serve the SAML flow over HTTPS so the browser can return the Secure SSO cookie on the cross-site POST.
4. Set `FOLKSART_TOS_VERSION` as a Flutter build definition when the published terms/privacy version changes.

The BFF uses one process-local session store. A process restart clears browser sessions. Host the Flutter build and BFF together behind HTTPS, restrict direct access to the IAM upstream, and use a shared session store before deploying multiple BFF instances. A real deployment needs vendor OTP, IdP configuration, and the gateway anti-bot policy. A build without the API definition continues to show the design preview. The connected build currently targets Flutter Web.

## Connected screens

- **Customer** — sign-in, registration and email OTP, password recovery, account security, password and contact changes, authenticator enrollment, device management, recovery codes, passkey enrollment and in-session verification, KYC metadata and document submission, and account closure eligibility.
- **Workforce** — company sign-in, profile and authenticator, directory, role management and permission catalog, access requests, policy management and evaluation, tenant settings, KYC metadata review, SoD rules, access reviews, support recovery, audit, notifications, and reports. Module visibility and mutations depend on the session's effective scope and the backend configuration.
- **Open verification** — the KYC adapter uses encrypted local storage. Configure `CLAMAV_ADDR` to enable scanning outside development. S3 quarantine/clean buckets, a vendor IdP and SCIM client, ArthaPay sandbox, and native apps need environment-specific verification. The Web passkey flow currently verifies an existing session, with password and TOTP or recovery code used at sign-in. Some design-preview actions, including bulk provisioning and local drafts, still have no equivalent in the connected console.

## Verify

```sh
flutter analyze
flutter test
node --test integration/server.test.mjs
```

## Container, GHCR, K3s, & Garage S3

- Container build & CI/CD GHCR: [`Dockerfile`](./Dockerfile) dan [`.github/workflows/frontend-ghcr.yml`](./.github/workflows/frontend-ghcr.yml).
- Deployment K3s (namespace terpisah `folksart-fe` menuju APISIX di `folksart-be`): [`deploy/k3s/README.md`](./deploy/k3s/README.md).
- Kolaborasi agen lintas-tim via Garage S3 (`folksart-fe` & `folksart-be`): [`docs/garage-s3-collab.md`](./docs/garage-s3-collab.md) dan [`scripts/garage-sync.sh`](./scripts/garage-sync.sh).

