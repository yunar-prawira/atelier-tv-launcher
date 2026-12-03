#!/bin/bash
# Functional sweep of the launcher: every dock action, the drawer, the long-press menu, edit mode.
# Each step captures a screenshot so the result can be judged without rerunning anything.
# Usage: sh tools/verify-functions.sh
set -u
DEV=${TV:?set TV to your set, e.g. TV=<TV_IP>:5555}
OUT=${OUT:-/tmp/atelier-fn-$(date +%H%M)}
mkdir -p "$OUT"
say() { printf '\n== %s\n' "$*"; }
k() { adb -s $DEV shell input keyevent "$1"; sleep 1.0; }
shot() { adb -s $DEV exec-out screencap -p > "$OUT/$1.png" 2>/dev/null; ls -l "$OUT/$1.png" | awk '{printf "  %-22s %s bytes\n", $9, $5}'; }
resumed() { adb -s $DEV shell dumpsys activity activities 2>/dev/null | grep -m1 -oE 'u0 [a-z0-9._]+/' | sed 's/u0 //'; }
home() { adb -s $DEV shell am start -n com.yunar.atelier/.MainActivity --activity-clear-top >/dev/null 2>&1; sleep 3; }

adb -s $DEV wait-for-device >/dev/null 2>&1 || exit 1
home
say "home row: 6 apps + ALL APPS, labels fitted"
shot 01-home

say "dock: DOWN lands on INPUT, RIGHT walks the five items"
k KEYCODE_DPAD_DOWN;      shot 02-dock-input
k KEYCODE_DPAD_RIGHT;     shot 03-dock-applications
say "APPLICATIONS (OK) must open the drawer"
adb -s $DEV shell input keyevent KEYCODE_DPAD_CENTER; sleep 2.5; shot 04-drawer
APP_COUNT=$(adb -s $DEV shell "dumpsys window | grep -c mCurrentFocus" | tr -d '\r')
k KEYCODE_BACK; sleep 1.5

say "SETTINGS must leave the launcher"
home; k KEYCODE_DPAD_DOWN; k KEYCODE_DPAD_RIGHT; k KEYCODE_DPAD_RIGHT
adb -s $DEV shell input keyevent KEYCODE_DPAD_CENTER; sleep 4
echo "  resumed after SETTINGS: $(resumed)"; shot 05-settings
adb -s $DEV shell input keyevent KEYCODE_BACK; sleep 2; adb -s $DEV shell input keyevent KEYCODE_HOME; sleep 2

say "long press (hold OK) on the first tile must open the app menu"
home
adb -s $DEV shell input keyevent --longpress KEYCODE_DPAD_CENTER; sleep 2; shot 06-longpress
k KEYCODE_BACK; sleep 1

say "EDIT toggles move mode and shows the hint"
home; k KEYCODE_DPAD_DOWN; k KEYCODE_DPAD_RIGHT; k KEYCODE_DPAD_RIGHT; k KEYCODE_DPAD_RIGHT; k KEYCODE_DPAD_RIGHT
adb -s $DEV shell input keyevent KEYCODE_DPAD_CENTER; sleep 2; shot 07-edit-mode
adb -s $DEV shell input keyevent KEYCODE_BACK; sleep 1; home

say "launch the first tile and come back"
adb -s $DEV shell input keyevent KEYCODE_DPAD_CENTER; sleep 5
echo "  resumed after OK: $(resumed)"; shot 08-launched
adb -s $DEV shell input keyevent KEYCODE_BACK; sleep 2; adb -s $DEV shell input keyevent KEYCODE_HOME; sleep 2
echo "artifacts: $OUT"
