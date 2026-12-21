<#
.SYNOPSIS
    Gracefully stops Firefox and its process tree, waiting up to 30 seconds before force killing if necessary.
.DESCRIPTION
    This script attempts a graceful shutdown of firefox.exe and its child processes.
    It waits for up to 30 seconds. If any firefox processes remain, it forcefully terminates the process tree.
#>

$processName = "firefox"

# Check if Firefox is running
$firefoxProcesses = Get-Process -Name $processName -ErrorAction SilentlyContinue

if (-not $firefoxProcesses) {
    Write-Host "Firefox is not currently running." -ForegroundColor Green
    exit 0
}

Write-Host "Attempting graceful shutdown of Firefox and its process tree..." -ForegroundColor Cyan

# Attempt graceful stop using taskkill without /F (sends WM_CLOSE / graceful exit signal)
# /T includes child processes (process tree)
taskkill /IM "${processName}.exe" /T 2>&1 | Out-Null

# Wait for up to 30 seconds
$timeoutSeconds = 30
$sw = [Diagnostics.Stopwatch]::StartNew()

while ($sw.Elapsed.TotalSeconds -lt $timeoutSeconds) {
    $remaining = Get-Process -Name $processName -ErrorAction SilentlyContinue
    if (-not $remaining) {
        $sw.Stop()
        Write-Host "Firefox stopped gracefully." -ForegroundColor Green
        exit 0
    }
    Start-Sleep -Seconds 1
}

$sw.Stop()

# If still running, force kill process tree
$remaining = Get-Process -Name $processName -ErrorAction SilentlyContinue
if ($remaining) {
    Write-Host "Firefox did not stop gracefully within $timeoutSeconds seconds. Force killing process tree..." -ForegroundColor Yellow
    taskkill /F /IM "${processName}.exe" /T 2>&1 | Out-Null
    
    # Brief pause to verify
    Start-Sleep -Seconds 2
    $finalCheck = Get-Process -Name $processName -ErrorAction SilentlyContinue
    if ($finalCheck) {
        Write-Warning "Some Firefox processes could not be terminated."
        exit 1
    } else {
        Write-Host "Firefox process tree was forcefully terminated." -ForegroundColor Green
        exit 0
    }
} else {
    Write-Host "Firefox stopped gracefully." -ForegroundColor Green
    exit 0
}
