#!/bin/bash
# Deploy Atelier v1.6 to tipi-jadul and verify it on the device.
# Everything here was learned the hard way; see STATUS.md "Catatan operasional".
# Usage: sh tools/deploy-1.6.sh [apk]   (default: out/atelier.apk)
set -u
DEV=100.97.14.61:5555
PKG=com.yunar.atelier
A11Y=$PKG/$PKG.AtelierA11y
APK=${1:-out/atelier.apk}
cd "$(dirname "$0")/.." || exit 1

say() { printf '\n== %s\n' "$*"; }
adb -s $DEV wait-for-device >/dev/null 2>&1

say "install (keeps data: same signing key)"
adb -s $DEV install -r "$APK" || exit 1

say "permissions the update always drops"
adb -s $DEV shell pm grant $PKG android.permission.WRITE_SECURE_SETTINGS
adb -s $DEV shell pm grant $PKG android.permission.REQUEST_DELETE_PACKAGES
adb -s $DEV shell cmd appops set $PKG APP_AUTO_START allow

say "rebind accessibility (service is 'Crashed' and never binds unless rebound in this order)"
adb -s $DEV shell settings put secure enabled_accessibility_services null
adb -s $DEV shell settings put secure accessibility_enabled 1
adb -s $DEV shell settings put secure enabled_accessibility_services $A11Y

say "home + launch"
adb -s $DEV shell am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null

say "verify"
sleep 8
adb -s $DEV shell dumpsys package $PKG | grep -m2 -E 'versionName|versionCode'
V=$(curl -s -m 5 http://127.0.0.1:7392/state | python3 -c 'import json,sys;print(json.load(sys.stdin)["payload"]["state"]["version"])' 2>/dev/null)
echo "link state version: ${V:-unavailable}"
adb -s $DEV shell 'tail -5 /sdcard/Android/data/com.yunar.atelier/files/arc.log'
echo
echo "Expect: version 1.6, no FATAL in logcat, and no new 'kick sent' line."
