# Atelier — a quiet home screen for Android TV / Google TV

An Android TV launcher (~30 KB) that replaces the ad-filled stock home screen, written in plain
Java and built **without Gradle or Android Studio**. It is deliberately boring: a clock, one
row of apps you choose, and a dock with Input / Applications / Settings / Setup / Edit.

Everything here was developed against one specific set — **TCL 43A30 (Smart TV Pro),
Android 11, platform `BeyondTV4`, 2 GB RAM**, driven only by a D-pad remote, reached over
`adb` on a Tailscale network — which is why [`docs/COMPATIBILITY.md`](docs/COMPATIBILITY.md)
separates what is universal from what is vendor-specific. Vendor firmware outranks documentation,
so the quirks in [`docs/DEVICE-NOTES.md`](docs/DEVICE-NOTES.md) are the most valuable part of this
repo.

## What it does

- **Home screen**: clock + date, one justified row of up to 10 apps, no ads, no "recommended" rows.
- **Setup** (dock chip): rename the wordmark, add an app by package name, reset the row to the
  apps compiled into the build. Everything below is reachable with the remote alone.
- **Theme** (dock chip, 2.10): `AUTO` follows the calendar, or pick one by hand — `ATELIER` (the
  everyday champagne look), `FESTIVE` (1 Dec – 2 Jan), `IMLEK` (7 days before Lunar New Year through
  Cap Go Meh) and `17 AGUSTUS` (all of August). Moving the focus previews the look live, OK applies,
  BACK keeps the current one. A hand-picked theme always wins over AUTO. Inside its own dates the
  greeting adds the occasion: `GOOD AFTERNOON · MERRY CHRISTMAS`. Every theme is static — a tint and
  a few shapes drawn once, nothing animates, nothing runs while the screen is idle.
- **Edit**: the `Edit` chip turns the row into a management surface. Press OK on a tile to get
  `Move` / `Remove from home` / `Uninstall`; `Move` shows an on-screen hint and uses left/right,
  OK to drop.
- **Applications**: a full-screen, alphabetically sorted list of everything launchable; hold OK
  on an entry to add it to the home row.
- **Settings / Input** chips: land on the TV's own Settings app and TCL's input panel (Settings
  falls back to `Settings.ACTION_SETTINGS` on other builds instead of doing nothing).
- **Vendor gear key**: an accessibility service catches the remote's gear key (vendor keycode
  `4077`, *not* `KEYCODE_SETTINGS`) from **any** foreground app — single press opens TCL's quick
  panel, double press opens full TV Settings. MENU / GUIDE are deliberately left to the app.
- **Gear key survives a cold boot**: the service that catches the beam is enabled again by the app
  itself, once, on `BOOT_COMPLETED` — this TCL firmware wipes the secure settings on a cold start.
  No watcher, no host, no polling: see `BootReceiver`.
- **Standalone by design** (2.9): no background service, no polling, no socket, no network
  permission. Nothing of ours runs between your button presses. Updates are a deliberate act:
  install the new APK, grant the one permission, done — see *Update* below.
- **Optional — HDMI ARC repair**: for sets whose soundbar sits in CEC standby while the TV keeps the
  route pinned to ARC. This is a *good to have*, not a headline feature: many setups never need it,
  and the fix is intentionally inert unless the link is already broken. Read
  [`docs/AUDIO-ARC.md`](docs/AUDIO-ARC.md) only if sound goes missing after a long sleep.

## What a replicator needs — and what this repo does not contain

You need your **own** TV, your **own** `adb` path to it (USB or network), a JDK, the Android SDK,
and your **own** signing key. Nothing here phones home: the app has no network code, no analytics,
no accounts.

Deliberately absent from this repository and from its git history:

- the author's keystore, any keystore password, and any signed APK;
- device addresses, tailnet names/keys, tokens, shell history, logs or screenshots of the author's
  TV (`STATUS.md`, `apps.txt`, `out/` are gitignored);
- any credential that would let a reader reach someone else's TV. The only paths in the docs are
  placeholders such as `<TV_IP>`.

So: yes, anyone can build and test this on their own set, and nothing they clone gives them access
to the machine or TV it was developed on.

## Reaching the TV: same Wi-Fi, or a VPN

Two setups are supported and both use plain `adb`; pick the one that matches where the agent runs.

**A — agent on the same network** (laptop, home server, Raspberry Pi, Hermes on your own machine):

```sh
# one-time, over USB, to switch the TV's adbd to TCP
adb devices                       # accept the "Allow debugging" prompt on the TV
adb tcpip 5555
adb connect 192.168.1.50:5555     # then unplug USB

# Android 11 wireless debugging (no USB at all):
#   TV: Settings > System > Developer options > Wireless debugging > Pair device with pairing code
sh tools/connect.sh --pair 192.168.1.50:37123 123456
sh tools/connect.sh 192.168.1.50:5555
```

**B — agent somewhere else, over a VPN such as Tailscale** (this is how the reference set was built:
Hermes on a VPS, TV at home):

