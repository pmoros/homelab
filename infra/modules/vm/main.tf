terraform {
  required_version = ">= 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.122.0, < 1.0.0"
    }
  }
}

# Proxmox's own cloud-init network config renames the NIC to eth0, which
# fails on images that bring the link up in the initrd (Ubuntu 26.04): the
# static address then never applies and the guest falls back to DHCP. This
# snippet matches the NIC as it is instead of renaming it.
resource "proxmox_virtual_environment_file" "network_config" {
  content_type = "snippets"
  datastore_id = var.snippets_datastore_id
  node_name    = var.node_name

  source_raw {
    file_name = "${var.name}-network-config.yaml"
    data = yamlencode({
      version = 2
      ethernets = {
        lan = {
          match       = { name = "en*" }
          addresses   = [var.ipv4_cidr]
          routes      = [{ to = "default", via = var.gateway }]
          nameservers = { addresses = [var.nameserver] }
        }
      }
    })
  }
}

resource "proxmox_virtual_environment_vm" "this" {
  name      = var.name
  node_name = var.node_name
  vm_id     = var.vm_id
  tags      = ["homelab", "opentofu"]

  on_boot = var.on_boot
  bios    = var.firmware
  machine = var.machine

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

  dynamic "efi_disk" {
    for_each = var.firmware == "ovmf" ? [1] : []

    content {
      datastore_id = var.datastore_id
      type         = "4m"
      # No Secure Boot: the NVIDIA kernel modules are not signed for it.
      pre_enrolled_keys = false
    }
  }

  dynamic "hostpci" {
    for_each = var.pci_mappings

    content {
      device  = "hostpci${hostpci.key}"
      mapping = hostpci.value
      pcie    = true
      rombar  = true
    }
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
    datastore_id         = var.datastore_id
    network_data_file_id = proxmox_virtual_environment_file.network_config.id
    # No full apt upgrade on first boot: it must come up without internet,
    # and unattended-upgrades (baseline role) takes over from there.
    upgrade = false

    user_account {
      username = var.username
      keys     = var.ssh_public_keys
    }
  }

  # Power state is the operator's call (the two GPU VMs take turns on one
  # card); an apply must never start or stop a guest behind their back.
  lifecycle {
    ignore_changes = [started]
  }
}
