# Unit tests for the infra contract. The provider is mocked, so these run
# anywhere (CI included) with no Proxmox access and no real credentials.
# They back the @static scenarios in tests/acceptance/features/.

mock_provider "proxmox" {
  # The provider validates file IDs by format; mocked computed IDs must look real.
  mock_resource "proxmox_download_file" {
    defaults = {
      id = "local:iso/mock-image.img"
    }
  }

  mock_resource "proxmox_virtual_environment_file" {
    defaults = {
      id = "local:snippets/mock-network-config.yaml"
    }
  }
}

mock_provider "tailscale" {}

variables {
  state_passphrase      = "test-passphrase-at-least-16-chars"
  admin_ssh_public_keys = ["ssh-ed25519 AAAATESTKEY test@test"]
}

run "fleet_shape" {
  command = plan

  assert {
    condition = (
      module.windows11.vm.cpu[0].cores == 12 && module.windows11.vm.memory[0].dedicated == 20480 &&
      module.ubuntu_gpu.vm.cpu[0].cores == 12 && module.ubuntu_gpu.vm.memory[0].dedicated == 20480
    )
    error_message = "Both GPU VMs must have 12 vCPUs and 20 GiB of memory"
  }

  assert {
    condition     = module.windows11.vm.cpu[0].type == "host" && module.ubuntu_gpu.vm.cpu[0].type == "host"
    error_message = "Both GPU VMs must use CPU type host"
  }

  assert {
    condition = (
      module.windows11.vm.bios == "ovmf" && startswith(module.windows11.vm.machine, "pc-q35") &&
      module.ubuntu_gpu.vm.bios == "ovmf" && module.ubuntu_gpu.vm.machine == "q35"
    )
    error_message = "Both GPU VMs must be q35 machines with UEFI firmware (PCIe passthrough)"
  }

  assert {
    condition     = module.win_testing.vm.cpu[0].cores == 4 && module.win_testing.vm.memory[0].dedicated == 6144
    error_message = "Win-testing must have 4 vCPUs and 6 GiB of memory"
  }

  assert {
    condition     = module.ubuntu_server.vm.cpu[0].cores == 2 && module.ubuntu_server.vm.memory[0].dedicated == 2048
    error_message = "ubuntu-server must have 2 vCPUs and 2 GiB of memory"
  }

  assert {
    condition = (
      module.ubuntu_gpu.vm.disk[0].size == 600 && module.win_testing.vm.disk[0].size == 100 &&
      module.ubuntu_server.vm.disk[0].size == 30 && length(module.windows11.vm.disk) == 0
    )
    error_message = "Virtual disks must be 600/100/30 GiB, and Windows11 must have none (it boots the passed-through NVMe)"
  }

  assert {
    condition = (
      module.ubuntu_gpu.vm.on_boot && !module.windows11.vm.on_boot &&
      !module.win_testing.vm.on_boot && !module.ubuntu_server.vm.on_boot
    )
    error_message = "Only ubuntu-gpu starts with the host"
  }
}

run "only_gpu_vms_get_passthrough" {
  command = plan

  assert {
    condition     = [for h in module.ubuntu_gpu.vm.hostpci : h.mapping] == ["gpu"]
    error_message = "ubuntu-gpu must pass through exactly the gpu mapping"
  }

  assert {
    condition     = [for h in module.windows11.vm.hostpci : h.mapping] == ["win-nvme", "gpu", "onboard-audio"]
    error_message = "Windows11 must pass through its NVMe (hostpci0, the boot drive), the gpu and onboard audio, in that order"
  }

  assert {
    condition     = module.windows11.vm.boot_order[0] == "hostpci0"
    error_message = "Windows11 must boot from the passed-through NVMe"
  }

  assert {
    condition = (
      length(module.win_testing.vm.hostpci) == 0 && length(module.win_testing.vm.usb) == 0 &&
      length(module.ubuntu_server.vm.hostpci) == 0
    )
    error_message = "The test VMs must not pass through any host hardware"
  }

  assert {
    condition     = module.win_testing.vm.boot_order[0] == "sata0"
    error_message = "Win-testing must boot from its own virtual disk"
  }

  assert {
    condition = alltrue([
      for vm in [module.windows11.vm, module.ubuntu_gpu.vm] :
      alltrue([for h in vm.hostpci : h.id == null && h.mapping != null])
    ])
    error_message = "Passed-through devices must be referenced by mapping name, never by raw PCI address"
  }
}

