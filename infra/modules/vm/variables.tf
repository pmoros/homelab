variable "name" {
  description = "VM name (also used as ansible inventory hostname)"
  type        = string
}

variable "vm_id" {
  description = "Proxmox VM ID"
  type        = number
}

variable "node_name" {
  type = string
}

variable "datastore_id" {
  type = string
}

variable "image_file_id" {
  description = "file_id of the downloaded cloud image the root disk is created from"
  type        = string
}

variable "bridge" {
  type = string
}

variable "ipv4_cidr" {
  description = "Static address in CIDR form, e.g. 192.168.128.60/24"
  type        = string

  validation {
    condition     = can(cidrhost(var.ipv4_cidr, 0))
    error_message = "ipv4_cidr must be a valid CIDR, e.g. 192.168.128.60/24."
  }
}

variable "gateway" {
  type = string
}

variable "nameserver" {
  type = string
}

variable "snippets_datastore_id" {
  description = "Datastore holding the cloud-init network snippet (must allow snippets content)"
  type        = string
}

variable "username" {
  description = "Admin user created via cloud-init"
  type        = string
}

variable "ssh_public_keys" {
  type = list(string)

  validation {
    condition     = length(var.ssh_public_keys) > 0
    error_message = "At least one SSH public key is required — password auth is never enabled."
  }
}

variable "cores" {
  type    = number
  default = 2
}

variable "memory_mb" {
  type    = number
  default = 2048
}

variable "disk_gb" {
  type    = number
  default = 20
}

variable "firmware" {
  description = "seabios, or ovmf (UEFI) — required together with machine q35 for PCIe passthrough"
  type        = string
  default     = "seabios"

  validation {
    condition     = contains(["seabios", "ovmf"], var.firmware)
    error_message = "firmware must be seabios or ovmf."
  }
}

variable "machine" {
  description = "QEMU machine type; null keeps the Proxmox default (i440fx)"
  type        = string
  default     = null
}

variable "pci_mappings" {
  description = "Names of cluster PCI resource mappings passed through to this VM"
  type        = list(string)
  default     = []
}

variable "on_boot" {
  description = "Start the VM when the host boots"
  type        = bool
  default     = true
}
