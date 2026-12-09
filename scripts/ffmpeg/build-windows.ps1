<#
.SYNOPSIS
  Build FFmpeg for Windows x64 (MSVC) in flavors lgpl/gpl - DevOps-2, ADR-002.

.DESCRIPTION
  Loads the Visual Studio x64 environment (vcvars64.bat), then runs
  scripts/ffmpeg/build-windows.sh inside MSYS2 with the MSVC tools on PATH.
  Output goes outside the repo (default C:\dev\ffmpeg\<version>\<flavor>\).
  Safe to re-run: up-to-date flavors are skipped unless -Force.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\ffmpeg\build-windows.ps1 -Flavor lgpl
  powershell -ExecutionPolicy Bypass -File scripts\ffmpeg\build-windows.ps1 -Flavor all -Jobs 8
#>
[CmdletBinding()]
param(
  [ValidateSet('lgpl', 'gpl', 'all')] [string] $Flavor = 'all',
  [string] $OutRoot = 'C:\dev\ffmpeg',
  [int] $Jobs = 0,
  [switch] $Force,
  [string] $Msys2Root = 'C:\msys64',
  [string] $VcVars = ''
)
$ErrorActionPreference = 'Stop'

if (-not $VcVars) {
  $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
  if (Test-Path $vswhere) {
    $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($vsPath) { $VcVars = Join-Path $vsPath 'VC\Auxiliary\Build\vcvars64.bat' }
  }
}
if (-not $VcVars -or -not (Test-Path $VcVars)) {
  throw "vcvars64.bat not found. Install Visual Studio with 'Desktop development with C++' or pass -VcVars <path>."
}
$bash = Join-Path $Msys2Root 'usr\bin\bash.exe'
if (-not (Test-Path $bash)) { throw "MSYS2 not found at $Msys2Root (winget install MSYS2.MSYS2)." }
foreach ($tool in 'make', 'nasm', 'pkgconf', 'diff') {
  if (-not (Test-Path (Join-Path $Msys2Root "usr\bin\$tool.exe"))) {
    throw "MSYS2 is missing '$tool'. In an MSYS2 shell run: pacman -S --needed make nasm pkgconf diffutils"
  }
}
if ($Jobs -le 0) { $Jobs = [Environment]::ProcessorCount }

$script = (Join-Path $PSScriptRoot 'build-windows.sh') -replace '\\', '/'
$out = $OutRoot -replace '\\', '/'
$shArgs = "--flavor $Flavor --out `"$out`" --jobs $Jobs"
if ($Force) { $shArgs += ' --force' }

Write-Host "vcvars : $VcVars"
Write-Host "msys2  : $Msys2Root"
Write-Host "args   : $shArgs"

# A temporary .cmd keeps the quoting simple: vcvars must run in the same cmd
# process that starts bash so the MSVC variables are inherited.
$cmdFile = Join-Path ([IO.Path]::GetTempPath()) ("autocut-ffmpeg-{0}.cmd" -f [guid]::NewGuid())
@"
@echo off
call "$VcVars" >nul || exit /b 1
set MSYSTEM=MSYS
set MSYS2_PATH_TYPE=inherit
set CHERE_INVOKING=1
"$bash" -l "$script" $shArgs
"@ | Set-Content -Path $cmdFile -Encoding ascii
try {
  & cmd.exe /d /c $cmdFile
  $code = $LASTEXITCODE
} finally {
  Remove-Item $cmdFile -ErrorAction SilentlyContinue
}
if ($code -ne 0) { throw "FFmpeg build failed (exit $code)" }
Write-Host "FFmpeg build finished. Output: $OutRoot"
