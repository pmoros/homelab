# Acceptance scenarios

Gherkin scenarios describing how the homelab is used. They are the agreed
definition of done for infra changes: written and reviewed first, then made
to pass.

| Feature | Covers |
|---|---|
| [fleet](features/fleet.feature) | Which guests exist, and that repo and host agree (no drift) |
| [gpu_passthrough](features/gpu_passthrough.feature) | GPU inside Windows11 or ubuntu-gpu, one at a time |
| [parallel_workloads](features/parallel_workloads.feature) | Test VMs running beside the active GPU VM |
| [offline_access](features/offline_access.feature) | No-internet operation and physical break-glass access |
| [remote_access](features/remote_access.feature) | Reaching trinity and ubuntu-gpu from the Mac and phone over Tailscale |
| [agentic_workspace](features/agentic_workspace.feature) | The optional layer: Claude Code and herdr on opted-in guests |

## Running

```sh
mise run test                   # includes the @static scenarios (CI does this)
mise run acceptance             # @live, read-only against trinity (~2 min)
mise run acceptance-disruptive  # starts/stops VMs, boots Windows11, reboots the host (~40 min)
```

## Tags

| Tag | Meaning | Runs |
|---|---|---|
| `@static` | Needs no host: doc checks here, fleet shape and budgets in `infra/tests/foundation.tftest.hcl` | CI and `mise run test` |
| `@live` | Read-only checks against trinity | `mise run acceptance` |
| `@live @disruptive` | Starts, stops or reboots guests or the host | `mise run acceptance-disruptive`, never unattended |
| `@manual` | Needs hands or eyes at the machine | skipped by pytest; do it and log it in the runbook's drill log |

Step definitions live in `test_acceptance.py`; `conftest.py` holds the SSH
plumbing and puts the fleet back to its resting state (`ubuntu-gpu` up,
everything else stopped) after each disruptive scenario.
