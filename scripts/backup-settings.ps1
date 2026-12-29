<#
.SYNOPSIS
    Gracefully stops a configurable list of apps, backs up each app's settings to
    its own 7z archive in "$HOME\Мій диск\backups", then restarts whatever was running.

.DESCRIPTION
    The engine is generic: snapshot -> stop -> stage -> archive -> restart, driven
    by the $apps table below. To back up another app, add one entry to that table;
    no engine changes are needed. Table order is the stop order; restart runs in
    reverse. Apps that were not running are not started. Restart happens in a
    finally block, so apps come back even if a backup fails.

    Traceability: every per-app log line is prefixed with the app name and phase,
    e.g. "[magpie] [archive] ...", matching the archive file name (magpie-<timestamp>.7z).
    Failures are collected per app and phase and printed as a summary at the end
    (exit code 1). Run with -Verbose for per-app snapshot details (PID, exe, args).

    App entry fields:
      Name            Archive/file key, also the log prefix. Required.
      Label           Human-readable name for the dry-run plan.
      Processes       Process names (without .exe) to stop, including children.
      MainProcess     Process used for restart exe/args. Default: Processes[0] + '.exe'.
      ExcludePattern  Regex on CommandLine excluding processes from primary selection
                      (e.g. Electron '--type=' workers, managed 'serve --service').
      FallbackExes    Exe candidates when the running process path is unreadable
                      (e.g. elevated Process Lasso) or the app is not running.
      ServiceName     Optional Windows service stopped/restarted with the app.
                      Stopping it needs elevation; failure is a warning, not fatal.
      ManagedBy       Name of an earlier app that spawns this app's processes
                      (e.g. opencode managed by OpenChamber). Managed processes are
                      not restarted separately while the manager was running.
      ManagedPattern  Regex identifying managed processes on the CommandLine;
                      excluded from primary selection.
      Sources         Settings to stage into the archive. Each source:
                        Path          Directory to copy (robocopy), or the directory
                                      holding Files when Files is set.
                        Dest          Folder inside the archive.
                        ExcludeDirs   Directory names excluded at any depth.
                        ExcludeFiles  File patterns excluded at any depth.
                        Files         Optional: copy only these files from Path.
      Scoop           Back up a Scoop-installed app. Nested table:
                        App           Scoop app name or wildcard (e.g. 'magpie-ai-latest').
                        Subpath       Optional folder inside the persist directory.
                        Dest          Archive folder. Default: 'persist'.
                        ExcludeDirs   Directory names excluded at any depth.
                        ExcludeFiles  File patterns excluded at any depth.
                      The persist directory (<scoop>\persist\<app>) is added as a
                      source and <scoop>\apps\<app>\current\<MainProcess> as a
                      restart fallback exe.

    Graceful stop means: CloseMainWindow, then taskkill without /F, wait up to
    -StopTimeoutSeconds. Tray/console apps often ignore both, so after the timeout
    the process tree is force-killed - a consistent SQLite backup needs the apps gone.
    An app is only restarted if it was running and actually stopped; a failed stop
    is recorded as a failure instead of risking a duplicate instance.

    The archives contain secrets (logins.json, API keys in opencode.json, ...).
    They are not encrypted; store them somewhere safe.

    Retention: after each successful archive, only the newest -KeepBackups
    archives for that app are kept; older ones are deleted.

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
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive script: progress output to the host is the UI.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingPositionalParameters', '', Justification = 'Internal helper functions are called positionally for brevity.')]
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

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$stagingDir = Join-Path $env:TEMP "settings-backup-$timestamp"
$failures = @()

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

# ---------------------------------------------------------------- helpers

function Write-AppHost([string]$AppName, [string]$Phase, [string]$Message) {
    Write-Host "[$AppName] [$Phase] $Message"
}

function Write-AppWarn([string]$AppName, [string]$Phase, [string]$Message) {
    Write-Warning "[$AppName] [$Phase] $Message"
}

function Add-Failure([string]$AppName, [string]$Phase, [string]$Message) {
    $script:failures += [pscustomobject]@{ App = $AppName; Phase = $Phase; Message = $Message }
    Write-AppWarn $AppName $Phase "FAILED: $Message"
}

function Get-CimProcess([string[]]$ExeNames) {
    $filter = ($ExeNames | ForEach-Object { "Name='$_'" }) -join ' OR '
    @(Get-CimInstance Win32_Process -Filter $filter -ErrorAction SilentlyContinue)
}

