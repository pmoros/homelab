output "guests" {
  description = "Guest map consumed by scripts/gen-inventory.sh to build the ansible inventory (Linux guests only)"
  value = {
    (module.ubuntu_gpu.name) = {
      ip     = module.ubuntu_gpu.ipv4_address
      user   = var.admin_username
      type   = "vm"
      groups = ["gpu", "tailnet"]
    }
    (module.ubuntu_server.name) = {
      ip     = module.ubuntu_server.ipv4_address
      user   = var.admin_username
      type   = "vm"
      groups = []
    }
  }
}

output "memory_budget_mb" {
  description = "Worst-case set of concurrently running guests (one GPU VM plus both test VMs) against host memory"
  value = {
    guests       = local.worst_case_memory_mb
    host_reserve = var.host_memory_mb - local.worst_case_memory_mb
  }
}

output "disk_budget_gb" {
  description = "Virtual disks allocated from the guest datastore against its capacity"
  value = {
    allocated = local.allocated_disk_gb
    free      = var.datastore_capacity_gb - local.allocated_disk_gb
  }
}

output "tailscale_auth_key_router" {
  description = "Join key for trinity (tag:subnet-router); read by scripts/with-tailscale-keys.sh"
  value       = tailscale_tailnet_key.router.key
  sensitive   = true
}

output "tailscale_auth_key_server" {
  description = "Join key for tailnet guests (tag:server); read by scripts/with-tailscale-keys.sh"
  value       = tailscale_tailnet_key.server.key
  sensitive   = true
}
