$mcpDir = "C:\Users\ruruo\MCP"

if (-Not (Test-Path -Path $mcpDir)) {
  New-Item -ItemType Directory -Path $mcpDir | Out-Null
}

$downloads = @(
  @{
    Name      = "apktool-mcp-server"
    Url       = "https://github.com/zinja-coder/apktool-mcp-server/releases/download/V3.0.2/apktool-mcp-server-v3.0.2.zip"
    ZipFile   = Join-Path $env:TEMP "apktool-mcp-server-v3.0.2.zip"
    TargetDir = Join-Path $mcpDir "apktool-mcp-server"
  },
  @{
    Name      = "jadx-mcp-server"
    Url       = "https://github.com/zinja-coder/jadx-ai-mcp/releases/download/v6.5.0/jadx-mcp-server-6.5.0.zip"
    ZipFile   = Join-Path $env:TEMP "jadx-mcp-server-6.5.0.zip"
    TargetDir = Join-Path $mcpDir "jadx-mcp-server"
  }
)

foreach ($item in $downloads) {
  Write-Host "`nProcessing: $($item.Name)" -ForegroundColor Cyan
   
  try {
    # 1. Check for 404 (HEAD request)
    $response = Invoke-WebRequest -Uri $item.Url -Method Head -UseBasicParsing -ErrorAction Stop
    if ($response.StatusCode -ne 200) { throw "Response status: $($response.StatusCode)" }
       
    # 2. Download
    Write-Host "  -> Downloading..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $item.Url -OutFile $item.ZipFile -UseBasicParsing
       
    # 3. Temporary extraction (to avoid double-nested folders)
    $tempExtractDir = Join-Path $env:TEMP "temp_extract_$($item.Name)"
    if (Test-Path $tempExtractDir) { Remove-Item -Path $tempExtractDir -Recurse -Force }
    New-Item -ItemType Directory -Path $tempExtractDir | Out-Null
       
    Expand-Archive -Path $item.ZipFile -DestinationPath $tempExtractDir -Force
       
    # 4. Smart move: if the temp folder contains only one folder with the same name, "lift" its contents up
    $nestedDir = Join-Path $tempExtractDir $item.Name
    if (Test-Path $nestedDir) {
      Write-Host "  -> Nested structure detected, flattening..." -ForegroundColor Yellow
      if (-Not (Test-Path $item.TargetDir)) { New-Item -ItemType Directory -Path $item.TargetDir | Out-Null }
      Get-ChildItem -Path $nestedDir -Force | Move-Item -Destination $item.TargetDir -Force
    }
    else {
      # If there is no nested folder, just move all contents
      if (-Not (Test-Path $item.TargetDir)) { New-Item -ItemType Directory -Path $item.TargetDir | Out-Null }
      Get-ChildItem -Path $tempExtractDir -Force | Move-Item -Destination $item.TargetDir -Force
    }
       
    # 5. Cleanup
    Remove-Item -Path $tempExtractDir -Recurse -Force
    Remove-Item -Path $item.ZipFile -Force
       
    Write-Host "  -> Done! Files are located in: $($item.TargetDir)" -ForegroundColor Green
  }
  catch {
    Write-Warning "  -> Error: $($_.Exception.Message)"
  }
}
