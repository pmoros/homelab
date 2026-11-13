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

Then: `mise run init && mise run apply`, `mise run inventory`,
`mise run ansible-guests`.

## Key rotation runbook

If the **age key** leaks (or on schedule):

```sh
age-keygen -o ~/.config/sops/age/keys.txt.new   # new keypair
# replace the recipient in .sops.yaml with the new public key
sops updatekeys secrets/prod.sops.yaml          # re-encrypt to new key
```

Then rotate the **underlying secret values** too (old ciphertexts remain in
git history, decryptable by the old key): re-run `scripts/bootstrap-pve.sh`
with `--rotate-token`, and change the state passphrase via
`tofu -chdir=infra state push` after re-encrypting (see OpenTofu docs on
changing encryption config with a `fallback` block). Update both 1Password items.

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

## TLS note

The provider trusts the self-signed PVE cert (`PROXMOX_VE_INSECURE=true` in
`mise.toml`). Acceptable on a trusted LAN; the clean fix later is a proper CA
or ACME cert on PVE, then flip the flag.
