#!/usr/bin/env bash
# Guardrail: committed OpenTofu state must be the client-side-encrypted
# envelope ("encrypted_data"), never plaintext state ("resources").
set -euo pipefail

fail=0
for f in "$@"; do
  if grep -q '"resources"' "$f" || ! grep -q '"encrypted_data"' "$f"; then
    echo "PLAINTEXT STATE: $f — refusing to commit unencrypted tfstate." >&2
    fail=1
  fi
done
exit "$fail"
