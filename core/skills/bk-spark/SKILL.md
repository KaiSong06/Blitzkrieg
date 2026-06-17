---
name: bk-spark
description: Use at the start of a feature or build task to go straight from an idea to a running demo. Emits a right-sized inline task list and starts building immediately — no brainstorm gate, no spec. Add --plan for hairy, multi-subsystem work. Triggered by a feature description or /bk-spark <idea>.
---

# bk-spark — idea → demo, fast

Keep the loop from idea to working demo as short as possible. No brainstorm dialogue, no
spec gate, no persona review up front.

## Default: inline task list

1. Restate the input in one line so intent is shared.
2. **Pick the slice.** If the input is broader than one focused task (a `bk-ideate`
   brief, a multi-part feature, or a teammate-shared scope), carve out the single next
   slice that delivers the wow moment — or the nearest blocker for it — and name what
   is deferred (`Not now: ...`). Skip this step when the input is already one focused
   thing.
3. Emit a **right-sized inline task list** for the chosen slice (no file) — a few
   concrete steps to a working demo of that slice. Not a project plan.
4. Start building immediately and work the list top to bottom.
5. Let always-on smoke QA verify each build-affecting change (see `bk-smoke`).

Bias toward the smallest thing that demos. Three similar lines beat a premature
abstraction. Skip error handling for cases that cannot happen.

## `--plan` escalation

When invoked as `/bk-spark --plan <idea>`, write **one short plan file** before building:

- **Goal** — one paragraph.
- **Approach** — the shape of the solution.
- **Task list** — the steps.
- **Risks** — what could bite.

A few paragraphs total. Then build the same way. Use this only for work that is genuinely
hairy or spans subsystems.

## Auto-nudge

If the idea clearly spans multiple subsystems or is ambiguous, *suggest* `--plan` in one
line — then proceed with the inline default anyway. The user stays in control; do not
block on the suggestion.
