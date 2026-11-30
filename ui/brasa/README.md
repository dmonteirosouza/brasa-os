# Brasa OS UI 0.3.0 — AD5X 2

Native 800×480 touchscreen interface on the existing Kiln OS / HelixScreen
runtime. Progress and outstanding work are tracked in [CHECKLIST.md](CHECKLIST.md).

Brasa is a fork customization of [Kiln OS](https://github.com/djvalic/kiln-os).
The touchscreen runtime is [HelixScreen](https://github.com/prestonbrown/helixscreen),
by Preston Brown / 356C LLC, pinned by Kiln to `f8c0c576` (v1.2.0-alpha.1).
Original credits and licenses remain available. The flame button also identifies
both upstream projects. Code here is GPL-3.0-or-later; the original centered flame
SVG is rendered to PNG with librsvg and displayed as an image, without font baselines.

## Implemented

The 0.3 layout uses the light palette shown in the prototype. The native
Appearance menu still offers dark mode. Shared margins align the header, status
cards and controls. The filename scrolls horizontally on Home. Open the job
details to read it wrapped. The native interface remains accessible through
**Mais / More**, including files, notifications, motion, IFS maintenance and
settings. Those menus keep the layout provided by HelixScreen.

- **Inicial:** real nozzle/bed values and targets, filename, actual embedded PNG
  thumbnail, progress, elapsed time/layers, approximate remaining time, confirmed
  reprint, pause/resume/cancel and IFS summary. Tap the preview or phase line for
  the progress panel. A file with no thumbnail says so instead of showing another job.
- **Progress:** firmware `display_status.message` (M117) identifies homing,
  heating bed/nozzle, bed stabilization, cleaning, Z check, leveling and purge.
  Heating is refined using actual heater targets/readings. Layer information
  identifies printing after preparation. Only observed steps get a completion
  mark; no fixed order, skipped step or past print history is fabricated.
- **IFS:** real loaded/available slots; selection never moves filament. Load/eject
  require confirmation and fresh idle checks. Material, named color palette and
  handling temperature are bounded choices saved together. The color picker uses
  named swatches with a draft selection and a preview in the editor.
  Existing custom colors/temperatures remain selectable. Changing material resets
  the temperature choice to Automatic. Editing metadata does not heat/move.
- **Ventoinhas:** requested/applied part cooling, adaptive status/control, and
  an applied-speed ring, a requested-speed slider that sends on release, and
  read-only protected hotend/electronics fans. Existing thermal safeguards remain.
- **Network:** actual connected SSID plus IPv4 details. A separate small Python
  companion reads only connection state, active UUID and SSID with `nmcli`; it
  never scans, enumerates saved profiles, reads passwords or changes networking.
  It publishes one Moonraker database key every 10s. The UI rejects a stale
  heartbeat rather than presenting an old SSID as current. Local connectivity
  does not mean Internet availability; no signal strength is claimed.
- **Language:** PT / EN opens a persistent Português/English selector. Brasa
  screens and dialogs switch immediately; upstream native menus retain their
  existing language/layout. Their redesign/translation is a separate checklist item.
- **Mais:** complete native menus remain available. The Brasa home tile reopens
  this interface; it opens once after touchscreen-service startup.

Rendering and startup never heat, move or extrude. Temperature changes require an
explicit keypad action. Load/eject recheck state after confirmation. Klipper's
own movement checks still apply. No executable, kernel, PID or heater-safety
configuration is patched; `thermal-fan` remains a separate existing controller.

## Add another language

1. Copy `helix-plugin/brasa/locales/en.lua` to a new locale file and translate values;
   keep stable keys and printf placeholders (`%s`, `%d`).
2. Register its code, label and module in `locales/index.lua` and add the code to
   the `language` enum in `manifest.json`.
3. Run tests and verify the new strings fit on 800×480; additional scripts may
   require fonts not shipped by this runtime.

Layout labels use bounded shared subjects from `labels.lua`; dynamic text and
confirmation dialogs use the same catalogs. G-code and material identifiers are
never translated. Firmware-provided raw status/errors retain their original text.

## Install and return to previous versions

Target: AD5X 2 with the pinned Kiln/HelixScreen version. Extract this directory to
`/data/ad5x/brasa-ui` and run as root while idle, cold and IFS not busy:

```sh
sh /data/ad5x/brasa-ui/install.sh
```

The installer validates printer state, saves the current 0.1 plugin/cache/settings
before upgrading, retains the original full runtime backup, installs the plugin
and offline cache, enables its existing `gcode`/`moonraker_write` permissions,
selects the Brasa theme and preserves touch calibration. The network companion
uses Kiln's existing root-plugin boot-hook mechanism (`S48brasa-ui`); it runs
outside Klipper and writes only `brasa-ui/network` in Moonraker's database.
The home unload shortcut becomes the Brasa launcher; native filament controls
remain reachable. On installation error the prior UI/settings are restored.

Return to the Brasa 0.2 snapshot, including its theme, preferences and SSID reader:

```sh
sh /data/ad5x/brasa-ui/restore-0.2.sh
```

Return specifically to the previous Brasa 0.1 snapshot:

```sh
sh /data/ad5x/brasa-ui/restore-0.1.sh
```

Return to the original interface/settings from before Brasa:

```sh
sh /data/ad5x/brasa-ui/rollback.sh
```

The older rollback paths remove the network companion. The 0.2 restoration
recovers its 0.2 version. All paths restart only HelixScreen. They do not
reboot or change Klipper, the kernel, Wi-Fi fixes, print profiles or thermal fan
controller. Settings are restored as a snapshot, so later UI preference changes
are also undone. Private backups (also copied to the Mac):

- `/data/ad5x/backups/brasa-before-20261129/interface.tar`
- `/data/ad5x/backups/brasa-before-20261129/settings-before-brasa.json`
- `/data/ad5x/backups/brasa-before-0.2-20261129/interface-0.1.tar`
- `/data/ad5x/backups/brasa-before-0.3/interface-0.2.tar`

Do not publish those archives or printer settings.

## Validation

From the repository root:

```sh
python3 ui/brasa/tests/check_package.py
python3 ui/brasa/tests/test_network_bridge.py
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_ui.lua
```

Lua 5.4 tests execute the real controller/modules with a fake Helix/Moonraker
boundary: live slot data, print/IFS guards, confirmation races, selector bounds,
language persistence/catalog parity, thumbnail path safety, phase history/null
message clearing, stale SSID heartbeat and disconnect behavior. Structural tests
check plugin XML/bindings, actual image centering and protected fan isolation.
Bridge tests verify disconnected/error behavior and the exact read-only nmcli calls.

Hardware validation: actual SSID, preview, progress panel, all IFS selectors,
persistent PT/EN selection, scrolling filename, swatch draft and rollback to 0.2.
The part fan was commanded to 25% through the slider and restored to 0% while cold.
The full live preparation sequence still needs observation during a real print;
no print, heating or extrusion is started just to test this UI. Check the checklist
for the current completed/remaining items.
