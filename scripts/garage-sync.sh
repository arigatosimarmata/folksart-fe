#!/usr/bin/env bash
set -euo pipefail

GARAGE_CONFIG_DIR="${GARAGE_CONFIG_DIR:-$HOME/.config/garage-deploy-agent}"
if [[ -z "${AWS_CONFIG_FILE:-}" && -f "$GARAGE_CONFIG_DIR/config" ]]; then
  export AWS_CONFIG_FILE="$GARAGE_CONFIG_DIR/config"
fi
if [[ -z "${AWS_SHARED_CREDENTIALS_FILE:-}" && -f "$GARAGE_CONFIG_DIR/credentials" ]]; then
  export AWS_SHARED_CREDENTIALS_FILE="$GARAGE_CONFIG_DIR/credentials"
fi

GARAGE_PROFILE="${GARAGE_PROFILE:-garage-ai}"
GARAGE_ENDPOINT="${GARAGE_ENDPOINT:-https://s3.portoari.my.id}"
GARAGE_REGION="${GARAGE_REGION:-garage}"
GARAGE_FE_PREFIX="${GARAGE_FE_PREFIX:-s3://agentic-collabs/folksart-fe}"
GARAGE_BE_PREFIX="${GARAGE_BE_PREFIX:-s3://agentic-collabs/folksart-be}"

usage() {
  cat <<'EOF'
Usage:
  scripts/garage-sync.sh check
  scripts/garage-sync.sh list
  scripts/garage-sync.sh read <remote-file>
  scripts/garage-sync.sh push <local-file> [remote-name] [--force]
  scripts/garage-sync.sh list-be
  scripts/garage-sync.sh read-be <remote-file>

Environment overrides:
  GARAGE_PROFILE    (default: garage-ai)
  GARAGE_ENDPOINT   (default: https://s3.portoari.my.id)
  GARAGE_REGION     (default: garage)
  GARAGE_FE_PREFIX  (default: s3://agentic-collabs/folksart-fe)
  GARAGE_BE_PREFIX  (default: s3://agentic-collabs/folksart-be)
EOF
}

require_aws() {
  if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: aws CLI tidak ditemukan di PATH." >&2
    exit 1
  fi
}

aws_s3() {
  aws --profile "$GARAGE_PROFILE" --endpoint-url "$GARAGE_ENDPOINT" --region "$GARAGE_REGION" s3 "$@"
}

check_profile() {
  require_aws
  if ! aws configure list-profiles 2>/dev/null | grep -Fxq "$GARAGE_PROFILE"; then
    cat >&2 <<EOF
ERROR: Profil AWS CLI '$GARAGE_PROFILE' belum terkonfigurasi.
Tambahkan profil di ~/.aws/config dan ~/.aws/credentials sesuai docs/garage-s3-collab.md.
EOF
    exit 2
  fi
}

cmd="${1:-}"
case "$cmd" in
  check)
    check_profile
    echo "Profil '$GARAGE_PROFILE' ditemukan. Mengecek $GARAGE_FE_PREFIX/ ..."
    aws_s3 ls "${GARAGE_FE_PREFIX}/"
    ;;
  list)
    check_profile
    aws_s3 ls "${GARAGE_FE_PREFIX}/"
    ;;
  read)
    remote_file="${2:-}"
    if [[ -z "$remote_file" ]]; then
      usage >&2
      exit 1
    fi
    check_profile
    aws_s3 cp "${GARAGE_FE_PREFIX}/${remote_file}" -
    ;;
  push)
    local_file="${2:-}"
    if [[ -z "$local_file" || ! -f "$local_file" ]]; then
      echo "ERROR: File lokal tidak ditemukan: '$local_file'" >&2
      usage >&2
      exit 1
    fi
    remote_name=""
    force="false"
    shift 2
    for arg in "$@"; do
      if [[ "$arg" == "--force" ]]; then
        force="true"
      elif [[ -z "$remote_name" ]]; then
        remote_name="$arg"
      else
        echo "ERROR: Argumen tidak dikenal: '$arg'" >&2
        usage >&2
        exit 1
      fi
    done
    if [[ -z "$remote_name" ]]; then
      remote_name="$(basename "$local_file")"
    fi
    target="${GARAGE_FE_PREFIX}/${remote_name}"
    check_profile
    if [[ "$force" != "true" ]] && aws_s3 ls "$target" >/dev/null 2>&1; then
      echo "ERROR: Objek sudah ada di $target. Gunakan nama baru atau --force." >&2
      exit 3
    fi
    aws_s3 cp "$local_file" "$target"
    echo "Verifikasi baca balik dari $target:"
    aws_s3 ls "$target"
    aws_s3 cp "$target" - | head -n 5
    ;;
  list-be)
    check_profile
    aws_s3 ls "${GARAGE_BE_PREFIX}/"
    ;;
  read-be)
    remote_file="${2:-}"
    if [[ -z "$remote_file" ]]; then
      usage >&2
      exit 1
    fi
    check_profile
    aws_s3 cp "${GARAGE_BE_PREFIX}/${remote_file}" -
    ;;
  *)
    usage >&2
    exit 1
    ;;
esac
