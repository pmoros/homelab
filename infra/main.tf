# Base images are downloaded by the PVE node itself (no Packer: the bpg
# provider can pull cloud images and LXC templates directly).

resource "proxmox_download_file" "debian13_cloud_image" {
  content_type = "iso"
  datastore_id = var.image_datastore_id
  node_name    = var.node_name
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
  # PVE only imports VM disks from .img/.iso names, hence the rename.
  file_name = "debian-13-genericcloud-amd64.img"
  overwrite = false
}

resource "proxmox_download_file" "debian13_lxc_template" {
  content_type = "vztmpl"
  datastore_id = var.image_datastore_id
  node_name    = var.node_name
  url          = "http://download.proxmox.com/images/system/debian-13-standard_13.6-1_amd64.tar.zst"
  overwrite    = false
}

module "example_vm" {
  source = "./modules/vm"

  name            = "example-vm"
  vm_id           = 1000
  node_name       = var.node_name
  datastore_id    = var.datastore_id
  image_file_id   = proxmox_download_file.debian13_cloud_image.id
  bridge          = var.bridge
  ipv4_cidr       = var.example_vm_ipv4_cidr
  gateway         = var.gateway
  username        = var.admin_username
  ssh_public_keys = var.admin_ssh_public_keys
}

module "docker_vm" {
  source = "./modules/vm"

  name            = "docker-vm"
  vm_id           = 1001
  node_name       = var.node_name
  datastore_id    = var.datastore_id
  image_file_id   = proxmox_download_file.debian13_cloud_image.id
  bridge          = var.bridge
  ipv4_cidr       = var.docker_vm_ipv4_cidr
  gateway         = var.gateway
  username        = var.admin_username
  ssh_public_keys = var.admin_ssh_public_keys
  cores           = 4
  memory_mb       = 8192
  disk_gb         = 60
}

module "example_lxc" {
  source = "./modules/lxc"

  name             = "example-lxc"
  vm_id            = 1100
  node_name        = var.node_name
  datastore_id     = var.datastore_id
  template_file_id = proxmox_download_file.debian13_lxc_template.id
  bridge           = var.bridge
  ipv4_cidr        = var.example_lxc_ipv4_cidr
  gateway          = var.gateway
  ssh_public_keys  = var.admin_ssh_public_keys
}
