# Brasa OS

[Leia em português](README.md)

Brasa OS is an open operating system for the **Flashforge Adventurer 5X (AD5X)**. The project develops its own touchscreen interface and brings together printer controls, the IFS filament system, and print monitoring. This stage focuses on the workflows operators use every day at the printer.

## Available features

- **Print dashboard.** Temperatures, thumbnail, preparation stages, progress, and material estimates in grams.
- **IFS and files.** Four slots with filament colors and status, thumbnails for local files, and slot mapping before printing.
- **Maintenance.** Axis movement, bed mesh visualization, full or individual calibration, and first-layer sample comparison.
- **Preferences.** Light and dark themes, Portuguese and English, volume selection, and a printer sound switch.
- **Wi-Fi.** Current network, network discovery, saved profiles, and connection details on the panel.

[AD5X Universal](https://github.com/dmonteirosouza/ad5x-universal) is a separate plugin for sending jobs through official OrcaSlicer. It also supports printers running stock Flashforge firmware.

## Installation and validation

The Brasa 0.16.1 interface is validated on one AD5X test printer. The interface package runs on a compatible AD5X installation with Klipper, Moonraker, and HelixScreen. The installation scripts save a copy of the previous interface for recovery.

- [Technical guide, interface installation, and rollback](ui/brasa/README.md)
- [Feature and physical validation checklist](ui/brasa/CHECKLIST.md)
- [Platform documentation, base installation, and recovery](docs/install.md)

## Development

The interface uses native HelixScreen XML and Lua components. Use a selector when a preference has several possible choices, and a switch when it turns a feature on or off. Keep Portuguese and English labels in sync, and check controls on the 800 × 480 display.

```sh
python3 ui/brasa/tests/check_package.py
BRASA_ROOT=ui/brasa/helix-plugin/brasa lua ui/brasa/tests/test_ui.lua
```

Run these commands from the repository root. See [CONTRIBUTING.md](CONTRIBUTING.md) for the development workflow.

## Origin and license

Brasa OS is maintained by Danilo Monteiro and contributors. The repository is based on [Kiln OS](https://github.com/djvalic/kiln-os) by djvalic and contributors. Buildroot, Klipper, Moonraker, Fluidd, and HelixScreen retain their own licenses and attribution. The inherited platform documentation remains available in [docs](docs).

[GPL-3.0 license](LICENSE)
