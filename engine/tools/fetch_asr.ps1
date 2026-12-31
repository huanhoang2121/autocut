# Downloads the speech recognition bundle (F-036) into engine/assets/asr and
# checks every file against bundle.json. Files already right are kept.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$dir = Join-Path $PSScriptRoot '..\assets\asr'
$bundle = Get-Content -Raw (Join-Path $dir 'bundle.json') | ConvertFrom-Json
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('ac_asr_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
function Test-Sha($path, $sha) { (Test-Path $path) -and ((Get-FileHash $path -Algorithm SHA256).Hash -eq $sha) }
try {
  foreach ($f in $bundle.files) {
    if ($f.os -and $f.os -ne 'windows') { continue }
    $target = Join-Path $dir $f.name
    if (Test-Sha $target $f.sha256) { Write-Output "ok      $($f.name)"; continue }
    if ($f.archive) {
      $pack = Join-Path $tmp (Split-Path $f.archive -Leaf)
      $out = Join-Path $tmp 'x'
      if (-not (Test-Path $pack)) {
        Invoke-WebRequest -UseBasicParsing $f.archive -OutFile $pack
        if (-not (Test-Sha $pack $f.archiveSha256)) { throw "Wrong checksum: $($f.archive)" }
        New-Item -ItemType Directory $out | Out-Null
        & "$env:SystemRoot\System32\tar.exe" -xf $pack -C $out
        if ($LASTEXITCODE -ne 0) { throw 'tar failed' }
      }
      $got = Get-ChildItem $out -Recurse -Filter $f.name | Where-Object { $_.Directory.Name -eq $f.path.TrimEnd('/') } | Select-Object -First 1
      $file = $got.FullName
    } else {
      $file = Join-Path $tmp $f.name
      Invoke-WebRequest -UseBasicParsing $f.url -OutFile $file
    }
    if (-not (Test-Sha $file $f.sha256)) { throw "Wrong checksum: $($f.name)" }
    Copy-Item $file $target -Force
    Write-Output "fetched $($f.name)"
  }
} finally {
  Remove-Item -Recurse -Force $tmp
}
