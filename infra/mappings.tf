# Cluster resource mappings: the names VMs use to refer to passed-through
# hardware. An API token can only pass through mapped devices, and a mapping
# pins vendor/device IDs so a reshuffled PCI address fails loudly at VM start.
#
# iommu_group is mandatory and is checked by Proxmox on every VM start. The
# numbers below are the groups under pcie_acs_override (see the
# pve_passthrough role); they change if that flag, the BIOS or the card
# layout changes — re-read them with `pvesh get /nodes/trinity/hardware/pci`.

resource "proxmox_hardware_mapping_pci" "gpu" {
  name    = "gpu"
  comment = "GeForce GTX 1660 SUPER, all functions (VGA, HDMI audio, USB-C)"

  map = [{
    node         = var.node_name
    id           = "10de:21c4"
    path         = "0000:08:00"
    subsystem_id = "1462:c75a"
    iommu_group  = 25
  }]
}

resource "proxmox_hardware_mapping_pci" "win_nvme" {
  name    = "win-nvme"
  comment = "Samsung 990 EVO Plus 1TB holding the bare-metal Windows 11 install"

  map = [{
    node         = var.node_name
    id           = "144d:a80d"
    path         = "0000:05:00"
    subsystem_id = "144d:a801"
    iommu_group  = 22
  }]
}

resource "proxmox_hardware_mapping_pci" "onboard_audio" {
  name    = "onboard-audio"
  comment = "Motherboard HD audio (rear jacks), used by Windows11"

  map = [{
    node         = var.node_name
    id           = "1022:1487"
    path         = "0000:0a:00.4"
    subsystem_id = "1043:8797"
    iommu_group  = 33
  }]
}

# Desk peripherals for Windows11. Matched by device ID, not port: USB bus
# numbers shift depending on whether the GPU's own USB controller is bound
# to the host (rescue boot) or to vfio-pci (normal boot).
resource "proxmox_hardware_mapping_usb" "desk_usb_1" {
  name    = "desk-usb-1"
  comment = "2.4G wireless receiver"

  map = [{
    node = var.node_name
    id   = "3554:fa09"
  }]
}

resource "proxmox_hardware_mapping_usb" "desk_usb_2" {
  name    = "desk-usb-2"
  comment = "Rapoo gaming device"

  map = [{
    node = var.node_name
    id   = "24ae:185a"
  }]
}
