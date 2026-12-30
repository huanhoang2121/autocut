# Gets the pinned yt-dlp for the Windows build (F-062, ADR-007).
# To update: change the version and the SHA-256 (from SHA2-256SUMS of the
# release), run this, build the app.
$ErrorActionPreference = 'Stop'
$version = '2026.12.12'
$sha256 = '4ecf269cf8d492df9a1e5c8b52658a2b531bb18cb7739045229707fa3d8c76b6'

$dir = Join-Path $PSScriptRoot '..\third_party\yt-dlp'
$exe = Join-Path $dir 'yt-dlp.exe'
function Test-Tool([string]$path) {
    (Test-Path $path) -and
        ((Get-FileHash $path -Algorithm SHA256).Hash -eq $sha256)
}
if (Test-Tool $exe) {
    Write-Output "yt-dlp $version is there already."
    exit 0
}
New-Item -ItemType Directory -Force $dir | Out-Null
$new = "$exe.new"
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$ProgressPreference = 'SilentlyContinue'
Invoke-WebRequest -UseBasicParsing -OutFile $new `
    "https://github.com/yt-dlp/yt-dlp/releases/download/$version/yt-dlp.exe"
if (-not (Test-Tool $new)) {
    Remove-Item $new
    throw 'The checksum does not match; nothing was installed.'
}
Move-Item -Force $new $exe
Write-Output "yt-dlp $version -> $exe"
