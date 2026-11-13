#!/usr/bin/env bash
# Guardrail: every file under secrets/ must be SOPS-encrypted.
# Runs in pre-commit (on staged files) and CI (on all files).
set -euo pipefail

fail=0
for f in "$@"; do
  if ! sops filestatus "$f" 2>/dev/null | grep -q '"encrypted": *true'; then
    echo "NOT ENCRYPTED: $f — encrypt with 'sops encrypt -i $f' before committing." >&2
    fail=1
  fi
done
exit "$fail"
