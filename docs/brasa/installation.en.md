# Install Brasa OS on an AD5X

[Português](instalacao.md)

Brasa OS is available in **beta** for the Flashforge Adventurer 5X. A clean USB installation of this package passed bench checks and still needs a test on a printer. [Brasa OS releases](https://github.com/dmonteirosouza/brasa-os/releases) · [Compatibility](compatibility.en.md)

To send plates from your computer, install **AD5X Universal** inside OrcaSlicer. [AD5X Universal setup](https://github.com/dmonteirosouza/ad5x-universal/blob/main/README.en.md)

## Install from a USB drive

You will need a **Flashforge Adventurer 5X**, a computer that can open ZIP files, and an **empty FAT32 USB drive** with at least 2 GB free for the backup. Formatting the drive erases its contents.

1. **Download the file ending in `-install.zip`** from the Brasa OS release.
2. **Unzip the file directly onto the drive.** Open the drive in File Explorer, Finder, or your Linux file manager. You should see `flashforge_init.sh` and the `ad5x-install` folder on the first screen of the drive.
3. With the printer **off**, insert the drive and turn the printer on.
4. **Follow the screen.** Keep the printer powered on while it creates the backup and installs Brasa OS.
5. **Remove the drive when prompted.** If the screen says **Switch off and on**, remove the drive before using the power switch. Follow Brasa setup on the touchscreen and keep the original backup saved on the USB drive.

If the installer does not open, check the FAT32 format, the location of the files and that only one USB drive is plugged in. If an error appears, keep `ad5x-install.log` from the drive.

See the [Brasa OS checklist](../../ui/brasa/CHECKLIST.md#beta-pública-v0221-beta1) for remaining tests.

## Update a printer already running Brasa OS

With the printer idle, open **More → System → Brasa OS updates** and tap **Check now**. The screen shows the installed version and tells you if a newer version is available.

When a new version is available, tap **Review update**, check the version number, and confirm with **Update Brasa OS**. Keep the printer powered on through the download and restart until the Home screen returns.

To install a downloaded beta, copy the whole `-update.zip` file to the first screen of the USB drive. With the printer idle, open **More → System → Recovery mode**. In recovery, open **Install update**, select the ZIP, and follow the screen. [Version and update details](../updates.md)

## If the panel needs recovery

With the printer idle, open **More → System**. Choose **Restart panel** to
reload the touchscreen. Choose **Recovery mode** and confirm to enter the
recovery system. From that menu, **Boot main OS** returns to Brasa.
If recovery has no network address and installation has finished, use the
same button on the printer to return to the main system.

If the Brasa screen does not open and the printer is still reachable over the
network, you can restore the interface backup through SSH. [Recovery for test builds](../../ui/brasa/DEVELOPMENT.md)