function Get-ExeArg([string]$CommandLine) {
    if ([string]::IsNullOrWhiteSpace($CommandLine)) { return '' }
    if ($CommandLine.StartsWith('"')) {
        $end = $CommandLine.IndexOf('"', 1)
        if ($end -gt 0) { return $CommandLine.Substring($end + 1).Trim() }
        return ''
    }
    $parts = $CommandLine -split '\s+', 2
    if ($parts.Count -gt 1) { return $parts[1].Trim() }
    return ''
}

function Resolve-FallbackExe([string[]]$Candidates) {
    foreach ($candidate in $Candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    return $null
}

function Resolve-ScoopApp([string]$Pattern) {
    $scoopRoot = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $HOME 'scoop' }
    $appDir = Get-ChildItem -LiteralPath (Join-Path $scoopRoot 'apps') -Directory -Filter $Pattern -ErrorAction SilentlyContinue |
        Sort-Object Name | Select-Object -First 1
    if (-not $appDir) { return $null }
    $currentDir = Join-Path $appDir.FullName 'current'
    $persistDir = Join-Path (Join-Path $scoopRoot 'persist') $appDir.Name
    [pscustomobject]@{
        Name       = $appDir.Name
        CurrentDir = if (Test-Path -LiteralPath $currentDir) { $currentDir } else { $null }
        PersistDir = if (Test-Path -LiteralPath $persistDir) { $persistDir } else { $null }
    }
}

function Add-ScoopSource($App) {
    $scoop = $App.Scoop
    $resolved = Resolve-ScoopApp -Pattern $scoop.App
    if (-not $resolved) {
        Write-AppWarn $App.Name 'scoop' "Scoop app '$($scoop.App)' not found, skipping persist backup."
        return
    }
    if ($resolved.PersistDir) {
        $persistPath = if ($scoop.Subpath) { Join-Path $resolved.PersistDir $scoop.Subpath } else { $resolved.PersistDir }
        if (Test-Path -LiteralPath $persistPath) {
            $source = @{
                Path = $persistPath
                Dest = if ($scoop.Dest) { $scoop.Dest } else { 'persist' }
            }
            if ($scoop.ExcludeDirs) { $source.ExcludeDirs = $scoop.ExcludeDirs }
            if ($scoop.ExcludeFiles) { $source.ExcludeFiles = $scoop.ExcludeFiles }
            $App.Sources = @($source) + @($App.Sources | Where-Object { $_ })
        } else {
            Write-AppWarn $App.Name 'scoop' "persist path not found: $persistPath"
        }
    } else {
        Write-AppWarn $App.Name 'scoop' "no persist folder for Scoop app '$($resolved.Name)'."
    }
    if ($resolved.CurrentDir) {
        $mainProcess = if ($App.MainProcess) { $App.MainProcess } else { "$($App.Processes[0]).exe" }
        $exe = Join-Path $resolved.CurrentDir $mainProcess
        $fallbacks = @($App.FallbackExes | Where-Object { $_ })
        if ((Test-Path -LiteralPath $exe) -and ($fallbacks -notcontains $exe)) {
            $App.FallbackExes = @($exe) + $fallbacks
        }
    }
}

function Stop-Gracefully {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Internal helper; -DryRun/-Force gating is handled by the caller script.')]
    param($App, [int]$TimeoutSeconds)
    $running = @(Get-Process -Name $App.Processes -ErrorAction SilentlyContinue)
    if ($running.Count -eq 0) {
        Write-AppHost $App.Name 'stop' 'not running, nothing to stop.'
        return $true
    }
    Write-AppHost $App.Name 'stop' "stopping gracefully (timeout ${TimeoutSeconds}s, PIDs: $($running.Id -join ', '))..."
    foreach ($proc in $running) {
        if ($proc.MainWindowHandle -ne 0) { [void]$proc.CloseMainWindow() }
    }
    foreach ($name in $App.Processes) {
        & taskkill.exe /IM "$name.exe" /T 2>&1 | Out-Null
    }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        if (-not (Get-Process -Name $App.Processes -ErrorAction SilentlyContinue)) {
            Write-AppHost $App.Name 'stop' 'stopped gracefully.'
            return $true
        }
        Start-Sleep -Seconds 1
    }
    Write-AppWarn $App.Name 'stop' "did not stop within ${TimeoutSeconds}s, force-killing process tree..."
    foreach ($name in $App.Processes) {
        & taskkill.exe /F /IM "$name.exe" /T 2>&1 | Out-Null
    }
    Start-Sleep -Seconds 2
    $remaining = @(Get-Process -Name $App.Processes -ErrorAction SilentlyContinue)
    if ($remaining.Count -gt 0) {
        Write-AppWarn $App.Name 'stop' "still running after force kill (PIDs: $($remaining.Id -join ', '))."
        return $false
    }
    Write-AppHost $App.Name 'stop' 'force-stopped.'
    return $true
}

