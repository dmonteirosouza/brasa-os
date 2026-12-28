# Brasa OS

[Português](README.md)

Brasa OS is an operating system for the **Flashforge Adventurer 5X**. From the printer's touchscreen, you can track prints, choose filaments, view alerts and guidance, adjust the printer, and set up Wi-Fi, language, theme, and sounds.

## Start here

**Brasa OS** runs on the printer. **AD5X Universal** runs on your computer inside OrcaSlicer, where it lets you choose the printer and filament slots before sending a plate. [Install AD5X Universal on Windows, macOS, or Linux](https://github.com/dmonteirosouza/ad5x-universal/blob/main/README.en.md#install-on-windows-macos-or-linux)

## Install Brasa OS on the printer

The public build is a **beta** for the Flashforge Adventurer 5X. A clean USB installation with this exact package still needs hardware validation. [Compatibility and testing](docs/brasa/compatibility.en.md)

1. **First installation.** Download the file ending in `-install.zip`. Have an empty FAT32 USB drive with at least 2 GB free for the backup. [Download Brasa OS](https://github.com/dmonteirosouza/brasa-os/releases)
2. **Prepare the drive.** Unzip the file directly onto the drive. When you open the drive, you should see `flashforge_init.sh` and the `ad5x-install` folder.
3. **Install on the printer.** With the AD5X turned off, insert the drive, turn the printer on, and follow the screen. Keep the printer powered on during backup and installation. [Step-by-step installation guide](docs/brasa/installation.en.md)

If you already use Brasa OS, see how to use `-update.zip` or update from the touchscreen. [Update and recovery guide](docs/brasa/installation.en.md#update-a-printer-already-running-brasa-os)

## Brasa OS screens

![Brasa OS touchscreen with part fan controls and automatic fan status](docs/brasa/images/ventoinhas.png)

![Brasa OS recovery menu with options to boot, install, back up, and restore](docs/brasa/images/recuperacao.png)

*Screenshots from bench testing with example data. The interface is shown in Portuguese.*

## Follow the project

- [Features and testing checklist](ui/brasa/CHECKLIST.md)
- [Developer guide](ui/brasa/DEVELOPMENT.md)
- [Compatibility](docs/brasa/compatibility.en.md)
- [Contribute translations](docs/brasa/traducoes.md)

Brasa OS is maintained by Danilo Monteiro and contributors and is based on Kiln OS by djvalic and contributors. [Original project](https://github.com/djvalic/kiln-os) · [GPL-3.0 license](LICENSE)
