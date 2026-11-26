# Compatibility — what is universal, what is TCL-only, what is untested

Every row says **what it is**, **why it is flagged that way**, and **what to do on another set**.
The honest summary: the launcher UI is portable, the boot-time gear-key repair is portable, the
*service layer* is where vendor firmware shows up.

Legend: **UNIVERSAL** = platform behaviour, expect it to work anywhere · **TCL** = depends on this
vendor's firmware/properties/keys · **UNTESTED** = plausible elsewhere but never verified on a
second brand, so treat it as a hypothesis, not a feature.

## Core launcher

| Piece | Flag | Notes / what to do on another set |
|---|---|---|
| Home screen, app row, drawer, dock, clock, backdrop | UNIVERSAL | Plain platform views, API 21+. No vendor APIs, no Gradle. |
| Replacing the stock HOME (role + `set-home-activity` + disabling the vendor launcher) | UNIVERSAL mechanics, **per-firmware procedure** | The commands are AOSP. *Which* packages are safe to disable is model-specific — resolve HOME before and after, keep an undo script, never disable every launcher. |
| Beating the setup-wraith recovery activity to own HOME | TCL | On Google TV builds the winner after disabling `launcherx` was `com.google.android.tungsten.setupwraith/.RecoveryActivity`. Other firmware will fail differently. |
| Gear-key remap (**keycode 4077**) | TCL | Vendor remotes do not send stock codes. Re-discover the code per remote — the cheapest oracle is the vendor IME's log (`TCL_IME…getKeyCode =`). |
| Accessibility service binding (needs `APP_AUTO_START` appop) | TCL | TCL refuses to bind a sideloaded a11y service without `cmd appops set <pkg> APP_AUTO_START allow`. Remove the workaround if your set binds normally. |
| Long-press on a D-pad, popup focus, "arm on key-down" | UNIVERSAL | Platform behaviour, applies to every remote. |
| `QUERY_ALL_PACKAGES` + `<queries>` | UNIVERSAL | Android 11+ requirement, or every icon/label lookup throws. |

## Background behaviour: none (2.9+)

| Piece | Flag | Notes / what to do on another set |
|---|---|---|
| Zero background work — no service, no poller, no socket | UNIVERSAL | The only component that runs unprompted is `BootReceiver`, once per boot. Nothing to port. |
| `RECEIVE_BOOT_COMPLETED` + `BOOT_COMPLETED` receiver | UNIVERSAL | Standard platform broadcast. Some vendors gate it behind an autostart toggle in their own settings app. |
| Self-repair of the accessibility list on boot | UNIVERSAL mechanics, **TCL trigger** | The trigger is TCL wiping the secure settings on cold boot. On a set that keeps them, the receiver simply finds everything healthy and exits. |
| `WRITE_SECURE_SETTINGS` granted over `adb` | UNIVERSAL | `pm grant` once per install; an `install -r` always drops it. |
| `adbd` dies on deep sleep and the TCP port stays closed | UNIVERSAL symptom, **untested fix elsewhere** | Measured here: port closed while `persist.adb.tcp.port=5555` still read 5555, and the set had **not** rebooted. **Deliberately unfixed** — a workaround only the host benefits from is not worth a permanent process on the set. |
| Reading device state with app APIs instead of `dumpsys` | UNIVERSAL | An untrusted uid gets `Can't find service` / `Permission denied` on `/proc` everywhere. |

If you *do* need a host to reach a set that loses `adbd` on sleep, the ≤2.8 design was: the launcher
POSTs `{state, result}` outbound every 8 s from a foreground service, the host replies with one
whitelisted command. It is preserved in git history (`v2.6`) rather than in the working tree, and
`docs/DEVICE-NOTES.md` records why it was removed.

## Optional: HDMI ARC soundbar repair

**Good to have, not required.** Only sets whose soundbar sits in CEC standby while the TV keeps the
route pinned to ARC need this. Plenty of setups never see it. Details in
[`AUDIO-ARC.md`](AUDIO-ARC.md).

| Piece | Flag | Notes / what to do on another set |
|---|---|---|
| Cycling `hdmi_control_enabled` off → 15 s → on | **UNTESTED elsewhere** | The setting is AOSP, so the lever probably exists on other sets. Only the *sequence and the gap* were measured — on this set, 2.5 s and 6 s gaps never rebuilt ARC; 15 s did, first try. |
| Skip when the link is already healthy | UNIVERSAL | Never tear down a working handshake: a blind toggle is what silenced the room in v1.3. |
| Health probe via `persist.tcl.isARCConnect` | TCL | Vendor property. Substitute your model's equivalent, or drop the probe and rely on the timing retry. |
| `earc_status`, `persist.tcl.*`, `mArcEstablished` | TCL | All vendor/`dumpsys` diagnostics. Not part of the app's runtime path. |
| Diagnosing "soundbar silent": `<Initiate ARC>` answered with `<Feature Abort>` | UNIVERSAL CEC semantics, TCL behaviour | The CEC messages are standard; *this* firmware refusing ARC after wake is not. Read the same history on your set before assuming. |
| Keeping the soundbar awake (Sony HT-S100F: hold **CINEMA** 5 s → USB LED flashes once) | UNIVERSAL advice, model-specific button | The root cause is often the bar's own auto-standby, not the TV. Check the bar's manual first — that fix needs no code at all. |

## Not planned

- **Non-Android TVs** (Tizen, webOS, Roku): no `adb`, no `pm`, different home-screen model. This
  repo does not apply.
- **Phones/tablets**: different OTA and role constraints; the design decisions here assume a D-pad.
