#!/usr/bin/env bash
# One-command deploy of Ghost on Hetzner Cloud behind a Cloudflare Tunnel.
set -euo pipefail

# shellcheck source=common.sh
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

check_inputs
export_tf_vars

tf init -input=false -no-color >/dev/null
tf apply -auto-approve -input=false -no-color

blog_url="$(tf output -raw blog_url)"
admin_url="$(tf output -raw admin_url)"
ssh_host="$(tf output -raw ssh_hostname)"

cat <<EOF

Deployed. The server has no public inbound ports; everything goes through the tunnel.
(First boot installs Docker and pulls images: allow ~3-5 minutes before the blog answers.)

  Blog:   $blog_url
  Admin:  $admin_url   (Cloudflare Access login as $ACCESS_EMAIL, then create the Ghost owner)

  SSH with cloudflared installed:
    ssh -o ProxyCommand='cloudflared access ssh --hostname %h' root@$ssh_host

  SSH with cloudflared from Docker (no install; the first run prints a login URL):
    ssh -o ProxyCommand='docker run --rm -i cloudflare/cloudflared:latest access ssh --hostname %h' root@$ssh_host
EOF
