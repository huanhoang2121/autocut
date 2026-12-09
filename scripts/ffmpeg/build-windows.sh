#!/usr/bin/env bash
# Build FFmpeg for Windows x64 with MSVC, flavors lgpl and/or gpl (ADR-002 §1.4, §3).
#
# Run through build-windows.ps1 (it loads vcvars64 and starts MSYS2 with the
# MSVC environment). Running directly requires: MSYS2 bash started with
# MSYS2_PATH_TYPE=inherit from a shell where vcvars64.bat was called, plus
# MSYS2 packages: make nasm pkgconf diffutils (tar, xz, curl, git are base).
#
#   build-windows.sh [--flavor lgpl|gpl|all] [--out C:/dev/ffmpeg] [--jobs N] [--force]
#
# Layout (outside the repo, never commit binaries):
#   <out>/_src/                      downloaded tarballs (checksum-verified, reused)
#   <out>/_work/                     scratch build trees (wiped per build)
#   <out>/_deps/<hash>/              static zlib/x264/x265 used to build FFmpeg
#   <out>/<ver>/<flavor>/            bin/ include/ lib/ licenses/ + reports
#   <out>/<ver>/ffmpeg-<ver>-windows-x64-<flavor>-<hash>.zip (+ .sha256)
#
# Idempotent: a flavor whose output already carries the same build hash is
# skipped unless --force.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLAVOR=all
OUT_ROOT="C:/dev/ffmpeg"
JOBS="${NUMBER_OF_PROCESSORS:-4}"
FORCE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --flavor) FLAVOR="$2"; shift 2 ;;
    --out)    OUT_ROOT="$2"; shift 2 ;;
    --jobs)   JOBS="$2"; shift 2 ;;
    --force)  FORCE=1; shift ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
case "$FLAVOR" in lgpl|gpl) FLAVORS=("$FLAVOR") ;; all) FLAVORS=(lgpl gpl) ;;
  *) echo "--flavor must be lgpl, gpl or all" >&2; exit 2 ;; esac

