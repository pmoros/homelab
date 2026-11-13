output "guests" {
  description = "Guest map consumed by scripts/gen-inventory.sh to build the ansible inventory"
  value = {
    (module.example_vm.name) = {
      ip     = module.example_vm.ipv4_address
      user   = var.admin_username
      type   = "vm"
      groups = []
    }
    (module.docker_vm.name) = {
      ip     = module.docker_vm.ipv4_address
      user   = var.admin_username
      type   = "vm"
      groups = ["docker"]
    }
    (module.example_lxc.name) = {
      ip     = module.example_lxc.ipv4_address
      user   = "root" # LXC cloud-init only injects root keys; baseline role adds the admin user
      type   = "lxc"
      groups = []
    }
  }
}
