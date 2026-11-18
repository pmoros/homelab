---
title: "Langfuse"
description: "Tracing, evals and prompt management for LLM apps and agents. On demand (ai profile)."
weight: 6
---

URL: {{< url langfuse >}} · LAN {{< url langfuse lan >}} (API) · user
`pmoros@homelab.local`, password `LANGFUSE_PASSWORD` in `stacks/apps/.env` ·
starts with `mise run apps-up -- ai`

## What it's for

Seeing what LLM calls actually did: inputs, outputs, latency, cost, across a
whole agent run. Also versioned prompts and evaluation datasets. Useful for
jarvis, Langflow flows and your own scripts.

## First login

Sign in on the **tailnet URL**. Sign-in redirects to it even if you start on
the LAN address (`NEXTAUTH_URL`). An organisation `homelab` and project
`default` already exist, with API keys `LANGFUSE_PUBLIC_KEY` /
`LANGFUSE_SECRET_KEY` from `.env`.

## Examples

```python
# pip install langfuse  (SDK v3)
import os
os.environ["LANGFUSE_HOST"] = "http://127.0.0.1:8456"   # or the tailnet URL from the Mac
os.environ["LANGFUSE_PUBLIC_KEY"] = "pk-lf-…"            # from stacks/apps/.env
os.environ["LANGFUSE_SECRET_KEY"] = "sk-lf-…"
from langfuse import observe

@observe()
def answer(q: str) -> str:
    ...                                  # your LLM call
```

| You want to… | Where |
|---|---|
| See every call an agent run made | **Traces**, filter by name/user/session |
| Keep a prompt versioned outside the code | **Prompts** (fetch it at runtime with the SDK) |
| Score outputs against a dataset | **Datasets → Run experiment** |
| Trace a Langflow flow | Langflow → Settings → Langfuse with the keys above |

## How it's built

- Web + worker + Postgres + ClickHouse + Redis, all on Langfuse's own network.
  ClickHouse runs with a low-memory config (about 1.5 GiB cap).
- **Blobs go to the workhub Garage**, bucket `langfuse`, with a key that can't
  touch any other bucket (`bin/setup.sh langfuse-s3`). Langfuse reaches it on
  the LAN address, not by joining workhub's network.
- **Media uploads** (images or audio attached to traces) go from the browser
  straight to Garage through presigned URLs on the tailnet S3 URL, so they
  work for tailnet clients only.
- Signup is off; add people (if ever) from **Settings → Members**.
