#!/bin/bash
# End-to-end check of the launcher on the device: does the remote actually drive it?
# Focus is proven by COLOUR (tools/focus_probe.py) because the accessibility tree lied on this set.
# The physical gear key (code 4077) cannot be injected — that stays a human test.
#
# Usage: sh tools/verify.sh [expect_version]
set -u
DEV=${TV:?set TV to your set, e.g. TV=<TV_IP>:5555}
PKG=com.yunar.atelier
EXPECT=${1:-$(sed -n "s/^VERSION_NAME=//p" "$(dirname "$0")/../build.sh")}
OUT=${OUT:-/tmp/atelier-verify-$(date +%H%M)}
mkdir -p "$OUT"
say() { printf '\n== %s\n' "$*"; }
k() { adb -s $DEV shell input keyevent "$1"; sleep 1.1; }
probe() {
  adb -s $DEV exec-out screencap -p > "$OUT/$1.png" 2>/dev/null
  printf '  %-14s ' "$1"; python3 "$(dirname "$0")/focus_probe.py" "$OUT/$1.png"
}

adb -s $DEV wait-for-device >/dev/null 2>&1 || { echo "!! device unreachable"; exit 1; }

say "version"; adb -s $DEV shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode'
V=$(adb -s $DEV shell dumpsys package $PKG | grep -m1 versionName | sed 's/.*=//' | tr -d '\r')
[ "$V" = "$EXPECT" ] && echo "  on-device version is $EXPECT ✓" || echo "  !! on-device version $V != $EXPECT"
say "home owner"; adb -s $DEV shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -1
say "a11y (gear key path)"; adb -s $DEV shell dumpsys accessibility | grep -E 'Bound services|Crashed services'

say "go home and walk the row"
adb -s $DEV shell am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1
sleep 2.5
probe 01-start
for i in 1 2 3 4 5 6; do k KEYCODE_DPAD_RIGHT; probe "02-right$i"; done
k KEYCODE_DPAD_LEFT; probe 03-left1

say "DOWN must reach the dock's FIRST item (INPUT), then RIGHT walks the dock"
k KEYCODE_DPAD_DOWN;  probe 04-dock-in
k KEYCODE_DPAD_RIGHT; probe 05-dock-right1
k KEYCODE_DPAD_RIGHT; probe 06-dock-right2
k KEYCODE_DPAD_UP;    probe 07-back-to-row

say "the row must scroll to ALL APPS at the far end"
for i in 1 2 3 4 5 6 7 8; do k KEYCODE_DPAD_RIGHT; done
probe 08-row-far-end

say "OK on whatever is focused must launch an app, BACK must come home"
adb -s $DEV shell input keyevent KEYCODE_DPAD_CENTER; sleep 5
adb -s $DEV shell dumpsys activity activities | grep -m1 -oE 'mResumedActivity[^,]*' | sed 's/^/  resumed: /'
probe 09-launched
adb -s $DEV shell input keyevent KEYCODE_BACK; sleep 2
adb -s $DEV shell am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1
sleep 2; probe 10-home-again

say "no crash loop in the log"
adb -s $DEV shell logcat -d -t 400 | grep -c 'buildHome failed' | sed 's/^/  buildHome failures: /'
echo "artifacts: $OUT"
