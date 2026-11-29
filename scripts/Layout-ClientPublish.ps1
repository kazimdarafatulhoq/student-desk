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

$versionLabel = "$ProductVersion.$revision"
$versionFolder = "StudentManagement.Desktop_$($ProductVersion.Replace('.', '_'))_$revision"
$versionPath = Join-Path $appFiles $versionFolder
if (Test-Path $versionPath) {
    Remove-Item $versionPath -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $versionPath | Out-Null
Copy-Item -Path (Join-Path $PayloadDir "*") -Destination $versionPath -Recurse -Force

$setupOut = Join-Path ([System.IO.Path]::GetTempPath()) ("studentdesk-setup-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $setupOut | Out-Null
try {
    & dotnet publish $SetupProject `
        -c Release `
        -r win-x64 `
        --self-contained true `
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

$appManifest = @"
<?xml version="1.0" encoding="utf-8"?>
<asmv1:assembly xsi:schemaLocation="urn:schemas-microsoft-com:asm.v1 assembly.adaptive.xsd" manifestVersion="1.0" xmlns:asmv1="urn:schemas-microsoft-com:asm.v1" xmlns="urn:schemas-microsoft-com:asm.v2" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <assemblyIdentity name="StudentManagement.Desktop.application" version="$versionLabel" publicKeyToken="0000000000000000" language="neutral" processorArchitecture="amd64" xmlns="urn:schemas-microsoft-com:asm.v1" />
  <description asmv2:publisher="Fouzdarhat Safiria Dakhil Madrasah" asmv2:product="Student Desk" xmlns="urn:schemas-microsoft-com:asm.v1" xmlns:asmv2="urn:schemas-microsoft-com:asm.v2" />
  <deployment install="true">
    <subscription>
      <update>
        <beforeApplicationStartup />
      </update>
    </subscription>
  </deployment>
  <dependency>
    <dependentAssembly dependencyType="install" codebase="Application Files/$versionFolder/StudentManagement.Desktop.exe" size="1">
      <assemblyIdentity name="StudentManagement.Desktop" version="$versionLabel" language="neutral" processorArchitecture="amd64" type="win32" />
    </dependentAssembly>
  </dependency>
</asmv1:assembly>
"@
Set-Content -Path (Join-Path $PublishRoot "StudentManagement.Desktop.application") -Value $appManifest -Encoding UTF8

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
  <p>Version: $versionFolder</p>
  <p><a class="setup" href="setup.exe">Install</a></p>
  <p class="muted">Keep setup.exe, StudentManagement.Desktop.application, index.html, and Application Files in the same folder. Client PCs do not need a separate .NET install (app is self-contained).</p>
</body>
</html>
"@
Set-Content -Path (Join-Path $PublishRoot "index.html") -Value $index -Encoding UTF8

Get-ChildItem -Path $PublishRoot -Force | Where-Object {
    $_.Name -notin @("Application Files", "index.html", "setup.exe", "StudentManagement.Desktop.application")
} | Remove-Item -Recurse -Force

Write-Host "Client installer ready: $PublishRoot"
Write-Host "  setup.exe"
Write-Host "  StudentManagement.Desktop.application"
Write-Host "  index.html"
Write-Host "  Application Files\$versionFolder\"
