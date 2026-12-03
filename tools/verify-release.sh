#!/bin/bash
# Ad-hoc release gate (NOT a project test suite — this repo has none). Reads the expected
# version from build.sh, so it keeps working for every release instead of pinning one number.
# Proves the three things that were actually changed: home row = 6 apps + door, labels no longer
# clipped vertically/horizontally, and the remote keys that used to be hijacked now pass through.
set -u
R=$(cd "$(dirname "$0")/.." && pwd)
D=${TV:?set TV to your set, e.g. TV=<TV_IP>:5555}
SRC=$R/src/com/yunar/atelier/MainActivity.java
WANT=$(sed -n "s/^VERSION_NAME=\(.*\)/\1/p" $R/build.sh | tr -d "\r")
CODE=$(sed -n "s/^VERSION_CODE=\(.*\)/\1/p" $R/build.sh | tr -d "\r")
pass=0; fail=0
ok()   { pass=$((pass+1)); printf '  PASS %s\n' "$1"; }
bad()  { fail=$((fail+1)); printf '  FAIL %s\n' "$1"; }
chk()  { if [ "$2" = "$3" ]; then ok "$1 ($2)"; else bad "$1 (want $3, got $2)"; fi; }

echo "== source invariants"
chk "home row capped at 6 + door"  "$(grep -c 'MAX_ROW = 6;' $SRC)" 1
chk "label fitted by real TextView" "$(grep -c 'private void fitLabel(TextView tv' $SRC)" 1
chk "no ellipsis on labels"         "$(grep -c 'tv.setEllipsize(null);' $SRC)" 2
chk "tile box tall enough"          "$(grep -c 'new LinearLayout.LayoutParams(width, px(170))' $SRC)" 1
chk "DOWN pinned to first dock item" "$(grep -c 'setNextFocusDownId(dockFirstId)' $SRC)" 2
chk "MENU/GUIDE/INFO handed to app"  "$(grep -A4 'case KeyEvent.KEYCODE_INFO:' $SRC | grep -c 'super.onKeyDown')" 1

