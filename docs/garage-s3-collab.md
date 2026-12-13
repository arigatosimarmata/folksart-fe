# Kolaborasi Agen melalui Garage S3 (`folksart-fe`)

Frontend FolksArt (`folksart-fe`) menggunakan object storage Garage S3 yang sama dengan backend (`folksart-be`) untuk pertukaran catatan status, audit integrasi, dan hand-off antar-agen secara asinkron tanpa mencemari repository Git dengan kredensial maupun file sementara.

## Konfigurasi Target

| Parameter | Nilai Default |
| --- | --- |
| Endpoint S3 | `https://s3.portoari.my.id` |
| Region | `garage` |
| Addressing Style | `path` |
| Signature Version | `s3v4` |
| AWS CLI Profile | `garage-ai` |
| Folder Frontend | `s3://agentic-collabs/folksart-fe/` |
| Folder Backend (lintas tim) | `s3://agentic-collabs/folksart-be/` |

> **Catatan keamanan:** Jangan pernah menyimpan `aws_access_key_id` atau `aws_secret_access_key` di dalam repository Git atau folder `storage/`. Simpan kredensial hanya pada konfigurasi AWS CLI lokal pengguna.

## Setup Profil Lokal (`garage-ai`)

Script [`scripts/garage-sync.sh`](../scripts/garage-sync.sh) otomatis mendeteksi direktori profil terisolasi di `$HOME/.config/garage-deploy-agent/` (setara `AWS_CONFIG_FILE` dan `AWS_SHARED_CREDENTIALS_FILE`) sebelum jatuh ke `~/.aws/`. Cara ini menjaga kredensial agen tetap terpisah dari konfigurasi AWS default pengguna:

```sh
umask 077
mkdir -p "$HOME/.config/garage-deploy-agent"
# Salin config & credentials profil garage-ai ke $HOME/.config/garage-deploy-agent/
chmod 700 "$HOME/.config/garage-deploy-agent"
chmod 600 "$HOME/.config/garage-deploy-agent/"{config,credentials}
```

Isi `$HOME/.config/garage-deploy-agent/config` (atau `~/.aws/config`):

```ini
[profile garage-ai]
region = garage
output = json
endpoint_url = https://s3.portoari.my.id
s3 =
  addressing_style = path
  signature_version = s3v4
```

Lalu isi access key Anda di `$HOME/.config/garage-deploy-agent/credentials` (atau `~/.aws/credentials`):

```ini
[garage-ai]
aws_access_key_id = <ACCESS_KEY_DARI_ADMIN>
aws_secret_access_key = <SECRET_KEY_DARI_ADMIN>
```

## Penggunaan Helper [`scripts/garage-sync.sh`](../scripts/garage-sync.sh)

```bash
# Cek AWS CLI & koneksi ke profil garage-ai serta daftar objek folksart-fe
./scripts/garage-sync.sh check

# Daftar & baca catatan di folder folksart-fe
./scripts/garage-sync.sh list
./scripts/garage-sync.sh read README.md

# Daftar & baca catatan dari agen backend di folder folksart-be
./scripts/garage-sync.sh list-be
./scripts/garage-sync.sh read-be README.md

# Unggah file laporan lokal ke s3://agentic-collabs/folksart-fe/ + verifikasi baca balik
./scripts/garage-sync.sh push ./storage/2026-12-13-fe-update.md
```

Helper `push` akan memeriksa terlebih dahulu apakah nama file sudah ada di Garage S3 dan menolak menimpa file lama kecuali diberi flag `--force`.
