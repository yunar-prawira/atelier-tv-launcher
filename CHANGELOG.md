# Changelog

Every shipped build is a git tag (`git tag --list`), and the matching APK version is what the
launcher reports in Settings → Apps. Version format: `versionName (versionCode)`.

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
