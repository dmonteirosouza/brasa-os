# Brasa OS lineage and platform changes

Repository: [dmonteirosouza/brasa-os](https://github.com/dmonteirosouza/brasa-os).
Maintainer: Danilo Gomes Monteiro de Souza.

This is a fork of **[djvalic/kiln-os](https://github.com/djvalic/kiln-os)**,
based on the public v1.0.1-rc6 export, commit `b28b812`.
Credit for Kiln OS, its original code, documentation and branding belongs
to the upstream project and its contributors. The original license and
third-party notices are retained; see [LICENSE](../LICENSE).

## Changes in this fork

- **Brasa OS UI** provides native Inicial, IFS, Ventoinhas and Arquivos screens
  on AD5X 2 using the existing HelixScreen XML/Lua plugin API, with live SSID,
  bounded IFS selectors, file preview and phase timeline, and persistent
  light/dark and Portuguese/English preferences. Empty IFS slots have their own
  appearance, and the gallery shows embedded previews for saved Kiln G-code.
  Brasa has visual slot mapping, a start review, live print status and tuning.
  The file preview and completion report show estimated mass, and the history screen displays saved job results. The More menu provides motion, calibration, a read-only bed mesh viewer and local Wi-Fi setup, with icon-based controls, leveling progress and Wi-Fi signal indicators. The original
  menus, executable, OS and credits remain available. Installation and
  rollback are documented in [ui/brasa](../ui/brasa/README.md).
- Kernel 6.6 patch `0019-rtw88-usb-reuse-rx-transfer-buffers.patch`
  keeps four USB receive buffers allocated for their URBs' lifetimes.
  This prevents permanent loss of reception after large atomic skb
  allocations fail during a Wi-Fi scan.
- A conservative recovery service can rebind the specific RTL8821CU
  interface after a previously connected adapter stalls. It checks the
  USB identity, radio state, fresh TX-report failures, cooldown and an
  attempt limit. See [network documentation](network.md).

The kernel change adapts the allocation-lifetime approach described in
[Bitterblue Smith's upstream receive-buffer pool fix](https://github.com/torvalds/linux/commit/3e3aa566dd1803f1697530de6c8489a8350765b3)
to the older, non-aggregating 6.6 receive path. It uses persistent per-URB
buffers and packet-sized copies rather than importing the newer RX
aggregation and BH workqueue changes.

## Hardware validation

Tested on one Flashforge AD5X with RTL8821CU, associated on 5 GHz, using
rc6 userspace and a custom `6.6.18-rt23-ad5x-wififix3` kernel.

The instrumented baseline reproduced four failed 32768-byte atomic skb
allocations, exhausting all four receive URBs. With the kernel patch:

- Five consecutive full scans returned 24–29 visible networks.
- All 110 one-second link samples remained associated.
- The recovery log was unchanged throughout those scans.
- An unthrottled 32 MiB upload completed with the expected SHA-256.
- A deliberate driver unbind/bind reconnected successfully.
- Kernel compilation and patch style checks passed. All nine offline
  recovery guard tests passed (`python3 tools/test_wifi_recovery.py`).

One of 107 HTTP probes exceeded two seconds during scanning, and 18
queue-flush timeout warnings remained. No TX-report stall or
disassociation occurred during the fixed scan window. This is
single-printer validation; printing endurance and full release
qualification have not been performed. The test system repacked official
rc6 userspace with the custom kernel, rather than rebuilding all of
Buildroot.

## Adaptive part cooling (experimental)

The opt-in `thermal-fan` plugin limits only `fan_generic fanM106` when
heater power is saturated and nozzle temperature falls below target.
It holds the limit with hysteresis and restores the slicer's request
slowly when temperature and power headroom recover. Hotend/PCB fans,
heater PID, maximum heater power and `verify_heater` are unchanged.
See [plugin documentation](../klipper/plugins/thermal-fan/README.md).

Bench validation on one AD5X with a compatible 40 W hotend on
2026-11-29, without motion or extrusion: for a 255 C target and a 90.2%
fan request, applied cooling fell to 45.0% and recovered to 48.0%.
The transient temperature minimum was 252.87 C; the last ten samples
were 254.83–255.26 C. M107 turned cooling off and the test ended with
heater targets zero and bench mode disabled. Twelve controller tests
and the plugin-manager harness pass. A startup conflict with Klipper's
reserved `stats` callback was found and fixed before bench heating;
a regression test instantiates the plugin and checks that name.

This is single-printer bench validation. Printing under extrusion load,
bridge/overhang quality, longer runs and real IFS changes still need
validation. Lowering cooling cannot compensate for insufficient heating
capacity even at zero part fan. No upstream PR or production release
is implied by this experiment.

## Updates and contributions

These are experimental local changes. Full OS updates from upstream can
replace the patched kernel. The existing updater configuration continues
to target upstream releases; this repository is not a separate release
channel.

Follow [CONTRIBUTING.md](../CONTRIBUTING.md) for building and contributing.
The upstream public repository is a release export; its maintainer may
need to port proposed changes into the private development repository.
The fixes in this fork have not yet been submitted upstream.
