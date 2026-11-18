# Changelog

## [0.1.8](https://github.com/pmoros/homelab/compare/v0.1.7...v0.1.8) (2026-11-18)


### Features

* **apps:** self-hosted apps stack — Nextcloud+Collabora, Stirling-PDF, Gotenberg, changedetection, Ghostfolio, Langfuse, Langflow, Portainer ([#20](https://github.com/pmoros/homelab/issues/20)) ([097f57b](https://github.com/pmoros/homelab/commit/097f57b4e4c9ee70efafcf3d85a7fe60d8f04f58))

## [0.1.7](https://github.com/pmoros/homelab/compare/v0.1.6...v0.1.7) (2026-11-18)


### Features

* workhub — notes, files, S3 and ops docs for the phone, isolated per work session ([#15](https://github.com/pmoros/homelab/issues/15)) ([4d9ae3f](https://github.com/pmoros/homelab/commit/4d9ae3f8c3c4ec959d5b8a80f6d5ed4c71886944))
* **workhub:** sync only on main; document jarvis, VS Code web and the host port map ([#19](https://github.com/pmoros/homelab/issues/19)) ([b0a7e6b](https://github.com/pmoros/homelab/commit/b0a7e6b38bc3782bb1e96a7346ef64e698b3d50c))


### Bug Fixes

* **mise:** pin python 3.13 so pipx tools don't inherit a parent pin ([#17](https://github.com/pmoros/homelab/issues/17)) ([3c76741](https://github.com/pmoros/homelab/commit/3c767410aea946405ad3398565e5db20043d8404))

## [0.1.6](https://github.com/pmoros/homelab/compare/v0.1.5...v0.1.6) (2026-11-13)


### Features

* optional agentic layer (Claude Code + herdr on opted-in guests) ([#13](https://github.com/pmoros/homelab/issues/13)) ([441e51c](https://github.com/pmoros/homelab/commit/441e51cecb161e1bda50830bdc716be10365e542))

## [0.1.5](https://github.com/pmoros/homelab/compare/v0.1.4...v0.1.5) (2026-11-13)


### Documentation

* laptop pins its own address, no router reservation ([#11](https://github.com/pmoros/homelab/issues/11)) ([74fe38a](https://github.com/pmoros/homelab/commit/74fe38a08401aee11c316f16b48fa7449e762075))

## [0.1.4](https://github.com/pmoros/homelab/compare/v0.1.3...v0.1.4) (2026-11-13)


### Features

* tailscale remote access to trinity and ubuntu-gpu ([#8](https://github.com/pmoros/homelab/issues/8)) ([6217f69](https://github.com/pmoros/homelab/commit/6217f692c0c7c98af5ef0518747a58313e025279))

## [0.1.3](https://github.com/pmoros/homelab/compare/v0.1.2...v0.1.3) (2026-11-13)


### Features

* gpu passthrough vm fleet, adopted from pre-IaC drift ([#4](https://github.com/pmoros/homelab/issues/4)) ([4100fc8](https://github.com/pmoros/homelab/commit/4100fc820ede17afe9582a55f6a8c3bcc07f837d))
* sunshine stream hosts on the windows vms, with moonlight pairing ([#7](https://github.com/pmoros/homelab/issues/7)) ([4032619](https://github.com/pmoros/homelab/commit/403261901bbf878e49ce21e61a0a669866dd1342))

## [0.1.2](https://github.com/pmoros/homelab/compare/v0.1.1...v0.1.2) (2026-11-13)


### Features

* docker host vm with portainer, repo-CA TLS, ansible-managed host network ([4564d77](https://github.com/pmoros/homelab/commit/4564d77f2a4fcf75dca19ffcd9edcab7642ac317))

## [0.1.1](https://github.com/pmoros/homelab/compare/v0.1.0...v0.1.1) (2026-11-13)


### Features

* first live apply — example vm and lxc on trinity ([facc286](https://github.com/pmoros/homelab/commit/facc286f3fb4636e54f2feb892b6de8d4b3c5612))


### Bug Fixes

* **ci:** init without state backend — CI has no state passphrase by design ([1da5a4d](https://github.com/pmoros/homelab/commit/1da5a4d926d0bb0cc38686740c1338255a4803f4))
* pve9 privileges, trinity node name, new 1password item ref ([0a95947](https://github.com/pmoros/homelab/commit/0a9594734ac880dd8185a0c0346b52c4e2a655ae))


### Documentation

* live bootstrap findings — network fixes, ssh-agent requirement, item rename ([333836f](https://github.com/pmoros/homelab/commit/333836f3c58b04ce00f2cbd2e78e3ede4bb474fe))

## 0.1.0 (2026-11-13)


### Features

* proxmox homelab IaC foundation ([72b1695](https://github.com/pmoros/homelab/commit/72b1695660c9501e90845d5eaa85f8543dd45b4f))
* release automation via release-please (trunk-based) ([6e0a0ff](https://github.com/pmoros/homelab/commit/6e0a0ff32987cb0b8b147609d7993102fef8f70d))
