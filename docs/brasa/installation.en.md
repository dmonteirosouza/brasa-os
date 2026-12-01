# Install Brasa OS on an AD5X

[Português](instalacao.md)

The public installer is in preparation. When the first version is ready, its numbered ZIP will be on the project's releases page. [Brasa OS releases](https://github.com/dmonteirosouza/brasa-os/releases)

## Install from a USB drive

You will need a **Flashforge Adventurer 5X** and an **empty FAT32 USB drive**, preferably with at least 2 GB free for the backup. Formatting the drive erases its contents.

1. **Download the Brasa OS ZIP.**
2. **Extract its contents directly to the drive.** You should see the installer files as soon as you open the drive.
3. With the printer **off**, insert the drive and turn the printer on.
4. **Follow the screen.** Keep the printer powered on while it creates the backup and installs Brasa OS.
5. **Remove the drive when prompted.** Then follow initial setup on the Brasa screen.

The ZIP will be published after installation and recovery tests on an AD5X and after the printer starts directly in Brasa. [MVP checklist](../../ui/brasa/CHECKLIST.md#primeira-versão-pública)

## If the panel needs recovery

With the printer idle, open **More → System**. Choose **Restart panel** to
reload the touchscreen. Choose **Recovery mode** and confirm to enter the
recovery system. From that menu, **Boot main OS** returns to Brasa.

If the Brasa screen does not open and the printer is still reachable over the
network, you can restore the interface backup through SSH. [Recovery for test builds](../../ui/brasa/DEVELOPMENT.md)
