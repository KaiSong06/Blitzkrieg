#!/usr/bin/env pwsh
# build.ps1 — reads core/, emits adapters/. Dumb string-templating + file copy, no framework.
# Mirror of build.sh. Edit only core/; this regenerates adapters/ from scratch each run.
[CmdletBinding()]
param([string]$Root = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Definition }

$core      = Join-Path $Root 'core'
$adapters  = Join-Path $Root 'adapters'
$skillsSrc = Join-Path $core 'skills'
$partial   = (Get-Content (Join-Path $core 'partials/smoke-always-on.md') -Raw -Encoding UTF8)
$toolmapMd = (Get-Content (Join-Path $core 'references/tool-map.md') -Raw -Encoding UTF8)

function Write-Text([string]$path, [string]$text) {
  $dir = Split-Path $path -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $text = $text -replace "`r`n", "`n"           # normalize to LF for cross-OS parity
  [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))  # no BOM
}

function Get-Frontmatter([string]$content) {
  $h = @{}
  if ($content -match '(?s)^---\r?\n(.*?)\r?\n---') {
    foreach ($line in ($Matches[1] -split '\r?\n')) {
      if ($line -match '^\s*([A-Za-z0-9_-]+)\s*:\s*(.*)$') { $h[$Matches[1]] = $Matches[2].Trim() }
    }
  }
  return $h
}

# Parse the markdown table in tool-map.md → rows of cells (row 0 is the header).
function Get-ToolMap([string]$md) {
  $rows = @()
  foreach ($line in ($md -split '\r?\n')) {
    $t = $line.Trim()
    if (-not $t.StartsWith('|')) { continue }
    if ($t -match '^\|[\s:\-\|]+\|$') { continue }   # separator row
    $cells = ($t.Trim('|') -split '\|') | ForEach-Object { $_.Trim() }
    $rows += , $cells
  }
  return , $rows
}

# Concrete tools for one runtime, derived from the tool-map column. Injected into each skill.
function Render-ToolsAppendix($rows, [int]$col, [string]$runtime) {
  $out = @('', "## Tools ($runtime)", '', 'Concrete tools for the neutral verbs used above:', '')
  for ($i = 1; $i -lt $rows.Count; $i++) { $out += "- $($rows[$i][0]) -> $($rows[$i][$col])" }
  $out += ''
  return ($out -join "`n")
}

function Short([string]$s) { return (($s -split '(?<=\.)\s')[0]).Trim() }

# --- review personas (single source for CC agents/ and OpenCode .opencode/agents/) ---
$personas = @(
  @{ key = 'correctness'
     desc = 'Reviews only for correctness and logic bugs.'
     body = "Review the diff for correctness and logic bugs ONLY: wrong results, off-by-one, bad state handling, mishandled async/concurrency, incorrect conditionals. For each finding give ``file:line`` and a concrete fix. Ignore style, architecture, naming, and security (other reviewers cover those)." }
  @{ key = 'security'
     desc = 'Reviews only for security vulnerabilities.'
     body = "Review the diff for security issues ONLY: leaked secrets/credentials, missing or incorrect auth, injection (SQL/command/XSS), exposed user data, unsafe deserialization. For each finding give ``file:line`` and a concrete fix. Ignore style and architecture." }
  @{ key = 'edge-cases'
     desc = 'Reviews only for broken edge cases.'
     body = "Review the diff for broken edge cases ONLY: empty/null/oversized inputs, boundary conditions, unhandled error paths, and races that crash or silently corrupt. For each finding give ``file:line`` and a concrete fix. Ignore style and architecture." }
)

$pluginDesc = 'bk - lightweight cross-platform hackathon plugin: fast idea-to-demo loop with always-on smoke QA and on-demand review.'

# enumerate skills from core/
$skills = @()
foreach ($d in (Get-ChildItem $skillsSrc -Directory | Sort-Object Name)) {
  $content = Get-Content (Join-Path $d.FullName 'SKILL.md') -Raw -Encoding UTF8
  $fm = Get-Frontmatter $content
  $skills += [pscustomobject]@{ Dir = $d.Name; Name = $fm.name; Desc = $fm.description; Body = $content }
}

