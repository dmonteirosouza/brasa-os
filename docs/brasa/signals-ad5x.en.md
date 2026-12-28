# AD5X signals and accessories

[Português](sinais-ad5x.md)

| Function | Verified on the AD5X 2 |
| --- | --- |
| Chamber light | The Brasa switch operates the chamber light output. |
| Fans | Brasa reads the part, hotend and control-board fans. The part fan has a manual control. |
| IFS feeder | Klipper reports the IFS connection, active slot, operation, stage and fault. The toolhead sensor detects filament presence. |
| Camera and timelapse | A Logitech C270 USB webcam provided a live feed and snapshots to Moonraker. |

## Maintenance routines

| Routine | Brasa menu |
| --- | --- |
| Home and jog axes, disable motors | More → Movement |
| Preheat, turn off the heaters and control the chamber light | Home → Heat and light |
| Load, eject and switch slots | IFS |
| Adjust and preview the purge box position | More → Movement → Purge box |
| Run the self-check, tune PID, measure the mesh or vibration, or adjust Z | More → Calibration |
| Check the installed version, restart services and enter recovery | More → System |

Open **More → System → Diagnostics** to check for an enabled camera and see whether timelapse is on. To choose the camera for recording, go to **Fluidd → Settings → Timelapse** and select the printer camera. The `screen` entry shows the remote touchscreen. [Timelapse setup](https://github.com/djvalic/kiln-timelapse#use)

To take a photo after every layer with the nozzle over the purge box, enable the `brasa-timelapse` plugin with the `timelapse` plugin installed. In Orca, choose **Print plate** and turn on **Timelapse** in the print dialog. AD5X Universal adds the layer capture commands to the file. Brasa uses the box position saved in **More → Movement → Purge box**.

For a manual profile, select layer mode in Fluidd, turn on recording and automatic rendering, and leave Fluidd's head parking off.

In the Orca printer profile, add this snippet to **Before layer change G-code**.

```gcode
{if layer_num > 0}
BRASA_TIMELAPSE_FRAME
{endif}
```

In **Machine end G-code**, add `BRASA_TIMELAPSE_FRAME` before `PRINT_END` for the final layer. Use one capture command per layer in the profile. Aim the camera at the center of the bed from above the plate edge. After the print, open **Brasa → Timelapses** in Orca to watch or download the video. The MP4 is saved on the printer in `/home/klipper/printer_data/timelapse/`.

## Filament present without movement

The stock IFS has a Hall sensor on each slot that reads a wheel driven by the filament. In serial mode, the reading is already available in the `stall` field of the `F21` response. The experimental guard compares this signal with the commanded extruder position. After seeing forward movement in the active slot, Brasa pauses if the wheel stays still for three readings and the extruder commands at least 35 mm of net filament travel. The warning shows the slot and resumption is manual. Invalid readings or a busy IFS reset the measurement.

For bench tests, set `motion_guard: True` in the `[ifs]` section of `local.cfg`. The initial extrusion limit `motion_guard_distance` is 35 mm and the change threshold `motion_guard_delta` is 48 units of the 12-bit reading. Calibrate these bench values on the printer before enabling the guard. The sensor tracks movement at the IFS. A loss of flow at the nozzle can go undetected if filament is still moving through the IFS. [IFS protocol](../ifs-protocol.md#commands)

## Notifications

Moonraker can send job start, pause, resume, completion, error and cancellation notifications to a destination chosen by the operator. An IFS-specific notification would need a trigger for that event. Current tests use Brasa's local alerts and history. [Moonraker notifier](https://moonraker.readthedocs.io/en/latest/configuration/#notifier)

## Reference times on the AD5X 2

Three normal A1 PLA prefeeds took 21.8 to 23.6 seconds from detection to release. A fixed 20-second alert would have flagged all three. In another trace, the nozzle reached within 2 °C of a 220 °C target in 94.9 seconds from 36 °C and in 53.2 seconds from 140 °C. The bed took 137.3 seconds to reach within 2 °C of its 65 °C target from 40.5 °C. A fixed 90-second alert would have flagged one normal nozzle warmup and the normal bed warmup.

Any early alert needs to account for the IFS slot and stage, and each heater's starting temperature and target. A larger sample is needed before introducing automatic thresholds.
