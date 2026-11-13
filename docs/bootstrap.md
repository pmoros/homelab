# Bootstrap

Two flows: onboarding a **new machine** (frequent) and the one-time **PVE
bootstrap** (already done; kept for disaster recovery).

## New machine onboarding

1. Install [mise](https://mise.jdx.dev), then:

   ```sh
   git clone git@github.com:pmoros/homelab.git && cd homelab
   mise trust && mise install
   mise run setup
   ```

2. Fetch the age private key from 1Password (item **"homelab age key"**) and
   write it to `~/.config/sops/age/keys.txt` (`chmod 600`). This is the single
   portable secret — everything else decrypts from the repo.

3. Create/copy the guest SSH key `~/.ssh/homelab` (private key in 1Password,
   item **"homelab ssh key"**), or generate a new one per machine and add its
   public key to `infra/terraform.tfvars` + `ansible/roles/baseline/defaults/main.yaml`.

4. `mise run doctor` — all checks must pass.

## One-time PVE bootstrap

Preconditions: PVE reachable at `https://192.168.128.16:8006/`, root
credentials in 1Password (item "proxmox root", tag homelab), `op` CLI connected (`op signin` or the desktop-app
CLI integration).

```sh
scripts/bootstrap-pve.sh
```

The script is idempotent and does, via the PVE API (root credentials are read
from 1Password and never written to disk):

1. Create role `TofuProvisioner` with the least privileges the bpg provider needs.
2. Create user `terraform@pve` and grant the role on `/`.
3. Create API token `terraform@pve!provider` and store it into
   `secrets/prod.sops.yaml` (sops-encrypted).
4. Install `~/.ssh/homelab.pub` for root on the PVE host (for `mise run ansible-pve`).

Then: `mise run ansible-pve` (GPU passthrough boot config; reboot the host
when it says so), `mise run init && mise run apply`, `mise run inventory`,
`mise run ansible-guests`.

Re-run the script after pulling a change to its privilege list (it syncs the
role and keeps the token).

### Adopting a VM that was created by hand

1. Describe it in `infra/main.tf`, then
   `scripts/with-secrets.sh tofu -chdir=infra import '<address>' trinity/<vmid>`.
   (`import` blocks are not used: they crash `tofu test` under a mocked provider.)
2. If it has raw passthrough lines (`hostpciN: 0000:..`, `usbN: host=..`),
   remove them as root first — `qm set <vmid> --delete hostpci0,usb0` — since
   the API token may neither set nor replace unmapped devices.
3. `mise run plan` must show an in-place update, never a replacement.

## Tailscale OAuth client

One-time, by hand (ADR-005): OpenTofu manages the tailnet through an OAuth
client (admin console: Settings → Trust credentials). Create it with Write
access to Policy File, DNS and Auth Keys and add its
`TAILSCALE_OAUTH_CLIENT_ID` / `TAILSCALE_OAUTH_CLIENT_SECRET` to
`secrets/prod.sops.yaml`. Details: [remote-access runbook](runbooks/remote-access.md#tailscale-oauth-client).

## Key rotation runbook

If the **age key** leaks (or on schedule):

```sh
age-keygen -o ~/.config/sops/age/keys.txt.new   # new keypair
# replace the recipient in .sops.yaml with the new public key
sops updatekeys secrets/prod.sops.yaml          # re-encrypt to new key
```

Then rotate the **underlying secret values** too (old ciphertexts remain in
git history, decryptable by the old key). Each has its own command; run them
from a checkout with a clean `secrets/` and state:

| Secret | How |
|---|---|
| OpenTofu state passphrase | `scripts/rotate-state-passphrase.sh` (new passphrase into 1Password, state re-encrypted, then sops). Commit `secrets/prod.sops.yaml` and `infra/terraform.tfstate` together. |
| Proxmox API token | `scripts/bootstrap-pve.sh --rotate-token` (updates sops) |
| Tailnet join keys | `mise run apply` with `-replace=tailscale_tailnet_key.router -replace=tailscale_tailnet_key.server`. Older states in git history hold the old keys; replacing them revokes those. Joined hosts are unaffected. |
| Sunshine web UI password | `sops set --value-stdin secrets/prod.sops.yaml '["SUNSHINE_PASSWORD"]'` with a new value on stdin, then `mise run ansible-windows` (the VMs must be running) |
| Tailscale OAuth client | create a new credential in the admin console, replace both values in sops, delete the old credential |

The old state passphrase keeps decrypting older states in git history, so
anything sensitive those hold must be replaced too (the join keys above).

If a **guest SSH key** leaks: remove its pubkey from `terraform.tfvars` and
the baseline defaults, re-apply + re-converge.

## Host network facts (discovered during first bootstrap, 2026-11-12)

- Node name is `trinity`; LAN is `192.168.128.0/24`, gateway/DNS `192.168.128.1`.
- The host shipped with leftovers from a previous network (gateway + nameserver
  `192.168.0.1`) which silently broke its internet access. Fixed in
  `/etc/network/interfaces` (backup: `interfaces.bak-gateway`) and
  `/etc/resolv.conf`. If PVE image downloads ever fail with name-resolution
  errors, check these two files first.
- Disk-from-image imports happen over SSH (bpg provider requirement):
  `PROXMOX_VE_SSH_USERNAME/AGENT` are set in `mise.toml`, and the `homelab`
  key must be loaded (`ssh-add ~/.ssh/homelab`; verified by doctor).

## TLS

PVE serves a certificate issued by the repo's own CA (`pki/ca.crt`; private
key sops-encrypted in `secrets/pki.sops.yaml`). Renew with
`scripts/issue-pve-cert.sh` before the 820-day validity runs out.

Trust on a new machine comes in two parts:

1. curl / python / ansible: automatic — `mise.toml` points `CURL_CA_BUNDLE`,
   `REQUESTS_CA_BUNDLE` and `SSL_CERT_FILE` at the committed
   `pki/ca-bundle.crt` (Mozilla roots + homelab CA).
2. OpenTofu (Go uses the macOS system verifier and ignores `SSL_CERT_FILE`):
   one-time sudo step —
   `sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain pki/ca.crt`
   (on Linux instead: copy `pki/ca.crt` to `/usr/local/share/ca-certificates/` + `update-ca-certificates`).
