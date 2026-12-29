# Documents folder are moved to OneDrive
# $documentsPath = [Environment]::GetFolderPath('MyDocuments')

# https://github.com/PowerShell/PowerShell/issues/15552
# Import-Module -Name (Get-ChildItem $documentsPath\PowerShell\Modules)
Import-Module "C:\Users\ruruo\git\posh-git-fork\src\posh-git-fork.psd1"

$env:POSH_STREAMING = 100
oh-my-posh init pwsh --config "pure" | Invoke-Expression

# No more cursor blinking https://github.com/microsoft/terminal/issues/1379#issuecomment-821825557 https://github.com/fish-shell/fish-shell/issues/3741#issuecomment-273209823 https://github.com/microsoft/terminal/issues/1379
# TODO: implement this?
Write-Output "`e[6 q"

# Toggle for hypervisor boot
function hypervisorboot_toggle {
  $currentState = (gsudo bcdedit /enum) -match 'hypervisorlaunchtype' -replace 'hypervisorlaunchtype\s+'
  if ($currentState -eq 'Off') {
    Write-Output "Enabling Hyper-V..."
    gsudo bcdedit /set hypervisorlaunchtype auto
  }
  else {
    Write-Output "Disabling Hyper-V..."
    gsudo bcdedit /set hypervisorlaunchtype off
  }
}

function Register-ScalarRepo {
  [CmdletBinding()]
  param (
    [Parameter(Position = 0, HelpMessage = "The root directory to scan for Git repositories.")]
    [string]$Path = "~/git"
  )

  # Check if the target directory exists
  if (-not (Test-Path -Path $Path)) {
    Write-Error "The specified path '$Path' does not exist."
    return
  }

  $resolvedPath = Resolve-Path -Path $Path

  Write-Host "Scanning for Git repositories in '$resolvedPath'..." -ForegroundColor Green

  # 'scalar register' records the worktree in the global 'scalar.repo' config
  # with forward slashes, e.g. 'C:/Users/ruruo/git/dotfiles_windows'
  $registeredRepos = @(git config --global --get-all scalar.repo 2>$null)
  $reconfigured = $false

  # Find all '.git' directories recursively.
  # -Force is required to see hidden directories like .git
  Get-ChildItem -Path $resolvedPath -Directory -Recurse -Filter '.git' -Force | ForEach-Object {
    $repoRoot = $_.Parent.FullName
    $repoRootGit = $repoRoot -replace '\\', '/'

    # Push-Location safely changes the directory and remembers the previous one
    Push-Location -Path $repoRoot
    try {
      if ($registeredRepos -contains $repoRootGit) {
        Write-Host "Already registered: $repoRoot" -ForegroundColor Yellow
        # Reconfigure registered enlistments once instead of re-registering each
        if (-not $reconfigured) {
          & scalar reconfigure --all
          $reconfigured = $true
        }
      }
      else {
        Write-Host "Registering: $repoRoot" -ForegroundColor Cyan
        # Execute scalar register in the repository root
        & scalar register
      }
    }
    catch {
      Write-Warning "Failed to process '$repoRoot'. Error: $_"
    }
    finally {
      # Always return to the previous directory, even if an error occurs
      Pop-Location
    }
  }

  Write-Host "Scan complete." -ForegroundColor Green
}

function YoutubeMarkWatched { yt-dlp --skip-download --mark-watched --cookies-from-browser=firefox $args }

function mkd {
  $newDir = $args[0]
  if (-not (Test-Path $newDir)) {
    mkdir $newDir | Out-Null
  }
  Set-Location (Join-Path $PWD $newDir)
}

# https://github.com/Jorman/Scripts/blob/master/AddqBittorrentTrackers/AddqBittorrentTrackers.py
function AddqBittorrentTrackers {
  uv run --with requests "$env:USERPROFILE\.local\bin\AddqBittorrentTrackers.py" -a
}

# Mirroring linux shells bindings and completion menu
# https://github.com/PowerShell/PSReadLine/issues/5240
Set-PSReadlineKeyHandler -Key Ctrl+a -Function BeginningOfLine
Set-PSReadlineKeyHandler -Key Ctrl+e -Function EndOfLine
# https://dev.to/ofhouse/add-a-bash-like-autocomplete-to-your-powershell-4257
# https://github.com/PowerShell/PSReadLine/issues/1839
Set-PSReadlineKeyHandler -Key Tab -Function MenuComplete
Set-PSReadLineKeyHandler -Key UpArrow -ScriptBlock {
  [Microsoft.PowerShell.PSConsoleReadLine]::HistorySearchBackward()
  [Microsoft.PowerShell.PSConsoleReadLine]::EndOfLine()
}
Set-PSReadLineKeyHandler -Key DownArrow -ScriptBlock {
  [Microsoft.PowerShell.PSConsoleReadLine]::HistorySearchForward()
  [Microsoft.PowerShell.PSConsoleReadLine]::EndOfLine()
}

# Direct paste keybinding
Set-PSReadLineKeyHandler -Key 'Ctrl+V' -Function Paste
Set-PSReadLineKeyHandler -Key 'Ctrl+М' -Function Paste

