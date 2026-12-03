#!/bin/sh
# Off-device test for the boot-time gear-key repair.
#
# The TV is unreachable most of the time on purpose (2.9 has no remote channel), so the part of
# BootReceiver that must never be wrong — "is this the boot wipe, or did the owner switch my
# service off?" — is proven here on the JVM against the real compiled class, using android.jar only
# as a compile-time stub. No device, no emulator.
#
# Run: sh tools/test/run.sh
set -eu
cd "$(dirname "$0")/../.."

if [ -z "${JAVA_HOME:-}" ]; then
  for j in /usr/lib/jvm/java-17-openjdk-amd64 /opt/homebrew/opt/openjdk@17 /usr/lib/jvm/java-17*; do
    [ -d "$j" ] && JAVA_HOME=$j && break
  done
fi
[ -n "${JAVA_HOME:-}" ] || { echo "JDK 17 not found; set JAVA_HOME." >&2; exit 1; }
export PATH="$JAVA_HOME/bin:$PATH"

SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/android-sdk}}
JAR=$SDK/platforms/android-34/android.jar
[ -f "$JAR" ] || { echo "Android SDK platform-34 missing (set ANDROID_HOME)." >&2; exit 1; }

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

javac -nowarn -source 8 -target 8 -bootclasspath "$JAR" -encoding UTF-8 -d "$OUT" \
  src/com/yunar/atelier/BootReceiver.java \
  src/com/yunar/atelier/Theme.java \
  tools/test/com/yunar/atelier/BootPlanTest.java \
  tools/test/com/yunar/atelier/ThemeTest.java 2>&1 | grep -v '^Note:' || true

# android.jar is a stub: the test only touches pure helpers, never an android.* call.
java -cp "$OUT:$JAR" com.yunar.atelier.BootPlanTest
java -cp "$OUT:$JAR" com.yunar.atelier.ThemeTest
