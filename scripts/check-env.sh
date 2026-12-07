#!/usr/bin/env bash
# Kiem tra moi truong dev Autocut tren macOS (CHI DOC, khong cai dat gi).
# In bang: Cong cu | Trang thai (OK / THIEU / CANH BAO / TUY CHON) | Phien ban | Ghi chu.
# Chay: bash scripts/check-env.sh [--flutter-doctor]
set -u

FLUTTER_DOCTOR=0
[ "${1:-}" = "--flutter-doctor" ] && FLUTTER_DOCTOR=1

ROWS=()
MISSING=0
WARN=0

row() { # name status version note
  ROWS+=("$1|$2|$3|$4")
  case "$2" in
    THIEU) MISSING=$((MISSING + 1)) ;;
    "CANH BAO") WARN=$((WARN + 1)) ;;
  esac
}

first_line() { "$@" 2>&1 | sed -n '/[^[:space:]]/{p;q;}' | tr -d '\r'; }

check_tool() { # name exe "version args" note [optional]
  local name="$1" exe="$2" args="$3" note="$4" opt="${5:-}"
  local p
  if p="$(command -v "$exe" 2>/dev/null)"; then
    # shellcheck disable=SC2086
    row "$name" "OK" "$(first_line "$p" $args)" "$p"
  else
    if [ -n "$opt" ]; then row "$name" "TUY CHON" "" "$note"; else row "$name" "THIEU" "" "$note"; fi
  fi
}

# --- He dieu hanh / phan cung ---
if [ "$(uname -s)" != "Darwin" ]; then
  echo "Canh bao: script nay viet cho macOS; dang chay tren $(uname -s)." >&2
fi
OSV="$(sw_vers -productVersion 2>/dev/null || uname -r)"
row "macOS" "OK" "$OSV ($(uname -m))" ""
CHIP="$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo '?')"
row "CPU" "OK" "$CHIP" "$(sysctl -n hw.ncpu 2>/dev/null) luong"
RAM_GB=$(( $(sysctl -n hw.memsize 2>/dev/null || echo 0) / 1073741824 ))
if [ "$RAM_GB" -ge 16 ]; then row "RAM" "OK" "${RAM_GB} GB" ""; else row "RAM" "CANH BAO" "${RAM_GB} GB" "De xuat >= 16 GB"; fi
FREE_GB=$(df -g / 2>/dev/null | awk 'NR==2{print $4}')
FREE_GB=${FREE_GB:-0}
if [ "$FREE_GB" -ge 80 ]; then st="OK"; elif [ "$FREE_GB" -ge 40 ]; then st="CANH BAO"; else st="THIEU"; fi
row "O dia /" "$st" "trong ${FREE_GB} GB" "Can ~80-100 GB (Xcode + simulator + Android + FFmpeg)"
if [ "$(uname -m)" = "arm64" ]; then
  if /usr/bin/pgrep -q oahd 2>/dev/null; then row "Rosetta 2" "OK" "" "";
  else row "Rosetta 2" "TUY CHON" "" "softwareupdate --install-rosetta (mot so cong cu x86 can)"; fi
fi

# --- Xcode ---
if XP="$(xcode-select -p 2>/dev/null)"; then
  row "xcode-select" "OK" "" "$XP"
  if [[ "$XP" == *CommandLineTools* ]]; then
    row "Xcode (app)" "THIEU" "" "Chi co Command Line Tools; can Xcode day du tu App Store, roi: sudo xcode-select -s /Applications/Xcode.app"
  else
    row "Xcode (app)" "OK" "$(xcodebuild -version 2>/dev/null | tr '\n' ' ')" ""
    if xcodebuild -license check >/dev/null 2>&1; then row "Xcode license" "OK" "" "";
    else row "Xcode license" "CANH BAO" "" "sudo xcodebuild -license accept"; fi
    SIMS=$(xcrun simctl list runtimes 2>/dev/null | grep -c '^iOS')
    if [ "$SIMS" -gt 0 ]; then row "iOS Simulator runtime" "OK" "$SIMS runtime" "";
    else row "iOS Simulator runtime" "THIEU" "" "xcodebuild -downloadPlatform iOS"; fi
  fi
else
  row "Xcode" "THIEU" "" "Cai Xcode tu App Store"
fi

# --- Cong cu chung ---
check_tool "Homebrew" brew "--version" "https://brew.sh"
check_tool "Git" git "--version" "brew install git"
check_tool "GitHub CLI" gh "--version" "brew install gh" opt
check_tool "Python 3" python3 "--version" "brew install python"
check_tool "CMake" cmake "--version" "brew install cmake"
check_tool "Ninja" ninja "--version" "brew install ninja"
check_tool "pkg-config" pkg-config "--version" "brew install pkg-config"
check_tool "NASM" nasm "-v" "brew install nasm (chi can khi build FFmpeg x86_64)" opt
check_tool "CocoaPods" pod "--version" "brew install cocoapods"
check_tool "7-Zip" 7zz "" "brew install sevenzip" opt
check_tool "create-dmg" create-dmg "--version" "brew install create-dmg (dong goi DMG)" opt

# --- Flutter / Dart ---
check_tool "Flutter" flutter "--version" "Xem docs/05-devops/setup.md"
check_tool "Dart" dart "--version" "Di kem Flutter SDK"

# --- Java / Android ---
check_tool "Java" java "-version" "Dung JBR cua Android Studio hoac brew install --cask zulu@17"
if [ -n "${JAVA_HOME:-}" ] && [ -d "${JAVA_HOME}" ]; then row "JAVA_HOME" "OK" "$JAVA_HOME" ""; else row "JAVA_HOME" "CANH BAO" "" "Gradle can JDK 17+"; fi
if [ -d "/Applications/Android Studio.app" ]; then row "Android Studio" "OK" "" "/Applications/Android Studio.app"; else row "Android Studio" "THIEU" "" "brew install --cask android-studio"; fi
SDK=""
for d in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk"; do
  if [ -n "$d" ] && [ -d "$d" ]; then SDK="$d"; break; fi
done
if [ -n "$SDK" ]; then
  row "Android SDK" "OK" "" "$SDK"
  NDK=$(ls "$SDK/ndk" 2>/dev/null | tr '\n' ' ')
  if [ -n "$NDK" ]; then row "Android NDK" "OK" "$NDK" ""; else row "Android NDK" "THIEU" "" "SDK Manager > NDK (Side by side)"; fi
  if [ -x "$SDK/platform-tools/adb" ]; then row "adb" "OK" "$(first_line "$SDK/platform-tools/adb" version)" ""; else row "adb" "THIEU" "" "SDK Manager > Platform-Tools"; fi
else
  row "Android SDK" "THIEU" "" "Cai qua Android Studio"
  row "Android NDK" "THIEU" "" ""
fi

# --- In ket qua ---
printf '%-24s | %-9s | %-50s | %s\n' "Cong cu" "Trang thai" "Phien ban" "Ghi chu"
printf '%s\n' "------------------------------------------------------------------------------------------------------------"
for r in "${ROWS[@]}"; do
  IFS='|' read -r a b c d <<< "$r"
  printf '%-24s | %-9s | %-50.50s | %s\n' "$a" "$b" "$c" "$d"
done
echo
echo "Tong ket: $MISSING muc THIEU, $WARN muc CANH BAO."

if [ "$FLUTTER_DOCTOR" = "1" ] && command -v flutter >/dev/null 2>&1; then
  echo; echo "===== flutter doctor -v ====="
  flutter doctor -v
fi
exit 0
