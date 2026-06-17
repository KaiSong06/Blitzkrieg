---
name: bk-review
description: Use on demand only, via /bk-review [path], for a depth check on risky code — auth, payments, user data, tricky logic. Focuses strictly on correctness bugs, security, and broken edge cases; no style or architecture. Defaults to the working diff. Not part of the default loop.
---

# bk-review — on-demand depth

Explicit-only review for the parts that actually bite. This is **not** part of the default
fast loop — it runs when you ask for it.

## Trigger

`/bk-review [path]`. With no path, review the **working diff**.

## Focus — only what bites

- **Correctness / logic bugs** — wrong results, off-by-one, bad state handling.
- **Security** — leaked secrets, missing auth, injection, exposed user data.
- **Broken edge cases** — the inputs that crash or silently corrupt.

Explicitly **out of scope:** style, formatting, architecture opinions, naming bikeshed,
persona commentary. Do not raise them.

## Fan-out

Time-boxed, small diffs. Delegate to **2–3 capped review subagents** — one each for
**correctness**, **security**, **edge-cases** — then merge and dedup their findings.
Where parallel subagents are unavailable, run a single focused pass with the same three
lenses. (The adapter resolves the concrete delegation mechanism per the tool-map.)

## Output

A short triaged list, each item with `file:line` and a concrete fix:

- **must-fix** — will break correctness or security.
- **consider** — real but not blocking.
- **nit** — minor; include sparingly.

Offer to apply the must-fixes on confirmation.
