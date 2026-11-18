---
title: "changedetection.io"
description: "Get told when a web page changes: prices, stock, docs, release notes, JS-heavy pages too."
weight: 4
---

URL: {{< url changedetection >}} · LAN {{< url changedetection lan >}} ·
password `CHANGEDETECTION_PASSWORD` in `stacks/apps/.env`

## What it's for

Watching pages **you don't control** and seeing a diff when they change. It
pairs with a headless Chrome (sockpuppetbrowser, internal only) for pages
that render with JavaScript.

## First login

Enter the password. It's set from the first start (a pre-hashed
`SALTED_PASS`), so the UI is never open without one.

## Examples

| Watch | How |
|---|---|
| A product's price | Add the URL, then **Filters → CSS/xPath** to just the price element |
| A JS-only page (SPA, dashboards) | **Request → Fetch method: Playwright Chromium** |
| Release notes of a tool you use | Add the releases page; set check interval to daily |
| A government/visa page | Add it with "Restock / text appears" triggers on a phrase |
| Something that needs a click first | **Browser Steps** (uses the Playwright browser) |

## Caveats

- **Private addresses are refused** (SSRF protection): it won't fetch
  `192.168.x.x`, `10.x`, container names, and so on. That's on purpose. To
  watch something on the LAN, set `ALLOW_IANA_RESTRICTED_ADDRESSES=true` in
  `stacks/apps/watch/compose.yaml`, knowing that anyone who can sign in can
  then make it fetch internal URLs.
- **Notifications** aren't set up yet (see the follow-ups); check the UI or
  its RSS feed.
- The datastore (`~/.local/share/homelab-apps/changedetection`) is written by
  the container as root.
