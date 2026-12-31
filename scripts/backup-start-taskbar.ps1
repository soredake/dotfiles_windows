<#
.SYNOPSIS
    Backs up the current user's Start menu layout and taskbar pinned items into a
    timestamped folder: the files Windows keeps them in, the matching registry keys,
    and a manifest.json describing what was captured.

.DESCRIPTION
    Two sections are backed up:

      start-menu   The StartMenuExperienceHost LocalState folder
                   (%LocalAppData%\Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState),
                   which holds start2.bin (start.bin on 21H2) plus the small helper files
                   26H2 keeps alongside it, and the Start registry keys under
                   HKCU\Software\Microsoft\Windows\CurrentVersion: Start, StartLayout and,
                   when present, the pre-24H2 CloudStore pinned-list entry.

                   The forum tutorial warns that its bin-file-only steps no longer work on
                   24H2+, while a comment in the same thread reports that Sordum's "Backup
                   Start Menu Layout" tool still works on 24H2 and backs up/restores both
                   the bin files and the registry entries. This script therefore always
                   captures both: on 26H2 the Start key's Config value and start2.bin share
                   the same 32-byte header, so neither is skipped.

      taskbar      The pinned shortcuts folder
                   (%AppData%\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar)
                   and the HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband key.

    Registry keys are exported from HKEY_USERS\<SID> rather than HKEY_CURRENT_USER. It is the
    same data, but the resulting .reg files keep working if they are later imported from an
    elevated context under Administrator protection, where HKCU belongs to another account.

    Run this as the signed-in user without elevation. Elevation is not needed, and with
    Administrator protection turned on an elevated process would see a different HKCU.

    Backup layout:
      <BackupDir>\start-taskbar-<yyyyMMdd-HHmmss>\
        manifest.json
        restore.ps1                     self-contained restore for this backup
        start-menu\
          LocalState\...                  copied LocalState folder
          registry\start.reg
          registry\start-layout.reg
          registry\cloudstore-start-pinnedlist.reg   (only if present)
        taskbar\
          TaskBar\...                     copied pinned shortcuts
          registry\taskband.reg

    Every backup folder gets its own restore.ps1 (copied from restore.ps1 next to this
    script, or from -RestoreScript). It reads that folder's manifest.json and puts the
    captured files and registry keys back with the steps from the elevenforum tutorials:
    close Explorer, copy the files home, import the registry exports, start Explorer again.
    The manifest also records the Windows build and user SID the backup was made on.
    Registry keys that do not exist on the current build are skipped.

    Retention: only the newest -KeepBackups backup folders (default 3) are kept; older
    start-taskbar-<timestamp> folders in -BackupDir are deleted after every run that produces
    a backup. A run that captured nothing keeps no folder; a partial backup is kept (still
    pruned to the newest -KeepBackups) and the script exits with code 1.

    References:
      https://www.elevenforum.com/t/backup-and-restore-pinned-items-on-start-menu-in-windows-11.3629/
      https://www.elevenforum.com/t/backup-and-restore-pinned-items-on-taskbar-in-windows-11.3630/

.PARAMETER BackupDir
    Destination folder. Default: "$HOME\Мій диск\backups" (same as backup-settings.ps1).

.PARAMETER KeepBackups
    How many backups to keep. Only this many newest start-taskbar-<timestamp> folders are
    retained in -BackupDir. Default: 3.

.PARAMETER RestoreScript
    Path to the restore.ps1 copied into each backup folder. Default: restore.ps1 next to
    this script. If that file is missing, the copy embedded in this script is used.

.PARAMETER DryRun
    Show what would be backed up without writing anything.

.EXAMPLE
    pwsh -File scripts\backup-start-taskbar.ps1

.EXAMPLE
    pwsh -File scripts\backup-start-taskbar.ps1 -DryRun

.EXAMPLE
    pwsh -File scripts\backup-start-taskbar.ps1 -BackupDir D:\backups -KeepBackups 5
