# Adaptive part cooling for hotends with limited thermal headroom.
# Copyright (C) 2026 Danilo Monteiro
# SPDX-License-Identifier: GPL-3.0-or-later
import math


class CoolingLimit:
    """Only reduces the slicer's request. Heater PID and checks are untouched."""
    def __init__(self, drop=2., recover=.7, reduction=.05,
                 recovery=.01, recovery_delay=5.):
        self.drop = drop
        self.recover = recover
        self.reduction = reduction
        self.recovery = recovery
        self.recovery_delay = recovery_delay
        self.cap = 1.
        self.stable = 0.
        self.reason = 'inactive'

    def update(self, temp, target, power, request, dt, active=True):
        dt = min(5., max(0., dt))
        request = min(1., max(0., request))
        if not active or target < 180. or request == 0.:
            self.cap = 1.
            self.stable = 0.
            self.reason = 'inactive' if not active else 'slicer_off'
            return request
        error = target - temp
        if error >= self.drop and power >= .95:
            # Start reducing from the requested speed, not from a 100% cap
            # above a smaller request. A large deficit deserves a faster cut.
            rate = .25 if error >= 6. else self.reduction
            self.cap = max(0., min(self.cap, request) - rate * dt)
            self.stable = 0.
            self.reason = 'temperature_low'
        elif abs(error) <= self.recover and power <= .90:
            self.stable += dt
            if self.stable >= self.recovery_delay:
                self.cap = min(1., self.cap + self.recovery * dt)
            self.reason = 'recovering' if self.cap < request else 'normal'
        else:
            self.stable = 0.
            self.reason = 'holding' if self.cap < request else 'normal'
        return min(request, self.cap)


class ThermalFan:
    def __init__(self, config):
        self.printer = config.get_printer()
        self.reactor = self.printer.get_reactor()
        self.gcode = self.printer.lookup_object('gcode')
        self.enabled = config.getboolean('enabled', True)
        self.limit = CoolingLimit(
            config.getfloat('drop', 2., minval=1., maxval=5.),
            config.getfloat('recover', .7, minval=.1, maxval=1.),
            config.getfloat('reduction', .05, minval=.01, maxval=.25),
            config.getfloat('recovery', .01, minval=.001, maxval=.05),
            config.getfloat('recovery_delay', 5., minval=2., maxval=30.))
        self.fan = self.heater = self.print_stats = self.ifs = None
        self.original = None
        self.requested = 0.
        self.temporary = None
        self.applied = 0.
        self.test_until = 0.
        self.last_time = 0.
        self.shutdown = False
        self.printer.register_event_handler('klippy:connect', self._connect)
        self.printer.register_event_handler('klippy:shutdown', self._shutdown)
        self.timer = self.reactor.register_timer(self._tick)
        self.gcode.register_command('THERMAL_FAN', self.cmd_THERMAL_FAN,
                                    desc='Adaptive part fan: ENABLE=0|1, TEST=0|1, or status')

    def _connect(self):
        # Deliberately fixed to the part fan. Never wrap heat_fan or pcb_fan.
        generic = self.printer.lookup_object('fan_generic fanM106')
        self.fan = generic.fan
        self.heater = self.printer.lookup_object('extruder').get_heater()
        self.print_stats = self.printer.lookup_object('print_stats', None)
        self.ifs = self.printer.lookup_object('ifs', None)
        self.original = self.fan.set_speed_from_command
        self.requested = self.applied = self.fan.get_status(
            self.reactor.monotonic())['speed']
        self.fan.set_speed_from_command = self._request
        self.last_time = self.reactor.monotonic()
        self.reactor.update_timer(self.timer, self.last_time + 1.)

    def _shutdown(self):
        # MCU shutdown values own the fans now; do not queue any PWM writes.
        self.shutdown = True
        self.test_until = 0.

    def _ifs_busy(self):
        return self.ifs is not None and getattr(self.ifs, 'busy', False)

    def _active(self, now):
        printing = self.print_stats is not None and self.print_stats.get_status(now)[
            'state'] == 'printing'
        return self.enabled and (printing or now < self.test_until)

    def _request(self, value):
        if self.shutdown:
            return
        value = float(value)
        if not math.isfinite(value):
            raise self.printer.command_error('Invalid part fan speed')
        value = min(1., max(0., value))
        # IFS temporarily changes cooling for wiping. Preserve the slicer's
        # requested value, even if the stock swap template saved a limited
        # actual speed for its restore. Release the temporary value when the
        # swap finishes, including its abort path.
        if self._ifs_busy():
            self.temporary = value
        else:
            self.requested = value
            self.temporary = None
        self._apply(self.reactor.monotonic(), 0.)

    def _apply(self, now, dt):
        if self.original is None or self.shutdown:
            return
        if not self._ifs_busy():
            self.temporary = None
        requested = self.requested if self.temporary is None else self.temporary
        status = self.heater.get_status(now)
        speed = self.limit.update(status['temperature'], status['target'],
                                  status['power'], requested, dt,
                                  self._active(now))
        if abs(speed - self.applied) >= .001:
            self.original(speed)
            self.applied = speed

    def _tick(self, now):
        if self.shutdown:
            return self.reactor.NEVER
        self._apply(now, now - self.last_time)
        self.last_time = now
        return now + 1.

    def cmd_THERMAL_FAN(self, gcmd):
        enabled = gcmd.get_int('ENABLE', None, minval=0, maxval=1)
        test = gcmd.get_int('TEST', None, minval=0, maxval=1)
        if enabled is not None:
            self.enabled = bool(enabled)
        if test is not None:
            # Bench mode expires on its own; never leave an idle test armed.
            self.test_until = self.reactor.monotonic() + 300. if test else 0.
        self._apply(self.reactor.monotonic(), 0.)
        gcmd.respond_info('Thermal fan: %s; requested %.0f%%, actual %.0f%%, '
                          'cap %.0f%% (%s)' % (
                              'enabled' if self.enabled else 'disabled',
                              self.requested * 100., self.applied * 100.,
                              self.limit.cap * 100., self.limit.reason))

    def get_status(self, eventtime):
        return {'enabled': self.enabled, 'active': self._active(eventtime),
                'requested_speed': self.requested, 'applied_speed': self.applied,
                'cap': self.limit.cap, 'reason': self.limit.reason,
                'test': eventtime < self.test_until}


def load_config(config):
    return ThermalFan(config)
