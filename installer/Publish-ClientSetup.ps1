# Builds a Windows Setup.exe for client PCs (self-contained, no extra .NET install).
# Output: artifacts\installer\StudentDeskSetup.exe
#
# Requires:
#   - .NET 5 SDK
#   - Inno Setup 6 (https://jrsoftware.org/isinfo.php) for the installer .exe

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $root

$publishDir = Join-Path $root 'artifacts\client'
$installerDir = Join-Path $root 'artifacts\installer'
$iss = Join-Path $root 'installer\StudentDeskSetup.iss'

Write-Host 'Publishing StudentManagement.Desktop (win-x64, self-contained)...'
if (Test-Path $publishDir) { Remove-Item $publishDir -Recurse -Force }
New-Item -ItemType Directory -Path $publishDir -Force | Out-Null
New-Item -ItemType Directory -Path $installerDir -Force | Out-Null

dotnet publish 'src\StudentManagement.Desktop\StudentManagement.Desktop.csproj' `
    -c Release `
    -r win-x64 `
    --self-contained true `
    -p:PublishSingleFile=false `
    -p:DebugType=None `
    -o $publishDir

$exe = Join-Path $publishDir 'StudentManagement.Desktop.exe'
if (-not (Test-Path $exe)) {
    throw "Publish failed: $exe not found."
}

$iscc = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles}\Inno Setup 6\ISCC.exe",
    "${env:LocalAppData}\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $iscc) {
    $cmd = Get-Command iscc -ErrorAction SilentlyContinue
    if ($cmd) { $iscc = $cmd.Source }
}

if (-not $iscc) {
    Write-Host ''
    Write-Host 'App folder is ready:'
    Write-Host "  $publishDir"
    Write-Host '  Run StudentManagement.Desktop.exe from that folder to test.'
    Write-Host ''
    Write-Host 'To build Setup.exe, install Inno Setup 6 from https://jrsoftware.org/isinfo.php'
    Write-Host 'then run this script again. The installer will be:'
    Write-Host '  artifacts\installer\StudentDeskSetup.exe'
    exit 0
}

Write-Host "Building installer with $iscc ..."
& $iscc $iss
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed with exit $LASTEXITCODE" }

$setup = Join-Path $installerDir 'StudentDeskSetup.exe'
Write-Host ''
Write-Host "Client installer: $setup"
Write-Host 'Copy this one file to the client PC and run it.'
