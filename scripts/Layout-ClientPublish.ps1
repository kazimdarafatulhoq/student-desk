param(
    [Parameter(Mandatory = $true)][string]$PayloadDir,
    [Parameter(Mandatory = $true)][string]$PublishRoot,
    [Parameter(Mandatory = $true)][string]$SetupProject,
    [string]$ProductVersion = "1.0.0"
)

$ErrorActionPreference = "Stop"

$PayloadDir = [System.IO.Path]::GetFullPath($PayloadDir)
$PublishRoot = [System.IO.Path]::GetFullPath($PublishRoot)
$SetupProject = [System.IO.Path]::GetFullPath($SetupProject)

if (-not (Test-Path $PayloadDir)) {
    throw "Publish payload not found: $PayloadDir"
}

$appFiles = Join-Path $PublishRoot "Application Files"
New-Item -ItemType Directory -Force -Path $appFiles | Out-Null

$revision = 1
$existing = Get-ChildItem -Path $appFiles -Directory -ErrorAction SilentlyContinue
if ($existing) {
    $nums = foreach ($dir in $existing) {
        if ($dir.Name -match "_(\d+)$") { [int]$Matches[1] }
    }
    if ($nums) {
        $revision = ([int]($nums | Measure-Object -Maximum).Maximum) + 1
    }
}

$versionFolder = "StudentManagement.Desktop_$($ProductVersion.Replace('.', '_'))_$revision"
$resources = Join-Path $appFiles (Join-Path $versionFolder "Resources")
if (Test-Path $resources) {
    Remove-Item $resources -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $resources | Out-Null
Copy-Item -Path (Join-Path $PayloadDir "*") -Destination $resources -Recurse -Force

$setupOut = Join-Path ([System.IO.Path]::GetTempPath()) ("studentdesk-setup-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $setupOut | Out-Null
try {
    & dotnet publish $SetupProject `
        -c Release `
        -r win-x64 `
        --self-contained false `
        -p:PublishSingleFile=true `
        -p:IncludeAllContentForSelfExtract=true `
        -p:DebugType=none `
        -p:DebugSymbols=false `
        -o $setupOut
    if ($LASTEXITCODE -ne 0) {
        throw "Setup publish failed."
    }

    $setupExe = Join-Path $setupOut "setup.exe"
    if (-not (Test-Path $setupExe)) {
        throw "setup.exe was not produced."
    }
    Copy-Item $setupExe (Join-Path $PublishRoot "setup.exe") -Force
}
finally {
    Remove-Item $setupOut -Recurse -Force -ErrorAction SilentlyContinue
}

$index = @"
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <title>Student Desk Setup</title>
  <style>
    body { font-family: Segoe UI, sans-serif; background: #111827; color: #e5e7eb; margin: 48px; }
    a.setup { display: inline-block; background: #2563eb; color: #fff; padding: 12px 22px; text-decoration: none; border-radius: 6px; font-weight: 600; }
    .muted { color: #9ca3af; margin-top: 16px; }
  </style>
</head>
<body>
  <h1>Student Desk</h1>
  <p>Fouzdarhat Safiria Dakhil Madrasah</p>
  <p>Version folder: $versionFolder</p>
  <p><a class="setup" href="setup.exe">Install</a></p>
  <p class="muted">Client PC needs .NET 5 Desktop Runtime (x64). Keep setup.exe, index.htm, and Application Files in the same folder.</p>
</body>
</html>
"@
Set-Content -Path (Join-Path $PublishRoot "index.htm") -Value $index -Encoding UTF8

Get-ChildItem -Path $PublishRoot -Force | Where-Object {
    $_.Name -notin @("Application Files", "index.htm", "setup.exe")
} | Remove-Item -Recurse -Force

Write-Host "Client installer ready: $PublishRoot"
Write-Host "  setup.exe"
Write-Host "  index.htm"
Write-Host "  Application Files\$versionFolder\Resources\"
