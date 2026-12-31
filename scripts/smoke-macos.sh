#!/usr/bin/env bash
# Try the packed macOS app on a CI machine: start it, make a project through
# the control channel, play, take pictures, export, recognise speech.
#
#   smoke-macos.sh <autocut.app> <output folder> [ffprobe]
#
# SMOKE_NO_GPU=1 leaves out the steps that draw (preview, export).
#
# Refuses to run where Autocut already has data: it switches the control
# channel on and leaves a project behind.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$1"
OUT="$2"
PROBE="${3:-}"
DATA="$HOME/Library/Application Support/com.autocut.internal.autocut/Autocut"
[ ! -e "$DATA" ] || { echo "Autocut was used on this Mac: not touching $DATA" >&2; exit 2; }
mkdir -p "$DATA" "$OUT"
OUT="$(cd "$OUT" && pwd)"
echo '{"aiControl.mode":"edit"}' > "$DATA/ui_prefs.json"

# macOS has no `timeout`: every call gets its own limit.
cli() { perl -e 'alarm 150; exec @ARGV' "$APP/Contents/Resources/cli/autocut" "$@"; }
# Low priority: a slow app must not take the CI runner down with it.
nice -n 10 "$APP/Contents/MacOS/autocut" > "$OUT/app.log" 2>&1 &
PID=$!
# Memory of the app every 3 s; stopped above 4 GB, before the machine starves.
memory() { top -l 1 -pid $PID -stats mem 2>/dev/null | tail -1 | tr -d ' +-'; }
( while kill -0 $PID 2>/dev/null; do
    m=$(memory)
    echo "$m" >> "$OUT/memory.txt"
    n=${m//[!0-9]/}
    case "$m" in
      *G) [ "${n:-0}" -lt 4 ] ;;
      *M) [ "${n:-0}" -lt 4096 ] ;;
    esac || { echo "too much memory: $m" >> "$OUT/memory.txt"; kill -9 $PID; }
    sleep 3
  done ) &
finish() {
  code=$?
  [ $code = 0 ] || { echo "--- app.log"; tail -30 "$OUT/app.log"; }
  echo "memory: $(sort -u "$OUT/memory.txt" 2>/dev/null | tr '\n' ' ' | cut -c1-600)"
  kill $PID 2>/dev/null || true
}
trap finish EXIT

for i in $(seq 60); do
  if cli status > "$OUT/status.json" 2>/dev/null; then break; fi
  kill -0 $PID 2>/dev/null || { echo "the app ended"; exit 1; }
  [ "$i" -lt 60 ] || { cat "$OUT/status.json"; echo "the app does not answer"; exit 1; }
  sleep 1
done
echo "status: $(tr -d '\n' < "$OUT/status.json" | cut -c1-400)"

echo "graphics: $(system_profiler SPDisplaysDataType 2>/dev/null | grep -E "Chipset|Metal|VRAM|Vendor" | tr -s ' \n' ' ')"
MEDIA="$ROOT/engine/tests/fixtures/media"
failed=0
# try <name> <longest text to show> <arguments>: one command of the control channel.
try() {
  local name="$1" keep="$2" rc=0
  shift 2
  cli "$@" > "$OUT/$name.json" 2>&1 || rc=$?
  echo "$name ($rc, ${SECONDS}s, $(tail -1 "$OUT/memory.txt" 2>/dev/null)): $(tr -d '\n' < "$OUT/$name.json" | cut -c1-"$keep")"
  [ $rc = 0 ] || failed=1
}
try create 300 create "Smoke" --aspect 9:16
try open 300 open "$(sed -n 's/.*"projectId": *"\([^"]*\)".*/\1/p' "$OUT/create.json" | head -1)"
sleep 2
try import 700 import "$MEDIA/h264_aac_320x180_2s.mp4" "$MEDIA/hevc_opengop_2s.mp4" --to-timeline
sleep 3
try get 700 get
if [ -z "${SMOKE_NO_GPU:-}" ]; then
  try snapshot 400 snapshot --at 0.5,2.5 --size 640 -o "$OUT"
  try seek 200 seek 0.5
  try play 200 play
  sleep 1
  perl -e 'alarm 20; exec @ARGV' screencapture -x -t jpg "$OUT/screen.jpg" || echo "no screen picture"
  sleep 1
  try export 900 export "$OUT/smoke.mp4" --short-side 720 --wait
  [ -s "$OUT/smoke.mp4" ] || { echo "no exported file"; failed=1; }
  if [ -n "$PROBE" ]; then
    "$PROBE" -v error -show_entries stream=codec_name,width,height,nb_frames -of csv=p=0 "$OUT/smoke.mp4" || failed=1
  fi
fi
if [ -d "$APP/Contents/Frameworks/autocut_engine.framework/Resources/asr" ]; then
  try captions 500 captions --wait
fi
if [ -x "$APP/Contents/Resources/tools/yt-dlp_macos" ]; then
  echo "yt-dlp: $(perl -e 'alarm 120; exec @ARGV' "$APP/Contents/Resources/tools/yt-dlp_macos" --version)" || failed=1
fi
kill -0 $PID || { echo "the app ended"; exit 1; }
[ $failed = 0 ] || exit 1
echo "smoke: ok"
