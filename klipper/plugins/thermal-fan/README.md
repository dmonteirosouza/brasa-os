# thermal-fan

Adaptive **part** cooling for a hotend that cannot hold its target temperature
with the slicer's full fan request. Keeps heater PID, thermal shutdown checks,
the hotend cooling fan and the PCB fan unchanged.

`M106`, `M107`, Fluidd and `SET_FAN_SPEED FAN=fanM106` still request the speed.
While printing, this plugin can apply a lower speed:

- At >=95% heater power and >=2 C below target, reduce by 5 percentage points/s.
- At >=6 C below target, reduce faster (25 points/s), down to zero if necessary.
- Hold the limit between thresholds. Restore only after 5 s within 0.7 C of
  target and <=90% heater power, at 1 point/s, never above the requested speed.
- S0 is immediate. Idle/manual cooling passes through. IFS wipe requests are
  temporary and do not overwrite the slicer's request for the end of the swap.

A fast cooling limit can change bridges, overhangs and small-layer finish. It
cannot compensate for insufficient heater power even with the part fan off.
Klipper's normal heater protection still shuts the printer down if needed.

## Commands

`THERMAL_FAN`: report requested/applied speed and the reason for limiting.

`THERMAL_FAN ENABLE=0|1`: temporarily bypass/enable the part fan limiter.
Disabling does not disable heater protection. On restart, plugin.cfg wins.

`THERMAL_FAN TEST=1`: enable idle bench operation for at most 300 s.
`THERMAL_FAN TEST=0`: end it. This command itself never heats or moves anything.

Status is exposed as `printer.thermal_fan`: enabled, active, requested_speed,
applied_speed, cap, reason and test. Thresholds/rates are in plugin.cfg.

Enable with `ENABLE_PLUGIN NAME=thermal-fan` after installing the folder.
Disable/remove with Kiln's normal plugin commands and restart Klipper.
Implementation targets Klipper v0.13 Fan.set_speed_from_command on
`fan_generic fanM106` only; it wraps no other fan or heater method.

## Verification

`tests/test_control.py` tests request limits, hysteresis, recovery/saturation,
IFS restoration, shutdown, idle bypass and bench expiry. A controlled hardware
bench test and then a supervised print are also needed before treating a new
hotend/filament combination as production validated.

Copyright (C) 2026 Danilo Monteiro. GPL-3.0-or-later. Kiln OS upstream:
https://github.com/djvalic/kiln-os
