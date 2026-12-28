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
