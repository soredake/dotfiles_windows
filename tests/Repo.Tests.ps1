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
