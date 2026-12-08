terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.66.0"
    }
  }
}

provider "proxmox" {
  endpoint = var.proxmox_api_url
  insecure = true
}

variable "proxmox_api_url" {
  type    = string
  default = "https://192.168.1"
}

resource "proxmox_virtual_environment_vm" "qurban_failover_vm" {
  name      = "qurban-failover-node"
  node_name = "pve-local-01"
  vm_id     = 201

  clone {
    vm_id = 9000 # Ubuntu 24.04 Cloud-Init Template
  }

  cpu {
    cores = 2
    type  = "host"
  }

  memory {
    dedicated = 4096
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 32
  }

  network_device {
    bridge = "vmbr0"
  }
}
