<#
.SYNOPSIS
  Kiem tra moi truong dev Autocut tren Windows (CHI DOC, khong cai dat gi).

.DESCRIPTION
  In ra bang: Cong cu | Trang thai (OK / THIEU / CANH BAO) | Phien ban | Ghi chu.
  Chay duoc nhieu lan, khong thay doi he thong. Tuong thich Windows PowerShell 5.1 va PowerShell 7.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\check-env.ps1
  powershell -ExecutionPolicy Bypass -File scripts\check-env.ps1 -FlutterDoctor
#>
[CmdletBinding()]
param(
  # Chay them `flutter doctor -v` (mat 10-60 giay) neu Flutter co san.
  [switch]$FlutterDoctor
)

$ErrorActionPreference = 'Continue'
$results = New-Object System.Collections.Generic.List[object]

function Add-Row([string]$Name, [string]$Status, [string]$Version, [string]$Note) {
  $results.Add([pscustomobject]@{ 'Cong cu' = $Name; 'Trang thai' = $Status; 'Phien ban' = $Version; 'Ghi chu' = $Note })
}

# Chay lenh ngoai va lay dong dau tien cua output (gop stderr qua cmd de tranh NativeCommandError tren PS 5.1).
function Get-FirstLine([string]$CommandLine) {
  try {
    $out = cmd /c "$CommandLine 2>&1"
    if ($out) { return (($out | Where-Object { $_ -and $_.ToString().Trim() } | Select-Object -First 1).ToString().Trim()) }
  } catch { }
  return ''
}

function Find-Exe([string]$Name, [string[]]$ExtraPaths = @()) {
  $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cmd) { return $cmd.Source }
  foreach ($p in $ExtraPaths) { if ($p -and (Test-Path $p)) { return $p } }
  return $null
}