log()  { printf '\n[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
die()  { echo "ERROR: $*" >&2; exit 1; }
winpath() { cygpath -m "$1"; }            # C:/style path for MSVC tools
unixpath() { cygpath -u "$1"; }

# shellcheck disable=SC1091
. "$SCRIPT_DIR/versions.env"

# ---------------------------------------------------------------- toolchain
[ -n "${VCToolsInstallDir:-}" ] || die "MSVC environment not loaded (run build-windows.ps1 or vcvars64.bat first)"
[ "${VSCMD_ARG_TGT_ARCH:-}" = "x64" ] || die "vcvars target arch is '${VSCMD_ARG_TGT_ARCH:-?}', expected x64"
# MSYS2 ships /usr/bin/link.exe (coreutils); make sure MSVC's link.exe/cl.exe win.
MSVC_BIN="$(unixpath "${VCToolsInstallDir}")/bin/Hostx64/x64"
export PATH="$MSVC_BIN:$PATH"
for t in cl link nasm make pkgconf cmake ninja tar xz curl git sha256sum diff; do
  command -v "$t" >/dev/null || die "missing tool: $t"
done
[ "$(command -v link)" = "$MSVC_BIN/link" ] || [ "$(command -v link)" = "$MSVC_BIN/link.exe" ] \
  || die "link.exe resolves to $(command -v link), expected MSVC"
export PKG_CONFIG=pkgconf

OUT_ROOT="$(winpath "$OUT_ROOT")"
OUT_U="$(unixpath "$OUT_ROOT")"
SRC_U="$OUT_U/_src"; WORK_U="$OUT_U/_work"
mkdir -p "$SRC_U" "$WORK_U"

CL_VER="$(cl 2>&1 | head -1 | tr -d '\r')"
NASM_VER="$(nasm -v | tr -d '\r')"
CMAKE_VER="$(cmake --version | head -1 | tr -d '\r')"

# Bump when a change to this script changes the produced binaries/layout.
RECIPE_VERSION=windows-2

# Build hash: pinned versions + flag lists + recipe version + compiler.
# Same hash = same inputs, so the flavor is skipped unless --force.
hash_inputs() {
  local flavor="$1"
  { cat "$SCRIPT_DIR/versions.env" "$SCRIPT_DIR/flags/common.txt" "$SCRIPT_DIR/flags/windows.txt"
    echo "$RECIPE_VERSION"
    [ "$flavor" = gpl ] && cat "$SCRIPT_DIR/flags/gpl.txt"
    echo "$flavor"; echo "$CL_VER"; } | tr -d '\r' | sha256sum | cut -c1-12
}
DEPS_HASH="$({ cat "$SCRIPT_DIR/versions.env"; echo "deps-v1 $CL_VER"; } | tr -d '\r' | sha256sum | cut -c1-12)"
DEPS_U="$OUT_U/_deps/$DEPS_HASH"
DEPS_W="$(winpath "$DEPS_U")"

read_flags() {   # strip comments/blank lines
  sed -e 's/\r$//' -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$@"
}

# ------------------------------------------------------------------ sources
fetch() {   # fetch <url> <sha256> -> path in _src
  local url="$1" sha="$2" f="$SRC_U/$(basename "$1")"
  if [ -f "$f" ] && echo "$sha  $f" | sha256sum -c --status; then echo "$f"; return; fi
  rm -f "$f"
  log "download $url" >&2
  curl -fL --retry 3 -o "$f.part" "$url" >&2
  mv "$f.part" "$f"
  echo "$sha  $f" | sha256sum -c --status || { rm -f "$f"; die "checksum mismatch: $url"; }
  echo "$f"
}

fetch_x264() {   # git checkout pinned by commit id
  local d="$SRC_U/x264-$X264_COMMIT"
  if [ ! -d "$d/.git" ]; then
    log "clone x264 $X264_COMMIT" >&2
    rm -rf "$d"
    git init -q "$d" >&2
    git -C "$d" fetch -q --depth 1 "$X264_GIT" "$X264_COMMIT" >&2
    git -C "$d" checkout -q FETCH_HEAD >&2
  fi
  [ "$(git -C "$d" rev-parse HEAD)" = "$X264_COMMIT" ] || die "x264 checkout is not $X264_COMMIT"
  echo "$d"
}

# --------------------------------------------------------------- deps build
build_zlib() {
  [ -f "$DEPS_U/lib/z.lib" ] && return
  log "build zlib $ZLIB_VERSION (static, /MD)"
  local tb; tb="$(fetch "$ZLIB_URL" "$ZLIB_SHA256")"
  rm -rf "$WORK_U/zlib"; mkdir -p "$WORK_U/zlib"
  tar -xzf "$tb" -C "$WORK_U/zlib" --strip-components=1
  cmake -S "$(winpath "$WORK_U/zlib")" -B "$(winpath "$WORK_U/zlib/build")" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$DEPS_W" \
    -DZLIB_BUILD_SHARED=OFF -DZLIB_BUILD_STATIC=ON -DZLIB_BUILD_TESTING=OFF
  cmake --build "$(winpath "$WORK_U/zlib/build")" -j "$JOBS"
  cmake --install "$(winpath "$WORK_U/zlib/build")"
  # FFmpeg's MSVC probe looks for z.lib / zlib.lib.
  local lib; lib="$(ls "$DEPS_U"/lib/libzs.lib "$DEPS_U"/lib/zs.lib "$DEPS_U"/lib/zlibstatic.lib "$DEPS_U"/lib/z.lib 2>/dev/null | head -1 || true)"
  [ -n "$lib" ] || die "zlib static library not found in $DEPS_U/lib"
  [ "$lib" = "$DEPS_U/lib/z.lib" ] || cp "$lib" "$DEPS_U/lib/z.lib"
  rm -f "$DEPS_U"/lib/pkgconfig/zlib.pc   # use the plain z.lib probe, not pkg-config
  mkdir -p "$DEPS_U/licenses"; cp "$WORK_U/zlib/LICENSE" "$DEPS_U/licenses/zlib-LICENSE.txt"
}

build_x264() {
  [ -f "$DEPS_U/lib/x264.lib" ] && return
  log "build x264 $X264_COMMIT (static, /MD)"
  local src; src="$(fetch_x264)"
  rm -rf "$WORK_U/x264"; cp -r "$src" "$WORK_U/x264"; rm -rf "$WORK_U/x264/.git"
  ( cd "$WORK_U/x264"
    CC=cl ./configure --prefix="$DEPS_W" --enable-static --disable-cli \
      --disable-opencl --enable-pic --extra-cflags="-MD"
    make -j "$JOBS"
    make install-lib-static )
  cp "$DEPS_U/lib/libx264.lib" "$DEPS_U/lib/x264.lib"
  mkdir -p "$DEPS_U/lib/pkgconfig" "$DEPS_U/licenses"
  local ver; ver="$(sed -n 's/^#define X264_BUILD \([0-9]*\).*/\1/p' "$DEPS_U/include/x264.h")"
  cat > "$DEPS_U/lib/pkgconfig/x264.pc" <<EOF
prefix=$DEPS_W
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: x264
Description: H.264 (MPEG4 AVC) encoder library
Version: 0.$ver
Libs: -L\${libdir} -lx264
Cflags: -I\${includedir}
EOF
  cp "$WORK_U/x264/COPYING" "$DEPS_U/licenses/x264-COPYING.txt"
  echo "$X264_GIT @ $X264_COMMIT" > "$DEPS_U/licenses/x264-SOURCE.txt"
}

build_x265() {
  [ -f "$DEPS_U/lib/x265.lib" ] && return
  log "build x265 $X265_VERSION (static, 8-bit, /MD)"
  local tb; tb="$(fetch "$X265_URL" "$X265_SHA256")"
  rm -rf "$WORK_U/x265"; mkdir -p "$WORK_U/x265"
  tar -xzf "$tb" -C "$WORK_U/x265" --strip-components=1
  cmake -S "$(winpath "$WORK_U/x265/source")" -B "$(winpath "$WORK_U/x265/build")" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$DEPS_W" \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DENABLE_SHARED=OFF -DENABLE_CLI=OFF -DENABLE_ASSEMBLY=ON \
    -DCMAKE_ASM_NASM_COMPILER="$(winpath "$(command -v nasm)").exe"
  cmake --build "$(winpath "$WORK_U/x265/build")" -j "$JOBS"
  cmake --install "$(winpath "$WORK_U/x265/build")"
  local lib; lib="$(ls "$DEPS_U"/lib/x265-static.lib "$DEPS_U"/lib/libx265.lib 2>/dev/null | head -1 || true)"
  [ -n "$lib" ] || die "x265 static library not found in $DEPS_U/lib"
  cp "$lib" "$DEPS_U/lib/x265.lib"
  mkdir -p "$DEPS_U/lib/pkgconfig" "$DEPS_U/licenses"
  cat > "$DEPS_U/lib/pkgconfig/x265.pc" <<EOF
prefix=$DEPS_W
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: x265
Description: H.265/HEVC video encoder
Version: $X265_VERSION
Libs: -L\${libdir} -lx265
Libs.private: -ladvapi32
Cflags: -I\${includedir}
EOF
  cp "$WORK_U/x265/COPYING" "$DEPS_U/licenses/x265-COPYING.txt"
  echo "$X265_URL sha256=$X265_SHA256" > "$DEPS_U/licenses/x265-SOURCE.txt"
}

# ------------------------------------------------------------- ffmpeg build
check_license() {   # check_license <flavor> <prefix_unix>
  local flavor="$1" p="$2" ff="$2/bin/ffmpeg.exe" conf lic
  conf="$("$ff" -hide_banner -buildconf 2>&1 | tr -d '\r')"
  lic="$("$ff" -hide_banner -L 2>&1 | tr -d '\r')"
  grep -q -- '--enable-nonfree' <<<"$conf" && die "$flavor: --enable-nonfree present"
  grep -q -- '--enable-version3' <<<"$conf" && die "$flavor: --enable-version3 present"
  if [ "$flavor" = lgpl ]; then
    grep -q -- '--enable-gpl' <<<"$conf" && die "lgpl: --enable-gpl present"
    grep -q 'GNU Lesser General Public' <<<"$lic" || die "lgpl: ffmpeg -L is not LGPL"
  else
    grep -q 'GNU General Public License' <<<"$lic" || die "gpl: ffmpeg -L is not GPL"
    local extra
    extra="$(grep -o -- '--enable-lib[a-z0-9_]*' <<<"$conf" | sort -u | grep -v -x -e '--enable-libx264' -e '--enable-libx265' || true)"
    [ -z "$extra" ] || die "gpl: unexpected external libraries: $extra"
  fi
  grep -q "FFMPEG_LICENSE" "$WORK_U/ffmpeg-$flavor/config.h" || die "config.h missing FFMPEG_LICENSE"
}

build_ffmpeg() {
  local flavor="$1" hash prefix_u prefix_w ffsrc
  hash="$(hash_inputs "$flavor")"
  prefix_u="$OUT_U/$FFMPEG_VERSION/$flavor"; prefix_w="$(winpath "$prefix_u")"
  if [ $FORCE = 0 ] && [ -f "$prefix_u/BUILD_HASH" ] && [ "$(cat "$prefix_u/BUILD_HASH")" = "$hash" ]; then
    log "$flavor: up to date ($prefix_w, hash $hash) - use --force to rebuild"; return
  fi
  local t0=$SECONDS
  log "build FFmpeg $FFMPEG_VERSION flavor=$flavor hash=$hash"

  build_zlib
  [ "$flavor" = gpl ] && { build_x264; build_x265; }

  local tb; tb="$(fetch "$FFMPEG_URL" "$FFMPEG_SHA256")"
  ffsrc="$WORK_U/ffmpeg-$flavor"
  rm -rf "$ffsrc"; mkdir -p "$ffsrc"
  tar -xJf "$tb" -C "$ffsrc" --strip-components=1

  local -a flags
  mapfile -t flags < <(read_flags "$SCRIPT_DIR/flags/common.txt" "$SCRIPT_DIR/flags/windows.txt")
  if [ "$flavor" = gpl ]; then
    mapfile -t flags < <(printf '%s\n' "${flags[@]}" | grep -v -x -- '--disable-gpl')
    mapfile -t -O "${#flags[@]}" flags < <(read_flags "$SCRIPT_DIR/flags/gpl.txt")
  fi
  flags+=("--prefix=$prefix_w"
          "--extra-cflags=-MD -I$DEPS_W/include"
          "--extra-ldflags=-LIBPATH:$DEPS_W/lib"
          "--pkg-config-flags=--static"
          "--extra-version=autocut-$flavor")

  rm -rf "$prefix_u"; mkdir -p "$prefix_u"
  ( cd "$ffsrc"
    # MSYS2 pkgconf splits PKG_CONFIG_PATH on ':' -> must be the /c/... form.
    export PKG_CONFIG_PATH="$DEPS_U/lib/pkgconfig"
    ./configure "${flags[@]}" 2>&1 | tee configure.out
    exit "${PIPESTATUS[0]}" ) || { tail -40 "$ffsrc/ffbuild/config.log" >&2; die "configure failed ($flavor)"; }
  if grep -q 'did not match anything' "$ffsrc/configure.out"; then
    grep 'did not match anything' "$ffsrc/configure.out" >&2; die "unknown component in flag list"
  fi
  ( cd "$ffsrc" && make -j "$JOBS" && make install )
  # MSVC shared install puts import libraries next to the DLLs; the engine
  # (engine/cmake/AutocutFFmpeg.cmake) looks for them in lib/.
  mv "$prefix_u"/bin/*.lib "$prefix_u/lib/"

  # Reports + licenses.
  mkdir -p "$prefix_u/licenses"
  cp "$ffsrc/LICENSE.md" "$prefix_u/licenses/FFmpeg-LICENSE.md"
  if [ "$flavor" = gpl ]; then cp "$ffsrc/COPYING.GPLv2" "$prefix_u/licenses/FFmpeg-COPYING.GPLv2.txt"
  else cp "$ffsrc/COPYING.LGPLv2.1" "$prefix_u/licenses/FFmpeg-COPYING.LGPLv2.1.txt"; fi
  cp "$DEPS_U"/licenses/zlib-* "$prefix_u/licenses/"
  [ "$flavor" = gpl ] && cp "$DEPS_U"/licenses/x26* "$prefix_u/licenses/"

  printf '%s\n' "${flags[@]}" > "$prefix_u/CONFIGURE_FLAGS.txt"
  check_license "$flavor" "$prefix_u"
  local ff="$prefix_u/bin/ffmpeg.exe"
  {
    echo "# FFmpeg $FFMPEG_VERSION windows-x64 flavor=$flavor build=$hash"
    echo "# built $(date -u +%Y-%m-%dT%H:%M:%SZ) in $((SECONDS - t0)) s"
    echo "## FFMPEG_LICENSE (config.h)"; grep FFMPEG_LICENSE "$ffsrc/config.h"
    echo "## ffmpeg -L"; "$ff" -hide_banner -L 2>&1 | tr -d '\r'
    echo "## ffmpeg -version"; "$ff" -version 2>&1 | tr -d '\r'
    echo "## ffmpeg -buildconf"; "$ff" -hide_banner -buildconf 2>&1 | tr -d '\r'
    echo "## configure summary"; sed -n '/^install prefix/,$p' "$ffsrc/configure.out"
  } > "$prefix_u/LICENSE-REPORT.txt"
  {
    echo "ffmpeg_version=$FFMPEG_VERSION"
    echo "flavor=$flavor"
    echo "platform=windows-x64"
    echo "build_hash=$hash"
    echo "built_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "build_seconds=$((SECONDS - t0))"
    echo "compiler=$CL_VER"
    echo "nasm=$NASM_VER"
    echo "cmake=$CMAKE_VER"
    echo "ffmpeg_source=$FFMPEG_URL sha256=$FFMPEG_SHA256"
    echo "zlib_source=$ZLIB_URL sha256=$ZLIB_SHA256"
    if [ "$flavor" = gpl ]; then
      echo "x264_source=$X264_GIT commit=$X264_COMMIT"
      echo "x265_source=$X265_URL sha256=$X265_SHA256"
    fi
  } > "$prefix_u/BUILDINFO.txt"

  ( cd "$prefix_u" && find bin include lib licenses -type f -print0 | sort -z | xargs -0 sha256sum ) > "$prefix_u/SHA256SUMS.txt"
  echo "$hash" > "$prefix_u/BUILD_HASH"

  local zip="$OUT_U/$FFMPEG_VERSION/ffmpeg-$FFMPEG_VERSION-windows-x64-$flavor-$hash.zip"
  rm -f "$OUT_U/$FFMPEG_VERSION/ffmpeg-$FFMPEG_VERSION-windows-x64-$flavor-"*.zip         "$OUT_U/$FFMPEG_VERSION/ffmpeg-$FFMPEG_VERSION-windows-x64-$flavor-"*.zip.sha256
  ( cd "$prefix_u" && /c/Windows/System32/tar.exe -a -c -f "$(winpath "$zip")" \
      bin include lib licenses BUILDINFO.txt CONFIGURE_FLAGS.txt LICENSE-REPORT.txt SHA256SUMS.txt BUILD_HASH )
  ( cd "$(dirname "$zip")" && sha256sum "$(basename "$zip")" > "$(basename "$zip").sha256" )
  rm -rf "$ffsrc"
  log "$flavor done in $((SECONDS - t0)) s -> $prefix_w"
}

log "FFmpeg $FFMPEG_VERSION | flavors: ${FLAVORS[*]} | out: $OUT_ROOT | jobs: $JOBS"
log "toolchain: $CL_VER | $NASM_VER | $CMAKE_VER"
for f in "${FLAVORS[@]}"; do build_ffmpeg "$f"; done
log "all done"
