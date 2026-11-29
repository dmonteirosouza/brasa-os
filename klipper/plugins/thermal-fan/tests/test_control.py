#!/usr/bin/env python3
import importlib.util
import pathlib
import random
import types
import unittest

path = pathlib.Path(__file__).parents[1] / 'extras/thermal_fan.py'
spec = importlib.util.spec_from_file_location('thermal_fan_test', path)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class ControlTests(unittest.TestCase):
    def test_only_reduces_and_clamps(self):
        c = m.CoolingLimit()
        rng = random.Random(3)
        for _ in range(1000):
            request = rng.random()
            value = c.update(rng.uniform(220, 260), 255, rng.random(), request, 1)
            self.assertTrue(0 <= value <= request)

    def test_low_request_reduced_immediately(self):
        c = m.CoolingLimit()
        self.assertAlmostEqual(c.update(252, 255, 1, .4, 1), .35)

    def test_large_deficit_can_cut_part_fan(self):
        c = m.CoolingLimit()
        for _ in range(4):
            value = c.update(243, 255, 1, 1, 1)
        self.assertEqual(value, 0)

    def test_hysteresis_and_slow_recovery(self):
        c = m.CoolingLimit()
        c.cap = .4
        for _ in range(10):
            self.assertEqual(c.update(253.6, 255, .8, .9, 1), .4)
        for _ in range(4):
            self.assertEqual(c.update(255, 255, .8, .9, 1), .4)
        self.assertAlmostEqual(c.update(255, 255, .8, .9, 1), .41)

    def test_saturation_prevents_recovery_even_at_target(self):
        c = m.CoolingLimit()
        c.cap = .4
        for _ in range(30):
            self.assertEqual(c.update(255, 255, 1, .9, 1), .4)

    def test_inactive_and_slicer_off(self):
        c = m.CoolingLimit()
        c.cap = .2
        self.assertEqual(c.update(240, 255, 1, .9, 1, active=False), .9)
        self.assertEqual(c.update(240, 255, 1, 0, 1), 0)
        self.assertEqual(c.cap, 1)
        self.assertEqual(c.update(25, 0, 0, .9, 1), .9)

    def test_delayed_tick_does_not_create_large_recovery_jump(self):
        c = m.CoolingLimit()
        c.cap = .2
        c.stable = 5
        self.assertAlmostEqual(c.update(255, 255, .8, 1, 100), .25)

    def rig(self):
        t = m.ThermalFan.__new__(m.ThermalFan)
        t.shutdown = False
        t.reactor = types.SimpleNamespace(monotonic=lambda: 10.)
        t.printer = types.SimpleNamespace(command_error=ValueError)
        t.ifs = types.SimpleNamespace(busy=False)
        t.requested = .9
        t.temporary = None
        t.applied = .4
        t.enabled = True
        t.test_until = 0
        t.print_stats = types.SimpleNamespace(get_status=lambda now: {'state': 'printing'})
        t.heater = types.SimpleNamespace(get_status=lambda now: {
            'temperature': 253.5, 'target': 255., 'power': 1.})
        t.limit = m.CoolingLimit()
        t.limit.cap = .4
        t.writes = []
        t.original = t.writes.append
        return t

    def test_ifs_preserves_slicer_request_and_limited_restore(self):
        t = self.rig()
        t.ifs.busy = True
        t._request(1.)
        self.assertEqual(t.requested, .9)
        t._request(.4)  # Stock template restores the previous actual fan.
        self.assertEqual(t.requested, .9)
        t.ifs.busy = False
        t._apply(11., 1.)
        self.assertIsNone(t.temporary)
        self.assertEqual(t.requested, .9)
        self.assertLessEqual(t.applied, .4)

    def test_shutdown_queues_no_pwm(self):
        t = self.rig()
        t._shutdown()
        t._request(0)
        t._apply(11., 1.)
        self.assertEqual(t.writes, [])

    def test_disable_restores_requested_cooling(self):
        t = self.rig()
        t.enabled = False
        t._apply(11., 1.)
        self.assertEqual(t.applied, .9)

    def test_stats_name_is_not_shadowed(self):
        # Klipper collects any object's stats attribute as a callback.
        reactor = types.SimpleNamespace(register_timer=lambda callback: object())
        printer = types.SimpleNamespace(
            get_reactor=lambda: reactor,
            lookup_object=lambda name: types.SimpleNamespace(
                register_command=lambda *args, **kwargs: None),
            register_event_handler=lambda *args: None)
        config = types.SimpleNamespace(
            get_printer=lambda: printer,
            getboolean=lambda key, default: default,
            getfloat=lambda key, default, **kwargs: default)
        t = m.ThermalFan(config)
        self.assertFalse(hasattr(t, 'stats'))

    def test_test_mode_expires(self):
        t = self.rig()
        t.print_stats = None
        t.test_until = 10.
        self.assertTrue(t._active(9.))
        self.assertFalse(t._active(10.))


if __name__ == '__main__':
    unittest.main()
