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

variable "example_vm_ipv4_cidr" {
  description = "Static address for the example VM"
  type        = string
  default     = "192.168.128.60/24"

  validation {
    condition     = can(cidrhost(var.example_vm_ipv4_cidr, 0))
    error_message = "example_vm_ipv4_cidr must be a valid CIDR, e.g. 192.168.128.60/24."
  }
}

variable "docker_vm_ipv4_cidr" {
  description = "Static address for the docker host VM"
  type        = string
  default     = "192.168.128.62/24"

  validation {
    condition     = can(cidrhost(var.docker_vm_ipv4_cidr, 0))
    error_message = "docker_vm_ipv4_cidr must be a valid CIDR, e.g. 192.168.128.62/24."
  }
}

variable "example_lxc_ipv4_cidr" {
  description = "Static address for the example LXC container"
  type        = string
  default     = "192.168.128.61/24"

  validation {
    condition     = can(cidrhost(var.example_lxc_ipv4_cidr, 0))
    error_message = "example_lxc_ipv4_cidr must be a valid CIDR, e.g. 192.168.128.61/24."
  }
}
