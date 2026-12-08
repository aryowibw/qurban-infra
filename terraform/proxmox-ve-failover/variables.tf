variable "proxmox_endpoint" {
  type        = string
  description = "URL API Proxmox VE lengkap dengan port 8006"
}

variable "proxmox_api_token" {
  type        = string
  sensitive   = true
  description = "API Token Proxmox VE"
}

variable "proxmox_node_name" {
  type    = string
  default = "pve"
}

variable "ubuntu_template_id" {
  type    = number
  default = 9000
}

variable "ssh_public_key" {
  type        = string
  description = "SSH Public Key untuk akses ke VM"
}
