#!/usr/bin/env bash
# Shared by deploy.sh and destroy.sh (sourced, not run).
# Loads .env, checks inputs by NAME, and wraps Terraform running in Docker.

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_IMAGE="hashicorp/terraform:1.12.2"

if [ -f "$DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$DIR/.env"
  set +a
fi

REQUIRED_VARS=(HCLOUD_TOKEN CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID CLOUDFLARE_ZONE_ID
  BLOG_HOSTNAME SSH_HOSTNAME ACCESS_EMAIL SSH_PUBLIC_KEY_FILE)

check_inputs() {
  local missing=() name
  for name in "${REQUIRED_VARS[@]}"; do
    [ -n "${!name:-}" ] || missing+=("$name")
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    echo "Missing required variables: ${missing[*]}" >&2
    echo "Export them or put them in $DIR/.env (see .env.example)." >&2
    exit 1
  fi
  if [ ! -r "$SSH_PUBLIC_KEY_FILE" ]; then
    echo "SSH_PUBLIC_KEY_FILE is not a readable file" >&2
    exit 1
  fi
  command -v docker >/dev/null || { echo "docker is required" >&2; exit 1; }
}

export_tf_vars() {
  export TF_VAR_hcloud_token="$HCLOUD_TOKEN"
  export TF_VAR_cloudflare_api_token="$CLOUDFLARE_API_TOKEN"
  export TF_VAR_cloudflare_account_id="$CLOUDFLARE_ACCOUNT_ID"
  export TF_VAR_cloudflare_zone_id="$CLOUDFLARE_ZONE_ID"
  export TF_VAR_blog_hostname="$BLOG_HOSTNAME"
  export TF_VAR_ssh_hostname="$SSH_HOSTNAME"
  export TF_VAR_access_email="$ACCESS_EMAIL"
  TF_VAR_ssh_public_key="$(cat "$SSH_PUBLIC_KEY_FILE")"
  export TF_VAR_ssh_public_key
}

# Terraform in Docker: only this directory is mounted; secrets travel as
# environment variables passed by name (values are never on the command line).
tf() {
  docker run --rm -i \
    --user "$(id -u):$(id -g)" \
    -v "$DIR:/work" -w /work \
    -e HOME=/tmp -e TF_IN_AUTOMATION=1 -e TF_INPUT=0 \
    -e TF_VAR_hcloud_token -e TF_VAR_cloudflare_api_token \
    -e TF_VAR_cloudflare_account_id -e TF_VAR_cloudflare_zone_id \
    -e TF_VAR_blog_hostname -e TF_VAR_ssh_hostname -e TF_VAR_access_email \
    -e TF_VAR_ssh_public_key \
    "$TF_IMAGE" "$@"
}
