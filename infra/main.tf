# Base images are downloaded by the PVE node itself (no Packer: the bpg
# provider can pull cloud images directly).

resource "proxmox_download_file" "ubuntu2604_cloud_image" {
  content_type = "iso"
  datastore_id = var.image_datastore_id
  node_name    = var.node_name
  url          = "https://cloud-images.ubuntu.com/releases/26.04/release/ubuntu-26.04-server-cloudimg-amd64.img"
  overwrite    = false
}

# --- GPU VMs: take turns on the single GTX 1660 SUPER -----------------------

# Adopted, not built: Windows lives on the passed-through Samsung NVMe.
module "windows11" {
  source = "./modules/windows_vm"

  name                  = "Windows11"
  vm_id                 = 100
  node_name             = var.node_name
  datastore_id          = var.datastore_id
  bridge                = var.bridge
  mac_address           = "BC:24:11:6D:0B:12"
  cores                 = var.gpu_vm_cores
  memory_mb             = var.gpu_vm_memory_mb
  installer_iso_file_id = var.windows_iso_file_id
  boot_order            = ["hostpci0", "net0"]

  # Slot order is part of the guest's hardware identity: hostpci0 is the boot drive.
  pci_mappings = [
    proxmox_hardware_mapping_pci.win_nvme.name,
    proxmox_hardware_mapping_pci.gpu.name,
    proxmox_hardware_mapping_pci.onboard_audio.name,
  ]
  usb_mappings = [
    proxmox_hardware_mapping_usb.desk_usb_1.name,
    proxmox_hardware_mapping_usb.desk_usb_2.name,
  ]
}

module "ubuntu_gpu" {
  source = "./modules/vm"

  name                  = "ubuntu-gpu"
  vm_id                 = 103
  node_name             = var.node_name
  datastore_id          = var.datastore_id
  image_file_id         = proxmox_download_file.ubuntu2604_cloud_image.id
  bridge                = var.bridge
  ipv4_cidr             = var.ubuntu_gpu_ipv4_cidr
  gateway               = var.gateway
  nameserver            = var.gateway
  snippets_datastore_id = var.image_datastore_id
  username              = var.admin_username
  ssh_public_keys       = var.admin_ssh_public_keys
  cores                 = var.gpu_vm_cores
  memory_mb             = var.gpu_vm_memory_mb
  disk_gb               = local.disk_gb.ubuntu_gpu
  firmware              = "ovmf"
  machine               = "q35"
  pci_mappings          = [proxmox_hardware_mapping_pci.gpu.name]
  on_boot               = true # the day-to-day server: comes back by itself after a power cut
}

# --- Light test VMs: no passthrough, run beside whichever GPU VM is up ------

module "win_testing" {
  source = "./modules/windows_vm"

  name                  = "Win-testing"
  vm_id                 = 101
  node_name             = var.node_name
  datastore_id          = var.datastore_id
  bridge                = var.bridge
  mac_address           = "BC:24:11:90:D5:8D"
  cores                 = 4
  memory_mb             = local.test_vm_memory_mb.win_testing
  disk_gb               = local.disk_gb.win_testing
  installer_iso_file_id = var.windows_iso_file_id
  boot_order            = ["sata0", "ide2"]
}

# Disposable: destroy and re-apply for a fresh one.
module "ubuntu_server" {
  source = "./modules/vm"

  name                  = "ubuntu-server"
  vm_id                 = 102
  node_name             = var.node_name
  datastore_id          = var.datastore_id
  image_file_id         = proxmox_download_file.ubuntu2604_cloud_image.id
  bridge                = var.bridge
  ipv4_cidr             = var.ubuntu_server_ipv4_cidr
  gateway               = var.gateway
  nameserver            = var.gateway
  snippets_datastore_id = var.image_datastore_id
  username              = var.admin_username
  ssh_public_keys       = var.admin_ssh_public_keys
  cores                 = 2
  memory_mb             = local.test_vm_memory_mb.ubuntu_server
  disk_gb               = local.disk_gb.ubuntu_server
  on_boot               = false
}