#>
[CmdletBinding()]
param(
    [string]$BackupDir = "$HOME\Мій диск\backups",
    [int]$KeepBackups = 3,
    [string]$RestoreScript = (Join-Path $PSScriptRoot 'restore.ps1'),
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) {
    $PSNativeCommandUseErrorActionPreference = $false
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupName = "start-taskbar-$timestamp"
$backupPath = Join-Path $BackupDir $backupName
$failures = @()

$userSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$localStateDir = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
$taskBarDir = Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'

# Registry keys (relative to HKEY_USERS\<SID>) for each section. Missing keys are skipped.
$startRegistry = @(
    @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\Start'; FileName = 'start.reg' }
    @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\StartLayout'; FileName = 'start-layout.reg' }
    @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.start.pinnedlist'; FileName = 'cloudstore-start-pinnedlist.reg' }
)
$taskbarRegistry = @(
    @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband'; FileName = 'taskband.reg' }
)

$sections = @(
    @{
        Name     = 'start-menu'
        Folder   = $localStateDir
        RelFiles = 'start-menu\LocalState'
        Registry = $startRegistry
    },
    @{
        Name     = 'taskbar'
        Folder   = $taskBarDir
        RelFiles = 'taskbar\TaskBar'
        Registry = $taskbarRegistry
    }
)

$restorePreamble = @'
<#
.SYNOPSIS
    Restores the Start menu layout and taskbar pinned items captured in this backup folder.

.DESCRIPTION
    Generated by scripts/backup-start-taskbar.ps1. Reads manifest.json next to this file and
    puts every captured item back where it came from:

      files      copied back over their original path, for example start2.bin into the
                 StartMenuExperienceHost LocalState folder, or the pinned shortcuts into
                 ...\Quick Launch\User Pinned\TaskBar.
      registry   imported from the captured .reg files. Those exports use
                 HKEY_USERS\<SID> keys, so the import lands in this account's hive whether
                 or not the restore runs elevated (Administrator protection included).

    Explorer holds the taskbar pins in memory and rewrites them, so a restore into this
    account's live taskbar data closes Explorer before writing and starts it again afterwards
    unless -NoRestart is used. The Start menu host is closed only when live LocalState files
    are restored. A restore that targets other paths (tests, another profile) leaves the
    running shell alone.

    Keep this folder, manifest.json and restore.ps1 together; the restore reads the manifest
    to know what to put back. Taskbar shortcuts that are already in the target folder but
    are not part of this backup are left alone.

    References:
      https://www.elevenforum.com/t/backup-and-restore-pinned-items-on-start-menu-in-windows-11.3629/
      https://www.elevenforum.com/t/backup-and-restore-pinned-items-on-taskbar-in-windows-11.3630/

.PARAMETER Force
    Skip the confirmation prompt. Also required to restore a backup taken on another account.

.PARAMETER NoRestart
    Do not close Explorer or start it again; the restored taskbar appears after the next
    sign-in or the next manual Explorer restart.

.EXAMPLE
    pwsh -File restore.ps1

.EXAMPLE
    pwsh -File restore.ps1 -Force -NoRestart
#>
[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$NoRestart
)

$ErrorActionPreference = 'Stop'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) {
    $PSNativeCommandUseErrorActionPreference = $false
}

$backupPath = $PSScriptRoot
$manifestPath = Join-Path $backupPath 'manifest.json'
if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw "manifest.json not found next to restore.ps1 ($backupPath). Run the restore.ps1 that sits inside the backup folder."
}
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json

$files = @($manifest.artifacts | Where-Object { $_.Type -eq 'file' })
$registry = @($manifest.artifacts | Where-Object { $_.Type -eq 'registry' })
if ($files.Count -eq 0 -and $registry.Count -eq 0) {
    throw 'manifest.json lists no artifacts, there is nothing to restore.'
}

$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
if ($manifest.userSid -and $manifest.userSid -ne $currentSid) {
    Write-Warning "This backup was taken on SID $($manifest.userSid), the current account is $currentSid."
    Write-Warning 'Registry items would be written into the other account''s profile.'
    if (-not $Force) { throw 'Refusing to restore another account''s backup. Re-run with -Force if that is intended.' }
}

