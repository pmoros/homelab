# Unit tests for the infra contract. The provider is mocked, so these run
# anywhere (CI included) with no Proxmox access and no real credentials.

mock_provider "proxmox" {
  # The provider validates file IDs by format; mocked computed IDs must look real.
  mock_resource "proxmox_download_file" {
    defaults = {
      id = "local:iso/mock-image.img"
    }
  }
}

variables {
  state_passphrase      = "test-passphrase-at-least-16-chars"
  admin_ssh_public_keys = ["ssh-ed25519 AAAATESTKEY test@test"]
}

run "guest_outputs_wire_static_ips" {
  command = plan

  assert {
    condition     = output.guests["example-vm"].ip == "192.168.128.60"
    error_message = "example-vm inventory IP must match its configured CIDR"
  }

  assert {
    condition     = output.guests["example-lxc"].ip == "192.168.128.61"
    error_message = "example-lxc inventory IP must match its configured CIDR"
  }

  assert {
    condition     = output.guests["example-lxc"].user == "root"
    error_message = "LXC guests are reached as root until the baseline role creates the admin user"
  }

  assert {
    condition     = output.guests["example-vm"].user == var.admin_username
    error_message = "VM guests must be reached as the cloud-init admin user"
  }

  assert {
    condition     = output.guests["docker-vm"].ip == "192.168.128.62"
    error_message = "docker-vm inventory IP must match its configured CIDR"
  }

  assert {
    condition     = contains(output.guests["docker-vm"].groups, "docker")
    error_message = "docker-vm must be in the docker inventory group (drives the docker_host/portainer plays)"
  }
}

run "images_download_with_correct_content_types" {
  command = plan

  assert {
    condition     = proxmox_download_file.debian13_lxc_template.content_type == "vztmpl"
    error_message = "LXC template must download as vztmpl content"
  }

  assert {
    condition     = endswith(proxmox_download_file.debian13_cloud_image.file_name, ".img")
    error_message = "Cloud image must be renamed to .img so PVE can import it as a VM disk"
  }

  assert {
    condition     = proxmox_download_file.debian13_cloud_image.overwrite == false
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
    example_vm_ipv4_cidr = "not-a-cidr"
  }

  expect_failures = [var.example_vm_ipv4_cidr]
}
