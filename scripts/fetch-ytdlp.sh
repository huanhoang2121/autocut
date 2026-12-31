#!/usr/bin/env bash
# Gets the pinned yt-dlp for the macOS build (F-062, ADR-007); both chips.
# Keep the version the same as in fetch-ytdlp.ps1.
set -euo pipefail
VERSION=2026.12.12
SHA256=1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/third_party/yt-dlp"
check() { echo "$SHA256  $1" | shasum -a 256 -c --status 2>/dev/null; }
if check "$DIR/yt-dlp_macos"; then echo "yt-dlp $VERSION is there already."; exit 0; fi
mkdir -p "$DIR"
curl -fL --retry 3 -o "$DIR/yt-dlp_macos.new" "https://github.com/yt-dlp/yt-dlp/releases/download/$VERSION/yt-dlp_macos"
check "$DIR/yt-dlp_macos.new" || { rm -f "$DIR/yt-dlp_macos.new"; echo "The checksum does not match; nothing was installed." >&2; exit 1; }
chmod +x "$DIR/yt-dlp_macos.new"
mv "$DIR/yt-dlp_macos.new" "$DIR/yt-dlp_macos"
echo "yt-dlp $VERSION -> $DIR/yt-dlp_macos"