run "capacity_budgets_hold" {
  command = plan

  assert {
    condition     = output.memory_budget_mb.host_reserve >= 3072
    error_message = "One GPU VM plus both test VMs must leave at least 3 GiB for the host"
  }

  assert {
    condition     = output.disk_budget_gb.free >= 50
    error_message = "At least 50 GiB of the guest datastore must stay unallocated"
  }
}

run "rejects_oversized_gpu_vms" {
  command = plan

  variables {
    gpu_vm_memory_mb = 24576
  }

  expect_failures = [check.memory_budget]
}

run "inventory_covers_linux_guests" {
  command = plan

  assert {
    condition     = output.guests["ubuntu-gpu"].ip == "192.168.128.70" && output.guests["ubuntu-server"].ip == "192.168.128.71"
    error_message = "Inventory IPs must match the configured CIDRs"
  }

  assert {
    condition     = contains(output.guests["ubuntu-gpu"].groups, "gpu")
    error_message = "ubuntu-gpu must be in the gpu inventory group (drives the nvidia_gpu play)"
  }

  assert {
    condition     = length(output.guests) == 2
    error_message = "Windows guests are not ansible-managed and must stay out of the inventory"
  }
}

run "images_download_idempotently" {
  command = plan

  assert {
    condition     = endswith(proxmox_download_file.ubuntu2604_cloud_image.url, ".img")
    error_message = "PVE only imports VM disks from .img/.iso names"
  }

  assert {
    condition     = proxmox_download_file.ubuntu2604_cloud_image.overwrite == false
    error_message = "Image downloads must be idempotent (no re-download on every apply)"
  }
}

run "rejects_weak_state_passphrase" {
  command = plan

  variables {
    state_passphrase = "too-short"
  }

  expect_failures = [var.state_passphrase]
}

run "rejects_invalid_guest_cidr" {
  command = plan

  variables {
    ubuntu_gpu_ipv4_cidr = "not-a-cidr"
  }

  expect_failures = [var.ubuntu_gpu_ipv4_cidr]
}

run "tailnet_policy" {
  command = plan

  assert {
    condition = (
      jsondecode(tailscale_acl.this.acl).tagOwners["tag:server"] == ["autogroup:admin", "tag:homelab-tofu"] &&
      jsondecode(tailscale_acl.this.acl).tagOwners["tag:subnet-router"] == ["autogroup:admin", "tag:homelab-tofu"] &&
      jsondecode(tailscale_acl.this.acl).tagOwners["tag:homelab-tofu"] == ["autogroup:admin"]
    )
    error_message = "Only tailnet admins and the OpenTofu OAuth client's own tag may own the server and subnet-router tags"
  }

  assert {
    condition = alltrue([
      for rule in jsondecode(tailscale_acl.this.acl).acls : !anytrue([for s in rule.src : startswith(s, "tag:")])
    ])
    error_message = "No access rule may use a tag as its source: tagged nodes must not initiate connections"
  }

  assert {
    condition = (
      jsondecode(tailscale_acl.this.acl).autoApprovers.routes[var.lan_cidr] == ["tag:subnet-router"] &&
      length(jsondecode(tailscale_acl.this.acl).autoApprovers.routes) == 1
    )
    error_message = "Only the subnet router may advertise the LAN, and nothing else is auto-approved"
  }

  assert {
    condition     = !contains(keys(jsondecode(tailscale_acl.this.acl)), "ssh")
    error_message = "Tailscale SSH stays off; hosts keep the ~/.ssh/homelab key flow"
  }

  assert {
    condition     = tailscale_dns_preferences.this.magic_dns
    error_message = "MagicDNS must be on so hosts are reachable by name"
  }

  assert {
    condition = (
      tailscale_tailnet_key.router.tags == toset(["tag:subnet-router"]) &&
      tailscale_tailnet_key.server.tags == toset(["tag:server"]) &&
      tailscale_tailnet_key.router.preauthorized && tailscale_tailnet_key.server.preauthorized
    )
    error_message = "Join keys must be pre-authorised and carry exactly one role tag each"
  }
}
