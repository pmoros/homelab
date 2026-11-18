---
title: "Langflow"
description: "Visual builder for LLM flows and agents. On demand (ai profile)."
weight: 7
---

URL: {{< url langflow >}} · LAN {{< url langflow lan >}} · user `pmoros`,
password `LANGFLOW_PASSWORD` in `stacks/apps/.env` · starts with
`mise run apps-up -- ai`

## What it's for

Sketching an LLM workflow (RAG over some documents, a tool-using agent, a
summariser) by wiring blocks together, trying it in the playground, then
calling it as an API.

## First login

Sign in as `pmoros`. Auto-login is off, and users created later start
inactive until the superuser activates them.

## Examples

| You want to… | Do this |
|---|---|
| Try a prompt against several models | New flow → **Basic Prompting**, swap the model block |
| Q&A over a folder of PDFs | **Vector Store RAG** template; load files in the File block |
| Call a flow from a script | Flow → **API** shows a ready `curl` with a Langflow API key |
| Trace runs | Settings → set the Langfuse keys (see [Langfuse](../langfuse/)) |

## Caveats

- Model API keys you add (Anthropic, OpenAI, …) are stored in Langflow's
  database, encrypted with `LANGFLOW_SECRET_KEY`. Treat the data folder as
  secret.
- Pinned at 1.13.0 (well past the 1.3.0 fix for CVE-2025-3248). It runs
  arbitrary Python components by design: keep it behind the login, and don't
  import flows you don't trust.
