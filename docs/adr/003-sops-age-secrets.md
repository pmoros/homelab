# ADR-003: SOPS + age for secrets

Date: 2026-11-12 · Status: accepted

## Context

Repo is private but treated as leak-safe ("as-if-open-source"). The same
pattern is standard in public homelab GitOps repos (Flux CD docs, onedr0p/home-ops,
sops-nix) — those publish their encrypted secrets openly.

## Decision

SOPS (CNCF) with an age X25519 keypair. Public key in `.sops.yaml`; private key
only in 1Password ("homelab age key") and `~/.config/sops/age/keys.txt` on each
machine. Secrets injected at runtime by `scripts/with-secrets.sh` (`sops exec-env`).

## Threat model if the repo leaks

- Ciphertexts are X25519 + ChaCha20-Poly1305 — not reversible without the key.
- Real risks and their mitigations:
  1. Plaintext committed once → gitleaks + sops checks in pre-commit AND CI
     from commit #1.
  2. Key names leak structure (sops encrypts values only) → no secret-bearing
     key names.
  3. The age private key itself leaks (from a machine) → rotation runbook in
     docs/bootstrap.md; rotate underlying values, not just the key.
  4. Weak passphrases are brute-forceable → keypair mode everywhere; the one
     passphrase (state) is 40 random chars from 1Password.