function Check-Tool([string]$Name, [string]$Exe, [string]$VersionArgs, [string]$Note, [string[]]$ExtraPaths = @(), [switch]$Optional) {
  $path = Find-Exe $Exe $ExtraPaths
  if ($path) {
    $v = Get-FirstLine "`"$path`" $VersionArgs"
    Add-Row $Name 'OK' $v $path
  } else {
    $status = if ($Optional) { 'TUY CHON' } else { 'THIEU' }
    Add-Row $Name $status '' $Note
  }
}

# --- He dieu hanh / phan cung ---------------------------------------------
$os = Get-CimInstance Win32_OperatingSystem
Add-Row 'Windows' 'OK' "$($os.Caption) $($os.Version) $($os.OSArchitecture)" ''

$ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
Add-Row 'RAM' $(if ($ramGB -ge 15) { 'OK' } elseif ($ramGB -ge 8) { 'CANH BAO' } else { 'THIEU' }) "$ramGB GB" 'De xuat >= 16 GB de build FFmpeg + Android emulator'

Get-CimInstance Win32_Processor | ForEach-Object {
  Add-Row 'CPU' 'OK' $_.Name.Trim() "$($_.NumberOfCores) nhan / $($_.NumberOfLogicalProcessors) luong"
}
Get-CimInstance Win32_VideoController | ForEach-Object {
  Add-Row 'GPU' 'OK' $_.Name "driver $($_.DriverVersion)"
}

Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -ne $null -and ($_.Used + $_.Free) -gt 0 } | ForEach-Object {
  $free = [math]::Round($_.Free / 1GB, 1)
  $st = if ($free -ge 60) { 'OK' } elseif ($free -ge 25) { 'CANH BAO' } else { 'THIEU' }
  Add-Row "O dia $($_.Name):" $st "trong $free GB" 'Can ~60-80 GB tong cho toolchain + FFmpeg + build'
}

$lp = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -ErrorAction SilentlyContinue).LongPathsEnabled
Add-Row 'Long paths' $(if ($lp -eq 1) { 'OK' } else { 'CANH BAO' }) "LongPathsEnabled=$lp" 'Nen bat (=1) cho Flutter/Gradle'

$dev = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -ErrorAction SilentlyContinue).AllowDevelopmentWithoutDevLicense
Add-Row 'Developer Mode' $(if ($dev -eq 1) { 'OK' } else { 'CANH BAO' }) "AllowDevelopmentWithoutDevLicense=$dev" 'Flutter plugin can symlink -> bat Developer Mode'

# --- Cong cu chung ----------------------------------------------------------
Check-Tool 'winget' 'winget' '--version' 'Cai App Installer tu Microsoft Store'
Check-Tool 'Git' 'git' '--version' 'winget install Git.Git'
Check-Tool 'GitHub CLI' 'gh' '--version' 'winget install GitHub.cli' -Optional
Check-Tool 'Python' 'python' '--version' 'winget install Python.Python.3.12'
Check-Tool 'CMake' 'cmake' '--version' 'winget install Kitware.CMake (>= 3.24)'
Check-Tool 'Ninja' 'ninja' '--version' 'winget install Ninja-build.Ninja'
Check-Tool '7-Zip' '7z' '' 'winget install 7zip.7zip' @("$env:ProgramFiles\7-Zip\7z.exe")
Check-Tool 'Java (java)' 'java' '-version' 'winget install Microsoft.OpenJDK.17 (hoac dung JBR cua Android Studio)'

# --- Flutter / Dart ---------------------------------------------------------
$flutter = Find-Exe 'flutter'
if ($flutter) {
  Add-Row 'Flutter' 'OK' (Get-FirstLine 'flutter --version') $flutter
  Add-Row 'Dart' 'OK' (Get-FirstLine 'dart --version') ''
} else {
  Add-Row 'Flutter' 'THIEU' '' 'Xem docs/05-devops/setup.md muc Flutter'
  $dart = Find-Exe 'dart'
  if ($dart) { Add-Row 'Dart' 'OK' (Get-FirstLine 'dart --version') $dart } else { Add-Row 'Dart' 'THIEU' '' 'Di kem Flutter SDK' }
}

# --- Visual Studio / MSVC ---------------------------------------------------
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vswhere) {
  $all = & $vswhere -all -products * -format json | ConvertFrom-Json
  foreach ($i in $all) { Add-Row 'Visual Studio' 'OK' "$($i.displayName) $($i.catalog.productDisplayVersion)" $i.installationPath }
  $cpp = & $vswhere -all -products * -requires Microsoft.VisualStudio.Workload.NativeDesktop Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -format value -property displayName
  if ($cpp) { Add-Row 'VS workload C++ desktop' 'OK' ($cpp -join '; ') '' }
  else { Add-Row 'VS workload C++ desktop' 'THIEU' '' 'Them workload "Desktop development with C++" (MSVC x64 + Windows SDK + CMake)' }
  $arm = & $vswhere -all -products * -requires Microsoft.VisualStudio.Component.VC.Tools.ARM64 -format value -property displayName
  Add-Row 'MSVC ARM64 (build Windows arm64)' $(if ($arm) { 'OK' } else { 'TUY CHON' }) ($arm -join '; ') 'Chi can khi build ban Windows arm64'
} else {
  Add-Row 'Visual Studio' 'THIEU' '' 'Cai VS 2022/2026 Community hoac Build Tools + workload C++'
}
$sdkLib = "${env:ProgramFiles(x86)}\Windows Kits\10\Lib"
$sdks = Get-ChildItem $sdkLib -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
Add-Row 'Windows 10/11 SDK' $(if ($sdks) { 'OK' } else { 'THIEU' }) ($sdks -join ', ') 'Di kem workload C++ cua VS'

# --- Android ----------------------------------------------------------------
$studio = @("$env:ProgramFiles\Android\Android Studio", "${env:ProgramFiles(x86)}\Android\Android Studio", "$env:LOCALAPPDATA\Programs\Android Studio") | Where-Object { Test-Path $_ } | Select-Object -First 1
Add-Row 'Android Studio' $(if ($studio) { 'OK' } else { 'THIEU' }) '' $(if ($studio) { $studio } else { 'winget install Google.AndroidStudio' })

$sdkRoot = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if ($sdkRoot) {
  Add-Row 'Android SDK' 'OK' '' $sdkRoot
  $ndks = Get-ChildItem (Join-Path $sdkRoot 'ndk') -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
  Add-Row 'Android NDK' $(if ($ndks) { 'OK' } else { 'THIEU' }) ($ndks -join ', ') 'SDK Manager > SDK Tools > NDK (Side by side)'
  $cm = Get-ChildItem (Join-Path $sdkRoot 'cmake') -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
  Add-Row 'Android SDK CMake' $(if ($cm) { 'OK' } else { 'THIEU' }) ($cm -join ', ') 'SDK Manager > SDK Tools > CMake'
  $bt = Get-ChildItem (Join-Path $sdkRoot 'build-tools') -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
  Add-Row 'Android build-tools' $(if ($bt) { 'OK' } else { 'THIEU' }) ($bt -join ', ') ''
  $adb = Join-Path $sdkRoot 'platform-tools\adb.exe'
  if (Test-Path $adb) { Add-Row 'adb' 'OK' (Get-FirstLine "`"$adb`" version") $adb } else { Add-Row 'adb' 'THIEU' '' 'SDK Manager > Platform-Tools' }
} else {
  Add-Row 'Android SDK' 'THIEU' '' 'Cai qua Android Studio (SDK Manager)'
  Add-Row 'Android NDK' 'THIEU' '' ''
}
Add-Row 'JAVA_HOME' $(if ($env:JAVA_HOME -and (Test-Path $env:JAVA_HOME)) { 'OK' } else { 'CANH BAO' }) "$env:JAVA_HOME" 'Gradle can JDK 17+'

# --- Build FFmpeg tren Windows ----------------------------------------------
$msys = @('C:\msys64', 'D:\msys64') | Where-Object { Test-Path "$_\usr\bin\bash.exe" } | Select-Object -First 1
Add-Row 'MSYS2' $(if ($msys) { 'OK' } else { 'THIEU' }) '' $(if ($msys) { $msys } else { 'winget install MSYS2.MSYS2 (de build FFmpeg bang MSVC)' })
if ($msys) {
  foreach ($t in 'make', 'nasm', 'pkg-config', 'diffutils') {
    $p = "$msys\usr\bin\$t.exe"; if ($t -eq 'diffutils') { $p = "$msys\usr\bin\diff.exe" }
    Add-Row "  msys2: $t" $(if (Test-Path $p) { 'OK' } else { 'THIEU' }) '' 'pacman -S make nasm pkgconf diffutils'
  }
} else {
  Check-Tool 'NASM' 'nasm' '-v' 'Can cho FFmpeg x86 asm (pacman -S nasm trong MSYS2)'
}
$wsl = Get-Command wsl -ErrorAction SilentlyContinue
Add-Row 'WSL' 'TUY CHON' $(if ($wsl) { 'co' } else { 'khong' }) 'Co the dung de build FFmpeg cho Android (Linux host)'

# --- In ket qua -------------------------------------------------------------
$results | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Output

$missing = @($results | Where-Object { $_.'Trang thai' -eq 'THIEU' })
$warn = @($results | Where-Object { $_.'Trang thai' -eq 'CANH BAO' })
Write-Output ("Tong ket: {0} muc THIEU, {1} muc CANH BAO." -f $missing.Count, $warn.Count)

if ($FlutterDoctor -and $flutter) {
  Write-Output "`n===== flutter doctor -v ====="
  cmd /c "flutter doctor -v 2>&1"
}
