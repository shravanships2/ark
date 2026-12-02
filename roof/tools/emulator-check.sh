#!/usr/bin/env bash
# Installs the built app on the emulator, opens its screens one by one and takes a picture of each.
# The pictures and the app's own messages go to the folder given, which the build pushes to the
# branch shots/roof.   Usage: bash roof/tools/emulator-check.sh <apk> <folder>
set -uo pipefail
apk="$1"; out="$2"
pkg=in.stgreenenergy.roofplanner
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$out"
: > "$out/app-messages.txt"
: > "$out/phone-log.txt"

# adb reads from the keyboard unless told not to; inside a loop that would swallow the list of screens
sh() { adb shell "$@" < /dev/null; }
messages() { adb logcat -d -v brief RoofPlanner:V AndroidRuntime:E '*:S' < /dev/null 2>/dev/null; }
# what the phone itself says went wrong with the app, if anything (a crash, a process closed)
trouble() {
  adb logcat -d -v brief '*:W' < /dev/null 2>/dev/null | grep -iE "roofplanner|Fatal signal|DEBUG   |lowmemorykiller|chromium.*(crash|gone|fatal)|RenderProcess" | grep -viE "RoofPlanner\(|avc: |Choreographer|hiddenapi|InputManager-JNI|inset control|dispatchAppVisibility" | tail -20
  # why the phone closed an app, when it did (short of memory, not answering, a fault)
  adb logcat -d -v brief ActivityManager:I lmkd:I lowmemorykiller:I libc:F DEBUG:F '*:S' < /dev/null 2>/dev/null | grep -iE "Killing|kill .*roofplanner|lmkd|Fatal signal|ANR in|backtrace|#0[0-9] pc" | grep -v "stop in.stgreenenergy" | tail -14
  echo "alive: $(sh pidof "$pkg" | tr -d '\r') | $(sh cat /proc/meminfo | grep -E 'MemAvailable' | tr -s ' ')"
}

adb install -r "$apk" < /dev/null || { echo "install failed"; exit 1; }
sh pm grant "$pkg" android.permission.CAMERA || true
# the phone's own "not responding" boxes would cover the pictures (an emulator with no graphics
# chip is slow enough to raise them for its own screens); keep them off
sh settings put global hide_error_dialogs 1 || true
# a phone that has just started still shuffles its home screen; let it settle
sleep 15
sh input keyevent 3
sleep 2

# shot <name> <page> [seconds to wait after the page says it is drawn]
shot() {
  messages >> "$out/app-messages.txt"
  adb logcat -c < /dev/null || true
  sh am force-stop "$pkg"
  sh "am start -W -n $pkg/.MainActivity --es path '$2'" > /dev/null
  local pid; pid="$(sh pidof "$pkg" | tr -d '\r' | awk '{print $1}')"
  # the page says when it is on the screen and done (3D is slow on an emulator, which has no graphics
  # chip); only this start of the app counts, not a line left from the one before
  local said=no
  for _ in $(seq 1 90); do
    if messages | grep -E "\( *${pid:-x}\): (ROOFAPP drawn|SELFTEST)" > /dev/null; then said=yes; break; fi
    sleep 1
  done
  sleep "${3:-3}"
  { echo "== $1 (app $pid, drawn: $said)"; trouble; } >> "$out/phone-log.txt"
  # in front? A phone settling after its start can push the home screen over the app once
  local focus; focus="$(sh dumpsys window 2>/dev/null | grep -E 'mCurrentFocus' | tr -d '\r')"
  if ! echo "$focus" | grep -q "$pkg"; then
    echo "not in front ($focus), brought back" | tee -a "$out/phone-log.txt"
    sh "am start -n $pkg/.MainActivity" > /dev/null
    sleep 5
  fi
  adb exec-out screencap -p < /dev/null > "$out/$1.png"
  echo "picture $1"
}

shot 01-check 'selftest.html?auto=1' 3
# one screen per line: name, page, seconds
while read -r name page wait; do
  [ -z "${name:-}" ] && continue
  case "$name" in \#*) continue ;; esac
  shot "$name" "$page" "${wait:-3}"
done < "$here/screens.txt"

# the phone's Back button, on the last screen (tracing): first it ends the tracing, then it leaves
# the plan for the list of plans
sh input keyevent 4; sleep 4; adb exec-out screencap -p < /dev/null > "$out/17-back-ends-tracing.png"
sh input keyevent 4; sleep 6; adb exec-out screencap -p < /dev/null > "$out/18-back-leaves-the-plan.png"
# a finger sliding the 3D view, then two fingers would turn it (the emulator has one finger)
shot 19-before-slide 'index.html?demo=1' 3
sh input swipe 300 1100 700 1250 400; sleep 6; adb exec-out screencap -p < /dev/null > "$out/20-after-slide.png"

messages >> "$out/app-messages.txt"
echo "== the app's own check"
grep -o 'SELFTEST.*' "$out/app-messages.txt" | head -3 | cut -c1-1200 || true
echo "== errors"
grep -iE 'AndroidRuntime|Uncaught|TypeError|ReferenceError|SyntaxError|ROOFAPP (error|failed|rejection)|evaluate failed' "$out/app-messages.txt" | head -40 || true
echo "== starts and screens drawn"
grep -c 'ROOFAPP ready' "$out/app-messages.txt" || true
grep -c 'ROOFAPP drawn' "$out/app-messages.txt" || true
ls -la "$out"
