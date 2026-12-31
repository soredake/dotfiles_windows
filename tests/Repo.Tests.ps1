BeforeAll {
  $script:RepoRoot = Split-Path $PSScriptRoot -Parent
  $script:AnalyzerSettings = Import-PowerShellDataFile (Join-Path $script:RepoRoot '.vscode\analyzersettings.psd1')
  $script:PowerShellFiles = Get-ChildItem -Path $script:RepoRoot -Recurse -Include *.ps1, *.psm1 -File |
    Where-Object { $_.FullName -notmatch '\\\.git\\' }
  $script:JsonFiles = Get-ChildItem -Path $script:RepoRoot -Recurse -Include *.json -File |
    Where-Object { $_.FullName -notmatch '\\\.git\\' }
}

Describe 'PowerShell syntax' {
  It 'parses every script without errors' {
    $failures = foreach ($file in $script:PowerShellFiles) {
      $tokens = $null
      $errors = $null
      [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors) | Out-Null
      if ($errors) {
        "$($file.Name): $($errors[0].Message)"
      }
    }
    $failures | Should -BeNullOrEmpty
  }
}

Describe 'JSON files' {
  It 'parses every JSON file' {
    $failures = foreach ($file in $script:JsonFiles) {
      try {
        Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json | Out-Null
      }
      catch {
        "$($file.Name): $($_.Exception.Message)"
      }
    }
    $failures | Should -BeNullOrEmpty
  }
}

Describe 'PSScriptAnalyzer' {
  It 'reports no findings' {
    $findings = foreach ($file in $script:PowerShellFiles) {
      Invoke-ScriptAnalyzer -Path $file.FullName -Settings $script:AnalyzerSettings
    }
    $findings | Should -BeNullOrEmpty
  }
}

Describe 'scripts/list-skills.ps1' {
  It 'outputs each skill as $name and /name without duplicates' {
    $output = & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\list-skills.ps1')
    $LASTEXITCODE | Should -Be 0

    $names = $output | Where-Object { $_ -like '$*' } | ForEach-Object { $_.Substring(1) }
    $slashes = $output | Where-Object { $_ -like '/*' } | ForEach-Object { $_.Substring(1) }

    $names.Count | Should -BeGreaterThan 0
    ($names | Select-Object -Unique).Count | Should -Be $names.Count
    $slashes | Should -Be $names
  }
}

Describe 'scripts/sync-agents.ps1' {
  BeforeEach {
    $script:TempHome = Join-Path ([System.IO.Path]::GetTempPath()) ("dotfiles-test-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $script:TempHome -Force | Out-Null
    $script:OriginalUserProfile = $env:USERPROFILE
    $env:USERPROFILE = $script:TempHome
  }

  AfterEach {
    $env:USERPROFILE = $script:OriginalUserProfile
    Remove-Item -Path $script:TempHome -Recurse -Force -ErrorAction SilentlyContinue
  }

  It 'copies dotfiles/AGENTS.md to the config directory with -ToConfig' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\sync-agents.ps1') -ToConfig | Out-Null
    $LASTEXITCODE | Should -Be 0

    $configAgents = Join-Path $script:TempHome '.config\opencode\AGENTS.md'
    $configAgents | Should -Exist
    (Get-Content -LiteralPath $configAgents -Raw) | Should -Be (Get-Content -LiteralPath (Join-Path $script:RepoRoot 'dotfiles\AGENTS.md') -Raw)
  }

  It 'copies the config AGENTS.md back to dotfiles with -ToDotfiles' {
    $configAgents = Join-Path $script:TempHome '.config\opencode\AGENTS.md'
    New-Item -ItemType Directory -Path (Split-Path $configAgents -Parent) -Force | Out-Null
    Set-Content -LiteralPath $configAgents -Value 'test content' -NoNewline

    $dotfilesAgents = Join-Path $script:RepoRoot 'dotfiles\AGENTS.md'
    $original = Get-Content -LiteralPath $dotfilesAgents -Raw
    try {
      & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\sync-agents.ps1') -ToDotfiles | Out-Null
      $LASTEXITCODE | Should -Be 0
      (Get-Content -LiteralPath $dotfilesAgents -Raw).Trim() | Should -Be 'test content'
    }
    finally {
      Set-Content -LiteralPath $dotfilesAgents -Value $original -NoNewline
    }
  }

  It 'exits 0 when already in sync' {
    $configAgents = Join-Path $script:TempHome '.config\opencode\AGENTS.md'
    New-Item -ItemType Directory -Path (Split-Path $configAgents -Parent) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $script:RepoRoot 'dotfiles\AGENTS.md') -Destination $configAgents

    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\sync-agents.ps1') | Out-Null
    $LASTEXITCODE | Should -Be 0
  }
}

