# Changelog

Every shipped build is a git tag (`git tag --list`), and the matching APK version is what the
launcher reports in Settings → Apps. Version format: `versionName (versionCode)`.

## 2.12 — 2026-12-14 · code 23

**ALL APPS opens with a highlight, and the row can hold eight.**

- Fixed: the drawer opened with no focus ring and a dead D-pad (only DOWN worked, and it jumped to
  the last row). Cause: the page's own `FrameLayout` and the wrapping `ScrollView` are both
  focusable, so `focusFirstIn` handed the first focus request to a container. The drawer now passes
  its first app tile to `openPage(view, initialFocus)`, the `ScrollView` is `setFocusable(false)`,
  and `focusFirstIn` walks depth-first so a leaf always outranks the container holding it.
- Fixed: "Row is full" was counted from the row *file*, not from what renders, so a package that is
  no longer installed made every add request fail on a row that looked empty. The gate and the slot
  maths now use `rowUsed()`, which counts only packages that can still draw a card.
- `MAX_ROW` 7 → 8: the owner's row is Netflix, YouTube, Prime Video, HBO Max, Vidio, Disney+,
  Spotify, ION TV. Nine slots (8 × 158 + 8 × 34 = 1694 px) still fit inside the 1744 px track, so
  the cards keep their size and `ALL APPS` is not clipped.

## 2.11 — 2026-12-14 · code 22

**Home row holds seven apps.**

- `MAX_ROW` 6 → 7: the row now shows seven apps plus the `ALL APPS` door. Tile width is still
  capped at 158 px, so eight slots (7 × 158 + 7 × 34 gap = 1502 px) fit inside the 1744 px track
  without shrinking the cards or clipping `ALL APPS`.
- Nothing else moved: same dock, same themes, same gear-key remap, same row file. An existing row
  with more than seven entries keeps its order — the eighth and later simply live in the drawer.

## 2.10 — 2026-12-03 · code 21

**Themes, chosen from the remote**, and a lighter, harder-to-crash HOME.

- **New `THEME` dock chip.** `AUTO` (default) follows the calendar; `ATELIER`, `FESTIVE`, `IMLEK` and
  `17 AGUSTUS` can be picked by hand and then always win. Moving the focus previews the look live
  on a full-screen page (no overlay: this firmware never gives an overlay the D-pad), OK saves to
  `theme.txt` (tmp + fsync + rename) and rebuilds HOME once, BACK changes nothing.
- **Windows:** FESTIVE 1 Dec – 2 Jan, IMLEK 7 days before Lunar New Year through Cap Go Meh (table
  2026–2036, checked against published calendars), 17 AGUSTUS all of August, ATELIER otherwise.
  When AUTO crosses a date edge while HOME is on screen, it rebuilds once, and never while a page,
  menu, Edit or Move is open.
- **Greeting** keeps the time of day and adds the occasion inside its real dates, only while the
  matching theme is on screen: `GOOD AFTERNOON · MERRY CHRISTMAS`, `HAPPY NEW YEAR` (31 Dec – 2 Jan),
  `HAPPY LUNAR NEW YEAR`, `HAPPY INDEPENDENCE DAY`.
- **Static only, by choice:** each theme is one wash, one glow and a handful of shapes (snow and gold
  sparkles, three lanterns, red/white bunting) drawn once. No animation, nothing runs while idle.
  Ornaments stay clear of the clock, the wordmark and the app row, including the longest greeting.
- **No photo decode per rebuild.** `buildHome()` runs on every Move step, edit, resume and now every
  theme apply; each run decoded `bg.jpg` (~4 MB) and loaded the system wallpaper it never drew. The
  backdrop is decoded once per process, sampled to screen size, and the wallpaper is only read when
  there is no photo. The three scrim shaders are built once per size instead of on every draw.
- **A drawing bug costs the decoration, not HOME:** Stage drawing and the theme preview are each
  guarded; a failure falls back to a plain dark backdrop and is logged.
- **`arc.log` is bounded** (256 KB, one `.1` copy; it used to grow by a line every time HOME came
  back), and a new **`crash.log`** records every uncaught exception with its stack trace before the
  normal crash path — logcat on this set rotates within minutes.
- **Tools:** `disable-pkg.sh` refuses to disable `setupwraith` while it owns the saved Wi-Fi network
  (disabling it deletes that network and takes the TV offline) and re-enables any package whose
  disable leaves HOME without a usable launcher. `verify*.sh` no longer hardcode the reference set's
  tailnet address or `/home/ubuntu` paths (`TV=<ip:port>`, `ANDROID_HOME`). `tools/test/run.sh`
  works with `JAVA_HOME` unset under `set -u`, and also runs the new `ThemeTest` (48 checks).

## 2.9 — 2026-11-26 · code 20

**The set is standalone.** The remote-control channel is gone, and with it the last reason anything
of ours ran while nobody was pressing a button.

