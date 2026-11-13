terraform {
  required_version = ">= 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.122.0, < 1.0.0"
    }
  }
}

resource "proxmox_virtual_environment_vm" "this" {
  name      = var.name
  node_name = var.node_name
  vm_id     = var.vm_id
  tags      = ["homelab", "opentofu"]

  # The guest agent is installed by the ansible baseline role, not the cloud
  # image; keep it disabled here so tofu never blocks waiting for it, and use
  # a plain stop (not agent shutdown) on destroy.
  stop_on_destroy = true

  agent {
    enabled = false
  }

  cpu {
    cores = var.cores
    type  = "host"
  }

  memory {
    dedicated = var.memory_mb
  }

  disk {
    datastore_id = var.datastore_id
    file_id      = var.image_file_id
    interface    = "virtio0"
    discard      = "on"
    size         = var.disk_gb
  }

  network_device {
    bridge = var.bridge
  }

  # Debian cloud images route their console to the serial port.
  serial_device {}

  operating_system {
    type = "l26"
  }

  initialization {
    datastore_id = var.datastore_id

    ip_config {
      ipv4 {
        address = var.ipv4_cidr
        gateway = var.gateway
      }
    }

    user_account {
      username = var.username
      keys     = var.ssh_public_keys
    }
  }
}
