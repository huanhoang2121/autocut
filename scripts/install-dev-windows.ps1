<#
.SYNOPSIS
  Cai moi truong dev Autocut tren Windows (build Windows + Android).

.DESCRIPTION
  - Uu tien winget. Moi buoc deu HOI XAC NHAN truoc khi cai (tra loi y/N).
  - Idempotent: buoc nao da co thi bo qua.
  - Khong ghi khoa/mat khau nao. Khong sua code du an.
  - Chu du an tu chay sau khi duyet. Nen mo PowerShell "Run as Administrator"
    (VS Installer va mot so goi winget can quyen admin).

.PARAMETER DryRun
  Chi in ra lenh se chay, khong cai gi.

.PARAMETER FlutterDir
  Thu muc dat Flutter SDK (mac dinh C:\dev\flutter). Tranh duong dan co dau cach / ky tu dac biet.

.PARAMETER FlutterChannelOrTag
  Nhanh/tag Flutter de clone (mac dinh 'stable'; nen ghim tag cu the khi team da chot, vd '3.38.5').

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\install-dev-windows.ps1 -DryRun
  powershell -ExecutionPolicy Bypass -File scripts\install-dev-windows.ps1
#>
[CmdletBinding()]
param(
  [switch]$DryRun,
  [string]$FlutterDir = 'C:\dev\flutter',
  [string]$FlutterChannelOrTag = 'stable'
)

$ErrorActionPreference = 'Stop'

function Confirm-Step([string]$Message) {
  if ($DryRun) { Write-Host "[DRY-RUN] $Message" -ForegroundColor Cyan; return $false }
  $a = Read-Host "$Message  Tiep tuc? [y/N]"
  return ($a -match '^(y|yes|c|co)$')
}

function Invoke-Cmd([string]$Display, [scriptblock]$Action) {
  Write-Host "  > $Display" -ForegroundColor DarkGray
  if (-not $DryRun) { & $Action }
}

function Test-Winget([string]$Id) {
  $out = cmd /c "winget list --id $Id --exact --accept-source-agreements 2>&1"
  return ($LASTEXITCODE -eq 0 -and ($out -match [regex]::Escape($Id)))
}

function Install-WingetPackage([string]$Id, [string]$Label, [string]$ExtraArgs = '') {
  Write-Host "`n== $Label ($Id)" -ForegroundColor Yellow
  if (Test-Winget $Id) { Write-Host "  Da cai - bo qua." -ForegroundColor Green; return }
  if (Confirm-Step "Cai $Label bang winget") {
    Invoke-Cmd "winget install --id $Id --exact --source winget $ExtraArgs" {
      cmd /c "winget install --id $Id --exact --source winget --accept-package-agreements --accept-source-agreements $ExtraArgs"
      if ($LASTEXITCODE -ne 0) { Write-Warning "winget tra ve ma $LASTEXITCODE cho $Id" }
    }
  } else { Write-Host "  Bo qua." }
}

function Add-UserPath([string]$Dir) {
  $p = [Environment]::GetEnvironmentVariable('Path', 'User')
  if (($p -split ';') -contains $Dir) { Write-Host "  PATH da co $Dir" -ForegroundColor Green; return }
  if (Confirm-Step "Them '$Dir' vao PATH (User)") {
    Invoke-Cmd "SetEnvironmentVariable Path += $Dir" {
      $new = if ([string]::IsNullOrEmpty($p)) { $Dir } else { "$p;$Dir" }
      [Environment]::SetEnvironmentVariable('Path', $new, 'User')
    }
  }
}

# ---------------------------------------------------------------------------
Write-Host "Autocut - cai moi truong dev Windows" -ForegroundColor White
if ($DryRun) { Write-Host "(che do DRY-RUN: khong cai gi)" -ForegroundColor Cyan }

# 0. Kiem tra nhanh
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
  throw "Khong tim thay winget. Cai 'App Installer' tu Microsoft Store roi chay lai."
}
Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null } | ForEach-Object {
  $free = [math]::Round($_.Free / 1GB, 1)
  $color = if ($free -lt 40) { 'Red' } else { 'Green' }
  Write-Host ("  O {0}: trong {1} GB" -f $_.Name, $free) -ForegroundColor $color
}
Write-Host "  Tong dung luong can them uoc tinh: ~45-60 GB (xem docs/05-devops/setup.md)." -ForegroundColor Yellow
if (-not (Confirm-Step "Bat dau (hay chac chan o dia du cho)")) { if (-not $DryRun) { return } }

# 1. Cong cu nen
Install-WingetPackage 'Git.Git' 'Git'
Install-WingetPackage 'Kitware.CMake' 'CMake'
Install-WingetPackage 'Ninja-build.Ninja' 'Ninja'
Install-WingetPackage '7zip.7zip' '7-Zip'
Install-WingetPackage 'GitHub.cli' 'GitHub CLI (tuy chon)'