```sh
# on the TV: install "Tailscale" from the Play Store, sign in to the same tailnet
tailscale status                  # on the agent machine; find the peer whose OS is android
sh tools/connect.sh 100.101.102.103:5555
```

Details that matter for the VPN path:

- Find the TV by `os: android` in `tailscale status` (or `--json`), not by node name — the owner
  renames the node to anything.
- `adb` over TCP goes **offline while the TV sleeps**. Wake the set, then reconnect.
- Tailscale on Android TV is an app, not a boot service: after a reboot nothing is reachable until
  it is started. Since 2.9 the launcher does not start it for you — open Tailscale on the TV when
  you want the set reachable, then close it when you are done.
- Never expose port 5555 to the internet. Either keep it on the LAN or reach it through the tailnet
  and restrict it with ACLs.

Whichever path you use, `sh tools/connect.sh` with no arguments will try mDNS discovery first and
then walk you through the failure ("unauthorized" means the prompt on the TV was not accepted).

## Build

Requirements: JDK 17, Android SDK with `platforms/android-34` and `build-tools/34.x`, and `zip`.
No Gradle, no Android Studio.

First, decide which apps your own TV should show — the row compiled into the APK is the first-run
default:

```sh
cp apps.txt.example apps.txt
adb shell pm list packages | sed 's/^package://' | sort | head -30   # pick yours
$EDITOR apps.txt        # one package per line; leave it empty to start with no tiles
```

Then build:

```sh
export ANDROID_HOME=$HOME/android-sdk
export KEYSTORE_PASS='your-keystore-password'   # required; there is no default
sh build.sh          # -> out/atelier.apk
```

`build.sh` signs with `$KEYSTORE` (default `~/.atelier/key.jks`, created on first run if missing).
The keystore is never stored in this repository: whoever holds it can sign an update the TV will
accept silently, so treat it as the device's identity, not as build output. A new keystore means
`INSTALL_FAILED_UPDATE_INCOMPATIBLE` — uninstalling to fix that also erases the app row.

`build.sh` compiles resources with `aapt2`, Java with `javac`, dexes with `d8`, aligns and signs
with `apksigner`. Version defaults to 1.1 / code 2 — override with `VERSION_NAME` / `VERSION_CODE`.

## Install on the TV

One script does the whole sequence **and verifies each step**:

```sh
sh tools/install.sh <TV_IP> out/atelier.apk
```