function Start-App {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Internal helper; -DryRun/-Force gating is handled by the caller script.')]
    param($App)
    if (-not $App.Exe -or -not (Test-Path -LiteralPath $App.Exe)) {
        Write-AppWarn $App.Name 'restart' "cannot restart, exe not found: $($App.Exe)"
        return $false
    }
    Write-AppHost $App.Name 'restart' "starting $($App.Exe) $($App.Args)".Trim()
    if ([string]::IsNullOrWhiteSpace($App.Args)) {
        Start-Process -FilePath $App.Exe
    } else {
        Start-Process -FilePath $App.Exe -ArgumentList $App.Args
    }
    return $true
}

function Copy-SettingsDir($App, [string]$Source, [string]$Destination, [string[]]$ExcludeDirs = @(), [string[]]$ExcludeFiles = @()) {
    if (-not (Test-Path -LiteralPath $Source)) {
        Write-AppWarn $App.Name 'stage' "skipping missing path: $Source"
        return
    }
    Write-AppHost $App.Name 'stage' "$Source -> $Destination"
    $roboArgs = @($Source, $Destination, '/E', '/R:2', '/W:2', '/NFL', '/NDL', '/NJH', '/NP')
    if ($ExcludeDirs.Count -gt 0) { $roboArgs += '/XD'; $roboArgs += $ExcludeDirs }
    if ($ExcludeFiles.Count -gt 0) { $roboArgs += '/XF'; $roboArgs += $ExcludeFiles }
    & robocopy.exe @roboArgs | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy failed ($LASTEXITCODE) copying $Source -> $Destination"
    }
}

function Remove-OldBackup {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Internal helper; retention pruning is part of the backup run.')]
    param($App, [string]$CurrentArchive, [int]$Keep)
    if (-not (Test-Path -LiteralPath $BackupDir)) { return }
    $archives = @(Get-ChildItem -LiteralPath $BackupDir -Filter "$($App.Name)-*.7z" -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending)
    $currentName = Split-Path $CurrentArchive -Leaf
    $toKeep = [System.Collections.Generic.HashSet[string]]::new()
    [void]$toKeep.Add($currentName)
    foreach ($archive in $archives) {
        if ($toKeep.Count -ge [math]::Max($Keep, 1)) { break }
        [void]$toKeep.Add($archive.Name)
    }
    foreach ($archive in $archives) {
        if ($toKeep.Contains($archive.Name)) { continue }
        try {
            Remove-Item -LiteralPath $archive.FullName -Force -ErrorAction Stop
            Write-AppHost $App.Name 'prune' "removed old archive $($archive.Name)"
        } catch {
            Write-AppWarn $App.Name 'prune' "could not remove $($archive.Name): $($_.Exception.Message)"
        }
    }
}

function Copy-SettingsFile($App, [string]$SourceDir, [string]$Destination, [string[]]$Files) {
    foreach ($file in $Files) {
        $source = Join-Path $SourceDir $file
        if (Test-Path -LiteralPath $source) {
            Write-AppHost $App.Name 'stage' "$source -> $Destination\$file"
            New-Item -ItemType Directory -Path $Destination -Force | Out-Null
            Copy-Item -LiteralPath $source -Destination (Join-Path $Destination $file) -Force
        } else {
            Write-AppWarn $App.Name 'stage' "skipping missing file: $source"
        }
    }
}

# ---------------------------------------------------------------- scoop persist sources

foreach ($app in $apps) {
    if ($app.Scoop) { Add-ScoopSource $app }
}

# ---------------------------------------------------------------- snapshot (before stopping anything)

$sevenZip = Get-Command 7z.exe -ErrorAction SilentlyContinue
if (-not $sevenZip) { throw '7z.exe not found in PATH. Install 7-Zip (e.g. scoop install 7zip).' }

