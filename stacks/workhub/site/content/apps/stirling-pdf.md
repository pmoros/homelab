---
title: "Stirling-PDF"
description: "PDF toolbox in the browser: merge, split, compress, OCR, sign, convert."
weight: 2
---

URL: {{< url stirling >}} · LAN {{< url stirling lan >}} · user `pmoros`,
password `STIRLING_PASSWORD` in `stacks/apps/.env`

## What it's for

Doing things to PDFs **by hand**, from the phone or the Mac, without
uploading them to a website. For scripts and agents, use
[Gotenberg](../gotenberg/) instead.

## First login

Sign in as `pmoros`. Stirling may ask you to change the password on first
login; put the new one in 1Password and in `.env`.

## Examples

| You want to… | Tool |
|---|---|
| Combine scanned receipts into one file | **Merge** |
| Make a scanned contract searchable | **OCR** (English/Spanish installed) |
| Shrink a PDF to email it | **Compress** |
| Sign a form on the phone | **Sign** (draw or type) |
| Turn photos into a PDF | **Image to PDF** |
| Pull pages 3–5 out | **Split** / **Select pages** |
| Remove a password you know | **Remove password** |

## Settings that matter

- Login is on (`SECURITY_ENABLELOGIN`). The page shell loads for anyone, but
  every operation needs a signed-in session.
- Memory limit 1.5 GiB (Java plus LibreOffice plus OCR). Big OCR jobs are the
  heaviest thing in the always-on set.
