variable "name" {
  type = string
}

variable "vm_id" {
  description = "Proxmox VM ID"
  type        = number
}

variable "node_name" {
  type = string
}

variable "datastore_id" {
  description = "Datastore for the EFI vars, TPM state and the optional virtual disk"
  type        = string
}

variable "bridge" {
  type = string
}

variable "mac_address" {
  description = "NIC MAC address; pin it for adopted VMs so Windows keeps its network identity"
  type        = string
  default     = null
}

variable "cores" {
  type = number
}

variable "memory_mb" {
  type = number
}

variable "disk_gb" {
  description = "Size of the virtual system disk; 0 when Windows lives on a passed-through drive"
  type        = number
  default     = 0
}

variable "installer_iso_file_id" {
  description = "Windows installer ISO kept attached as the CD-ROM"
  type        = string
}

variable "boot_order" {
  type = list(string)
}

variable "pci_mappings" {
  description = "Names of cluster PCI resource mappings passed through, in hostpci slot order"
  type        = list(string)
  default     = []
}

variable "usb_mappings" {
  description = "Names of cluster USB resource mappings passed through, in usb slot order"
  type        = list(string)
  default     = []
}
