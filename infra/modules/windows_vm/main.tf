terraform {
  required_version = ">= 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.122.0, < 1.0.0"
    }
  }
}

# Windows 11 guest: UEFI + TPM 2.0 on q35. Windows itself is installed by
# hand (from the attached ISO, or it already lives on a passed-through
# drive), so there is no cloud-init and no guest agent here.
resource "proxmox_virtual_environment_vm" "this" {
  name      = var.name
  node_name = var.node_name
  vm_id     = var.vm_id
  tags      = ["homelab", "opentofu"]

  on_boot         = false
  started         = false
  stop_on_destroy = true

  bios    = "ovmf"
  machine = "pc-q35-11.0" # pinned: Windows re-detects hardware when it moves
  # virtio-scsi-single is what the hand-made VMs were created with.
  scsi_hardware = "virtio-scsi-single"
  boot_order    = var.boot_order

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

  efi_disk {
    datastore_id      = var.datastore_id
    type              = "4m"
    pre_enrolled_keys = false
  }

  tpm_state {
    datastore_id = var.datastore_id
    version      = "v2.0"
  }

  # SATA and e1000 work with the stock Windows installer — no virtio driver
  # disk needed during setup.
  dynamic "disk" {
    for_each = var.disk_gb > 0 ? [1] : []

    content {
      datastore_id = var.datastore_id
      interface    = "sata0"
      size         = var.disk_gb
      discard      = "on"
      ssd          = true
    }
  }

  cdrom {
    file_id   = var.installer_iso_file_id
    interface = "ide2"
  }

  network_device {
    bridge      = var.bridge
    model       = "e1000"
    mac_address = var.mac_address
    firewall    = true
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

  dynamic "usb" {
    for_each = var.usb_mappings

    content {
      mapping = usb.value
      usb3    = true
    }
  }

  operating_system {
    type = "win11"
  }

  lifecycle {
    # EFI vars and TPM state hold the Windows boot entries and keys; never
    # let a config diff rebuild them.
    prevent_destroy = true
    ignore_changes  = [started, efi_disk, tpm_state]
  }
}