Describe 'scripts/backup-settings.ps1 Scoop sources' {
  BeforeAll {
    function Write-AppWarn { }
    function Write-AppHost { }

    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile(
      (Join-Path $script:RepoRoot 'scripts\backup-settings.ps1'), [ref]$tokens, [ref]$errors
    )
    foreach ($name in 'Resolve-ScoopApp', 'Add-ScoopSource') {
      $fn = $ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
      }, $true) | Select-Object -First 1
      Invoke-Expression $fn.Extent.Text
    }
  }

  BeforeEach {
    $script:ScoopRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("scoop-test-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path (Join-Path $script:ScoopRoot 'apps\demo-app\current') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $script:ScoopRoot 'persist\demo-app\data') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $script:ScoopRoot 'apps\demo-app\current\demo.exe') -Value ''
    $script:OriginalScoop = $env:SCOOP
    $env:SCOOP = $script:ScoopRoot
  }

  AfterEach {
    $env:SCOOP = $script:OriginalScoop
    Remove-Item -Path $script:ScoopRoot -Recurse -Force -ErrorAction SilentlyContinue
  }

  It 'resolves persist and current directories from a Scoop app pattern' {
    $resolved = Resolve-ScoopApp -Pattern 'demo-*'
    $resolved.Name | Should -Be 'demo-app'
    $resolved.PersistDir | Should -Be (Join-Path $script:ScoopRoot 'persist\demo-app')
    $resolved.CurrentDir | Should -Be (Join-Path $script:ScoopRoot 'apps\demo-app\current')
  }

  It 'adds the persist subpath as a source and the current exe as a fallback' {
    $app = @{
      Name        = 'demo'
      Processes   = @('demo')
      MainProcess = 'demo.exe'
      Scoop       = @{ App = 'demo-app'; Subpath = 'data'; ExcludeDirs = @('cache') }
      Sources     = @(@{ Path = 'C:\config'; Dest = 'config' })
    }
    Add-ScoopSource $app

    $app.Sources.Count | Should -Be 2
    $app.Sources[0].Path | Should -Be (Join-Path $script:ScoopRoot 'persist\demo-app\data')
    $app.Sources[0].Dest | Should -Be 'persist'
    $app.Sources[0].ExcludeDirs | Should -Be @('cache')
    $app.Sources[1].Dest | Should -Be 'config'
    $app.FallbackExes | Should -Be @((Join-Path $script:ScoopRoot 'apps\demo-app\current\demo.exe'))
  }

  It 'leaves sources untouched when the Scoop app is missing' {
    $app = @{
      Name        = 'demo'
      Processes   = @('demo')
      MainProcess = 'demo.exe'
      Scoop       = @{ App = 'missing-app' }
      Sources     = @(@{ Path = 'C:\config'; Dest = 'config' })
    }
    Add-ScoopSource $app

    $app.Sources.Count | Should -Be 1
    $app.FallbackExes | Should -BeNullOrEmpty
  }
}

