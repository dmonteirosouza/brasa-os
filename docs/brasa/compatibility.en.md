# Brasa OS compatibility

[Português](compatibilidade.md)

| Item | What was checked |
| --- | --- |
| Printer | Flashforge Adventurer 5X. AD5X 2 is the Brasa test unit. |
| Starting firmware | The installer checks the model, stock firmware state, partition layout, kernel, and available space. The read-only check passed with the test unit's stock backup in both slots. |
| Network and touchscreen | Wi-Fi, the 800 × 480 touchscreen, and the Brasa interface in Portuguese and English. |
| Fans and sensors | Chamber light, temperatures, fans, and filament presence were checked on AD5X 2. |
| Camera and timelapse | Both require a camera available to the system. Fluidd's remote touchscreen view is separate from the chamber camera. |
| OrcaSlicer | The integration uses the AD5X Universal plugin with official OrcaSlicer. Its source is available in the plugin repository. [AD5X Universal](https://github.com/dmonteirosouza/ad5x-universal) |

Physical USB installation, print tests, and recovery from the public image are part of MVP validation. [Checklist](../../ui/brasa/CHECKLIST.md) · [Installation and recovery guide](installation.en.md) · [Signals and accessories](signals-ad5x.en.md)