$snapshotByName = @{}
foreach ($app in $apps) {
    if (-not $app.MainProcess) { $app.MainProcess = "$($app.Processes[0]).exe" }
    $exeNames = @($app.Processes | ForEach-Object { "$_.exe" })
    $cim = Get-CimProcess $exeNames
    $mainCandidates = @($cim | Where-Object Name -eq $app.MainProcess)
    $primary = $mainCandidates | Where-Object {
        (-not $app.ExcludePattern -or $_.CommandLine -notmatch $app.ExcludePattern) -and
        (-not $app.ManagedPattern -or $_.CommandLine -notmatch $app.ManagedPattern)
    } | Select-Object -First 1

    $app.ManagedNote = $false
    if (-not $primary -and $app.ManagedPattern) {
        $managed = $mainCandidates | Where-Object { $_.CommandLine -match $app.ManagedPattern } | Select-Object -First 1
        $managerRunning = $app.ManagedBy -and $snapshotByName[$app.ManagedBy] -and $snapshotByName[$app.ManagedBy].WasRunning
        if ($managed -and -not $managerRunning) {
            $primary = $managed
        } elseif ($managed) {
            $app.ManagedNote = $true
        }
    }

    $app.WasRunning = $null -ne $primary
    $app.Exe = if ($primary -and $primary.ExecutablePath) { $primary.ExecutablePath } else { Resolve-FallbackExe $app.FallbackExes }
    $app.Args = if ($primary) { Get-ExeArg $primary.CommandLine } else { '' }
    $app.Stopped = $false
    $app.ServiceWasRunning = $false
    $app.ServiceStoppedByUs = $false
    if ($app.ServiceName) {
        $service = Get-Service -Name $app.ServiceName -ErrorAction SilentlyContinue
        $app.ServiceWasRunning = $null -ne $service -and $service.Status -eq 'Running'
    }
    $app.ArchivePath = Join-Path $BackupDir "$($app.Name)-$timestamp.7z"
    $snapshotByName[$app.Name] = $app
    Write-Verbose "[$($app.Name)] snapshot: running=$($app.WasRunning) pid=$(if ($primary) { $primary.ProcessId }) exe=$($app.Exe) args=$($app.Args) serviceRunning=$($app.ServiceWasRunning) managedNote=$($app.ManagedNote)"
}

# Refuse to kill the session this script was launched from (e.g. run inside opencode)
$ancestorNames = @()
$currentId = $PID
for ($i = 0; $i -lt 10; $i++) {
    $current = Get-CimInstance Win32_Process -Filter "ProcessId=$currentId" -ErrorAction SilentlyContinue
    if (-not $current -or $current.ParentProcessId -eq 0) { break }
    $parent = Get-CimInstance Win32_Process -Filter "ProcessId=$($current.ParentProcessId)" -ErrorAction SilentlyContinue
    if (-not $parent) { break }
    $ancestorNames += $parent.Name
    $currentId = $parent.ProcessId
}
$blockingAncestor = $ancestorNames | Where-Object { $_ -in @('opencode.exe', 'OpenChamber.exe', 'magpie.exe', 'ProcessLasso.exe') } | Select-Object -First 1

# ---------------------------------------------------------------- plan / dry run

Write-Host "Backup archives in: $BackupDir"
foreach ($app in $apps) {
    $state = if ($app.WasRunning) { "running -> stop, backup, restart ($($app.Exe) $($app.Args))".Trim() } else { 'not running -> backup only' }
    Write-Host "  [$($app.Name)] $($app.Label): $state -> $(Split-Path $app.ArchivePath -Leaf)"
    foreach ($source in $app.Sources) {
        $detail = if ($source.Files) { "files: $($source.Files -join ', ')" } else { "path: $($source.Path)" }
        if ($source.ExcludeDirs) { $detail += " exclude-dirs: $($source.ExcludeDirs -join ', ')" }
        if ($source.ExcludeFiles) { $detail += " exclude-files: $($source.ExcludeFiles -join ', ')" }
        Write-Host "      $($source.Dest) ($detail)"
    }
    if ($app.ServiceName -and $app.ServiceWasRunning) { Write-Host "      service $($app.ServiceName): running -> try stop, restart if stopped by us" }
    if ($app.ManagedNote) { Write-Host "      managed by $($app.ManagedBy), will return with it, not restarted separately" }
}

