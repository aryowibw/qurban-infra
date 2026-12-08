terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.66.0"
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint  # Format: "https://IP-PROXMOX:8006/"
  api_token = var.proxmox_api_token # Format: "terraform@pam!provider=xxxxxxxx-xxxx-xxxx"
  insecure  = true                  # Ubah ke false jika Proxmox menggunakan SSL valid
}

# Cloud-Init Snippet untuk otomatis install Docker & Docker Compose saat VM boot
resource "proxmox_virtual_environment_file" "cloud_init_docker" {
  content_type = "snippets"
  datastore_id = "local"
  node_name    = var.proxmox_node_name

  source_raw {
    data = <<-EOF
      #cloud-config
      package_update: true
      packages:
        - docker.io
        - docker-compose-v2
        - mysql-client
      runcmd:
        - systemctl enable --now docker
        - usermod -aG docker ubuntu
    EOF

    file_name = "qurban-failover-cloud-init.yaml"
  }
}

resource "proxmox_virtual_environment_vm" "qurban_failover_vm" {
  name        = "qurban-failover-node"
  description = "Failover Node untuk Sistem Kupon Qurban (Cloudflare Tunnel)"
  node_name   = var.proxmox_node_name
  vm_id       = 201

  clone {
    vm_id = var.ubuntu_template_id # ID Template Ubuntu 24.04 Cloud-Init (misal: 9000)
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096 # 4 GB RAM
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 32 # 32 GB SSD
  }

  network_device {
    bridge = "vmbr0"
  }

  initialization {
    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      username = "ubuntu"
      keys     = [var.ssh_public_key]
    }

    user_data_file_id = proxmox_virtual_environment_file.cloud_init_docker.id
  }
}
