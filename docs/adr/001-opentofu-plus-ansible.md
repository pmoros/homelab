# ADR-001: OpenTofu + Ansible as the IaC core

Date: 2026-11-12 · Status: accepted

## Context

Proxmox work splits into provisioning (resource lifecycle: VMs/LXC exist or
don't) and configuration (convergence inside guests and on the host). Candidates
evaluated: OpenTofu+Ansible, Terraform+Ansible, Ansible-only, Pulumi+Ansible.

## Decision

OpenTofu with the `bpg/proxmox` provider for provisioning; Ansible for
configuration.

## Rationale

- Plan/apply diffing and orphan destruction are the core of idempotent infra
  management; Ansible-only has no state and can't detect drift or deletions.
- OpenTofu over Terraform: MPL-2.0/Linux Foundation vs BUSL, and native state
  encryption — the enabler for ADR-002. Code is identical (same provider), so
  switching back is a one-line mise change.
- Pulumi scores best on testability but adds a heavy runtime, has a thin
  Proxmox community, and wraps the same bpg provider anyway.

## Consequences

Two mental models (HCL + playbooks); the seam is `tofu output guests` →
`scripts/gen-inventory.sh` → ansible inventory.
