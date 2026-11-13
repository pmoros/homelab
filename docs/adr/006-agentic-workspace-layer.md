# ADR-006: Agentic workspace as an optional layer

Date: 2026-11-13 · Status: accepted

## Context

I run coding agents (Claude Code) on `ubuntu-gpu` and drive them from the Mac
through herdr: terminals that outlive SSH sessions, with agent state in one
sidebar next to my other machines. Setting that up by hand worked, but it is
the kind of thing that must be repeatable when the VM is rebuilt. It is also
not part of the lab itself: the fleet is complete without it, and a host that
never runs agents should not carry the tooling.

## Decisions

1. **An optional layer, outside the core flows.** One role (`agent_tools`), one
   playbook (`ansible/playbooks/agentic.yaml`), one task
   (`mise run ansible-agentic`). `ansible-guests` does not run it, `mise run
   apply` does not know it exists, and deleting the layer removes nothing the
   lab depends on.
2. **Membership is a static inventory file**, `ansible/inventory/agentic.yaml`,
   not a tofu `groups` entry. Opting a host in is a one-line edit that touches
   no OpenTofu code or encrypted state (compare `tailnet`, which is a property
   of the fleet and so lives in `infra/outputs.tf`).
3. **The vendors' installers, not pinned packages.** Claude Code and herdr both
   ship an installer and update themselves (`claude update`, `herdr update`).
   The role installs what is missing and never upgrades, so a converge does not
   change a version someone is using mid-session. The trade-off: two installers
   fetched over HTTPS without a hash pin.
4. **`~/.local/bin` goes first in `~/.bashrc`.** Ubuntu's file returns early for
   non-interactive shells, and `ssh host claude` and remote herdr terminals are
   exactly that.
5. **Claude login and the client link stay manual.** Signing in is account
   authentication; the Mac registers the host with `hc machine add`, which is
   per-client state. Neither can be code in this repo, and neither stores a
   secret in it.

## Consequences

- A rebuilt `ubuntu-gpu` needs `mise run ansible-agentic`, a `claude` login and
  `hc machine add ubuntu-gpu` again. The runbook lists the three steps.
- A rebuilt VM gets a new SSH host key; clear the old one first
  (`ssh-keygen -R <address>`) after checking the new fingerprint through
  Proxmox, not through the path that raised the warning.
- Claude's credentials live in the VM's home directory, so they go when the VM
  does, and are not in git, state or SOPS.
- The layer needs the internet on the VM (two installers). It does not affect
  offline operation of the lab (ADR-004).
