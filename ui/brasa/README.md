# Brasa OS UI 0.1.0 — AD5X 2

Native 800×480 touchscreen interface, implemented as HelixScreen XML/Lua,
with a dual-palette Brasa theme. This is the first Brasa UI release on the
existing Kiln OS system, not a replacement kernel or a browser mockup.

Brasa is a fork customization of [Kiln OS](https://github.com/djvalic/kiln-os).
The touchscreen runtime is [HelixScreen](https://github.com/prestonbrown/helixscreen),
by Preston Brown / 356C LLC, pinned by Kiln to `f8c0c576` (v1.2.0-alpha.1).
Original credits and licenses are preserved, including the native About screen.
The Brasa flame button also identifies both upstream projects.
Code in this directory is GPL-3.0-or-later. The upright flame SVG is original
geometry, centered on x=24; its PNG was rendered with librsvg.

## Installed screens

- **Inicial:** live nozzle/bed readings and targets, print state/file/progress,
  elapsed time/layers, approximate remaining time when progress permits,
  pause/resume/cancel, confirmed reprint, and real IFS slot materials/colors.
- **IFS:** four live slots, selection distinguished from the loaded slot,
  confirmed load/eject, separate material/color/handling-temperature editors.
  Selection alone never moves filament. Material changes retain Kiln's normal
  metadata/temperature-reset behavior; refresh comes from the printer.
- **Ventoinhas:** requested and applied part-fan speed, thermal-fan reason and
  enable control; hotend/electronics fans are read-only, automatic and protected.
- **Mais:** returns to the complete native HelixScreen menus (files, motion,
  settings, calibration and other existing functionality). The Brasa home tile
  reopens this interface. Brasa opens once after each touchscreen-service start.

No startup/render operation heats, moves or extrudes. Heater targets can only be
changed explicitly through a keypad. Load/eject recheck printer/IFS state after
confirmation. All movement operations remain subject to Kiln's own checks.
Wi-Fi status means a wlan0 IPv4 address is reported by Moonraker, not Internet
availability or measured signal strength. Network info is refreshed every 10s
without triggering Wi-Fi scans. Other printer data uses live subscriptions;
fresh status is queried before commands. Lost connections blank the readouts.

The implementation uses the existing runtime plugin API and does not patch the
HelixScreen executable, system partition, kernel, PID or thermal safeguards.
The other native menus keep their original layout/language with Brasa colors.
The adaptive fan controller is a separate existing `thermal-fan` Klipper plugin.

## Installation and rollback

Target: AD5X 2 running the tested Kiln/HelixScreen version. Do not install during
printing, with active heaters, or while IFS is busy. Keep a local backup too.
Extract this directory to `/data/ad5x/brasa-ui`, then run as root:

```sh
sh /data/ad5x/brasa-ui/install.sh
```

The installer validates idle/cold/IFS state, backs up interface files and original
settings, installs the plugin in Moonraker config plus its offline cache, enables
its `gcode` and `moonraker_write` permissions, selects the Brasa theme, names this
printer AD5X 2, and adds its launcher in place of the home unload shortcut. Unload
remains available in the native filament screen and Brasa IFS. Every other home
widget and the current touch calibration are retained.

Original files are kept in `/data/ad5x/backups/brasa-before-20261129/`.
To restore the previous UI and its saved settings:

```sh
sh /data/ad5x/brasa-ui/rollback.sh
```

Rollback stops only HelixScreen, restores the original settings, removes Brasa's
plugin/cache/theme, and starts the previous interface. It does not reboot or
change the kernel, Wi-Fi fixes, Klipper, print profiles or thermal fan plugin.
It restores a settings snapshot, including any UI settings changed since install.
A complete `interface.tar` is an additional backup of the unchanged runtime.
Do not publish these backup archives or printer settings: they are private.

## Validation

```sh
python3 ui/brasa/tests/check_package.py
BRASA_MAIN=ui/brasa/helix-plugin/brasa/main.lua lua ui/brasa/tests/test_ui.lua
```

The Lua test uses a fake Helix/Moonraker boundary and checks startup has no printer
side effects, real slot metadata, distinct requested/applied fan values,
selection-only behavior, print/IFS guards, a print-start race during confirmation,
part-fan-only commands, invalid editor input, lost connections and snapshot resets.
Run with Lua 5.4. The loader accepts the path from this workspace; use
`BRASA_MAIN=...` to point to a different checkout.

Hardware validation on 2026-11-29: all three screens rendered on the actual AD5X 2,
slot selection changed without filament movement, native menus remained accessible,
and rollback was executed successfully before reinstalling Brasa. No test print,
heating or extrusion was started for UI validation. Physical touch feel and
legibility should also be evaluated by the operator during normal use.