echo "== 2.9: standalone (no background anything)"
MAN=$R/AndroidManifest.xml
BT0=$(ls -d "${ANDROID_HOME:-$HOME/android-sdk}"/build-tools/* | sort -V | tail -1)
# Check the BUILT APK for permissions, not the manifest text: the manifest carries a comment
# naming the removed permissions, and grepping prose proves nothing about what ships.
PERMS=$($BT0/aapt2 dump permissions "$R/out/atelier.apk" 2>/dev/null)
has_perm() { echo "$PERMS" | grep -q "name='$1'" && echo 1 || echo 0; }
chk "apk: no INTERNET"            "$(has_perm android.permission.INTERNET)" 0
chk "apk: no ACCESS_NETWORK_STATE" "$(has_perm android.permission.ACCESS_NETWORK_STATE)" 0
chk "apk: no FOREGROUND_SERVICE"  "$(has_perm android.permission.FOREGROUND_SERVICE)" 0
chk "apk: RECEIVE_BOOT_COMPLETED" "$(has_perm android.permission.RECEIVE_BOOT_COMPLETED)" 1
chk "BOOT_COMPLETED declared"     "$(grep -c 'android.intent.action.BOOT_COMPLETED' $MAN)" 1
chk "BootReceiver declared"       "$(grep -c 'name=".BootReceiver"' $MAN)" 1
chk "only one <service> element"  "$(grep -c '^ *<service$' $MAN)" 1
chk "no VPN kick left in code"    "$(grep -c 'maybeKickVpn\|vpnUp\|startControlService' $SRC)" 0
chk "no socket code in sources"   "$(grep -rl 'HttpURLConnection' $R/src | wc -l)" 0

echo "== 2.9: boot repair decision (off-device)"
if sh "$R/tools/test/run.sh" >/tmp/bootplan.out 2>&1; then ok "BootReceiver plan tests"; else bad "BootReceiver plan tests"; tail -5 /tmp/bootplan.out; fi


echo "== build + signature"
BT=$(ls -d "${ANDROID_HOME:-$HOME/android-sdk}"/build-tools/* | sort -V | tail -1)
if $BT/apksigner verify --print-certs "$R/out/atelier.apk" >/dev/null 2>&1; then ok "apk signature valid"; else bad "apk signature"; fi
VN=$($BT/aapt2 dump badging "$R/out/atelier.apk" 2>/dev/null | head -1 | grep -oE "versionName='[^']+'" | cut -d"'" -f2)
chk "apk versionName" "$VN" "$WANT"

echo "== device state"
timeout 20 adb -s $D wait-for-device >/dev/null 2>&1 || { echo "  BLOCKER: TV unreachable"; exit 2; }
chk "installed versionName" "$(adb -s $D shell dumpsys package com.yunar.atelier | tr -d '\r' | sed -n 's/.*versionName=//p' | head -1)" "$WANT"
chk "ATEILER owns HOME" "$(adb -s $D shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tr -d '\r' | tail -1)" "com.yunar.atelier/.MainActivity"
chk "a11y service bound" "$(adb -s $D shell dumpsys accessibility | tr -d '\r' | grep -c 'label=Atelier')" 1

echo "== live screen: labels inside their slots, glyph bottoms not chopped"
adb -s $D shell input keyevent KEYCODE_HOME; sleep 3
IMG=/tmp/hv-home.png
adb -s $D exec-out screencap -p > $IMG 2>/dev/null
python3 - "$IMG" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB"); w,h = im.size; px = im.load()
SLOT, GAP, PAD, TOP, BOT = 158, 34, 88, 880, 966
rows=[]; cols=[]
for y in range(TOP, BOT):
    for x in range(w):
        r,g,b = px[x,y]
        if r>200 and g>195 and b>185:
            rows.append(y); cols.append(x)
if not rows:
    print("  FAIL no label pixels found"); raise SystemExit(1)
# 1) horizontal: every label must sit inside its own slot with margin
bad=0
for i in range(7):
    left, right = PAD+i*(SLOT+GAP), PAD+i*(SLOT+GAP)+SLOT
    xs=[x for x in range(max(0,left-8), min(w,right+8)) if any(px[x,y][0]>200 and px[x,y][1]>195 and px[x,y][2]>185 for y in range(TOP,BOT))]
    if xs and not (min(xs) > left+1 and max(xs) < right-1): bad+=1
print("  %s labels inside slot bounds (%d/7 clean)" % ("PASS" if bad==0 else "FAIL", 7-bad))
# 2) vertical: the text band must END with rows of decreasing width (rounded glyph bottoms),
#    not with a hard horizontal cut where width stays flat right up to a container edge.
widths={}
for y in rows:
    xs=[x for x in range(w) if px[x,y][0]>200 and px[x,y][1]>195 and px[x,y][2]>185]
    widths[y]=max(xs)-min(xs) if xs else 0
last=sorted(widths)[-1]; prev=sorted(widths)[-2]
# a clipped baseline shows the maximum width on the very last row of the band
peak=max(widths.values()); tail=[widths[y] for y in sorted(widths)[-3:]]
clean = not (tail[-1] >= peak*0.92)
print("  %s glyph bottoms end softly (last rows %s vs peak %d)" % ("PASS" if clean else "FAIL", tail, peak))
PY

echo "== remote contracts"
res() { adb -s $D shell "dumpsys activity activities | grep -m1 -oE 'u0 [a-z0-9._/]+'" 2>/dev/null | tr -d '\r'; }
BEFORE=$(res)
for K in KEYCODE_INFO KEYCODE_MENU KEYCODE_GUIDE; do adb -s $D shell input keyevent $K; sleep 1; done
AFTER=$(res)
if [ "$BEFORE" = "$AFTER" ]; then ok "MENU/GUIDE/INFO do not reroute ($AFTER)"; else bad "key passthrough ($BEFORE -> $AFTER)"; fi
MU=$(adb -s $D shell "dumpsys audio | grep -m1 'Muted:'" | tr -d '\r ' | cut -d: -f2)
adb -s $D shell input keyevent KEYCODE_VOLUME_MUTE; sleep 1
MU2=$(adb -s $D shell "dumpsys audio | grep -m1 'Muted:'" | tr -d '\r ' | cut -d: -f2)
[ "$MU" != "$MU2" ] && ok "mute reaches the system ($MU -> $MU2)" || bad "mute did not change ($MU)"
adb -s $D shell input keyevent KEYCODE_VOLUME_MUTE; sleep 1

echo
echo "ad-hoc verification for $WANT (code $CODE): $pass passed, $fail failed"
[ $fail -eq 0 ] || exit 1
