# ADR-004: Single-GPU passthrough on a headless host

Date: 2026-11-13 · Status: accepted

## Context

trinity has one GPU (GTX 1660 SUPER) and a CPU without integrated graphics.
Two VMs need that GPU — `Windows11` and `ubuntu-gpu` — and the Windows install
lives on a physical NVMe that sits behind the B550 chipset.

## Decisions

1. **Reserve the GPU for guests at boot** (`vfio-pci` by device ID, host
   drivers blacklisted; role `pve_passthrough`). The alternative, letting the
   host keep the GPU for its console and handing it over when a VM starts,
   gives a local screen whenever no GPU VM runs but makes every VM start
   depend on a clean driver unbind. A server that autostarts its GPU VM would
   almost never have that screen anyway.
2. **The host is headless; a rescue boot entry is the local way in.** The
   entry blacklists `vfio_pci`, so the firmware framebuffer stays a console.
   Procedure: [offline-access runbook](../runbooks/offline-access.md).
3. **The two GPU VMs take turns.** Proxmox refuses to start the second one
   while the first holds the card; nothing in this repo tries to arbitrate.
   Power state is the operator's call, so OpenTofu ignores `started`.
4. **Hardware is referenced through cluster resource mappings** (`gpu`,
   `win-nvme`, `onboard-audio`, `desk-usb-*`). An API token cannot pass
   through raw addresses, and Proxmox re-checks a mapping's IDs and IOMMU
   group on every VM start.
5. **`pcie_acs_override=downstream,multifunction` on the kernel command line.**
   The Windows NVMe really shares an IOMMU group with the host NIC, chipset
   USB, SATA and Wi-Fi. Proxmox hands a device's whole group to the VM, so
   without the override starting `Windows11` takes the host off the network
   (this happened on 2026-11-13).

## Trade-offs accepted

- **ACS override weakens isolation.** Devices the kernel now treats as
  separate can in principle still reach each other's memory through the
  chipset. Acceptable for a single-operator homelab running only my own
  guests; not acceptable for untrusted guests.
  *Exit:* move the Samsung NVMe to the CPU-attached M.2 slot (its own IOMMU
  group), drop the flag, update the mapping's address and group.
- **IOMMU group numbers are pinned in `infra/mappings.tf`** and change with
  the kernel flag, firmware or card layout. A mismatch blocks the VM start
  with a clear error rather than misbehaving; re-read the numbers and apply.
- **No local console in normal operation.** Mitigated by the static
  management address (direct-cable access) and the rescue entry.

## Guard rails

- `pve_passthrough` fails the host play if any passthrough device shares its
  IOMMU group with something that is not one of its own functions.
- `infra/budget.tf` fails the plan if the worst-case set of running guests
  does not leave 3 GiB of memory for the host.
