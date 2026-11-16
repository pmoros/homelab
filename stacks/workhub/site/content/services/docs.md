---
title: "docs (this site)"
description: "How this site is built and how to change it."
weight: 4
---

URL: {{< url docs >}} · LAN {{< url docs lan >}}

A Hugo site in `stacks/workhub/site/` of the homelab repo, built into an nginx
image by `site/Dockerfile`. The real URLs on these pages come from `.env` at
build time (`TS_HOST`, `LAN_IP`, the ports), so they're always the ones this
deployment uses.

To change a page, edit `site/content/…` in a homelab worktree, merge it, then:

```sh
cd ~/repos/homelab && git pull
mise run workhub-up          # rebuilds the docs image
```

Preview locally without docker: `cd stacks/workhub/site && hugo server`.
