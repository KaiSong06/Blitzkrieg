---
name: bk-smoke
description: Use after any change that affects what builds or runs, before reporting work done — and on demand via /bk-smoke. Stack-agnostic smoke QA that detects the repo's build/run/test commands, builds, boots the app, and exercises the golden path. The cheap check that catches demo-breaking failures.
---

# bk-smoke — always-on smoke QA

The net under the fast loop: cheap, stack-agnostic verification that catches
demo-breaking failures. No tests required.

## When it runs

- **Automatically** after any change that affects what builds or runs (the always-on rule
  injected from `partials/smoke-always-on.md`).
- **On demand** via `/bk-smoke`.

## Procedure

1. **Detect** build/run/test commands from the repo. Search for and read the manifest that
   matches the stack:
   - JS/TS: `package.json` scripts (`build`, `dev`/`start`, `test`).
   - Make: `Makefile` targets.
   - Python: `pyproject.toml` / `uv` / `tox` / `Makefile`.
   - Go: `go.mod` → `go build ./...`, `go run`, `go test ./...`.
   - Rust: `Cargo.toml` → `cargo build`, `cargo run`, `cargo test`.
   - Fall back to any obvious entrypoint script if no manifest is found.
2. **Build / compile** — run the build command. Succeeds?
3. **Boot** — start the app (dev server / binary). Starts without crashing?
4. **Golden path** — exercise the primary flow with whatever is available, in order:
   - headless browser if one is present → drive the main user flow;
   - else an HTTP / curl check against the main endpoint;
   - else, for a CLI, run the main command;
   - else confirm it "boots clean."
5. **Report** pass/fail **tersely**. On failure: surface the actual error and offer to
   fix. Never report success on a failed step.

## Tests

No tests are required and smoke QA never blocks on them. If a **fast** test command
exists, it may run it as an extra signal — but a slow or failing-to-find test suite is
skipped, not waited on.
