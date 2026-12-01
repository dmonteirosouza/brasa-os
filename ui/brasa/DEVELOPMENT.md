# Brasa OS interface development

Native 800×480 touchscreen interface on the existing Kiln OS / HelixScreen
runtime. Progress and outstanding work are tracked in [CHECKLIST.md](CHECKLIST.md). For the public USB workflow, see the [installation guide](../../docs/brasa/installation.en.md).

The Brasa OS platform is based on [Kiln OS](https://github.com/djvalic/kiln-os).

Use purpose-built test samples and generic names in public documentation,
screenshots, fixtures and commits. Keep personal print projects and their
identifying details in private working notes.

## USB installer and primary interface

The current panel opens Brasa as a HelixScreen overlay. The public image must
start in Brasa, including initial setup and normal navigation, with recovery
available through its own entry point. Use the [MVP checklist](CHECKLIST.md#primeira-versão-pública)
to track the controls that must move into Brasa before shipping.

The existing AD5X installer loads its files from a FAT32 USB drive at startup.
For a local packaging check, give `tools/make_install_stick.sh` a recovery
image and main system update ZIP. Its output contains the two short printed
guides and a checksum manifest. Set `AD5X_NOTO_FONTS` to the Noto Sans font
directory if the build host does not use the default Linux font paths.

The AD5X Buildroot configuration includes the Brasa touchscreen package.
On boot, `S59brasa-image` prepares the panel's offline cache, theme, and
companions before Moonraker and HelixScreen start. It keeps saved setup
progress and skips a newer Brasa already installed on the printer. The
recovery image has its own touchscreen and configuration.

The local v0.20.4-test.1 candidate combines the tested MIPS panel with the
running AD5X 2 system and its matching recovery image. Its USB archive
passed a FAT32 copy and checksum test. The physical first-boot and USB
installation tests are tracked in the checklist.

After the MVP tests, use a versioned public package named
`brasa-os-vX.Y.Z-install.zip` with its SHA-256 checksum. See the
[inherited installation internals](../../docs/install.md) for the USB hook,
firmware compatibility, and recovery steps.
The touchscreen runtime is [HelixScreen](https://github.com/prestonbrown/helixscreen),
by Preston Brown / 356C LLC, pinned by Kiln to `f8c0c576` (v1.2.0-alpha.1).
Original credits and licenses remain available. The flame button also identifies
both upstream projects. Code here is GPL-3.0-or-later; the original centered flame
SVG is rendered to PNG with librsvg and displayed as an image, without font baselines.

## Boot artwork

`tools/make_logo.py` renders the 800×480 boot screen from the panel's
flame and dark theme. Pass `--recovery` for the bilingual recovery label
and `--raw path/to/logo.jpg` to produce framebuffer assets from the JPEG.
The main image carries RGB565 (16-bit) and XRGB8888 (32-bit) frames.
The recovery image uses the 32-bit frame and the JPEG fallback.
Keep the raw files in sync with their respective JPEGs.

The USB installer and board update artwork use the same flame and palette
via `tools/make_install_screens.py`. The boot ROM, boot loader and original
Flashforge firmware do not load this artwork.

## Icons in the touchscreen UI

Pair named actions, device readings and meaningful states with a recognizable
native icon and a text label. Reuse the same symbol for the same meaning, and
align the icon and its label as a group. A color swatch, thumbnail, or numeric
step already communicates its purpose on its own.

## Implemented

The light and dark palettes apply to Brasa and the native menus. Shared margins
align the header, status cards and controls. The filename is fixed on Home and wraps in job details. Gallery cards fit titles to two static lines. The native interface remains accessible through
**Mais → Menus da impressora / More → Printer menus**, including files, notifications, motion, IFS maintenance and settings.

- **Inicial:** real nozzle/bed values and targets, filename, actual embedded PNG
  thumbnail, progress, elapsed time/layers, approximate remaining time, confirmed
  reprint, pause/resume/cancel and IFS summary. Tap the preview or phase line for
  the progress panel. A file with no thumbnail shows a fallback icon.
- **Progress:** firmware `display_status.message` (M117) identifies homing,
  heating bed/nozzle, bed stabilization, cleaning, Z check, leveling and purge.
  Heating is refined using actual heater targets/readings. Layer information
  identifies printing after preparation. The timeline highlights the current
  step and marks completion for observed steps. The Brasa job panel also shows
  the thumbnail, current nozzle temperature, part fan and active IFS slot.
  Pause, resume, light, cancel and tuning are available on that panel.
  The back action restores Brasa Home even when the native status panel sits
  between the Brasa progress panel and its home screen.
- **Ajustes / Tuning:** speed multiplier, extrusion multiplier, pressure advance
  and Z-offset. Live speed and volumetric flow are shown where Klipper reports
  them. Adjustment commands require an active layer and an idle IFS. Reset
  restores the speed and extrusion multipliers to 100%. Z changes use one of
  four steps and are bounded to ±0.10 mm from the initial offset for the job.
- **Arquivos / Files** browses the folders on the printer. Each folder has a
  paged gallery with saved thumbnails, and each file preview shows slicer time,
  layer count and estimated material mass where the file provides them.
  **Imprimir / Print** opens one mapping screen with tabs for each project
  color, spool swatches and matching-color highlights. Tap a selected slot
  again to clear its assignment. The final review shows the thumbnail and slot
  assignments before starting. The last print and saved history entries both
  open the same preview and require a fresh slot selection. Each project color
  needs a distinct physical slot. The analysis explains when a file needs
  compatible start commands, complete tool metadata or a new slicing plan.
  Project archives show how to export a compatible G-code. **Delete** checks
  that the current file still matches the selected gallery entry and requires
  confirmation. The original G-code stays intact during a print or reprint.
- **Histórico / History:** open from **Arquivos → Histórico** to page through
  Moonraker's print records. A record shows its result, start time (UTC),
  elapsed and estimated time, and estimated material based on the original
  job metadata. Historical previews are shown when the original file is available.
- **Conclusão / Completion:** total elapsed time, layers and estimated material
  consumed in grams or kilograms. Consumption uses Klipper's measured filament
  length and the slicer's ratio of mass to length. This can include additional
  extrusion such as purging, so it can exceed the file estimate. Missing weight
  or length metadata is shown as a dash.
- **IFS:** real loaded/available slots; selection never moves filament. Load/eject
  require confirmation and fresh idle checks. Material, named color palette and
  handling temperature are bounded choices saved together. The color picker uses
  named swatches with a draft selection and a preview in the editor.
  Existing custom colors/temperatures remain selectable. Changing material resets
  the temperature choice to Automatic. Editing metadata does not heat/move.
  Empty slots use an amber card and gray swatch on Home and IFS. Connected
  slot readings drive this display, and the saved filament details remain available
  in the editor. The configured color returns when the slot detects filament,
  with a separate single-line label for a present spool without a material type.
  A status badge shows the IFS stage and affected slot as reported by the driver.
  During an operation it appears in the controls card, below the notification area.
  Brasa setup turns off the native editor's automatic opening on insertion for
  the active printer. Use **Edit** on the selected slot when changing its details.
  Load checks slot presence before opening the confirmation and again before
  sending the command. The selected empty slot shows how to prepare it for loading.
- **Ventoinhas:** requested/applied part cooling, adaptive status/control, and
  an applied-speed ring, a requested-speed slider that sends on release, and
  read-only protected hotend/electronics fans. Existing thermal safeguards remain.
- **Network:** actual connected SSID plus IPv4 details. A separate small Python
  status poll reads the connection state, active UUID and SSID with `nmcli`.
  Automatic status updates use cached network data; the Wi-Fi menu starts a scan
  when requested.
  It publishes one Moonraker database key every 10s. The UI rejects a stale
  heartbeat rather than presenting an old SSID as current. Local connectivity
  does not mean Internet availability. The Wi-Fi picker shows signal strength
  from NetworkManager for each listed network.
  Tap the connection in the header to see the network, IPv4 and printer state.
- **Avisos / Alerts:** the bell opens current faults and the most recent 48 entries
  from the printer's existing event journal. Brasa displays localized guidance,
  time and the source, with read markers in its Moonraker database namespace.
  Reading an entry does not clear a fault. Diagnostics reads connection and
  Klipper state, IFS, the toolhead sensor, heater temperatures and reported fans.
- **Preferences:** the Home header opens theme, language and printer sound settings. Choose
  **Claro / Light** or **Escuro / Dark**. The choice is saved and the touchscreen
  service reloads briefly when the printer and IFS are idle. Choose
  **Português / English** to switch Brasa screens and dialogs immediately.
  Tap **Nome da impressora / Printer name** to edit the name on Home and in
  local discovery. The discovery identifier stays stable when you rename it.
  Open **Sons / Sounds** for the print-alert switch, 0–100% volume slider, and
  test tone. Dragging the slider previews the percentage. The printer stores
  the new volume when the slider is released.
  Brasa confirmation dialogs use localized buttons. Closing or dismissing a
  confirmation leaves the action unexecuted.
- **Mais / More:** shortcuts to Motion, Calibration, Wi-Fi networks, Bed mesh,
  preferences and native printer menus. The Brasa home tile returns to Brasa.
- **Movimento / Motion:** show individual X/Y/Z cards with positions, movement
  controls and a shared 0.1, 1 or 10 mm selector. Homing and disabling the motors require confirmation.
  Brasa checks the current job, calibration, IFS activity and the machine
  limits before sending a manual movement.
- **Calibração / Calibration:** run an individual calibration or start **Full
  calibration** to run thermal PID, bed leveling, vibration and Z offset in
  order. The timeline shows previous, current and upcoming steps from Kiln's
  live state. Keep the timeline open to advance automatically. Closing it
  or losing the connection pauses the sequence after the current operation.
  Thermal calibration screens show the live bed and nozzle temperatures
  and any active targets.
  During Z offset calibration the screen shows the current offset and the sample
  number. **New sample** prints beside the previous sample at the current offset.
  Brasa allows up to five samples per run to use Kiln's five available positions.
  **Accept Z** confirms the offset and then asks for the samples to be removed.
  **Apply and restart** saves the results that Kiln marks as pending.
- **Redes Wi-Fi / Wi-Fi networks:** show the current connection and detected
  networks with signal bars and security labels. Refresh on request and join
  open or personal WPA networks. Tap a saved network to reuse its NetworkManager
  profile. The editor masks new passwords and its eye button reveals the draft
  for up to 12 seconds. The panel labels the target and displays the connection phase.
  The editor sends credentials to a local-only Moonraker component on confirmation.
  The root companion uses NetworkManager D-Bus to try the connection under
  a checkpoint, save it once it has connected, and roll back on failure.
- **Malha da mesa / Bed mesh:** inspect the active mesh and saved profiles,
  including the measured area, grid size and total height variation. Each cell
  shows the height above the lowest measured point. The chart uses the probe's
  measured matrix and reads profiles without loading them. The native printer
  menus contain the calibration controls.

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

## IFS insertion on AD5X 2

This AD5X 2 uses a device-local `[ifs]` override in `local.cfg`.
The IFS checks for insertion every 0.5 s. Automatic pre-feed uses 2,100 mm/min,
up from 1,800. The normal loading stage during manual loads and swaps uses
1,500 mm/min, up from 1,200. The calibrated fast section still uses 2,700
mm/min. The selector, distances, sensors, extrusion and unloading retain their
existing settings. The UI installer leaves these per-printer settings alone.

## Install and return to previous versions

Target: AD5X 2 with the pinned Kiln/HelixScreen version. Extract this directory to
`/data/ad5x/brasa-ui` and run as root while idle, cold and IFS not busy:

```sh
sh /data/ad5x/brasa-ui/install.sh
```

The installer validates printer state, backs up the 0.15 plugin, cache, settings
and local companion, installs the plugin and offline cache, enables its existing
`gcode`/`moonraker_write` permissions, and preserves touch calibration and the
light/dark preference. The installer registers the Brasa Wi-Fi component
and restarts Moonraker when that component changes. The 0.10 restore removes
the registration. The companion
uses Kiln's existing root-plugin boot-hook
mechanism (`S48brasa-ui`). It publishes `brasa-ui/network` in Moonraker's database
and applies pending theme choices to the local HelixScreen settings. It reads
requested on-printer G-code files in a worker and returns the used tools through
the `brasa-ui` database namespace.
The home unload shortcut becomes the Brasa launcher; native filament controls
remain reachable. On installation error the prior UI/settings are restored.

The guided setup opens on a fresh installation. On an upgrade, start it
from **More → Getting started**. The panel saves the active step in
`setup_step` and resumes it on restart while the printer is idle. **Continue**
on Wi-Fi keeps the current connection. **View networks** opens the existing
Brasa Wi-Fi screen. The final step shows the current printer name and lets you
edit it before selecting **Finish**.

On a configured printer, Brasa opens as the panel starts. The HelixScreen
build patch `0112-brasa-home-before-first-refresh.patch` moves this handoff
before the first refresh and keeps the native hardware setup wizard visible
until it finishes. The plugin still uses its timed startup on existing builds.
**More → System → Printer menus** opens the native menus. The Brasa tile returns to
Brasa. If the navigation host discards the Brasa home during a panel change or
connection loss, Brasa restores it after the host finishes closing the overlays.
If Klipper is unavailable, Home points to **Alerts** and disables unavailable
actions. The native hardware setup wizard and the explicit **Printer menus**
action keep their own navigation until Brasa is opened again.

**More → System** shows the base firmware and kernel versions and opens
Diagnostics directly. Restart panel reloads only the touchscreen. Recovery
mode reboots to the installed recovery system. Use **Boot main OS** there to
return. Both actions check for an idle printer before and after confirmation,
and Moonraker checks the request again.

Open **More → System → Restart services** to restart the touchscreen, Klipper,
Moonraker or the printer firmware. Brasa checks the current job, heaters, IFS
and calibration before confirming a restart. It shows the connection state
until Klipper is ready again. When Moonraker reports a firmware shutdown or
error, **Restart firmware** can recover the machine without a power cycle.

The red **STOP** control on Home and Print Progress asks for confirmation,
then sends the emergency command directly to Moonraker. Brasa shows firmware
fault and connection states in Portuguese and English. The installed base
image still supplies an English fault dialog with its own recovery actions.

The Alerts panel distinguishes filament that failed to reach the toolhead,
filament that remained during retraction, runout, and loss of IFS communication.
It reports the affected slot when the driver identifies it. Unclassified IFS
failures keep the generic guidance. The panel uses existing Klipper readings
and journal events. The toolhead sensor reports filament presence.

The HelixScreen build patch `0113-brasa-localize-spool-reinsertion-notice.patch`
lets the native same-spool notice follow Brasa's PT or EN preference. It keeps
the existing **Clear** action and its guards. It takes effect on builds that
include the native patch.

While the printer is idle, use the verified interface backup to restore 0.21.3.

```sh
sh /data/ad5x/backups/brasa-before-0.21.4/restore-0.21.3.sh
```

While the printer is idle, use the previous backup to restore 0.21.2.

```sh
sh /data/ad5x/backups/brasa-before-0.21.3/restore-0.21.2.sh
```

While the printer is idle, use the previous backup to restore 0.21.1.

```sh
sh /data/ad5x/backups/brasa-before-0.21.2/restore-0.21.1.sh
```

To restore the 0.21.0 panel from 0.21.1, use the verified interface backup while
the printer is idle.

```sh
sh /data/ad5x/backups/brasa-before-0.21.1/restore-0.21.0.sh
```

To restore the 0.20.5 panel from 0.21.0, use the verified interface backup while
the printer is idle.

```sh
sh /data/ad5x/backups/brasa-before-0.21.0/restore-0.20.5.sh
```

If the 0.20.4 panel fails to open, connect to the printer through SSH while it is
idle and restore its 0.20.3 interface snapshot. The restore script verifies the
archive before it restarts the panel.

```sh
sh /data/ad5x/backups/brasa-before-0.20.4/restore-0.20.3.sh
```

To return from 0.20.3 to 0.20.2, use the preceding backup.

```sh
sh /data/ad5x/backups/brasa-before-0.20.3/restore-0.20.2.sh
```

To return from 0.20.2 to 0.20.1, use the preceding backup.

```sh
sh /data/ad5x/backups/brasa-before-0.20.2/restore-0.20.1.sh
```

To return from 0.20.1 to 0.20.0, use the preceding backup.

```sh
sh /data/ad5x/backups/brasa-before-0.20.1/restore-0.20.0.sh
```

To return from 0.20.0 to 0.19.1, use the preceding backup.

```sh
sh /data/ad5x/backups/brasa-before-0.20/restore-0.19.1.sh
```

Return from 0.19 to the Brasa 0.18.0 snapshot while the printer is idle.

```sh
sh /data/ad5x/backups/brasa-before-0.19/restore-0.18.0.sh
```

Return from 0.18 to the Brasa 0.17.0 snapshot while the printer is idle.

```sh
sh /data/ad5x/backups/brasa-before-0.18/restore-0.17.0.sh
```

Return from 0.17 to the Brasa 0.16.2 snapshot while the printer is idle.
On AD5X 2, run the following command using the verified snapshot on the printer.

```sh
sh /data/ad5x/backups/brasa-before-0.17/restore-0.16.2.sh
```

The repository also includes the restore script at `ui/brasa/restore-0.16.2.sh`.

Return to the Brasa 0.15 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.15.sh
```

Return to the Brasa 0.14.2 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.14.2.sh
```

Return to the Brasa 0.14.1 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.14.1.sh
```

Return to the Brasa 0.14 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.14.sh
```

Return to the Brasa 0.13 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.13.sh
```

Return to the Brasa 0.12 snapshot, including its Wi-Fi components.

```sh
sh /data/ad5x/brasa-ui/restore-0.12.sh
```

Return to the Brasa 0.11 snapshot, including its Wi-Fi controls.

```sh
sh /data/ad5x/brasa-ui/restore-0.11.sh
```

Return to the Brasa 0.10 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.10.sh
```

Return to the Brasa 0.9 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.9.sh
```

Return to the Brasa 0.8 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.8.sh
```

Return to the Brasa 0.7 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.7.sh
```

Return to the Brasa 0.6 snapshot.

```sh
sh /data/ad5x/brasa-ui/restore-0.6.sh
```

Return to the Brasa 0.5 snapshot:

```sh
sh /data/ad5x/brasa-ui/restore-0.5.sh
```

Return to the Brasa 0.4 snapshot:

```sh
sh /data/ad5x/brasa-ui/restore-0.4.sh
```

Return to the Brasa 0.3 snapshot:

```sh
sh /data/ad5x/brasa-ui/restore-0.3.sh
```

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

The 0.2 through 0.10 restorations recover their corresponding network companion.
All UI rollback paths restart HelixScreen and restore UI settings from the
snapshot. To return the IFS to its settings before 0.8, restore
`prefeed_speed` and `load_speed` under `[ifs]` using
`local.cfg.before-ifs-speed`, then restart Klipper while the printer is idle
and cold. Private backups (also copied
to the Mac):

- `/data/ad5x/backups/brasa-before-20261129/interface.tar`
- `/data/ad5x/backups/brasa-before-20261129/settings-before-brasa.json`
- `/data/ad5x/backups/brasa-before-0.2-20261129/interface-0.1.tar`
- `/data/ad5x/backups/brasa-before-0.3/interface-0.2.tar`
- `/data/ad5x/backups/brasa-before-0.4/interface-0.3.tar`
- `/data/ad5x/backups/brasa-before-0.4/local.cfg.before-ifs-prefeed`
- `/data/ad5x/backups/brasa-before-0.5/interface-0.4.tar`
- `/data/ad5x/backups/brasa-before-0.5/local.cfg.before-ifs-prefeed`
- `/data/ad5x/backups/brasa-before-0.6/interface-0.5.tar`
- `/data/ad5x/backups/brasa-before-0.7/interface-0.6.tar`
- `/data/ad5x/backups/brasa-before-0.8/interface-0.7.tar`
- `/data/ad5x/backups/brasa-before-0.8/local.cfg.before-ifs-speed`

- `/data/ad5x/backups/brasa-before-0.9/interface-0.8.tar`

- `/data/ad5x/backups/brasa-before-0.10/interface-0.9.tar`

- `/data/ad5x/backups/brasa-before-0.11/interface-0.10.tar`

- `/data/ad5x/backups/brasa-before-0.12/interface-0.11.tar`

- `/data/ad5x/backups/brasa-before-0.13/interface-0.12.tar`

- `/data/ad5x/backups/brasa-before-0.14/interface-0.13.tar`

- `/data/ad5x/backups/brasa-before-0.14.1/interface-0.14.tar`

- `/data/ad5x/backups/brasa-before-0.14.2/interface-0.14.1.tar`

- `/data/ad5x/backups/brasa-before-0.15/interface-0.14.2.tar`

- `/data/ad5x/backups/brasa-before-0.15.1/interface-0.15.tar`

Do not publish those archives or printer settings.

## Validation

From the repository root:

```sh
python3 ui/brasa/tests/check_package.py
python3 ui/brasa/tests/test_network_bridge.py
python3 ui/brasa/tests/test_appearance.py
python3 ui/brasa/tests/test_file_tools.py
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_ui.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_files.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_print_view.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_system.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_history.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_bed_mesh.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_maintenance.lua
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_wifi_ui.lua
python3 ui/brasa/tests/test_wifi_control.py
```

Lua 5.4 tests execute the real controller/modules with a fake Helix/Moonraker
boundary: live slot data, print/IFS guards, confirmation races, selector bounds,
language persistence/catalog parity, thumbnail path safety, phase history/null
message clearing, stale SSID heartbeat, disconnect behavior, per-color
assignment and clearing, mass units, completion and bounded print tuning. Structural tests
check plugin XML/bindings, actual image centering and protected fan isolation.
Bridge tests verify disconnected/error behavior, the exact read-only nmcli calls,
and deferred appearance changes during prints or IFS activity.

See [CHECKLIST.md](CHECKLIST.md) for the on-printer checks and remaining tests.
