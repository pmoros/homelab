variable "node_name" {
  description = "Proxmox node name (see `pvesh get /nodes` or the UI sidebar)"
  type        = string
  default     = "trinity"
}

variable "datastore_id" {
  description = "Datastore for guest disks and cloud-init"
  type        = string
  default     = "local-lvm"
}

variable "image_datastore_id" {
  description = "Datastore for downloaded images/templates (must allow iso + vztmpl content)"
  type        = string
  default     = "local"
}

variable "bridge" {
  description = "Network bridge guests attach to"
  type        = string
  default     = "vmbr0"
}

variable "gateway" {
  description = "IPv4 gateway for guests"
  type        = string
  default     = "192.168.128.1"
}

variable "admin_username" {
  description = "Admin user created on VMs via cloud-init"
  type        = string
  default     = "pmoros"
}

variable "admin_ssh_public_keys" {
  description = "SSH public keys granted access to guests (one per machine you work from)"
  type        = list(string)
}

variable "ubuntu_gpu_ipv4_cidr" {
  description = "Static address for the Ubuntu GPU VM"
  type        = string
  default     = "192.168.128.70/24"

  validation {
    condition     = can(cidrhost(var.ubuntu_gpu_ipv4_cidr, 0))
    error_message = "ubuntu_gpu_ipv4_cidr must be a valid CIDR, e.g. 192.168.128.70/24."
  }
}

variable "ubuntu_server_ipv4_cidr" {
  description = "Static address for the small Ubuntu test VM"
  type        = string
  default     = "192.168.128.71/24"

  validation {
    condition     = can(cidrhost(var.ubuntu_server_ipv4_cidr, 0))
    error_message = "ubuntu_server_ipv4_cidr must be a valid CIDR, e.g. 192.168.128.71/24."
  }
}

variable "gpu_vm_cores" {
  description = "vCPUs for each GPU VM (Windows11 and ubuntu-gpu are kept the same size)"
  type        = number
  default     = 12
}

variable "gpu_vm_memory_mb" {
  description = "Memory for each GPU VM"
  type        = number
  default     = 20480
}

variable "host_memory_mb" {
  description = "Usable memory on the node, as reported by `free -m`"
  type        = number
  default     = 31744
}

variable "datastore_capacity_gb" {
  description = "Capacity of the guest datastore (local-lvm thin pool)"
  type        = number
  default     = 793
}

variable "windows_iso_file_id" {
  description = "Windows 11 installer ISO, uploaded to the node by hand"
  type        = string
  default     = "local:iso/Win11_25H2_English_x64_v2.iso"
}

variable "lan_cidr" {
  description = "Home LAN that trinity advertises to the tailnet as a subnet router"
  type        = string
  default     = "192.168.128.0/24"

  validation {
    condition     = can(cidrhost(var.lan_cidr, 0))
    error_message = "lan_cidr must be a valid CIDR, e.g. 192.168.128.0/24."
  }
}
