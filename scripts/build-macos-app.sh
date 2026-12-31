#!/usr/bin/env bash
# Build the complete macOS app: engine, FFmpeg, fonts, speech model, yt-dlp and
# the `autocut` command line tool inside autocut.app, for both Mac chips.
#
#   build-macos-app.sh [--archs "arm64 x86_64"] [--ffmpeg ~/dev/ffmpeg]
#
# Needs Xcode, Flutter, cmake, ninja, and nasm for x86_64. An engine already in
# engine/build/macos-dist/<arch> is used as it is (CI builds each on its own
# machine); delete that folder to build it again. Speech model and yt-dlp are
# packed when they were fetched: engine/tools/fetch_asr.sh, scripts/fetch-ytdlp.sh.
#
# Result: app/build/macos/Build/Products/Release/autocut.app and, next to the
# repo's build folders, dist/Autocut-macOS.zip. Signed ad hoc (no Apple
# account): on another Mac the first start needs System Settings > Privacy &
# Security > Open Anyway (docs/05-devops/build-macos.md).

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHS="arm64 x86_64"
FFMPEG="$HOME/dev/ffmpeg"
while [ $# -gt 0 ]; do
  case "$1" in
    --archs)  ARCHS="$2"; shift 2 ;;
    --ffmpeg) FFMPEG="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
step() { echo; echo "== $*"; }

ENGINE="$ROOT/engine/build/macos-dist"
FIRST=""
for a in $ARCHS; do
  [ -n "$FIRST" ] || FIRST="$a"
  if [ ! -f "$ENGINE/$a/libautocut_engine.dylib" ]; then
    step "Engine for $a"
    bash "$ROOT/scripts/build-macos-engine.sh" --arch "$a" --ffmpeg "$FFMPEG"
  fi
done

step "App"
cd "$ROOT/app"
flutter pub get --enforce-lockfile
flutter build macos --release --no-pub --dart-define=AUTOCUT_ENGINE=ffi
APP="$ROOT/app/build/macos/Build/Products/Release/autocut.app"
FRAMEWORKS="$APP/Contents/Frameworks"
RESOURCES="$APP/Contents/Resources"

# join <file name> <target>: one file with every chip.
join() {
  local parts=()
  for a in $ARCHS; do parts+=("$ENGINE/$a/$1"); done
  lipo -create "${parts[@]}" -output "$2"
}

step "Engine framework"
FW="$FRAMEWORKS/autocut_engine.framework"
rm -rf "$FW"
mkdir -p "$FW/Versions/A/Resources"
join libautocut_engine.dylib "$FW/Versions/A/autocut_engine"
install_name_tool -id @rpath/autocut_engine.framework/Versions/A/autocut_engine "$FW/Versions/A/autocut_engine"
# The app's Frameworks folder: FFmpeg is there.
install_name_tool -add_rpath @loader_path/../../.. "$FW/Versions/A/autocut_engine"
cat > "$FW/Versions/A/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>autocut_engine</string>
	<key>CFBundleIdentifier</key><string>com.autocut.internal.engine</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>autocut_engine</string>
	<key>CFBundlePackageType</key><string>FMWK</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>12.0</string>
</dict>
</plist>
PLIST
cp -R "$ROOT/engine/assets/fonts" "$FW/Versions/A/Resources/fonts"
cp -R "$ENGINE/$FIRST/licenses" "$FW/Versions/A/Resources/licenses"
if [ -f "$ROOT/engine/assets/asr/libsherpa-onnx-c-api.dylib" ]; then
  mkdir "$FW/Versions/A/Resources/asr"
  find "$ROOT/engine/assets/asr" -maxdepth 1 -type f ! -name '*.dll' ! -name .gitignore \
    -exec cp {} "$FW/Versions/A/Resources/asr/" \;
else
  echo "WARNING: no speech model (engine/tools/fetch_asr.sh): no automatic captions in this app"
