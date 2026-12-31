#!/usr/bin/env bash
# Build FFmpeg and the engine for one Mac chip and collect what the app needs.
#
#   build-macos-engine.sh --arch arm64|x86_64 [--ffmpeg ~/dev/ffmpeg] [--tests]
#
# Result: engine/build/macos-dist/<arch>/ with libautocut_engine.dylib and the
# FFmpeg libraries, plus licenses/. scripts/build-macos-app.sh joins the two
# chips. Tests are built with --tests (build folder engine/build/macos-<arch>).

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCH=""
FFMPEG="$HOME/dev/ffmpeg"
TESTS=OFF
while [ $# -gt 0 ]; do
  case "$1" in
    --arch)   ARCH="$2"; shift 2 ;;
    --ffmpeg) FFMPEG="$2"; shift 2 ;;
    --tests)  TESTS=ON; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
case "$ARCH" in arm64|x86_64) ;; *) echo "--arch must be arm64 or x86_64" >&2; exit 2 ;; esac

bash "$ROOT/scripts/ffmpeg/build-macos.sh" --arch "$ARCH" --out "$FFMPEG"
# shellcheck disable=SC1091
. "$ROOT/scripts/ffmpeg/versions.env"
PREFIX="$FFMPEG/$FFMPEG_VERSION/macos-$ARCH-lgpl"

BUILD="$ROOT/engine/build/macos-$ARCH"
cd "$ROOT/engine"
cmake --preset macos-release -B "$BUILD" "-DCMAKE_OSX_ARCHITECTURES=$ARCH" \
  -DAC_WITH_FFMPEG=ON "-DAC_FFMPEG_ROOT=$PREFIX" "-DAC_BUILD_TESTS=$TESTS"
cmake --build "$BUILD" -- -k 0

DIST="$ROOT/engine/build/macos-dist/$ARCH"
rm -rf "$DIST"
mkdir -p "$DIST"
cp "$BUILD/lib/libautocut_engine.dylib" "$DIST/"
# Paths of this machine out.
otool -l "$DIST/libautocut_engine.dylib" | awk '/LC_RPATH/{f=1} f&&/ path /{print $2; f=0}' | while read -r rpath; do
  install_name_tool -delete_rpath "$rpath" "$DIST/libautocut_engine.dylib"
done
for lib in avcodec avformat avutil swresample swscale; do
  # The file is stored under the name the others ask for (libavcodec.63.dylib).
  name="$(otool -D "$PREFIX/lib/lib$lib.dylib" | tail -1)"
  cp -L "$PREFIX/lib/lib$lib.dylib" "$DIST/$(basename "$name")"
done
cp -R "$PREFIX/licenses" "$DIST/licenses"
echo "engine: $DIST"