# 2. Visual Studio - workload "Desktop development with C++"
Write-Host "`n== Visual Studio: workload Desktop development with C++" -ForegroundColor Yellow
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vsComponents = @(
  'Microsoft.VisualStudio.Workload.NativeDesktop',
  'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
  'Microsoft.VisualStudio.Component.VC.CMake.Project',
  'Microsoft.VisualStudio.Component.Windows11SDK.22621'
)
$hasCpp = $false
if (Test-Path $vswhere) {
  $hasCpp = [bool](& $vswhere -all -products * -requires Microsoft.VisualStudio.Workload.NativeDesktop Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath)
}
if ($hasCpp) {
  Write-Host "  Da co workload C++ - bo qua." -ForegroundColor Green
} else {
  # Uu tien bo sung vao ban VS moi nhat dang co; neu khong co VS thi cai VS 2022 Build Tools.
  $latest = $null
  if (Test-Path $vswhere) { $latest = & $vswhere -latest -products * -property installationPath }
  $addArgs = ($vsComponents | ForEach-Object { "--add $_" }) -join ' '
  if ($latest) {
    $setup = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\setup.exe"
    if (Confirm-Step "Bo sung workload C++ vao VS tai '$latest' (~8-10 GB tren o C:, can admin)") {
      Invoke-Cmd "setup.exe modify --installPath `"$latest`" $addArgs --includeRecommended --passive --norestart" {
        $p = Start-Process -FilePath $setup -ArgumentList "modify --installPath `"$latest`" $addArgs --includeRecommended --passive --norestart" -Wait -PassThru -Verb RunAs
        Write-Host "  VS Installer ket thuc, ma $($p.ExitCode) (0 hoac 3010 = OK, 3010 can khoi dong lai)."
      }
    }
  } else {
    Install-WingetPackage 'Microsoft.VisualStudio.2022.BuildTools' 'VS 2022 Build Tools + C++' "--override `"--wait --passive --norestart $addArgs --includeRecommended`""
  }
}
Write-Host "  (Tuy chon) Build Windows arm64 can them component Microsoft.VisualStudio.Component.VC.Tools.ARM64 - them sau khi can."

# 3. Flutter SDK (git clone, khong co goi winget chinh thuc)
Write-Host "`n== Flutter SDK -> $FlutterDir ($FlutterChannelOrTag)" -ForegroundColor Yellow
if (Test-Path (Join-Path $FlutterDir 'bin\flutter.bat')) {
  Write-Host "  Da co Flutter tai $FlutterDir - bo qua clone." -ForegroundColor Green
} elseif (Confirm-Step "git clone Flutter ($FlutterChannelOrTag) vao $FlutterDir (~2-3 GB sau lan chay dau)") {
  Invoke-Cmd "git clone https://github.com/flutter/flutter.git -b $FlutterChannelOrTag $FlutterDir" {
    $parent = Split-Path $FlutterDir -Parent
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent | Out-Null }
    git clone https://github.com/flutter/flutter.git -b $FlutterChannelOrTag $FlutterDir
  }
}
Add-UserPath (Join-Path $FlutterDir 'bin')

# 4. Android Studio (kem SDK, emulator, JBR = JDK 17/21)
Install-WingetPackage 'Google.AndroidStudio' 'Android Studio'
Write-Host @"
  Sau khi cai Android Studio, mo no 1 lan va vao Settings > Languages & Frameworks > Android SDK > SDK Tools, tick:
    - Android SDK Command-line Tools (latest)
    - Android SDK Build-Tools, Platform-Tools
    - NDK (Side by side)  -> dung dung ban ghi trong docs/05-devops/setup.md
    - CMake (ban 3.22.1 hoac moi hon)
  Hoac dung sdkmanager (buoc 5 ben duoi).
"@

# 5. Android SDK packages qua sdkmanager (neu da co cmdline-tools)
$sdkRoot = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$sdkmanager = if ($sdkRoot) { Get-ChildItem "$sdkRoot\cmdline-tools\*\bin\sdkmanager.bat" -ErrorAction SilentlyContinue | Select-Object -First 1 } else { $null }
if ($sdkmanager) {
  $pkgs = '"platform-tools" "platforms;android-35" "build-tools;35.0.0" "ndk;27.2.12479018" "cmake;3.22.1"'
  if (Confirm-Step "Cai goi Android SDK: $pkgs (~4-5 GB)") {
    Invoke-Cmd "sdkmanager $pkgs" { cmd /c "`"$($sdkmanager.FullName)`" $pkgs" }
    Write-Host "  Chap nhan license Android SDK: chu du an tu chay 'flutter doctor --android-licenses' va doc dieu khoan." -ForegroundColor Yellow
  }
} else {
  Write-Host "  Chua co sdkmanager (cmdline-tools) - lam buoc 4 bang giao dien Android Studio truoc." -ForegroundColor DarkYellow
}

# 6. MSYS2 (moi truong de chay ./configure cua FFmpeg voi MSVC)
Install-WingetPackage 'MSYS2.MSYS2' 'MSYS2'
$msysBash = 'C:\msys64\usr\bin\bash.exe'
if (Test-Path $msysBash) {
  if (Confirm-Step "Cai goi MSYS2 cho build FFmpeg: make nasm pkgconf diffutils") {
    Invoke-Cmd "pacman -S --needed --noconfirm make nasm pkgconf diffutils" {
      & $msysBash -lc "pacman -S --needed --noconfirm make nasm pkgconf diffutils"
    }
  }
}

# 7. Developer Mode (Flutter plugin can symlink) - mo trang Settings de chu du an tu bat
Write-Host "`n== Developer Mode" -ForegroundColor Yellow
$dev = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -ErrorAction SilentlyContinue).AllowDevelopmentWithoutDevLicense
if ($dev -eq 1) { Write-Host "  Da bat." -ForegroundColor Green }
elseif (Confirm-Step "Mo Settings > For developers de anh tu bat Developer Mode") {
  Invoke-Cmd "start ms-settings:developers" { Start-Process 'ms-settings:developers' }
}

Write-Host "`nXong. Mo cua so PowerShell MOI (de nap PATH) roi chay:" -ForegroundColor White
Write-Host "  powershell -ExecutionPolicy Bypass -File scripts\check-env.ps1 -FlutterDoctor"