Describe 'scripts/backup-start-taskbar.ps1' {
  BeforeEach {
    $script:TempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("pins-test-" + [guid]::NewGuid())
    $script:TempLocalAppData = Join-Path $script:TempRoot 'LocalAppData'
    $script:TempAppData = Join-Path $script:TempRoot 'AppData'
    $script:TempBackupDir = Join-Path $script:TempRoot 'backups'

    $localState = Join-Path $script:TempLocalAppData 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
    New-Item -ItemType Directory -Path $localState -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $localState 'start2.bin') -Value 'fake-start-layout'

    $script:TempTaskBar = Join-Path $script:TempAppData 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
    New-Item -ItemType Directory -Path $script:TempTaskBar -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $script:TempTaskBar 'Firefox.lnk') -Value 'fake-shortcut'

    $script:OriginalLocalAppData = $env:LOCALAPPDATA
    $script:OriginalAppData = $env:APPDATA
    $env:LOCALAPPDATA = $script:TempLocalAppData
    $env:APPDATA = $script:TempAppData
  }

  AfterEach {
    $env:LOCALAPPDATA = $script:OriginalLocalAppData
    $env:APPDATA = $script:OriginalAppData
    Remove-Item -Path $script:TempRoot -Recurse -Force -ErrorAction SilentlyContinue
  }

  It 'backs up Start menu files, taskbar pinned shortcuts and a manifest' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir | Out-Null
    $LASTEXITCODE | Should -Be 0

    $backups = @(Get-ChildItem -LiteralPath $script:TempBackupDir -Directory)
    $backups.Count | Should -Be 1
    $backups[0].Name | Should -Match '^start-taskbar-\d{8}-\d{6}$'
    Join-Path $backups[0].FullName 'start-menu\LocalState\start2.bin' | Should -Exist
    Join-Path $backups[0].FullName 'taskbar\TaskBar\Firefox.lnk' | Should -Exist

    $manifest = Get-Content -LiteralPath (Join-Path $backups[0].FullName 'manifest.json') -Raw | ConvertFrom-Json
    $manifest.failures | Should -BeNullOrEmpty
    $manifest.artifacts.Path | Should -Contain 'start-menu/LocalState/start2.bin'
    $manifest.artifacts.Path | Should -Contain 'taskbar/TaskBar/Firefox.lnk'
  }

  It 'keeps the partial backup after a failure and still prunes to the newest three' {
    Remove-Item -LiteralPath $script:TempTaskBar -Recurse -Force
    foreach ($old in '20200101', '20200102', '20200103') {
      New-Item -ItemType Directory -Path (Join-Path $script:TempBackupDir "start-taskbar-$old-000000") -Force | Out-Null
    }

    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir | Out-Null
    $LASTEXITCODE | Should -Be 1

    $backups = @(Get-ChildItem -LiteralPath $script:TempBackupDir -Directory | Sort-Object Name -Descending)
    $backups.Count | Should -Be 3
    $backups.Name | Should -Contain 'start-taskbar-20200103-000000'
    $backups.Name | Should -Contain 'start-taskbar-20200102-000000'
    $backups.Name | Should -Not -Contain 'start-taskbar-20200101-000000'

    $manifest = Get-Content -LiteralPath (Join-Path $backups[0].FullName 'manifest.json') -Raw | ConvertFrom-Json
    $manifest.failures | Should -Not -BeNullOrEmpty
    ($manifest.failures -join "\n") | Should -BeLike '*[taskbar]*source folder not found*'
  }

  It 'keeps only the three newest backups by default and leaves unrelated folders alone' {
    foreach ($old in '20200101', '20200102', '20200103', '20200104') {
      New-Item -ItemType Directory -Path (Join-Path $script:TempBackupDir "start-taskbar-$old-000000") -Force | Out-Null
    }
    New-Item -ItemType Directory -Path (Join-Path $script:TempBackupDir 'unrelated') -Force | Out-Null

    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir | Out-Null
    $LASTEXITCODE | Should -Be 0

    $names = @(Get-ChildItem -LiteralPath $script:TempBackupDir -Directory | ForEach-Object Name)
    $names | Should -Contain 'unrelated'
    $names | Should -Contain 'start-taskbar-20200104-000000'
    $names | Should -Contain 'start-taskbar-20200103-000000'
    $names | Should -Not -Contain 'start-taskbar-20200102-000000'
    $names | Should -Not -Contain 'start-taskbar-20200101-000000'
    @($names | Where-Object { $_ -match '^start-taskbar-\d{8}-\d{6}$' }).Count | Should -Be 3
  }

  It 'writes nothing with -DryRun' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir -DryRun | Out-Null
    $LASTEXITCODE | Should -Be 0
    $script:TempBackupDir | Should -Not -Exist
  }

  It 'places restore.ps1 in the backup folder, identical to scripts\restore.ps1' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir | Out-Null
    $LASTEXITCODE | Should -Be 0

    $backup = Get-ChildItem -LiteralPath $script:TempBackupDir -Directory | Select-Object -First 1
    $restoreFile = Join-Path $backup.FullName 'restore.ps1'
    $restoreFile | Should -Exist
    (Get-FileHash -LiteralPath $restoreFile).Hash | Should -Be (Get-FileHash -LiteralPath (Join-Path $script:RepoRoot 'scripts\restore.ps1')).Hash
  }

  It 'uses the embedded restore.ps1 when -RestoreScript does not exist' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir -RestoreScript (Join-Path $script:TempRoot 'missing-restore.ps1') | Out-Null
    $LASTEXITCODE | Should -Be 0

    $backup = Get-ChildItem -LiteralPath $script:TempBackupDir -Directory | Select-Object -First 1
    $restoreFile = Join-Path $backup.FullName 'restore.ps1'
    $restoreFile | Should -Exist
    (Get-FileHash -LiteralPath $restoreFile).Hash | Should -Be (Get-FileHash -LiteralPath (Join-Path $script:RepoRoot 'scripts\restore.ps1')).Hash
  }

  It 'restores changed and deleted files with -Force -NoRestart and leaves extra pins alone' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir | Out-Null
    $LASTEXITCODE | Should -Be 0
    $backup = Get-ChildItem -LiteralPath $script:TempBackupDir -Directory | Select-Object -First 1

    # Restore the file artifacts only so the test never imports into the live registry.
    $manifestPath = Join-Path $backup.FullName 'manifest.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    $manifest.artifacts = @($manifest.artifacts | Where-Object { $_.Type -eq 'file' })
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8

    $localState = Join-Path $script:TempLocalAppData 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
    Set-Content -LiteralPath (Join-Path $localState 'start2.bin') -Value 'changed-layout'
    Remove-Item -LiteralPath (Join-Path $script:TempTaskBar 'Firefox.lnk')
    Set-Content -LiteralPath (Join-Path $script:TempTaskBar 'NewApp.lnk') -Value 'new-pin'

    & pwsh -NoProfile -File (Join-Path $backup.FullName 'restore.ps1') -Force -NoRestart 2>&1 | Out-Null
    $LASTEXITCODE | Should -Be 0

    (Get-Content -LiteralPath (Join-Path $localState 'start2.bin') -Raw).Trim() | Should -Be 'fake-start-layout'
    (Get-Content -LiteralPath (Join-Path $script:TempTaskBar 'Firefox.lnk') -Raw).Trim() | Should -Be 'fake-shortcut'
    Join-Path $script:TempTaskBar 'NewApp.lnk' | Should -Exist
  }

  It 'refuses a backup taken on another account unless -Force is given' {
    & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'scripts\backup-start-taskbar.ps1') -BackupDir $script:TempBackupDir | Out-Null
    $LASTEXITCODE | Should -Be 0
    $backup = Get-ChildItem -LiteralPath $script:TempBackupDir -Directory | Select-Object -First 1

    $manifestPath = Join-Path $backup.FullName 'manifest.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    $manifest.userSid = 'S-1-5-21-0-0-0-9999'
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8

    & pwsh -NoProfile -File (Join-Path $backup.FullName 'restore.ps1') -NoRestart 2>&1 | Out-Null
    $LASTEXITCODE | Should -Be 1
  }
}
