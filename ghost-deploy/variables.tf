variable "hcloud_token" {
  description = "Hetzner Cloud API token (read/write)."
  type        = string
  sensitive   = true
}

variable "cloudflare_api_token" {
  description = "Cloudflare API token, see README for the permissions."
  type        = string
  sensitive   = true
}

variable "cloudflare_account_id" {
  description = "Cloudflare account ID (owns the tunnel and Access apps)."
  type        = string
}

variable "cloudflare_zone_id" {
  description = "Zone ID of the domain that holds the blog and SSH hostnames."
  type        = string
}

variable "blog_hostname" {
  description = "Public blog hostname, e.g. blog.example.com."
  type        = string
}

variable "ssh_hostname" {
  description = "Hostname that exposes SSH through the tunnel, e.g. ssh.example.com."
  type        = string
}

variable "access_email" {
  description = "The one email allowed through Cloudflare Access (SSH and /ghost admin)."
  type        = string
}

variable "ssh_public_key" {
  description = "Contents of the operator's SSH public key."
  type        = string
}

variable "server_type" {
  description = "Hetzner server type."
  type        = string
  default     = "cx23"
}

variable "location" {
  description = "Hetzner location."
  type        = string
  default     = "nbg1"
}

variable "name" {
  description = "Name prefix for every created resource."
  type        = string
  default     = "ghost-blog"
}