Write-Host "Backup:  $backupPath"
Write-Host "Taken:   $($manifest.createdAt) on $($manifest.computer) (Windows $($manifest.windows.displayVersion), build $($manifest.windows.build))"
foreach ($file in $files) { Write-Host "  file      $($file.Path)  ->  $($file.Source)" }
foreach ($key in $registry) { Write-Host "  registry  $($key.Path)  ->  $($key.Source)" }

if (-not $Force) {
    $answer = Read-Host 'Overwrite the current Start menu layout and taskbar pins with this backup? [y/N]'
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host 'Cancelled, nothing was changed.'
        return
    }
}

$failures = @()
# Only touch Explorer / StartMenuExperienceHost when the backup targets this account's live
# folders and hive; restores aimed at other paths leave the running shell alone. The known
# folders are used instead of $env:LOCALAPPDATA/$env:APPDATA so a redirected shell or test
# environment does not look like the live profile.
$startStateRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
$taskBarRoot = Join-Path ([Environment]::GetFolderPath('ApplicationData')) 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
$taskbandKey = "HKEY_USERS\$currentSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband"
$liveStartMenu = @($files | Where-Object { $_.Source.StartsWith($startStateRoot, [System.StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
$liveTaskbar = (@($files | Where-Object { $_.Source.StartsWith($taskBarRoot, [System.StringComparison]::OrdinalIgnoreCase) }).Count -gt 0) -or
    (@($registry | Where-Object { $_.Source -eq $taskbandKey -or $_.Source.StartsWith("$taskbandKey\", [System.StringComparison]::OrdinalIgnoreCase) }).Count -gt 0)

# Close the processes holding this data in memory; Explorer is started again at the end.
if ($liveStartMenu -and @(Get-Process -Name 'StartMenuExperienceHost' -ErrorAction SilentlyContinue).Count -gt 0) {
    Write-Host '[close] StartMenuExperienceHost (it comes back when the Start menu is opened)'
    & taskkill.exe /F /IM StartMenuExperienceHost.exe 2>&1 | Out-Null
    Start-Sleep -Milliseconds 500
}
$explorerClosed = $false
if ($liveTaskbar -and -not $NoRestart -and @(Get-Process -Name 'explorer' -ErrorAction SilentlyContinue).Count -gt 0) {
    Write-Host '[close] explorer.exe (started again at the end)'
    & taskkill.exe /F /IM explorer.exe 2>&1 | Out-Null
    $explorerClosed = $true
    Start-Sleep -Milliseconds 1500
}

foreach ($file in $files) {
    try {
        $source = Join-Path $backupPath $file.Path
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
            throw "missing file in backup: $($file.Path)"
        }
        New-Item -ItemType Directory -Path (Split-Path -Path $file.Source -Parent) -Force | Out-Null
        [System.IO.File]::Copy($source, $file.Source, $true)
        Write-Host "[file] restored $($file.Source)"
    } catch {
        $failures += "[file] $($file.Source): $($_.Exception.Message)"
        Write-Warning $failures[-1]
    }
}

foreach ($key in $registry) {
    try {
        $source = Join-Path $backupPath $key.Path
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
            throw "missing registry export in backup: $($key.Path)"
        }
        # reg.exe reports success on stderr; capture both streams and show them only on failure.
        $regOutput = (& reg.exe import $source 2>&1 | Out-String).Trim()
        if ($LASTEXITCODE -ne 0) { throw "reg import failed with exit code $LASTEXITCODE ($regOutput)" }
        Write-Host "[registry] restored $($key.Source)"
    } catch {
        $failures += "[registry] $($key.Source): $($_.Exception.Message)"
        Write-Warning $failures[-1]
    }
}

if ($explorerClosed -and @(Get-Process -Name 'explorer' -ErrorAction SilentlyContinue).Count -eq 0) {
    Write-Host '[start] explorer.exe'
    Start-Process -FilePath 'explorer.exe'
}

if ($failures.Count -gt 0) {
    Write-Host ''
    Write-Host "Restore incomplete ($($failures.Count) failure(s)):"
    $failures | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Write-Host ''
Write-Host "Restore complete: $($files.Count) file(s) and $($registry.Count) registry key(s) put back."
if ($liveStartMenu -and -not $explorerClosed) { Write-Host 'Open the Start menu to reload the layout.' }

'@

# ---------------------------------------------------------------- helpers

function Add-Failure([string]$Section, [string]$Message) {
    $script:failures += "[$Section] $Message"
    Write-Warning "[$Section] FAILED: $Message"
}

function Copy-SourceFolder {
    param([string]$Section, [string]$Source, [string]$DestDir, [string]$RelBase)
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        Add-Failure $Section "source folder not found: $Source"
        return @()
    }
    $files = @(Get-ChildItem -LiteralPath $Source -Recurse -File -Force)
    if ($files.Count -eq 0) {
        Write-Warning "[$Section] [files] source folder is empty: $Source"
        return @()
    }
    $items = foreach ($file in $files) {
        $relative = $file.FullName.Substring($Source.Length).TrimStart('\')
        $target = Join-Path $DestDir $relative
        New-Item -ItemType Directory -Path (Split-Path -Path $target -Parent) -Force | Out-Null
        # Copy-Item fails on hidden/system files such as the TaskBar folder's desktop.ini.
        [System.IO.File]::Copy($file.FullName, $target, $true)
        [pscustomobject]@{
            Section = $Section
            Type    = 'file'
            Source  = $file.FullName
            Path    = "$RelBase/$($relative.Replace('\', '/'))"
            Bytes   = (Get-Item -LiteralPath $target -Force).Length
        }
    }
    Write-Host "[$Section] [files] $Source -> $RelBase ($(@($items).Count) file(s))"
    return @($items)
}

function Export-RegistryKey {
    param([string]$Section, [string]$Sid, [string]$SubKey, [string]$FileName, [string]$DestDir, [string]$RelBase)
    $fullKey = "HKEY_USERS\$Sid\$SubKey"
    if (-not (Test-Path -LiteralPath "Registry::HKEY_USERS\$Sid\$SubKey")) {
        Write-Host "[$Section] [registry] $SubKey not present on this build, skipping."
        return $null
    }
    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
    $target = Join-Path $DestDir $FileName
    $regOutput = (& reg.exe export $fullKey $target /y 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $target)) {
        throw "reg export failed with exit code $LASTEXITCODE for $fullKey ($regOutput)"
    }
    $size = (Get-Item -LiteralPath $target).Length
    Write-Host "[$Section] [registry] $fullKey -> $RelBase ($size bytes)"
    [pscustomobject]@{
        Section = $Section
        Type    = 'registry'
        Source  = $fullKey
        Path    = $RelBase
        Bytes   = $size
    }
}

function Remove-OldBackup {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Internal helper; retention pruning is part of the backup run.')]
    param([string]$Dir, [string]$CurrentName, [int]$Keep)
    if (-not (Test-Path -LiteralPath $Dir)) { return }
    $backups = @(Get-ChildItem -LiteralPath $Dir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^start-taskbar-\d{8}-\d{6}$' } |
        Sort-Object Name -Descending)
    $keepNames = [System.Collections.Generic.HashSet[string]]::new()
    [void]$keepNames.Add($CurrentName)
    foreach ($backup in $backups) {
        if ($keepNames.Count -ge [math]::Max($Keep, 1)) { break }
        [void]$keepNames.Add($backup.Name)
    }
    foreach ($backup in $backups) {
        if ($keepNames.Contains($backup.Name)) { continue }
        try {
            Remove-Item -LiteralPath $backup.FullName -Recurse -Force -ErrorAction Stop
            Write-Host "[prune] removed old backup $($backup.Name)"
        } catch {
            Write-Warning "[prune] could not remove $($backup.Name): $($_.Exception.Message)"
        }
    }
}

# ---------------------------------------------------------------- restore script

# restore.ps1 next to this script is the source; the copy embedded below is the fallback so
# the backup script also works when it is deployed on its own.
if (Test-Path -LiteralPath $RestoreScript -PathType Leaf) {
    $restoreContent = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $RestoreScript).Path)
} else {
    Write-Warning "Restore script not found at $RestoreScript, using the copy embedded in this script."
    $restoreContent = $restorePreamble
}

# ---------------------------------------------------------------- dry run

if ($DryRun) {
    Write-Host "Dry run - would back up into: $backupPath"
    foreach ($section in $sections) {
        Write-Host "[$($section.Name)]"
        if (Test-Path -LiteralPath $section.Folder -PathType Container) {
            $count = @(Get-ChildItem -LiteralPath $section.Folder -Recurse -File -Force).Count
            Write-Host "  files    $($section.Folder) ($count file(s)) -> $($section.RelFiles)"
        } else {
            Write-Warning "[$($section.Name)] source folder not found: $($section.Folder)"
        }
        foreach ($entry in $section.Registry) {
            $state = if (Test-Path -LiteralPath "Registry::HKEY_USERS\$userSid\$($entry.SubKey)") { 'present' } else { 'not present, would skip' }
            Write-Host "  registry HKEY_USERS\$userSid\$($entry.SubKey) -> $($section.Name)\registry\$($entry.FileName) ($state)"
        }
    }
    Write-Host 'Dry run: nothing was copied or exported.'
    return
}

# ---------------------------------------------------------------- backup

if (Test-Path -LiteralPath $backupPath) {
    throw "Backup folder already exists: $backupPath"
}
New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
[System.IO.File]::WriteAllText((Join-Path $backupPath 'restore.ps1'), $restoreContent, [System.Text.UTF8Encoding]::new($true))
Write-Host "Backup destination: $backupPath"

$artifacts = @()
foreach ($section in $sections) {
    try {
        $sectionArtifacts = @()
        $relFiles = $section.RelFiles.Replace('\', '/')
        $sectionArtifacts += Copy-SourceFolder -Section $section.Name -Source $section.Folder -DestDir (Join-Path $backupPath $section.RelFiles) -RelBase $relFiles
        foreach ($entry in $section.Registry) {
            $artifact = Export-RegistryKey -Section $section.Name -Sid $userSid -SubKey $entry.SubKey -FileName $entry.FileName -DestDir (Join-Path $backupPath "$($section.Name)\registry") -RelBase "$($section.Name)/registry/$($entry.FileName)"
            if ($null -ne $artifact) { $sectionArtifacts += $artifact }
        }
        if ($sectionArtifacts.Count -eq 0) {
            Add-Failure $section.Name 'nothing was backed up (no source files and no registry keys found)'
        } else {
            $artifacts += $sectionArtifacts
        }
    } catch {
        Add-Failure $section.Name $_.Exception.Message
    }
}

if ($artifacts.Count -eq 0) {
    # Nothing was captured, so this is not a backup version: drop the folder and leave
    # existing backups untouched.
    Remove-Item -LiteralPath $backupPath -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host "Backup failed ($($failures.Count) failure(s)): nothing was captured, no backup kept."
    $failures | ForEach-Object { Write-Host "  $_" }
    exit 1
}

$version = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$manifest = [ordered]@{
    createdAt = (Get-Date).ToString('o')
    computer  = $env:COMPUTERNAME
    user      = "$env:USERDOMAIN\$env:USERNAME"
    userSid   = $userSid
    windows   = [ordered]@{
        productName    = $version.ProductName
        displayVersion = $version.DisplayVersion
        build          = "$($version.CurrentBuild).$($version.UBR)"
    }
    artifacts = @($artifacts)
    failures  = @($failures)
}
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $backupPath 'manifest.json') -Encoding utf8

# Retention applies to every run that produced a backup, partial ones included.
Remove-OldBackup -Dir $BackupDir -CurrentName $backupName -Keep $KeepBackups

if ($failures.Count -gt 0) {
    Write-Host ''
    Write-Host "Backup incomplete ($($failures.Count) failure(s)): $backupPath"
    $failures | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Write-Host ''
Write-Host "Backup complete: $backupPath"
Write-Host "  $($artifacts.Count) item(s) captured, details in manifest.json"
