<#
.SYNOPSIS
    Defines applications to back up and invokes the core backup engine script.

.DESCRIPTION
    This is the main runner script for backup-settings. It defines the $apps table
    containing the apps (OpenChamber, opencode, Magpie, Process Lasso) and passes them
    along with parameters to scripts\backup-settings-core.ps1.

.PARAMETER BackupDir
    Destination folder. Default: "$HOME\Мій диск\backups".

.PARAMETER StopTimeoutSeconds
    How long to wait for a graceful stop before force-killing. Default: 15.

.PARAMETER DryRun
    Print what would be stopped, backed up and restarted, without doing it.

.PARAMETER Force
    Proceed even when this script appears to run inside one of the apps
    (stopping it would kill the session the script was launched from).

.PARAMETER KeepBackups
    How many archives to keep per app. Older ones are deleted. Default: 3.

.EXAMPLE
    pwsh -File scripts\backup-settings.ps1
.EXAMPLE
    pwsh -File scripts\backup-settings.ps1 -DryRun -Verbose
#>
[CmdletBinding()]
param(
    [string]$BackupDir = "$HOME\Мій диск\backups",
    [int]$StopTimeoutSeconds = 15,
    [switch]$DryRun,
    [switch]$Force,
    [int]$KeepBackups = 3
)

$ErrorActionPreference = 'Stop'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) {
    $PSNativeCommandUseErrorActionPreference = $false
}

# ---------------------------------------------------------------- app table
# Stop order = table order. Restart runs in reverse.

$apps = @(
    @{
        Name           = 'openchamber'
        Label          = 'OpenChamber'
        Processes      = @('OpenChamber', 'OpenChamber Server')
        MainProcess    = 'OpenChamber.exe'
        ExcludePattern = '--type='
        FallbackExes   = @("$HOME\AppData\Local\Programs\@openchamberelectron\OpenChamber.exe")
        Sources        = @(
            @{ Path = "$HOME\.config\openchamber"; Dest = 'config'; ExcludeDirs = @('bin', 'managed-opencode', 'run') }
            @{ Path = "$HOME\AppData\Roaming\OpenChamber"; Dest = 'roaming'; Files = @('Preferences', 'Local State') }
        )
    },
    @{
        Name            = 'opencode'
        Label           = 'opencode'
        Processes       = @('opencode', 'opencode-pty')
        MainProcess     = 'opencode.exe'
        ManagedBy       = 'openchamber'
        ManagedPattern  = 'serve\s+--service'
        FallbackExes    = @("$HOME\AppData\Local\Programs\opencode-no-flash\opencode.exe", (Get-Command opencode.exe -ErrorAction SilentlyContinue).Source)
        Sources         = @(
            @{ Path = "$HOME\.config\opencode"; Dest = 'config' }
            @{ Path = "$HOME\.local\share\opencode"; Dest = 'share'; ExcludeDirs = @('log', 'snapshot', 'tool-output', 'worktree', 'repos', 'shell'); ExcludeFiles = @('*.pre-repair-copy') }
            @{ Path = "$HOME\.local\state\opencode"; Dest = 'state' }
        )
    },
    @{
        Name        = 'magpie'
        Label       = 'Magpie'
        Processes   = @('magpie', 'magpie-bun')
        MainProcess = 'magpie.exe'
        Scoop       = @{
            App          = 'magpie-ai-latest'
            Subpath      = 'data'
            Dest         = 'persist-data'
            ExcludeDirs  = @('cache', 'logs', 'backups', 'auto-backups', 'RegistryBackups', 'webview2', 'plugin-work')
            ExcludeFiles = @('*.lock', '*.run', 'pypi_index.json', 'steam_applist.json', 'usage.jsonl')
        }
        Sources     = @(
            @{ Path = "$HOME\.config\magpie"; Dest = 'config'; ExcludeFiles = @('*.lock') }
        )
    },
    @{
        Name        = 'processlasso'
        Label       = 'Process Lasso'
        Processes   = @('ProcessLasso', 'ProcessLassoLauncher')
        MainProcess = 'ProcessLasso.exe'
        FallbackExes = @("$env:ProgramFiles\Process Lasso\ProcessLasso.exe", "${env:ProgramFiles(x86)}\Process Lasso\ProcessLasso.exe")
        ServiceName = 'ProcessGovernor'
        Sources     = @(
            @{ Path = "$env:ProgramData\ProcessLasso\config"; Dest = 'config' }
        )
    }
)

$coreScript = Join-Path $PSScriptRoot 'backup-settings-core.ps1'
if (-not (Test-Path -LiteralPath $coreScript)) {
    throw "Core backup script not found: $coreScript"
}

$coreParams = @{
    Apps = $apps
}
if ($PSBoundParameters.ContainsKey('BackupDir')) { $coreParams.BackupDir = $BackupDir }
if ($PSBoundParameters.ContainsKey('StopTimeoutSeconds')) { $coreParams.StopTimeoutSeconds = $StopTimeoutSeconds }
if ($PSBoundParameters.ContainsKey('DryRun')) { $coreParams.DryRun = $DryRun }
if ($PSBoundParameters.ContainsKey('Force')) { $coreParams.Force = $Force }
if ($PSBoundParameters.ContainsKey('KeepBackups')) { $coreParams.KeepBackups = $KeepBackups }

& $coreScript @coreParams
exit $LASTEXITCODE
