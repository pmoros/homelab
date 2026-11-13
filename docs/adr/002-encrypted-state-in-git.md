# ADR-002: Encrypted OpenTofu state committed to git

Date: 2026-11-12 · Status: accepted

## Context

State contains plaintext secrets and maps code to real resource IDs. Options:
local gitignored (not portable across machines), remote backend (adds a cloud
account + network as hard dependencies of local infra), or client-side
encrypted state committed to the repo.

## Decision

OpenTofu native state+plan encryption (PBKDF2 → AES-GCM, `enforced = true`),
state committed to git. Passphrase via `TF_VAR_state_passphrase` from
`secrets/prod.sops.yaml`; canonical copy in 1Password.

## Rationale

Single operator optimizing for resume-from-any-machine and minimal external
dependencies; state travels with the repo, works offline, and has full history.

## Consequences

- No locking: mitigated by `scripts/apply.sh` (refuse dirty state, pull
  `--ff-only` before, commit+push state immediately after). Never apply from
  two machines concurrently.
- `scripts/check-state-encrypted.sh` makes committing plaintext state
  impossible via pre-commit and CI.
- If this ever becomes multi-operator: migrate to an S3-compatible backend
  with `tofu init -migrate-state`.