- **Deleted `NetLink`, `ControlService`, `ControlServer` and `tools/link/`.** No
  foreground service, no 8-second poll to a host, no notification on screen, no socket in the APK.
  `INTERNET`, `ACCESS_NETWORK_STATE` and `FOREGROUND_SERVICE` left the manifest with them.
- **New `BootReceiver`** restores the gear key (accessibility service) once per boot. This firmware
  wipes the secure setting on a cold start; the fix used to live in a cron job on the operator's
  machine, hitting the TV over `adb` every 3 minutes. It only worked while that machine was awake,
  and it did nothing at all when `adbd` had been reaped — which was most of the time.
- **The repair never overrides an opt-out.** It writes only when it has seen the service healthy
  before (sticky flag) *and* the list is missing our component, and it always preserves every other
  accessibility service the owner enabled. Those two rules come from the audit of the old host-side
  script; `tools/test/run.sh` pins them with 14 assertions that run on the JVM, no device needed.
- **No more VPN kick.** The launcher no longer starts Tailscale (v1.5 took the screen every couple of
  minutes doing that; v1.6 only made it rarer). Remote access is now an explicit act: open Tailscale
  on the TV, do the update, close it.
- **`tools/deploy-2.9.sh`** replaces the 1.6 deploy script: install, re-grant the permission an
  `adb install` always drops, read the version and HOME off the device, and assert that no
  `ControlService` survives.
- HDMI ARC repair stays, in the launcher, on wake and on `onStart` — it was never the part that
  needed a host.

## 2.6 — 2026-11-01 · code 17

- Greeting raised 15 → 22 px and the date 14 → 20 px, with tracking eased from `0.44`/`0.30` to
  `0.34`/`0.24` so the wider glyphs still sit inside the clock's right edge. Readable from the sofa
  without turning the meta block into a second headline.

## 2.5 — 2026-11-01 · code 16

The "proper TV launcher" pass: the home row is a curated six, and the remote behaves like Google TV.

- **Home row is 6 apps + the ALL APPS door.** Everything else lives in the Applications drawer, so
  the row no longer turns into a crowded strip of ten icons on a 1080p canvas.
- **App names render in full.** The tile box was shorter than icon + label, so the bottom ~15% of
  every glyph was clipped (U, D, O lost their curves). Box is now 170 px, the label is fitted to the
  real `TextView` width with `letterSpacing` and font padding included, and ellipsis is off — a name
  either fits completely or shrinks, it is never cut and never gets a "…".
- **D-pad DOWN from a tile lands on INPUT.** It used to jump to EDIT, the last dock item, because
  Android picks the geometrically nearest focusable; the first dock item now owns an explicit
  `nextFocusDownId` for every tile and for the door. UP still returns to the last focused tile.
- **Remote contracts match Google TV defaults.** MENU / GUIDE / INFO are handed to the foreground app
  instead of being hijacked to open Settings or the drawer (IPTV and players need them). The SETTINGS
  key still opens TV settings, BACK on home stays a no-op, and volume / mute / media keys were never
  intercepted — verified against `dumpsys audio`.
- Focus ring is champagne gold `#E0B93F` (the mockup's `#C9A227` vanishes on a bright photo), 280 px
  serif clock top-right, English greeting + date, text dock, original coloured artwork.

> 2.0 – 2.4 were device-side iterations of this pass (slot width for long rows, per-tile label
> measuring, tile height). They are folded into 2.5 rather than shipped separately.

## 1.7 — 2026-10-31 · code 8

- Home screen redrawn to the approved "take 5" mockup: 280 px serif clock top-right with a
  `-0.045em` tracking and a dimmed colon, uppercase `GOOD EVENING` above it, `SATURDAY · 31 OCTOBER
  2026` below, hairline gold rule, six icon-first tiles with labels underneath, gold focus ring,
  dock as plain uppercase text with a gold underline.
- No blur / `RenderEffect`: 2 GB of RAM and an old GPU, so the focus treatment is a ring plus a
  soft halo drawn on the tile itself.

## 1.6 — 2026-10-26

- The VPN kick no longer steals the screen, and the control channel survives a cached process.
- `tools/deploy-1.6.sh`: one-shot deploy — reinstall, re-grant, rebind accessibility, read back.

## 1.5 — 2026-10-26 · tag `v1.5`

- Remote link that survives standby; Tailscale + ARC watchdogs.
- HDMI ARC documented as optional and flagged UNIVERSAL / TCL / UNTESTED.

## 1.3 — 2026-10-26 · code 4

- New home screen as shipped: focus ring actually renders, predictable scroll, backdrop contrast and
  memory budget fixed.

## 1.2 — 2026-10-26 · code 3

- Tiles start through the TV entry point first and fall through when a candidate bounces — the fix
  that made launching reliable on vendor firmware.

## 1.0 — 2026-10-25

- First release: a clock, one row of chosen apps, a dock, a Setup page that adds apps by package name
  without a PC.
