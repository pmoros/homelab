variable "name" {
  description = "Container hostname (also used as ansible inventory hostname)"
  type        = string
}

variable "vm_id" {
  description = "Proxmox CT ID"
  type        = number
}

variable "node_name" {
  type = string
}

variable "datastore_id" {
  type = string
}

variable "template_file_id" {
  description = "file_id of the downloaded LXC template"
  type        = string
}

variable "bridge" {
  type = string
}

variable "ipv4_cidr" {
  description = "Static address in CIDR form, e.g. 192.168.128.61/24"
  type        = string

  validation {
    condition     = can(cidrhost(var.ipv4_cidr, 0))
    error_message = "ipv4_cidr must be a valid CIDR, e.g. 192.168.128.61/24."
  }
}

variable "gateway" {
  type = string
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
  default = 1
}

variable "memory_mb" {
  type    = number
  default = 512
}

variable "disk_gb" {
  type    = number
  default = 8
}
