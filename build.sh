#!/usr/bin/env bash
# build.sh - reads core/, emits adapters/. Dumb string-templating + file copy, no framework.
# Mirror of build.ps1. Edit only core/; this regenerates adapters/ from scratch each run.
set -euo pipefail

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
CORE="$ROOT/core"
ADAPTERS="$ROOT/adapters"
SKILLS_SRC="$CORE/skills"
PARTIAL_FILE="$CORE/partials/smoke-always-on.md"
TOOLMAP_FILE="$CORE/references/tool-map.md"

PLUGIN_DESC='bk - lightweight cross-platform hackathon plugin: fast idea-to-demo loop with always-on smoke QA and on-demand review.'

write_text() { mkdir -p "$(dirname "$1")"; cat > "$1"; }   # content on stdin

# extract a frontmatter scalar (first --- ... --- block)
fm_field() {  # file key
  awk -v key="$2" '
    /^---[[:space:]]*$/ { d++; next }
    d==1 && $0 ~ "^[[:space:]]*"key"[[:space:]]*:" {
      sub("^[[:space:]]*"key"[[:space:]]*:[[:space:]]*",""); print; exit
    }' "$1"
}

short() { printf '%s' "$1" | sed 's/\. .*/./'; }   # up to first sentence

# concrete tools for one runtime (awk field of the tool-map table), injected into each skill
render_appendix() {  # field runtime
  printf '\n## Tools (%s)\n\nConcrete tools for the neutral verbs used above:\n\n' "$2"
  awk -F'|' -v col="$1" '
    /^\|/ {
      if ($0 ~ /^\|[ \t:|-]+\|$/) next      # separator row
      n++; if (n==1) next                    # header row
      verb=$2; tool=$col
      gsub(/^[ \t]+|[ \t]+$/,"",verb); gsub(/^[ \t]+|[ \t]+$/,"",tool)
      printf "- %s -> %s\n", verb, tool
    }' "$TOOLMAP_FILE"
}

# review personas: single source for CC agents/ and OpenCode .opencode/agents/
P_KEYS=(correctness security edge-cases)
P_DESC=(
  'Reviews only for correctness and logic bugs.'
  'Reviews only for security vulnerabilities.'
  'Reviews only for broken edge cases.'
)
P_BODY=(
  'Review the diff for correctness and logic bugs ONLY: wrong results, off-by-one, bad state handling, mishandled async/concurrency, incorrect conditionals. For each finding give `file:line` and a concrete fix. Ignore style, architecture, naming, and security (other reviewers cover those).'
  'Review the diff for security issues ONLY: leaked secrets/credentials, missing or incorrect auth, injection (SQL/command/XSS), exposed user data, unsafe deserialization. For each finding give `file:line` and a concrete fix. Ignore style and architecture.'
  'Review the diff for broken edge cases ONLY: empty/null/oversized inputs, boundary conditions, unhandled error paths, and races that crash or silently corrupt. For each finding give `file:line` and a concrete fix. Ignore style and architecture.'
)

mapfile -t SKILL_DIRS < <(find "$SKILLS_SRC" -mindepth 1 -maxdepth 1 -type d | sort)

rm -rf "$ADAPTERS"

# ===== Claude Code: skills/, commands/, agents/, .claude-plugin/, CLAUDE.md =====
CC="$ADAPTERS/claude-code"
for d in "${SKILL_DIRS[@]}"; do
  dir="$(basename "$d")"; name="$(fm_field "$d/SKILL.md" name)"; desc="$(fm_field "$d/SKILL.md" description)"
  { cat "$d/SKILL.md"; render_appendix 3 "Claude Code"; } | write_text "$CC/skills/$dir/SKILL.md"
  write_text "$CC/commands/$name.md" <<EOF
---
description: $(short "$desc")
---

Use the \`$name\` skill to handle the following request.

\$ARGUMENTS
EOF
done
for i in "${!P_KEYS[@]}"; do
  write_text "$CC/agents/bk-review-${P_KEYS[$i]}.md" <<EOF
---
name: bk-review-${P_KEYS[$i]}
description: ${P_DESC[$i]}
tools: Read, Grep, Glob, Bash
---

${P_BODY[$i]}
EOF
done
# NOTE(open-q #3): minimal shapes for local install - verify against a live /plugin install.
write_text "$CC/.claude-plugin/plugin.json" <<EOF
{
  "name": "bk",
  "description": "$PLUGIN_DESC",
  "version": "0.1.0"
}
EOF
write_text "$CC/.claude-plugin/marketplace.json" <<EOF
{
  "name": "bk",
  "owner": { "name": "local" },
  "plugins": [
    { "name": "bk", "source": "./", "description": "$PLUGIN_DESC" }
  ]
}
EOF
mkdir -p "$CC"; cp "$PARTIAL_FILE" "$CC/CLAUDE.md"

# ===== Codex: .agents/skills/ (auto-load), AGENTS.md =====
CX="$ADAPTERS/codex"
for d in "${SKILL_DIRS[@]}"; do
  dir="$(basename "$d")"
  { cat "$d/SKILL.md"; render_appendix 4 "Codex"; } | write_text "$CX/.agents/skills/$dir/SKILL.md"
done
mkdir -p "$CX"; cp "$PARTIAL_FILE" "$CX/AGENTS.md"

# ===== OpenCode: skills + command wrappers + subagents + AGENTS.md =====
# NOTE(open-q #4): wrapper/agent frontmatter + skill discovery path are best-effort;
# confirm against a live OpenCode install before relying on them.
OC="$ADAPTERS/opencode"
for d in "${SKILL_DIRS[@]}"; do
  dir="$(basename "$d")"; name="$(fm_field "$d/SKILL.md" name)"; desc="$(fm_field "$d/SKILL.md" description)"
  { cat "$d/SKILL.md"; render_appendix 5 "OpenCode"; } | write_text "$OC/.opencode/skills/$dir/SKILL.md"
  write_text "$OC/.opencode/commands/$name.md" <<EOF
---
description: $(short "$desc")
---

Use the \`$name\` skill (via the skill tool) to handle the following request.

\$ARGUMENTS
EOF
done
for i in "${!P_KEYS[@]}"; do
  write_text "$OC/.opencode/agents/bk-review-${P_KEYS[$i]}.md" <<EOF
---
description: ${P_DESC[$i]}
mode: subagent
---

${P_BODY[$i]}
EOF
done
mkdir -p "$OC"; cp "$PARTIAL_FILE" "$OC/AGENTS.md"

count=$(find "$ADAPTERS" -type f | wc -l | tr -d ' ')
echo "build: wrote $count files to adapters/ (${#SKILL_DIRS[@]} skills x 3 runtimes)"
