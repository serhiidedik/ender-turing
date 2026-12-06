locals {
  # Ghost listens on loopback; cloudflared runs with host networking.
  ghost_origin = "http://127.0.0.1:2368"
  ssh_origin   = "ssh://127.0.0.1:22"
}

# ---------------------------------------------------------------- secrets

resource "random_password" "db_root" {
  length  = 32
  special = false
}

resource "random_password" "db_user" {
  length  = 32
  special = false
}

resource "random_id" "tunnel_secret" {
  byte_length = 32
}

# ------------------------------------------------------------- cloudflare

resource "cloudflare_zero_trust_tunnel_cloudflared" "this" {
  account_id    = var.cloudflare_account_id
  name          = var.name
  config_src    = "cloudflare"
  tunnel_secret = random_id.tunnel_secret.b64_std
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "this" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "this" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id

  config = {
    ingress = [
      { hostname = var.blog_hostname, service = local.ghost_origin },
      { hostname = var.ssh_hostname, service = local.ssh_origin },
      { service = "http_status:404" },
    ]
  }
}

# Access: SSH host and the Ghost admin path accept one operator email only.
resource "cloudflare_zero_trust_access_application" "ssh" {
  account_id = var.cloudflare_account_id
  name       = "${var.name}-ssh"
  type       = "self_hosted"

  destinations = [{ type = "public", uri = var.ssh_hostname }]

  policies = [{
    name       = "operator only"
    decision   = "allow"
    precedence = 1
    include    = [{ email = { email = var.access_email } }]
  }]
}

resource "cloudflare_zero_trust_access_application" "ghost_admin" {
  account_id = var.cloudflare_account_id
  name       = "${var.name}-admin"
  type       = "self_hosted"

  destinations = [
    { type = "public", uri = "${var.blog_hostname}/ghost" },
    { type = "public", uri = "${var.blog_hostname}/ghost/*" },
  ]

  policies = [{
    name       = "operator only"
    decision   = "allow"
    precedence = 1
    include    = [{ email = { email = var.access_email } }]
  }]
}

# Ghost's Content API is public by design (read-only key) and themes call it from
# visitors' browsers (e.g. search), so it bypasses the /ghost admin app above.
resource "cloudflare_zero_trust_access_application" "ghost_content_api" {
  account_id = var.cloudflare_account_id
  name       = "${var.name}-content-api"
  type       = "self_hosted"

  destinations = [{ type = "public", uri = "${var.blog_hostname}/ghost/api/content/*" }]

  policies = [{
    name       = "public content api"
    decision   = "bypass"
    precedence = 1
    include    = [{ everyone = {} }]
  }]
}

# DNS is created after Access so /ghost is never public, even briefly.
resource "cloudflare_dns_record" "blog" {
  zone_id    = var.cloudflare_zone_id
  name       = var.blog_hostname
  type       = "CNAME"
  content    = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
  proxied    = true
  ttl        = 1
  depends_on = [cloudflare_zero_trust_access_application.ghost_admin, cloudflare_zero_trust_access_application.ghost_content_api]
}

resource "cloudflare_dns_record" "ssh" {
  zone_id    = var.cloudflare_zone_id
  name       = var.ssh_hostname
  type       = "CNAME"
  content    = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
  proxied    = true
  ttl        = 1
  depends_on = [cloudflare_zero_trust_access_application.ssh]
}

# ----------------------------------------------------------------- hetzner

resource "hcloud_ssh_key" "operator" {
  name       = var.name
  public_key = var.ssh_public_key
}

# Zero rules: all inbound traffic is dropped, outbound stays open
# (cloudflared dials out to Cloudflare, apt and Docker Hub need it too).
resource "hcloud_firewall" "deny_all_inbound" {
  name = "${var.name}-deny-inbound"
}

resource "hcloud_server" "ghost" {
  name         = var.name
  image        = "ubuntu-24.04"
  server_type  = var.server_type
  location     = var.location
  ssh_keys     = [hcloud_ssh_key.operator.id]
  firewall_ids = [hcloud_firewall.deny_all_inbound.id]

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    blog_hostname    = var.blog_hostname
    db_root_password = random_password.db_root.result
    db_password      = random_password.db_user.result
    tunnel_token     = data.cloudflare_zero_trust_tunnel_cloudflared_token.this.token
    compose          = file("${path.module}/compose.yaml")
  })

  depends_on = [cloudflare_zero_trust_tunnel_cloudflared_config.this]

  # Re-running deploy.sh must never replace the server (it would drop the DB and
  # content volumes). Change a running server over SSH instead.
  lifecycle {
    ignore_changes = [user_data, ssh_keys]
  }
}
