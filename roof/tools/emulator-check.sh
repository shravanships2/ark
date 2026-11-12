#!/usr/bin/env bash
# Installs the built app on the emulator, opens its screens one by one and takes a picture of each.
# The pictures and the app's own messages go to the folder given, which the build pushes to the
# branch shots/roof.   Usage: bash roof/tools/emulator-check.sh <apk> <folder>
set -uo pipefail
apk="$1"; out="$2"
pkg=in.stgreenenergy.roofplanner
mkdir -p "$out"

adb install -r "$apk" || { echo "install failed"; exit 1; }
adb shell pm grant "$pkg" android.permission.CAMERA || true
adb logcat -c || true

# shot <name> <page> [seconds to wait]: opens the page fresh and takes the picture
shot() {
  adb shell am force-stop "$pkg"
  adb shell "am start -W -n $pkg/.MainActivity --es path '$2'" >/dev/null
  sleep "${3:-10}"
  adb exec-out screencap -p > "$out/$1.png"
  echo "picture $1"
}

shot 01-check 'selftest.html?auto=1' 20
if [ -f "$(dirname "$0")/screens.txt" ]; then
  # one screen per line: name, page, seconds
  while read -r name page wait; do
    [ -z "${name:-}" ] && continue
    case "$name" in \#*) continue ;; esac
    shot "$name" "$page" "${wait:-10}"
  done < "$(dirname "$0")/screens.txt"
fi

adb logcat -d -v brief RoofPlanner:V AndroidRuntime:E '*:S' > "$out/app-messages.txt" || true
echo "== the app's own check"
grep -o 'SELFTEST.*' "$out/app-messages.txt" | head -5 || true
echo "== errors"
grep -iE 'AndroidRuntime|Uncaught|TypeError|ReferenceError|SyntaxError' "$out/app-messages.txt" | head -40 || true
ls -la "$out"
