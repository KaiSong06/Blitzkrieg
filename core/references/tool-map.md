# tool-map — neutral verbs ↔ per-runtime tools

Skill bodies in `core/` are written in **neutral verbs** (read, edit, run, search,
delegate). The build injects this map into each adapter so the model uses the runtime's
real tool names instead of guessing.

| Neutral verb | Claude Code | Codex | OpenCode |
|---|---|---|---|
| read file | `Read` | `shell` (cat) | `read` |
| edit file | `Edit` | `apply_patch` | `edit` |
| run command | `Bash` | `shell` | `bash` |
| search | `Grep` / `Glob` | `shell` (rg / find) | `grep` / `glob` |
| delegate review | `Task` + `agents/` | prompt-driven parallel threads | `task` + `.opencode/agents/` |

Rules for skill authors:

- Write "read the file", "run the build", "search for X" — never name a concrete tool in
  a `core/` body.
- If a step genuinely needs a runtime-specific mechanism (e.g. review fan-out), describe
  it by neutral verb ("delegate to N review subagents") and let the adapter resolve it.
