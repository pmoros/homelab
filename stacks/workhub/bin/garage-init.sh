#!/usr/bin/env bash
# One-time Garage setup: give the single node a role, create the buckets and
# an access key. Safe to re-run: existing layout, buckets and key are kept.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
CAPACITY="${GARAGE_CAPACITY:-200G}" # what Garage may use, not a reservation
read -ra BUCKETS <<<"${GARAGE_BUCKETS:-sessions drive backups}"
KEY_NAME="${GARAGE_KEY_NAME:-workhub}"

g() { docker compose exec -T -e RUST_LOG=warn s3 /garage "$@"; }

if g status | grep -q 'NO ROLE ASSIGNED'; then
  node="$(g node id -q | cut -d@ -f1)"
  g layout assign -z home -c "$CAPACITY" "$node"
  g layout apply --version 1
fi

for b in "${BUCKETS[@]}"; do
  g bucket info "$b" >/dev/null 2>&1 || g bucket create "$b" >/dev/null
done

g key info "$KEY_NAME" >/dev/null 2>&1 || g key create "$KEY_NAME" >/dev/null
for b in "${BUCKETS[@]}"; do
  g bucket allow --read --write --owner "$b" --key "$KEY_NAME" >/dev/null
done

echo "buckets: ${BUCKETS[*]}"
echo "key '$KEY_NAME' (put it in 1Password, then in your S3 clients):"
g key info "$KEY_NAME" --show-secret | grep -E 'Key ID|Secret key'
