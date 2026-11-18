---
title: "Ghostfolio"
description: "Portfolio and net-worth tracking: holdings, performance, allocation, dividends."
weight: 5
---

URL: {{< url ghostfolio >}} · LAN {{< url ghostfolio lan >}} · sign in with
the **security token** `GHOSTFOLIO_SECURITY_TOKEN` in `stacks/apps/.env`

## What it's for

Keeping your investments and accounts in one private place: what you hold,
how it performed, how it's allocated, without handing the data to a SaaS.

## First login

Ghostfolio has no username/password: you sign in with a **security token**.
`bin/setup.sh` created the first user (which makes it the admin), saved its
token in `.env`, and turned signup off. Open the URL → **Sign in** → paste the
token. Put the token in 1Password; it's the only key to the account.

## Examples

| You want to… | Do this |
|---|---|
| Track a brokerage account | **Accounts → Add**, then **Activities → Import** (CSV) or add trades by hand |
| See allocation by asset class or country | **Portfolio → Allocations** |
| Compare against an index | **Portfolio → Analysis → Benchmark** |
| Record cash in a bank account | Account with a cash balance; update it when it changes |

## Settings that matter

- Signup is off (admin setting `IS_USER_SIGNUP_ENABLED=false`, set by setup).
- Market data comes from public providers (Yahoo Finance by default), so
  Ghostfolio does call out to the internet for prices.
- Own Postgres and Redis on its own network; nothing else can reach them.
