#!/bin/sh
# Deploy Atelier 2.9 to a TV reachable over adb, then read the result back off the device.
#
# This is the WHOLE update path since 2.9. There is no daemon, no watchdog and nothing to leave
# running: the launcher repairs its own gear key once per boot (BootReceiver), and ARC is handled by
# the launcher's own wake hooks. If you are updating over a tailnet, open Tailscale on the TV first —
# the launcher no longer starts it for you.
#
# Usage: sh tools/deploy-2.9.sh <TV_IP[:PORT]> [path/to/atelier.apk]
set -u
TV=${1:?usage: deploy-2.9.sh <TV_IP[:PORT]> [apk]}
DEV="$TV"
case "$TV" in *:*) ;; *) DEV="$TV:5555" ;; esac
PKG=com.yunar.atelier
A11Y=$PKG/$PKG.AtelierA11y
APK=${2:-out/atelier.apk}
cd "$(dirname "$0")/.." || exit 1

say() { printf '\n== %s\n' "$*"; }
die() { echo "FAILED: $*" >&2; exit 1; }

[ -f "$APK" ] || die "APK not found: $APK (run sh build.sh)"

say "connect $DEV"
timeout 30 adb connect "$DEV" >/dev/null 2>&1 || true
adb -s "$DEV" get-state 2>/dev/null | grep -qx device \
  || die "adb cannot reach $DEV — wake the TV, open Tailscale if you use it, or accept the debug prompt"

say "install -r (same signing key keeps the app row)"
adb -s "$DEV" install -r "$APK" | grep -q Success || die "install failed (signature mismatch?)"

say "permissions an install always drops"
adb -s "$DEV" shell pm grant $PKG android.permission.WRITE_SECURE_SETTINGS \
  || die "pm grant WRITE_SECURE_SETTINGS failed (gear key + ARC re-arm need it)"
adb -s "$DEV" shell cmd appops set $PKG APP_AUTO_START allow \
  || echo "warn: APP_AUTO_START appop refused (a11y may not bind on TCL)"

say "start the app BEFORE touching accessibility (order matters on TCL)"
adb -s "$DEV" shell am start -n $PKG/.MainActivity >/dev/null
sleep 3

say "seed the receiver's 'seen healthy' flag"
# BootReceiver only repairs a service it has observed working, so that an opt-out is never
# overridden. Opening the app with the service already enabled sets that flag.
if adb -s "$DEV" shell dumpsys accessibility | grep -q "AtelierA11y"; then
  echo "service already enabled — flag will be set on first launch"
else
  adb -s "$DEV" shell settings put secure enabled_accessibility_services null
  adb -s "$DEV" shell settings put secure accessibility_enabled 1
  adb -s "$DEV" shell settings put secure enabled_accessibility_services $A11Y
  sleep 3
  adb -s "$DEV" shell am start -n $PKG/.MainActivity >/dev/null
  sleep 2
fi

say "verify from the device"
V=$(adb -s "$DEV" shell dumpsys package $PKG | tr -d '\r' | grep -m1 versionName)
HOME_NOW=$(adb -s "$DEV" shell cmd package resolve-activity --brief -a android.intent.action.MAIN \
  -c android.intent.category.HOME | tr -d '\r' | tail -1)
ENABLED=$(adb -s "$DEV" shell dumpsys accessibility | grep -m1 "Enabled services" | tr -d '\r')
BOUND=$(adb -s "$DEV" shell dumpsys accessibility | grep -m1 "Bound services" | tr -d '\r')
PROCS=$(adb -s "$DEV" shell "ps -A | grep $PKG | grep -c ." | tr -d '\r')

echo "version      : ${V:-unknown}"
echo "HOME         : ${HOME_NOW:-unknown}"
echo "a11y enabled : ${ENABLED:-unknown}"
echo "a11y bound   : ${BOUND:-unknown}"
echo "our processes: ${PROCS:-?}"

echo "$HOME_NOW" | grep -q "$PKG" || die "HOME is not $PKG"
echo "$ENABLED" | grep -q "$A11Y" || echo "warn: accessibility not enabled — gear key will not work until you toggle it once"
case "$BOUND" in *"{}"*) echo "warn: a11y enabled but not bound (restart the app, then re-toggle)";; esac

say "no background service"
adb -s "$DEV" shell dumpsys activity services $PKG 2>/dev/null | tr -d '\r' | grep -i "ControlService" \
  && echo "warn: the old foreground service is still listed — this APK did not replace it" \
  || echo "ok: no ControlService, nothing of ours runs in the background"

echo
echo "Done. Nothing needs to keep running — not here, not on the TV."
