# Builds the music generator of F-081 for Windows (acestep.cpp, MIT) at a
# pinned commit into third_party/acestep/bin. The model files (3.3 GB) are
# only downloaded with -Models, into third_party/acestep/bin/models, and
# checked against their SHA-256. See docs/03-architecture/m3-music-generation.md.
param([switch]$Models, [int]$Jobs = 4)
$ErrorActionPreference = 'Stop'
$commit = 'dea01b490beb0a58dfd6d4b8d37bfb8392236176'
$repo = 'https://github.com/ServeurpersoCom/acestep.cpp.git'

$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\third_party\acestep'))
$src = Join-Path $root 'src'
$out = Join-Path $root 'bin'
New-Item -ItemType Directory -Force $root, $out | Out-Null

function Invoke-Tool([string]$exe, [string[]]$with) {
    & $exe @with
    if ($LASTEXITCODE -ne 0) { throw "$exe failed ($LASTEXITCODE)" }
}

if (-not (Test-Path (Join-Path $src '.git'))) {
    Invoke-Tool git @('clone', '--quiet', $repo, $src)
}
if ((git -C $src rev-parse HEAD) -ne $commit) {
    Invoke-Tool git @('-C', $src, 'fetch', '--quiet', 'origin', $commit)
    Invoke-Tool git @('-C', $src, 'checkout', '--quiet', $commit)
}
Invoke-Tool git @('-C', $src, 'submodule', 'update', '--quiet', '--init', '--depth', '1', 'ggml')

# File names with Vietnamese letters: the programs use the ANSI functions.
$manifest = Join-Path $root 'utf8.manifest'
Set-Content -Encoding ascii $manifest @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly manifestVersion="1.0" xmlns="urn:schemas-microsoft-com:asm.v1">
  <application xmlns="urn:schemas-microsoft-com:asm.v3">
    <windowsSettings>
      <activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>
    </windowsSettings>
  </application>
</assembly>
'@

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -property installationPath
$build = Join-Path $root 'build'
# Graphics (Vulkan) make it about three times as fast; building that part
# needs the Vulkan SDK (https://vulkan.lunarg.com). Computers without a usable
# card leave the file alone and run on the processor.
$sdk = $env:VULKAN_SDK
if (-not $sdk) {
    $sdk = Get-ChildItem 'C:\VulkanSDK' -Directory -ErrorAction SilentlyContinue |
        Sort-Object { [version]$_.Name } | Select-Object -Last 1 -ExpandProperty FullName
}
$vulkan = if ($sdk) { 'ON' } else { 'OFF' }
if (-not $sdk) { Write-Warning 'No Vulkan SDK: this build uses the processor only.' }
$bat = Join-Path $root 'build.bat'
Set-Content -Encoding ascii $bat @"
@echo off
call "$vs\VC\Auxiliary\Build\vcvars64.bat" >nul
set VULKAN_SDK=$sdk
set PATH=$sdk\Bin;%PATH%
cmake -S "$src" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=OFF -DGGML_BACKEND_DL=ON -DGGML_CPU_ALL_VARIANTS=ON -DGGML_LLAMAFILE=ON -DGGML_OPENMP=OFF -DGGML_VULKAN=$vulkan || exit /b 1
cmake --build "$build" --target ggml ace-lm ace-synth -j $Jobs || exit /b 1
for %%f in (ace-lm ace-synth) do mt -nologo -manifest "$manifest" -updateresource:"$build\%%f.exe;#1" || exit /b 1
"@
Invoke-Tool cmd @('/c', $bat)
Copy-Item -Force (Join-Path $build 'ace-lm.exe'), (Join-Path $build 'ace-synth.exe') $out
Copy-Item -Force (Join-Path $build 'ggml*.dll') $out
Copy-Item -Force (Join-Path $src 'LICENSE') (Join-Path $out 'LICENSE.txt')

if ($Models) {
    $files = [ordered]@{
        'vae-BF16.gguf'                 = '0599862ac5d15cd308e1d2e368373aea6c02e25ebd1737ad4a4562a0901b0ef8'
        'acestep-5Hz-lm-0.6B-Q8_0.gguf' = 'bdaf9e292d4470f31c19cafeaca1b74936a114667e3a85e5d33b65247e9908ec'
        'Qwen3-Embedding-0.6B-Q8_0.gguf' = '972f23255e46adfe744a0eb9a0039f3c63988f65753b0968d776e8b27168c321'
        'acestep-v15-turbo-Q4_K_M.gguf' = '55b4d8514850f3d0f82536f37e99673aaf48df802b5ae5b153eea32a2e2daa5e'
    }
    $dir = Join-Path $out 'models'
    New-Item -ItemType Directory -Force $dir | Out-Null
    foreach ($f in $files.Keys) {
        $to = Join-Path $dir $f
        if (-not (Test-Path $to)) {
            Invoke-Tool curl.exe @('-fL', '-C', '-', '--retry', '5', '-o', "$to.part",
                "https://huggingface.co/Serveurperso/ACE-Step-1.5-GGUF/resolve/main/$f")
            Move-Item "$to.part" $to
        }
        if ((Get-FileHash $to -Algorithm SHA256).Hash -ne $files[$f]) {
            throw "The checksum of $f does not match."
        }
    }
}
Write-Output "Done: $out"