fi
ln -sfn A "$FW/Versions/Current"
ln -sfn Versions/Current/autocut_engine "$FW/autocut_engine"
ln -sfn Versions/Current/Resources "$FW/Resources"

for f in "$ENGINE/$FIRST"/lib{av,sw}*.dylib; do
  join "$(basename "$f")" "$FRAMEWORKS/$(basename "$f")"
done

step "Tools"
mkdir -p "$RESOURCES/cli" "$RESOURCES/tools"
DART="$(dirname "$(command -v flutter)")/cache/dart-sdk/bin/dart"
# Dart compiles for the chip it runs on only. The other half comes from
# engine/build/macos-dist/<arch>/autocut-cli when there is one.
"$DART" compile exe --packages=.dart_tool/package_config.json -o "$RESOURCES/cli/autocut-$(uname -m)" \
  packages/autocut_control/bin/autocut.dart
for a in $ARCHS; do
  if [ ! -f "$RESOURCES/cli/autocut-$a" ] && [ -f "$ENGINE/$a/autocut-cli" ]; then
    cp "$ENGINE/$a/autocut-cli" "$RESOURCES/cli/autocut-$a"
  fi
done
cat > "$RESOURCES/cli/autocut" <<'SH'
#!/bin/sh
# The autocut command line tool for the chip of this Mac.
here="$(cd "$(dirname "$0")" && pwd)"
tool="$here/autocut-$(uname -m)"
# Built on an Intel Mac: Apple chips run that one through Rosetta.
[ -x "$tool" ] || tool="$here/autocut-x86_64"
[ -x "$tool" ] || { echo "autocut: this build has no command line tool for $(uname -m)" >&2; exit 1; }
exec "$tool" "$@"
SH
chmod +x "$RESOURCES"/cli/*
if [ -f "$ROOT/third_party/yt-dlp/yt-dlp_macos" ]; then
  cp "$ROOT/third_party/yt-dlp/yt-dlp_macos" "$RESOURCES/tools/"
  chmod +x "$RESOURCES/tools/yt-dlp_macos"
else
  echo "WARNING: no yt-dlp (scripts/fetch-ytdlp.sh): this app cannot import from links"
fi

step "Signing (ad hoc)"
sign() { codesign --force --sign - "$@"; }
# The speech libraries keep the signature they came with: the engine checks
# their size against bundle.json.
if [ -d "$FW/Versions/A/Resources/asr" ]; then codesign --verify "$FW/Versions/A/Resources/asr/"*.dylib; fi
sign "$FRAMEWORKS"/lib{av,sw}*.dylib
sign "$FW/Versions/A"
sign "$RESOURCES"/cli/autocut-*
sign --entitlements "$ROOT/app/macos/Runner/Release.entitlements" "$APP"
codesign --verify --deep --strict "$APP"

step "Checks"
fail=0
# Nothing may point at the machine it was built on.
while IFS= read -r -d '' f; do
  file -b "$f" | grep -q Mach-O || continue
  if otool -L "$f" | tail -n +2 | grep -vE '^\s+(@rpath|@loader_path|@executable_path|/usr/lib|/System)/|:$'; then
    echo "ERROR: $f depends on a file outside the app"; fail=1
  fi
done < <(find "$APP/Contents/Frameworks" "$APP/Contents/MacOS" -type f -print0)
for a in $ARCHS; do
  for f in "$APP/Contents/MacOS/autocut" "$FW/Versions/A/autocut_engine"; do
    lipo "$f" -verify_arch "$a" || { echo "ERROR: $f lacks $a"; fail=1; }
  done
done
[ $fail = 0 ] || exit 1

mkdir -p "$ROOT/dist"
rm -f "$ROOT/dist/Autocut-macOS.zip"
ditto -c -k --keepParent "$APP" "$ROOT/dist/Autocut-macOS.zip"
du -sh "$APP" "$ROOT/dist/Autocut-macOS.zip"
