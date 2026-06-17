#!/usr/bin/env pwsh
# install.ps1 - regenerates adapters from core/ and wires them into the chosen scope.
# Copy-based (no symlinks, Windows-friendly), idempotent, non-destructive. Mirror of install.sh.
[CmdletBinding()]
param(
  [ValidateSet('project', 'global')] [string]$Scope = 'project',
  [string]$Target = (Get-Location).Path,           # where project-scope files land
  [ValidateSet('claude-code', 'codex', 'opencode')] [string[]]$Runtimes,
  [string]$Root = $PSScriptRoot,
  [switch]$SkipBuild
)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent $MyInvocation.MyCommand.Definition }
$adapters = Join-Path $Root 'adapters'

function Write-Text([string]$path, [string]$text) {
  $dir = Split-Path $path -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $text = $text -replace "`r`n", "`n"
  [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
}

# Copy adapter subtree into dest, first clearing our own (bk-namespaced) items so renames don't leave stragglers.
function Install-Tree([string]$srcDir, [string]$destDir, [string]$prefix) {
  if (-not (Test-Path $srcDir)) { return }
  if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
  Get-ChildItem $destDir -Filter "$prefix*" -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
  Copy-Item (Join-Path $srcDir '*') $destDir -Recurse -Force
  Write-Output "  + $destDir"
}

# Replace any existing <!-- bk:start -->..<!-- bk:end --> block, else append. Never touches other content.
function Splice-Block([string]$targetFile, [string]$blockFile) {
  $block = (Get-Content $blockFile -Raw -Encoding UTF8).Trim()
  $existing = ''
  if (Test-Path $targetFile) { $existing = Get-Content $targetFile -Raw -Encoding UTF8 }
  $existing = [regex]::Replace($existing, '(?s)\r?\n*<!-- bk:start -->.*?<!-- bk:end -->\r?\n*', '').TrimEnd()
  $new = if ($existing) { "$existing`n`n$block`n" } else { "$block`n" }
  Write-Text $targetFile $new
  Write-Output "  ~ $targetFile (bk block)"
}

function Test-Runtime([string]$name) {
  switch ($name) {
    'claude-code' { return (Test-Path (Join-Path $HOME '.claude')) -or [bool](Get-Command claude -ErrorAction SilentlyContinue) }
    'codex' { return (Test-Path (Join-Path $HOME '.codex')) -or [bool](Get-Command codex -ErrorAction SilentlyContinue) }
    'opencode' {
      return [bool](Get-Command opencode -ErrorAction SilentlyContinue) `
        -or [bool]$env:OPENCODE_CONFIG_DIR `
        -or (Test-Path (Join-Path $HOME '.config/opencode')) `
        -or ($env:APPDATA -and (Test-Path (Join-Path $env:APPDATA 'opencode')))
    }
  }
}

# OpenCode global dir is version-dependent on Windows (open-q #4): env override -> existing candidate -> project-local.
function Resolve-OpenCodeDir([string]$projectBase) {
  if ($env:OPENCODE_CONFIG_DIR) { return $env:OPENCODE_CONFIG_DIR }
  $candidates = @((Join-Path $HOME '.config/opencode'))
  if ($env:APPDATA) { $candidates += (Join-Path $env:APPDATA 'opencode') }
  if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'opencode') }
  foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
  Write-Warning "OpenCode global dir not found; falling back to project-local .opencode/ (set OPENCODE_CONFIG_DIR to override)."
  return (Join-Path $projectBase '.opencode')
}

# 1) regenerate adapters
if (-not $SkipBuild) { & (Join-Path $Root 'build.ps1') -Root $Root | Out-Null }
if (-not (Test-Path $adapters)) { throw "adapters/ not found - build failed, or run without -SkipBuild." }

# 2) pick runtimes: project scope wires all (portable for teammates); global wires only what's installed.
if (-not $Runtimes) {
  $all = @('claude-code', 'codex', 'opencode')
  $Runtimes = if ($Scope -eq 'project') { $all } else { $all | Where-Object { Test-Runtime $_ } }
}
if (-not $Runtimes) { Write-Output "No installed runtimes detected for global scope. Nothing to do."; return }

Write-Output "bk install - scope=$Scope, runtimes=$($Runtimes -join ', ')"

$cc = Join-Path $adapters 'claude-code'
$cx = Join-Path $adapters 'codex'
$oc = Join-Path $adapters 'opencode'

foreach ($rt in $Runtimes) {
  switch ($rt) {
    'claude-code' {
      Write-Output "claude-code:"
      if ($Scope -eq 'project') { $base = Join-Path $Target '.claude'; $instr = Join-Path $Target 'CLAUDE.md' }
      else { $base = Join-Path $HOME '.claude'; $instr = Join-Path $base 'CLAUDE.md' }
      Install-Tree (Join-Path $cc 'skills')   (Join-Path $base 'skills')   'bk-'
      Install-Tree (Join-Path $cc 'commands') (Join-Path $base 'commands') 'bk-'
      Install-Tree (Join-Path $cc 'agents')   (Join-Path $base 'agents')   'bk-'
      Splice-Block $instr (Join-Path $cc 'CLAUDE.md')
    }
    'codex' {
      Write-Output "codex:"
      if ($Scope -eq 'project') { $skills = Join-Path $Target '.agents/skills'; $instr = Join-Path $Target 'AGENTS.md' }
      else { $skills = Join-Path $HOME '.agents/skills'; $instr = Join-Path $HOME '.codex/AGENTS.md' }
      Install-Tree (Join-Path $cx '.agents/skills') $skills 'bk-'
      Splice-Block $instr (Join-Path $cx 'AGENTS.md')
    }
    'opencode' {
      Write-Output "opencode:"
      if ($Scope -eq 'project') { $ocBase = Join-Path $Target '.opencode'; $instr = Join-Path $Target 'AGENTS.md' }
      else { $ocBase = Resolve-OpenCodeDir $Target; $instr = Join-Path $ocBase 'AGENTS.md' }
      Install-Tree (Join-Path $oc '.opencode/skills')   (Join-Path $ocBase 'skills')   'bk-'
      Install-Tree (Join-Path $oc '.opencode/commands') (Join-Path $ocBase 'commands') 'bk-'
      Install-Tree (Join-Path $oc '.opencode/agents')   (Join-Path $ocBase 'agents')   'bk-'
      Splice-Block $instr (Join-Path $oc 'AGENTS.md')
    }
  }
}
Write-Output "done."
