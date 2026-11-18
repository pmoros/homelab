---
title: "Gotenberg"
description: "HTML, Markdown and Office → PDF over an HTTP API, for scripts and agents on this host."
weight: 3
---

URL: `http://127.0.0.1:8454` (this host only: no LAN, no tailnet, no login)

## What it's for

Turning things into PDFs **from code**: an agent's HTML report, a Markdown
runbook, a `.docx` template. It's an API with no UI and no authentication,
which is why only processes on ubuntu-gpu can reach it.

## First login

None. There's no auth, so it's bound to `127.0.0.1` only.

## Examples

```sh
# HTML → PDF (Chromium)
curl -sf -F files=@report.html http://127.0.0.1:8454/forms/chromium/convert/html -o report.pdf

# A web page → PDF
curl -sf -F url=https://example.com http://127.0.0.1:8454/forms/chromium/convert/url -o page.pdf

# Word/Excel/PowerPoint → PDF (LibreOffice)
curl -sf -F files=@letter.docx http://127.0.0.1:8454/forms/libreoffice/convert -o letter.pdf

# Merge PDFs
curl -sf -F files=@a.pdf -F files=@b.pdf http://127.0.0.1:8454/forms/pdfengines/merge -o merged.pdf
```

An agent in a work session can use it the same way and put the result in
the session's `files/` or its S3 bucket (`ws-s3 cp report.pdf ws:out/`).

## Caveats

- **Trusted callers only.** The Chromium route fetches whatever URL it's given,
  including things on your LAN. Don't expose it, and don't feed it URLs from
  untrusted input.
- `file://` URLs are refused (Gotenberg's default deny list).
