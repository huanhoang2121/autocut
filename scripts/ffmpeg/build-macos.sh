#!/usr/bin/env bash
# Build FFmpeg for macOS, one architecture per run, flavor lgpl (ADR-002 §1.4, §3).
#
#   build-macos.sh --arch arm64|x86_64 [--out ~/dev/ffmpeg] [--jobs N] [--force]
#
# Needs the Xcode command line tools, and nasm for x86_64 (brew install nasm).
# zlib is the one of macOS. Either architecture builds on either kind of Mac.
#
# Layout (outside the repo, never commit binaries):
#   <out>/_src/                          downloaded tarball (checksum-verified, reused)
#   <out>/<ver>/macos-<arch>-lgpl/       bin/ include/ lib/ licenses/ + BUILDINFO.txt
#
# A build whose output already carries the same hash is skipped unless --force.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARCH=""
OUT="$HOME/dev/ffmpeg"
JOBS="$(sysctl -n hw.ncpu)"
FORCE=0
MIN_MACOS=12.0

while [ $# -gt 0 ]; do
  case "$1" in
    --arch)  ARCH="$2"; shift 2 ;;
    --out)   OUT="$2"; shift 2 ;;
    --jobs)  JOBS="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
case "$ARCH" in arm64|x86_64) ;; *) echo "--arch must be arm64 or x86_64" >&2; exit 2 ;; esac

die() { echo "ERROR: $*" >&2; exit 1; }
# shellcheck disable=SC1091
. "$SCRIPT_DIR/versions.env"

read_flags() {   # strip comments/blank lines
  sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$@"
}

# Bump when a change to this script changes the produced binaries/layout.
RECIPE_VERSION=macos-1
HASH="$({ cat "$SCRIPT_DIR/versions.env" "$SCRIPT_DIR/flags/common.txt" "$SCRIPT_DIR/flags/macos.txt"
  echo "$RECIPE_VERSION $ARCH $MIN_MACOS"; } | tr -d '\r' | shasum -a 256 | cut -c1-12)"
PREFIX="$OUT/$FFMPEG_VERSION/macos-$ARCH-lgpl"
if [ $FORCE = 0 ] && [ "$(cat "$PREFIX/BUILD_HASH" 2>/dev/null)" = "$HASH" ]; then
  echo "up to date: $PREFIX (hash $HASH)"; exit 0
fi

[ "$ARCH" = arm64 ] || command -v nasm >/dev/null || die "missing nasm (brew install nasm)"
mkdir -p "$OUT/_src"
TARBALL="$OUT/_src/$(basename "$FFMPEG_URL")"
if ! echo "$FFMPEG_SHA256  $TARBALL" | shasum -a 256 -c --status 2>/dev/null; then
  curl -fL --retry 3 -o "$TARBALL.part" "$FFMPEG_URL"
  mv "$TARBALL.part" "$TARBALL"
  echo "$FFMPEG_SHA256  $TARBALL" | shasum -a 256 -c --status || { rm -f "$TARBALL"; die "checksum mismatch: $FFMPEG_URL"; }
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
tar -xJf "$TARBALL" -C "$WORK" --strip-components=1

FLAGS=()
while IFS= read -r f; do FLAGS+=("$f"); done < <(read_flags "$SCRIPT_DIR/flags/common.txt" "$SCRIPT_DIR/flags/macos.txt")
TARGET="-arch $ARCH -mmacosx-version-min=$MIN_MACOS"
FLAGS+=("--arch=$ARCH" "--prefix=$PREFIX" "--extra-cflags=$TARGET" "--extra-ldflags=$TARGET -Wl,-headerpad_max_install_names"
        "--extra-version=autocut-lgpl")
[ "$ARCH" = "$(uname -m)" ] || FLAGS+=("--enable-cross-compile")

rm -rf "$PREFIX"
cd "$WORK"
./configure "${FLAGS[@]}" > configure.out 2>&1 || { tail -30 configure.out ffbuild/config.log >&2; die "configure failed"; }
if grep 'did not match anything' configure.out >&2; then die "unknown component in flag list"; fi
make -j "$JOBS" > make.log 2>&1 || { grep -E "error:|Undefined" make.log >&2 || tail -40 make.log >&2; die "make failed"; }
make install > /dev/null

grep -qE -- '--enable-(gpl|nonfree|version3)' "$WORK/ffbuild/config.mak" && die "not an LGPL build"
grep -q 'define FFMPEG_LICENSE "LGPL' "$WORK/config.h" || die "config.h does not say LGPL"
mkdir -p "$PREFIX/licenses"
cp LICENSE.md "$PREFIX/licenses/FFmpeg-LICENSE.md"
cp COPYING.LGPLv2.1 "$PREFIX/licenses/FFmpeg-COPYING.LGPLv2.1.txt"
{
  echo "ffmpeg_version=$FFMPEG_VERSION"
  echo "flavor=lgpl"
  echo "platform=macos-$ARCH"
  echo "build_hash=$HASH"
  echo "compiler=$(clang --version | head -1)"
  echo "ffmpeg_source=$FFMPEG_URL sha256=$FFMPEG_SHA256"
} > "$PREFIX/BUILDINFO.txt"
echo "$HASH" > "$PREFIX/BUILD_HASH"
echo "done: $PREFIX"
