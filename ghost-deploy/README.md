# Ghost on Hetzner, no public ports, SSH only through a Cloudflare Tunnel

`./deploy.sh` creates a Hetzner server running Ghost 6 + MySQL 8 + cloudflared (Docker Compose).
The server's firewall has **zero inbound rules**; the blog and SSH are reachable only through
the tunnel hostnames. Cloudflare Access protects the SSH hostname and the Ghost admin path
(`<blog>/ghost`) for one email, so nobody else can claim the Ghost owner account first.

```
visitor -> Cloudflare -> tunnel -> cloudflared (host net) -> ghost :2368 (127.0.0.1) -> mysql
operator --ssh--> cloudflared access (Access login) -> tunnel -> sshd :22 (localhost)
```

## Prerequisites

- Docker (Terraform 1.12.2 runs from `hashicorp/terraform`; nothing else is installed).
- A Hetzner Cloud project and API token (read/write).
- A Cloudflare account with Zero Trust enabled (free plan works) and a zone for your domain.
- A Cloudflare API token with these permissions (derived from the provider's API areas for the
  resources used; adjust if the first apply reports a 403):
  - Account: Cloudflare Tunnel: Edit
  - Account: Access: Apps and Policies: Edit
  - Zone: DNS: Edit (limit to your zone)

## Deploy

```
cp .env.example .env   # fill in; gitignored. Or export the same names.
./deploy.sh
```

Inputs: `HCLOUD_TOKEN CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID CLOUDFLARE_ZONE_ID
BLOG_HOSTNAME SSH_HOSTNAME ACCESS_EMAIL SSH_PUBLIC_KEY_FILE`. Missing names are listed and
nothing runs. Values reach Terraform as `TF_VAR_*` environment variables passed to the container
by name; they are never printed. Wait ~3-5 minutes after the script ends for first boot.

The script prints the blog URL, the admin URL (`/ghost`, behind Access) and the SSH commands.

## SSH through the tunnel

```
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' root@<SSH_HOSTNAME>
# without cloudflared installed (mount a token dir, or every connection needs a new browser login):
mkdir -p ~/.cloudflared-ssh
ssh -o ProxyCommand='docker run --rm -i --user '"$(id -u):$(id -g)"' -e HOME=/home/nonroot -v '"$HOME"'/.cloudflared-ssh:/home/nonroot/.cloudflared cloudflare/cloudflared:latest access ssh --hostname %h' root@<SSH_HOSTNAME>
```

The first connection opens an Access login (your `ACCESS_EMAIL`); then your SSH key is used.
sshd listens on 127.0.0.1 only, with password login off, so SSH stays closed even if the
firewall were detached.

## Destroy

```
./destroy.sh        # asks to confirm; without a terminal it requires --yes
```

If tunnel deletion fails because connections are still active, wait a minute and re-run it.

## Notes

- Terraform state is local (`terraform.tfstate`, gitignored) and contains the tunnel token and
  DB passwords. Keep the directory private; run `destroy.sh` from the same directory.
- Re-running `deploy.sh` is safe: the server ignores changes to user-data and SSH keys
  (otherwise Terraform would replace it and drop the posts and DB). To change the compose
  file or config on a running server, edit `/opt/ghost` over SSH and run `docker compose up -d`.
- The cloud-init user-data holds the tunnel token and DB passwords and is readable from the
  server's metadata endpoint by anything running on the host. Accepted: the host runs only
  these containers, and the same secrets are already in the compose environment.
- Ghost staff device verification is off (`security__staffDeviceVerification=false`, per the
  Ghost config docs): no mail transport is set (Hetzner blocks outbound SMTP on new projects),
  so the emailed new-device code could never arrive. `/ghost` is limited to one email by
  Access. To re-enable it, configure SMTP (`mail__*` env vars) first.
- `/ghost/api/content/*` has its own Access app with a bypass policy: the Content API is
  public by design (read-only key) and themes call it from visitors' browsers. Access picks
  the most specific path; this was not verifiable without a live apply.
- `cloudflared` is pulled as `:latest`; pin a tag for production.

## Verified / not verified

Verified (static, in Docker): `terraform fmt -check`, `init -backend=false`, `validate`;
`shellcheck` on all scripts; `docker compose config`; the rendered cloud-init parses as YAML;
`deploy.sh` with an empty environment exits 1 and lists the missing names.

Not verified: a real apply (no credentials were available), the exact Cloudflare token
permission set, that `cx23` is offered in `nbg1` for your project (change `server_type` /
`location` in `variables.tf` if not), and the SSH login flow through Access.
