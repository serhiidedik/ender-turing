output "blog_url" {
  value = "https://${var.blog_hostname}"
}

output "admin_url" {
  value = "https://${var.blog_hostname}/ghost"
}

output "ssh_hostname" {
  value = var.ssh_hostname
}

output "tunnel_id" {
  value = cloudflare_zero_trust_tunnel_cloudflared.this.id
}
