# Deploy FolksArt FE (Flutter Web + Node BFF) di K3s (`/opt/app/folksart-fe`)

Direktori operasional frontend di cluster berada di namespace terpisah `folksart-fe`, sedangkan upstream API mengarah internal cluster ke APISIX (`http://folksart-apisix.folksart-be.svc.cluster.local:80`) di namespace `folksart-be`. Seluruh image rilis diambil dari GHCR menggunakan digest (`ghcr.io/arigatosimarmata/folksart-fe@sha256:...`).

> **Catatan Replicas & Session:** BFF (`integration/server.mjs`) menyimpan session dan flow OIDC/SAML di memori proses (`Map`). Pertahankan `replicas: 1` pada [`deployment.yaml`](./deployment.yaml) sebelum mengaktifkan shared session store.

---

## 1. Persiapan Namespace & Pull Secret GHCR

Terapkan namespace terlebih dahulu:

```bash
kubectl apply -f namespace.yaml
```

Buat `ghcr-pull-secret` di namespace `folksart-fe` menggunakan GitHub **classic** PAT dengan scope `read:packages`:

```bash
kubectl -n folksart-fe create secret docker-registry ghcr-pull-secret \
  --docker-server=ghcr.io \
  --docker-username=GITHUB_USERNAME \
  --docker-password=GHCR_READ_PACKAGES_TOKEN \
  --dry-run=client -o yaml | kubectl apply -f -
```

---

## 2. Konfigurasi Domain, Upstream APISIX, & Kebijakan Lintas-Namespace

1. **Perbarui [`configmap.yaml`](./configmap.yaml):**
   - `FOLKSART_ORIGIN`: default staging K3s terverifikasi memakai `https://portoari.my.id` (sesuaikan bila mengganti domain). Non-localhost **wajib HTTPS** agar validasi startup BFF dan cookie `__Host-folksart_*` aktif.
   - `IAM_API_ORIGIN`: mengarah internal cluster ke `http://folksart-apisix.folksart-be.svc.cluster.local:80` (Service APISIX port `80` -> `targetPort: http` `9080`). Verifikasi dengan:
     ```bash
     kubectl -n folksart-be get svc folksart-apisix
     ```
   - `IAM_OIDC_PROVIDER`: isi jika ada provider SSO workforce default.

2. **Edge HTTPS (Cloudflare Tunnel atau Ingress Controller):**
   - Di cluster `artech` saat ini, apex `https://portoari.my.id` (dan `www` redirect `308`) mengarah langsung via Cloudflare Tunnel ke `http://folksart-fe-web.folksart-fe.svc.cluster.local:80` sehingga [`ingress.yaml`](./ingress.yaml) bersifat opsional untuk cluster tanpa Tunnel.
   - Pastikan rule cache edge **tidak** meng-cache `/bff/*` atau `/index.html` / `/flutter_bootstrap.js`; jika mengaktifkan cache untuk `/canvaskit/*.wasm`, lakukan purge saat merilis versi Flutter/CanvasKit baru.

3. **Selaraskan CORS di Backend (`folksart-be`):**
   - Pastikan `CORS_ALLOWED_ORIGINS` pada `ConfigMap` backend (`/opt/app/folksart-be/deploy/k3s/configmap.yaml`) menyertakan nilai `FOLKSART_ORIGIN` frontend apabila diperlukan lintas-origin/OIDC.

4. **Izinkan Traffic `folksart-fe` -> `folksart-apisix` di `NetworkPolicy`:**
   - Secara default `folksart-apisix` di `folksart-be` membatasi ingress hanya dari namespace `folksart-be`.
   - [`networkpolicy-apisix-ingress.yaml`](./networkpolicy-apisix-ingress.yaml) mengizinkan ingress TCP `9080` ke pod `app.kubernetes.io/name: folksart-apisix` dari pod `folksart-fe-web` di namespace `folksart-fe`:
     ```bash
     kubectl apply -f networkpolicy-apisix-ingress.yaml
     ```

---

## 3. Urutan Eksekusi Rilis

Ganti `REPLACE_WITH_RELEASE_DIGEST` pada [`deployment.yaml`](./deployment.yaml) dengan digest `sha256:...` dari job `publish` di workflow [`.github/workflows/frontend-ghcr.yml`](../../.github/workflows/frontend-ghcr.yml).

1. **Terapkan resource dasar:**
   ```bash
   kubectl apply -f namespace.yaml -f configmap.yaml -f service.yaml
   ```
2. **Terapkan NetworkPolicy lintas-namespace ke APISIX (bila belum):**
   ```bash
   kubectl apply -f networkpolicy-apisix-ingress.yaml
   ```
3. **Deploy Flutter Web + BFF dan tunggu readiness:**
   ```bash
   kubectl apply -f deployment.yaml
   kubectl -n folksart-fe rollout status deployment/folksart-fe-web --timeout=180s
   ```
4. **Publikasikan HTTPS Ingress** *(ketika domain & `IngressClass` sudah ditentukan)*:
   Perbarui `ingressClassName`, host `app.REPLACE_WITH_DOMAIN`, dan issuer pada [`ingress.yaml`](./ingress.yaml), lalu:
   ```bash
   kubectl apply -f ingress.yaml
   ```

---

## 4. Verifikasi & Rollback

### Verifikasi Internal Cluster

```bash
kubectl -n folksart-fe get pods,svc,ingress
kubectl -n folksart-fe logs deploy/folksart-fe-web --tail=100
kubectl -n folksart-fe port-forward svc/folksart-fe-web 18767:80 &
curl -fsS http://127.0.0.1:18767/healthz
curl -fsS http://127.0.0.1:18767/readyz
curl -fsS http://127.0.0.1:18767/bff/v1/health/ready
```

### Rollback

```bash
kubectl -n folksart-fe rollout undo deployment/folksart-fe-web
kubectl -n folksart-fe rollout status deployment/folksart-fe-web --timeout=180s
```
