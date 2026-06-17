<!-- bk:start -->
## Always-on smoke QA

After any change that affects **what builds or what runs**, run smoke QA before reporting
the work done. Smoke QA is the cheap check that catches demo-breaking failures: the build
compiles, the app boots, and the golden path works.

- Trigger automatically — do not wait to be asked.
- Skip only for changes that cannot affect build/runtime (docs, comments, this file).
- On failure: surface the error and offer to fix; do not report success.

The full procedure lives in the `bk-smoke` skill (also runnable on demand via
`/bk-smoke`).
<!-- bk:end -->