$toolRows = Get-ToolMap $toolmapMd

# fresh output
if (Test-Path $adapters) { Remove-Item $adapters -Recurse -Force }

# =====================================================================
# Claude Code  — skills/, commands/, agents/, .claude-plugin/, CLAUDE.md
# =====================================================================
$cc = Join-Path $adapters 'claude-code'
foreach ($s in $skills) {
  Write-Text (Join-Path $cc "skills/$($s.Dir)/SKILL.md") ($s.Body + (Render-ToolsAppendix $toolRows 1 'Claude Code'))
  $cmd = @("---", "description: $(Short $s.Desc)", "---", "", "Use the ``$($s.Name)`` skill to handle the following request.", "", "`$ARGUMENTS", "") -join "`n"
  Write-Text (Join-Path $cc "commands/$($s.Name).md") $cmd
}
foreach ($p in $personas) {
  $agent = @("---", "name: bk-review-$($p.key)", "description: $($p.desc)", "tools: Read, Grep, Glob, Bash", "---", "", $p.body, "") -join "`n"
  Write-Text (Join-Path $cc "agents/bk-review-$($p.key).md") $agent
}
# NOTE(open-q #3): minimal shapes for local install — verify against a live `/plugin` install.
$pluginJson = @"
{
  "name": "bk",
  "description": "$pluginDesc",
  "version": "0.1.0"
}
"@
$marketplaceJson = @"
{
  "name": "bk",
  "owner": { "name": "local" },
  "plugins": [
    { "name": "bk", "source": "./", "description": "$pluginDesc" }
  ]
}
"@
Write-Text (Join-Path $cc '.claude-plugin/plugin.json') ($pluginJson + "`n")
Write-Text (Join-Path $cc '.claude-plugin/marketplace.json') ($marketplaceJson + "`n")
Write-Text (Join-Path $cc 'CLAUDE.md') $partial

# =====================================================================
# Codex  — .agents/skills/ (auto-load), AGENTS.md. No command/agent files
#          (custom prompts deprecated; review uses prompt-driven threads).
# =====================================================================
$cx = Join-Path $adapters 'codex'
foreach ($s in $skills) {
  Write-Text (Join-Path $cx ".agents/skills/$($s.Dir)/SKILL.md") ($s.Body + (Render-ToolsAppendix $toolRows 2 'Codex'))
}
Write-Text (Join-Path $cx 'AGENTS.md') $partial

# =====================================================================
# OpenCode  — skills + generated command wrappers + subagents + AGENTS.md.
# NOTE(open-q #4): wrapper/agent frontmatter + skill discovery path are
# best-effort; confirm against a live OpenCode install before relying on them.
# =====================================================================
$oc = Join-Path $adapters 'opencode'
foreach ($s in $skills) {
  Write-Text (Join-Path $oc ".opencode/skills/$($s.Dir)/SKILL.md") ($s.Body + (Render-ToolsAppendix $toolRows 3 'OpenCode'))
  $cmd = @("---", "description: $(Short $s.Desc)", "---", "", "Use the ``$($s.Name)`` skill (via the skill tool) to handle the following request.", "", "`$ARGUMENTS", "") -join "`n"
  Write-Text (Join-Path $oc ".opencode/commands/$($s.Name).md") $cmd
}
foreach ($p in $personas) {
  $agent = @("---", "description: $($p.desc)", "mode: subagent", "---", "", $p.body, "") -join "`n"
  Write-Text (Join-Path $oc ".opencode/agents/bk-review-$($p.key).md") $agent
}
Write-Text (Join-Path $oc 'AGENTS.md') $partial

$count = (Get-ChildItem $adapters -Recurse -File).Count
Write-Output "build: wrote $count files to adapters/ ($($skills.Count) skills x 3 runtimes)"
