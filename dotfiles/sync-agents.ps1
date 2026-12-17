
<# 
.SYNOPSIS
  Sync AGENTS.md between dotfiles and opencode-synced config.
.DESCRIPTION
  Two-way sync with diff detection. Run before committing dotfiles or after opencode-synced pull.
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
$dotfilesAgents = Join-Path $PSScriptRoot '.config\opencode\AGENTS.md'
$configAgents   = Join-Path $env:USERPROFILE '.config\opencode\AGENTS.md'
if(-not (Test-Path $dotfilesAgents)) { Write-Error "Dotfiles AGENTS.md not found: $dotfilesAgents"; exit 1 }
if(-not (Test-Path $configAgents))   { Write-Error "Config AGENTS.md not found: $configAgents"; exit 1 }
$dot = Get-Content $dotfilesAgents -Raw
$cfg = Get-Content $configAgents   -Raw
if($dot -eq $cfg){ Write-Host "OK Already in sync" -ForegroundColor Green; exit 0 }
function Show-Diff { param($a,$b,$labelA,$labelB)
  $diff = Compare-Object ($a -split '?
') ($b -split '?
') -IncludeEqual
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
  if($ToConfig){ Copy-Item $dotfilesAgents $configAgents -Force }
  else { Copy-Item $configAgents $dotfilesAgents -Force }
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
  '1' { Copy-Item $dotfilesAgents $configAgents -Force; Write-Host "OK dotfiles -> config" -ForegroundColor Green }
  '2' { Copy-Item $configAgents $dotfilesAgents -Force; Write-Host "OK config -> dotfiles" -ForegroundColor Green }
  '3' { Write-Host "Aborted" -ForegroundColor Yellow; exit 1 }
  default { Write-Error "Invalid choice"; exit 1 }
}
