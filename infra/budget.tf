# Capacity guard rails. Passthrough VMs pin all of their memory, so nothing
# here is overcommitted: the numbers have to add up before an apply.

locals {
  test_vm_memory_mb = {
    win_testing   = 6144
    ubuntu_server = 2048
  }

  # Windows11 is absent: it owns the whole passed-through Samsung NVMe.
  disk_gb = {
    ubuntu_gpu    = 600
    win_testing   = 100
    ubuntu_server = 30
  }

  # Only one GPU VM can run at a time; both are the same size.
  worst_case_memory_mb = var.gpu_vm_memory_mb + sum(values(local.test_vm_memory_mb))
  allocated_disk_gb    = sum(values(local.disk_gb))
}

check "memory_budget" {
  assert {
    condition     = var.host_memory_mb - local.worst_case_memory_mb >= 3072
    error_message = "One GPU VM plus both test VMs must leave at least 3 GiB of memory for the host."
  }
}

check "disk_budget" {
  assert {
    condition     = var.datastore_capacity_gb - local.allocated_disk_gb >= 50
    error_message = "Virtual disks must leave at least 50 GiB of the guest datastore unallocated."
  }
}