It installs, grants `WRITE_SECURE_SETTINGS`, sets the `APP_AUTO_START` appop TCL requires, starts
the app, enables the accessibility service in the order that actually binds on this firmware, sets
it as HOME, then prints `HOME`, `Bound services` and `Crashed services` and exits non-zero with a
specific message if any of them is wrong (a bound check is the difference between "the gear key
works" and "the gear key silently does nothing").

Doing it by hand, the order matters — start the app **before** enabling accessibility:

```sh
adb connect <TV_IP>:5555
adb install -r out/atelier.apk
adb shell pm grant com.yunar.atelier android.permission.WRITE_SECURE_SETTINGS
adb shell cmd appops set com.yunar.atelier APP_AUTO_START allow
adb shell am start -n com.yunar.atelier/.MainActivity
adb shell settings put secure enabled_accessibility_services null
adb shell settings put secure accessibility_enabled 1
adb shell settings put secure enabled_accessibility_services com.yunar.atelier/com.yunar.atelier.AtelierA11y
adb shell cmd package set-home-activity com.yunar.atelier/.MainActivity
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
adb shell dumpsys accessibility | grep -E "Bound services|Crashed services"
```

After a normal `adb install -r` with the same key, permissions and the accessibility binding
usually survive. Verify instead of resetting: `dumpsys accessibility` should list Atelier under
`Bound services`. Only if that line is missing, re-run the three `settings put secure` lines —
clearing them while the app is not running is what makes a TCL set mark the service as crashed.

### Where the app row lives at runtime

```
/sdcard/Android/data/com.yunar.atelier/files/apps.txt      one package per line
/sdcard/Android/data/com.yunar.atelier/files/apps.txt.bak  previous version, kept automatically
/sdcard/Android/data/com.yunar.atelier/files/title.txt     the wordmark (optional)
/sdcard/Android/data/com.yunar.atelier/files/theme.txt     auto | atelier | festive | imlek | merdeka
/sdcard/Android/data/com.yunar.atelier/files/arc.log       ARC evidence, capped at 256 KB (+ arc.log.1)
/sdcard/Android/data/com.yunar.atelier/files/crash.log     every uncaught exception with its stack trace
```

A missing or unreadable `theme.txt` means `auto`; junk in it also means `auto`, never a crash.

Precedence: the on-device file wins; a **missing** file means "first run" and the row compiled into
the APK is used; an **empty** file is a real empty row. Writes are tmp-file + fsync + rename, so a
power cut cannot truncate the row. The file survives `adb install -r` and is deleted by uninstall.

## Removing it

`uninstall` while Atelier is still HOME leaves the TV with no home screen. Use the script, which
re-enables the stock launcher, points HOME back at it, proves that HOME resolves, and only then
offers to remove the package:

```sh
sh tools/uninstall.sh <TV_IP>                  # restore stock launcher, keep the APK
sh tools/uninstall.sh <TV_IP> --uninstall-apk  # restore first, then uninstall
```

By hand, in this order (the stock launcher's activity is `.home.HomeActivity`, not
`.MainActivity`):

```sh
adb shell pm enable com.google.android.apps.tv.launcherx
adb shell pm enable com.google.android.tungsten.setupwraith
adb shell cmd package set-home-activity com.google.android.apps.tv.launcherx/.home.HomeActivity
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
# only when the line above no longer mentions com.yunar.atelier:
adb uninstall com.yunar.atelier
```

## Updating the set (no background anything)

Until 2.9 this project carried a remote-control channel: the launcher dialled out to an operator
machine every 8 seconds, inside a foreground service, so the set stayed reachable after Android
killed `adbd` in deep sleep. **2.9 removes it.** The reasons are worth keeping, because the
temptation to add it back will return:

- it only existed so a *host* could reach the TV; the set itself gains nothing from it;
- it kept a permanent notification on screen and a process the vendor sweeper kept killing;
- it made the launcher's correctness depend on a computer somewhere being awake — and when that
  computer's cron silently lost `adb`, nothing was repaired for days while every check stayed green.

What replaces it, in full:

| Old (≤2.8) | Now (2.9) |
|---|---|
| Foreground service polling a host every 8 s | *nothing* |
| Host cron re-binding the gear key over `adb` every 3 min | `BootReceiver` restores it once per boot, on the device |
| Host cron repairing ARC audio every minute over `adb` | the launcher's own wake/onStart hooks (already shipped) |
| `INTERNET`, `ACCESS_NETWORK_STATE`, `FOREGROUND_SERVICE` | none of them — the APK holds no socket |

So an update is a deliberate act, done when you decide to do it:

```sh
# the TV must be reachable: adb over the LAN, or open Tailscale on the TV first
adb connect <TV_IP>:5555
sh tools/install.sh <TV_IP> out/atelier.apk
```

`tools/install.sh` is the whole update: `install -r`, re-grant `WRITE_SECURE_SETTINGS` (an
`adb install` always drops it), re-assert the auto-start appop, then read the state back off the
device. Nothing needs to stay running afterwards — not on the TV, not on your machine.

**If you subscribe to the tailnet, remember the trade:** with no kick in the app, Tailscale on the
TV is started by you, not by the launcher. Winning that back means reintroducing a launcher that
can take the screen, which is exactly what 2.5–1.6 spent three releases undoing.

## Does it work on other TVs, and with other agents?

Short version: the launcher and the remote channel are portable; the **service layer** is where
vendor firmware shows up. Every piece is flagged **UNIVERSAL**, **TCL** or **UNTESTED** (plausible
elsewhere, never verified on a second brand) in [`docs/COMPATIBILITY.md`](docs/COMPATIBILITY.md),
including what to swap on another set. The HDMI ARC repair is deliberately filed there as optional.

For non-Hermes agents: [`docs/AGENT-PLAYBOOK.md`](docs/AGENT-PLAYBOOK.md) needs only shell access,
image reading, a scratch file and a status file. Nothing in this repo imports an agent API; the
app is stdlib Java and the reference agent host is stdlib Python 3.

The bundled backdrop is `assets/bg.jpg` (1920x1080, packed into the APK and drawn full-bleed with
scrims). It ships with the repo so the home screen looks finished out of the box — replace it with
your own photo, ideally 3840x2160 or larger if your panel is 4K.

## Repo layout

```
src/com/yunar/atelier/MainActivity.java   home screen, pages, key handling
src/com/yunar/atelier/AtelierA11y.java    accessibility service for the vendor gear key
src/com/yunar/atelier/BootReceiver.java   one-shot gear-key restore after a cold boot
src/com/yunar/atelier/Theme.java          seasonal palettes + calendar (pure Java, JVM-tested)
src/com/yunar/atelier/Logs.java           bounded evidence logs + crash.log
res/                                      strings + accessibility service config
AndroidManifest.xml                       permissions, HOME + LEANBACK intent filters
build.sh                                  aapt2 + javac + d8 + zipalign + apksigner
tools/test/                               off-device JVM tests: BootReceiver's repair decision, theme calendar
tools/install.sh, tools/uninstall.sh      verified install / safe removal
tools/*.sh                                read-only diagnostics (storage, CEC audio, wake)
docs/DEVICE-NOTES.md                      the TCL-specific findings, in detail
docs/COMPATIBILITY.md                     UNIVERSAL vs TCL vs UNTESTED, per piece
docs/AUDIO-ARC.md                         optional soundbar repair (not needed by everyone)
docs/AGENT-PLAYBOOK.md                    driving this repo with any AI agent
assets/bg.jpg                             the bundled backdrop (1920x1080)
```

## Versions

Each shipped build has a git tag and a line in [CHANGELOG.md](CHANGELOG.md), so anyone can see what
changed between two versions. Current build: **2.10 (code 21)**.

## Licence

MIT. See [LICENSE](LICENSE).
