
<# 
.SYNOPSIS
  Sync AGENTS.md between dotfiles and opencode-synced config.
.DESCRIPTION
  Two-way sync with diff detection. Run before committing dotfiles or after opencode-synced pull.
  Repo source is dotfiles/AGENTS.md. -ToConfig copies it to ~/.config/opencode/AGENTS.md.
.EXAMPLE
  .\sync-agents.ps1           # interactive, shows diff and asks direction
  .\sync-agents.ps1 -ToConfig # dotfiles -> config (for fresh machine bootstrap)
  .\sync-agents.ps1 -ToDotfiles # config -> dotfiles (after opencode-synced pull)
#>
[CmdletBinding()]
param(
  [switch]$ToConfig,   # dotfiles -> ~/.config/opencode
  [switch]$ToDotfiles  # ~/.config/opencode -> dotfiles
)
$ErrorActionPreference='Stop'
$dotfilesAgents = Join-Path (Split-Path $PSScriptRoot -Parent) 'dotfiles\AGENTS.md'
$configAgents   = Join-Path $env:USERPROFILE '.config\opencode\AGENTS.md'
if(-not (Test-Path -LiteralPath $dotfilesAgents)) { Write-Error "Dotfiles AGENTS.md not found: $dotfilesAgents"; exit 1 }
function Read-Raw([string]$Path) {
  if(Test-Path -LiteralPath $Path) { return (Get-Content -LiteralPath $Path -Raw) }
  return $null
}
$dot = Read-Raw $dotfilesAgents
$cfg = Read-Raw $configAgents
if($null -ne $cfg -and $dot -eq $cfg){ Write-Host "OK Already in sync" -ForegroundColor Green; exit 0 }
function Copy-AgentsFile([string]$Source, [string]$Destination) {
  $parent = Split-Path -Parent $Destination
  if(-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
  Copy-Item -LiteralPath $Source -Destination $Destination -Force
}
function Show-Diff { param($a,$b,$labelA,$labelB)
  if($null -eq $b){ Write-Host "$labelB is missing" -ForegroundColor Yellow; return }
  $diff = Compare-Object ($a -split '\r?\n') ($b -split '\r?\n') -IncludeEqual
  Write-Host ("Diff ($labelA vs $labelB):") -ForegroundColor Cyan
  $diff | ForEach-Object {
    switch($_.SideIndicator){
      '==' { Write-Host "  $($_.InputObject)" -ForegroundColor Gray }
      '=>' { Write-Host "  - $($_.InputObject)" -ForegroundColor Red }
      '<=' { Write-Host "  + $($_.InputObject)" -ForegroundColor Green }
    }
  }
}
if($ToConfig -xor $ToDotfiles){
  $dir = if($ToConfig){'dotfiles -> config'}else{'config -> dotfiles'}
  Write-Host "Syncing $dir..." -ForegroundColor Yellow
  Show-Diff $dot $cfg 'dotfiles' 'config'
  if($ToConfig){
    Copy-AgentsFile $dotfilesAgents $configAgents
  } else {
    if($null -eq $cfg){ Write-Error "Config AGENTS.md not found: $configAgents"; exit 1 }
    Copy-AgentsFile $configAgents $dotfilesAgents
  }
  Write-Host "OK Synced" -ForegroundColor Green
  exit 0
}
# Interactive
Show-Diff $dot $cfg 'dotfiles' 'config'
Write-Host ''
Write-Host "Choose direction:" -ForegroundColor Cyan
Write-Host "  [1] dotfiles -> config (overwrite local config with dotfiles)"
Write-Host "  [2] config -> dotfiles (overwrite dotfiles with synced config)"
Write-Host "  [3] Abort"
$choice = Read-Host 'Enter 1, 2, or 3'
switch($choice){
  '1' {
    Copy-AgentsFile $dotfilesAgents $configAgents
    Write-Host "OK dotfiles -> config" -ForegroundColor Green
  }
  '2' {
    if($null -eq $cfg){ Write-Error "Config AGENTS.md not found: $configAgents"; exit 1 }
    Copy-AgentsFile $configAgents $dotfilesAgents
    Write-Host "OK config -> dotfiles" -ForegroundColor Green
  }
  '3' { Write-Host "Aborted" -ForegroundColor Yellow; exit 1 }
  default { Write-Error "Invalid choice"; exit 1 }
}