if ($DryRun) {
    if ($blockingAncestor) { Write-Warning "Dry run: launched from inside $blockingAncestor - a real run would abort (use -Force to override)." }
    Write-Host 'Dry run: nothing was stopped, copied or started.'
    return
}
if ($blockingAncestor -and -not $Force) {
    throw "This script runs inside $blockingAncestor; stopping it would kill this session. Re-run from a standalone terminal or pass -Force."
}

# ---------------------------------------------------------------- stop -> stage -> archive per app, restart in finally

try {
    if (-not (Test-Path -LiteralPath $BackupDir)) {
        New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
    }

    foreach ($app in $apps) {
        # --- stop
        try {
            $app.Stopped = Stop-Gracefully $app $StopTimeoutSeconds
            if (-not $app.Stopped -and $app.WasRunning) {
                Add-Failure $app.Name 'stop' 'still running after force kill; archive may be inconsistent, restart skipped'
            }
            if ($app.ServiceName -and $app.ServiceWasRunning) {
                try {
                    Stop-Service -Name $app.ServiceName -ErrorAction Stop
                    $app.ServiceStoppedByUs = (Get-Service -Name $app.ServiceName).Status -eq 'Stopped'
                    if ($app.ServiceStoppedByUs) { Write-AppHost $app.Name 'stop' "service $($app.ServiceName) stopped." }
                } catch {
                    Write-AppWarn $app.Name 'stop' "could not stop service $($app.ServiceName) (needs elevation): $($_.Exception.Message)"
                }
            }
        } catch {
            Add-Failure $app.Name 'stop' $_.Exception.Message
        }

        # --- stage
        try {
            foreach ($source in $app.Sources) {
                $destination = Join-Path $stagingDir "$($app.Name)\$($source.Dest)"
                if ($source.Files) {
                    Copy-SettingsFile $app $source.Path $destination $source.Files
                } else {
                    Copy-SettingsDir $app $source.Path $destination $source.ExcludeDirs $source.ExcludeFiles
                }
            }
        } catch {
            Add-Failure $app.Name 'stage' $_.Exception.Message
        }

        # --- archive (one per app; a failure here does not skip the other apps)
        try {
            $appStaging = Join-Path $stagingDir $app.Name
            if (-not (Test-Path -LiteralPath $appStaging)) {
                Write-AppWarn $app.Name 'archive' 'no staged settings, skipping archive.'
                continue
            }
            Write-AppHost $app.Name 'archive' "creating $($app.ArchivePath) ..."
            & 7z.exe a -t7z -mx=5 $app.ArchivePath "$appStaging\*" | Select-Object -Last 3
            if ($LASTEXITCODE -ge 2) { throw "7z failed with exit code $LASTEXITCODE" }
            if ($LASTEXITCODE -eq 1) { Write-AppWarn $app.Name 'archive' '7z finished with warnings (exit 1), some files may have been skipped.' }
            if (-not (Test-Path -LiteralPath $app.ArchivePath)) { throw "archive was not created: $($app.ArchivePath)" }
            $sizeMb = [math]::Round((Get-Item -LiteralPath $app.ArchivePath).Length / 1MB, 2)
            Write-AppHost $app.Name 'archive' "done: $($app.ArchivePath) ($sizeMb MB)"
            Remove-Item -LiteralPath $appStaging -Recurse -Force -ErrorAction SilentlyContinue
            Remove-OldBackup $app $app.ArchivePath $KeepBackups
        } catch {
            Add-Failure $app.Name 'archive' $_.Exception.Message
        }
    }
}
finally {
    if (Test-Path -LiteralPath $stagingDir) {
        Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    # Restart in reverse stop order, only apps that were running and actually stopped.
    $restartApps = @($apps)
    [array]::Reverse($restartApps)
    foreach ($app in $restartApps) {
        try {
            if ($app.ServiceStoppedByUs) {
                Start-Service -Name $app.ServiceName -ErrorAction Stop
                Write-AppHost $app.Name 'restart' "service $($app.ServiceName) started."
            }
            if ($app.WasRunning -and $app.Stopped) {
                if (-not (Start-App $app)) {
                    Add-Failure $app.Name 'restart' "exe not found: $($app.Exe)"
                }
            }
        } catch {
            Add-Failure $app.Name 'restart' $_.Exception.Message
        }
    }
}

if ($failures.Count -gt 0) {
    Write-Host ''
    Write-Host "Failures by app ($($failures.Count)):"
    $failures | Sort-Object App, Phase | ForEach-Object {
        Write-Host "  [$($_.App)] [$($_.Phase)] $($_.Message)"
    }
    exit 1
}
