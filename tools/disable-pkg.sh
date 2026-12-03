#!/bin/sh
# Disable one package: log it on the TV first (so undo works), then disable, then verify.
# Skips PERSISTENT packages, which ignore pm disable-user.
# Usage: sh disable-pkg.sh <serial> <package> [package...]
#
# Two guards, both learned the hard way on Google TV sets (and documented by CleanYourTV, which
# hit them across hundreds of models):
#
#  * setupwraith owns Wi-Fi. A network saved during the first-run wizard belongs to
#    com.google.android.tungsten.setupwraith, and Android deletes that network the moment the
#    package is disabled: the TV drops off Wi-Fi, and adb and the tailnet go with it. Skipped
#    unless the saved network belongs to someone else. FORCE_SETUPWRAITH=1 overrides (Ethernet).
#
#  * HOME guard. After every disable, HOME must still resolve to a real launcher. If it resolves
#    to nothing, to setupwraith's RecoveryActivity, to a vendor FallbackHome or to Settings, the
#    package is re-enabled on the spot. A TV with no usable HOME is a dead TV.
D="$1"; shift
[ -n "$D" ] && [ -n "${1:-}" ] || { echo "usage: sh disable-pkg.sh <serial> <pkg>..." >&2; exit 1; }
LOG=/data/local/tmp/tvhome-disabled.txt
SETUP=com.google.android.tungsten.setupwraith
st() { adb -s "$D" shell "$@" </dev/null 2>&1 | tr -d '\r'; }

home_now() {
  st cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -1
}

home_usable() {
  case "$1" in
    ""|*"No activity found"*) return 1 ;;
    "$SETUP"/*|com.android.tv.settings/*|com.android.settings/*|com.android.provision/*) return 1 ;;
    */*FallbackHome) return 1 ;;
  esac
  return 0
}

# setupwraith first: with it still enabled, its RecoveryActivity takes HOME the moment the stock
# launcher goes, and the HOME guard would (correctly) undo that. Same order DEVICE-NOTES.md gives.
PKGS=""
for p in "$@"; do [ "$p" = "$SETUP" ] && PKGS="$p"; done
for p in "$@"; do [ "$p" = "$SETUP" ] || PKGS="$PKGS $p"; done

rc=0
for p in $PKGS; do
  flags=$(st "dumpsys package $p 2>/dev/null | sed -n '/pkgFlags=\[/{p;q;}'")
  if [ -z "$flags" ]; then echo "SKIP  $p (not installed)"; continue; fi
  case "$flags" in
    *PERSISTENT*) echo "SKIP  $p (PERSISTENT — Android restarts it anyway)"; continue ;;
  esac
  if st "pm list packages -d" | grep -Fqx "package:$p"; then echo "ALREADY OFF $p"; continue; fi

  if [ "$p" = "$SETUP" ] && [ -z "${FORCE_SETUPWRAITH:-}" ]; then
    owners=$(st "dumpsys wifi" | grep -o 'cname=[^ ]*' || true)
    if [ -z "$owners" ] && ! st "dumpsys wifi" | grep -q .; then
      echo "SKIP  $p (could not read dumpsys wifi to see who owns the saved network)"; rc=1; continue
    fi
    if printf '%s\n' "$owners" | grep -q setupwraith; then
      echo "SKIP  $p (it owns the saved Wi-Fi network; disabling it deletes that network and takes"
      echo "      the TV offline. Forget the network and join it again in Settings, then retry, or"
      echo "      set FORCE_SETUPWRAITH=1 if the TV is on Ethernet)"
      rc=1; continue
    fi
  fi

  before=$(home_now)
  st "echo $p >> $LOG" || { echo "SKIP  $p (could not write undo log)"; rc=1; continue; }
  st "pm disable-user --user 0 $p" >/dev/null 2>&1
  if ! st "pm list packages -d" | grep -Fqx "package:$p"; then
    echo "FAIL  $p (still enabled)"
    st "sed -i '/^$p\$/d' $LOG" >/dev/null 2>&1
    rc=1; continue
  fi

  after=$(home_now)
  if ! home_usable "$after"; then
    st "pm enable $p" >/dev/null 2>&1
    st "sed -i '/^$p\$/d' $LOG" >/dev/null 2>&1
    echo "UNDO  $p (HOME went from '$before' to '${after:-nothing}'; re-enabled. Install Atelier"
    echo "      as HOME first (tools/install.sh); if HOME fell to setupwraith, disable $SETUP first)"
    rc=1; continue
  fi
  echo "OFF   $p"
done
exit $rc
