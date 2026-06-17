#!/usr/bin/env bash
# install.sh - regenerates adapters from core/ and wires them into the chosen scope.
# Copy-based (no symlinks), idempotent, non-destructive. Mirror of install.ps1.
set -euo pipefail

scope=project
target="$(pwd)"
runtimes=""
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skip_build=0

while [ $# -gt 0 ]; do
  case "$1" in
    --scope)       scope="$2"; shift 2 ;;
    --target)      target="$2"; shift 2 ;;
    --runtimes)    runtimes="$2"; shift 2 ;;
    --root)        root="$2"; shift 2 ;;
    --skip-build)  skip_build=1; shift ;;
    -h|--help)
      cat <<EOF
Usage: install.sh [--scope project|global] [--target DIR] [--runtimes "claude-code codex opencode"] [--root DIR] [--skip-build]
  --scope     project (default) writes into --target; global writes to home/config dirs.
  --target    project-scope destination (default: current directory).
  --runtimes  space-separated list. Default: all three for project, detected for global.
  --root      location of the bk repo (default: this script's dir).
EOF
      exit 0 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

[ "$scope" = "project" ] || [ "$scope" = "global" ] || { echo "scope must be project|global" >&2; exit 2; }

# Copy adapter subtree into dest, first clearing our own (bk-namespaced) items.
install_tree() {  # src_dir dest_dir prefix
  [ -d "$1" ] || return 0
  mkdir -p "$2"
  ( cd "$2" && find . -maxdepth 1 -name "$3*" -exec rm -rf {} + ) 2>/dev/null || true
  cp -R "$1"/. "$2"/
  echo "  + $2"
}

# Replace any existing <!-- bk:start -->..<!-- bk:end --> block, else append.
splice_block() {  # target_file block_file
  local target_file="$1" block_file="$2"
  local block existing
  block=$(sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}' "$block_file")

  if [ -f "$target_file" ]; then
    existing=$(awk '
      /<!-- bk:start -->/ { skip=1; next }
      /<!-- bk:end -->/   { skip=0; next }
      !skip { print }
    ' "$target_file")
    existing=$(printf '%s\n' "$existing" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')
  else
    existing=""
  fi

  mkdir -p "$(dirname "$target_file")"
  if [ -n "$existing" ]; then
    printf '%s\n\n%s\n' "$existing" "$block" > "$target_file"
  else
    printf '%s\n' "$block" > "$target_file"
  fi
  echo "  ~ $target_file (bk block)"
}

detect_runtime() {
  case "$1" in
    claude-code) [ -d "$HOME/.claude" ] || command -v claude >/dev/null 2>&1 ;;
    codex)       [ -d "$HOME/.codex" ]  || command -v codex  >/dev/null 2>&1 ;;
    opencode)    command -v opencode >/dev/null 2>&1 \
                 || [ -n "${OPENCODE_CONFIG_DIR:-}" ] \
                 || [ -d "$HOME/.config/opencode" ] \
                 || { [ -n "${APPDATA:-}" ] && [ -d "${APPDATA}/opencode" ]; } ;;
  esac
}

# OpenCode global dir is version-dependent on Windows (open-q #4): env override -> existing -> project-local.
resolve_opencode_dir() {  # project_base
  if [ -n "${OPENCODE_CONFIG_DIR:-}" ]; then echo "$OPENCODE_CONFIG_DIR"; return; fi
  for c in "$HOME/.config/opencode" "${APPDATA:-}/opencode" "${LOCALAPPDATA:-}/opencode"; do
    [ -n "$c" ] && [ "$c" != "/opencode" ] && [ -d "$c" ] && { echo "$c"; return; }
  done
  echo "WARNING: OpenCode global dir not found; falling back to project-local .opencode/ (set OPENCODE_CONFIG_DIR to override)." >&2
  echo "$1/.opencode"
}

# 1) regenerate adapters
if [ "$skip_build" -eq 0 ]; then ( cd "$root" && bash build.sh ) >/dev/null; fi
[ -d "$root/adapters" ] || { echo "adapters/ not found - build failed, or run without --skip-build" >&2; exit 1; }

# 2) pick runtimes
if [ -z "$runtimes" ]; then
  if [ "$scope" = "project" ]; then
    runtimes="claude-code codex opencode"
  else
    rs=""
    for rt in claude-code codex opencode; do
      if detect_runtime "$rt"; then rs="$rs $rt"; fi
    done
    runtimes="$(echo "$rs" | sed 's/^ *//')"
  fi
fi
if [ -z "$runtimes" ]; then echo "No installed runtimes detected for global scope. Nothing to do."; exit 0; fi

echo "bk install - scope=$scope, runtimes=$runtimes"

ADAPTERS="$root/adapters"
cc="$ADAPTERS/claude-code"
cx="$ADAPTERS/codex"
oc="$ADAPTERS/opencode"

for rt in $runtimes; do
  case "$rt" in
    claude-code)
      echo "claude-code:"
      if [ "$scope" = "project" ]; then base="$target/.claude"; instr="$target/CLAUDE.md";
      else base="$HOME/.claude"; instr="$base/CLAUDE.md"; fi
      install_tree "$cc/skills"   "$base/skills"   "bk-"
      install_tree "$cc/commands" "$base/commands" "bk-"
      install_tree "$cc/agents"   "$base/agents"   "bk-"
      splice_block "$instr" "$cc/CLAUDE.md"
      ;;
    codex)
      echo "codex:"
      if [ "$scope" = "project" ]; then skills="$target/.agents/skills"; instr="$target/AGENTS.md";
      else skills="$HOME/.agents/skills"; instr="$HOME/.codex/AGENTS.md"; fi
      install_tree "$cx/.agents/skills" "$skills" "bk-"
      splice_block "$instr" "$cx/AGENTS.md"
      ;;
    opencode)
      echo "opencode:"
      if [ "$scope" = "project" ]; then ocbase="$target/.opencode"; instr="$target/AGENTS.md";
      else ocbase="$(resolve_opencode_dir "$target")"; instr="$ocbase/AGENTS.md"; fi
      install_tree "$oc/.opencode/skills"   "$ocbase/skills"   "bk-"
      install_tree "$oc/.opencode/commands" "$ocbase/commands" "bk-"
      install_tree "$oc/.opencode/agents"   "$ocbase/agents"   "bk-"
      splice_block "$instr" "$oc/AGENTS.md"
      ;;
    *) echo "Unknown runtime: $rt" >&2; exit 2 ;;
  esac
done
echo "done."
