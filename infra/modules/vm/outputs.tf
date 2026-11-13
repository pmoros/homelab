output "name" {
  value = proxmox_virtual_environment_vm.this.name
}

output "vm_id" {
  value = proxmox_virtual_environment_vm.this.vm_id
}

output "ipv4_address" {
  description = "Static IPv4 address (without prefix length)"
  value       = split("/", var.ipv4_cidr)[0]
}

output "vm" {
  description = "The full VM resource, for contract tests"
  value       = proxmox_virtual_environment_vm.this
}
