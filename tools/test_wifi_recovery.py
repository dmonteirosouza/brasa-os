#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline guards: no hardware or network writes. Run with Python's unittest."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[1] / 'buildroot/package/ad5x-system/lib/wifi_recovery.py'
spec = importlib.util.spec_from_file_location('wifi_recovery', SOURCE)
wifi = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wifi)


class RecoveryTests(unittest.TestCase):
    def connected_gate(self):
        gate = wifi.RecoveryGate()
        self.assertFalse(gate.observe(100, True, True, [10, 11, 12]))
        return gate

    def test_normal_ap_loss_and_old_reports_do_not_reset(self):
        gate = self.connected_gate()
        for now in (105, 120, 200):
            self.assertFalse(gate.observe(now, False, True, [10, 11, 12]))

    def test_requires_previously_connected(self):
        gate = wifi.RecoveryGate()
        for now in (1, 30, 90):
            self.assertFalse(gate.observe(now, False, True, [20, 21, 22]))

    def test_fresh_reports_and_sustained_disconnect(self):
        gate = self.connected_gate()
        self.assertFalse(gate.observe(105, False, True, [20, 21, 22]))
        self.assertFalse(gate.observe(119, False, True, [20, 21, 22]))
        self.assertTrue(gate.observe(120, False, True, [20, 21, 22]))
        self.assertFalse(gate.observe(140, False, True, [20, 21, 22]))

    def test_brief_scan_loss_does_not_reset(self):
        gate = self.connected_gate()
        self.assertFalse(gate.observe(105, False, True, [20, 21, 22]))
        self.assertFalse(gate.observe(110, True, True, [20, 21, 22]))
        self.assertFalse(gate.observe(200, False, True, [20, 21, 22]))

    def test_radio_off_and_failed_diagnostics_are_fail_closed(self):
        for connected, enabled in ((False, False), (False, None), (None, True)):
            gate = self.connected_gate()
            self.assertFalse(gate.observe(105, False, True, [20, 21, 22]))
            self.assertFalse(gate.observe(130, connected, enabled, [20, 21, 22]))
            self.assertFalse(gate.observe(200, False, True, [30, 31, 32]))

    def test_cooldown_and_attempt_limit(self):
        gate = self.connected_gate()
        for now, expected in ((120, True), (150, False), (240, True),
                              (360, True), (480, False)):
            gate.observe(now - 20, True, True, [])
            gate.observe(now - 16, False, True, [now, now + 1, now + 2])
            self.assertEqual(expected, gate.observe(now, False, True, [now, now + 1, now + 2]))

    def test_reports_are_for_this_driver_interface_only(self):
        text = ('[ 10.5] rtw_8821cu 2-1.4:1.0: failed to get tx report from firmware\n'
                '[ 11.5] rtw_8821cu 2-1.3:1.0: failed to get tx report from firmware\n'
                '[ 12.5] other 2-1.4:1.0: failed to get tx report from firmware\n')
        self.assertEqual([10.5], wifi.tx_reports(text, '2-1.4:1.0'))

    def test_only_the_exact_usb_adapter_is_selected(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            interface = root / 'devices/2-1.4/2-1.4:1.0'
            driver = root / 'bus/usb/drivers/rtw_8821cu'
            interface.mkdir(parents=True)
            driver.mkdir(parents=True)
            (interface.parent / 'idVendor').write_text('0bda\n')
            (interface.parent / 'idProduct').write_text('c811\n')
            (interface / 'driver').symlink_to(driver)
            (driver / interface.name).symlink_to(interface)
            (root / 'class/net/wlan0').mkdir(parents=True)
            (root / 'class/net/wlan0/device').symlink_to(interface)
            self.assertEqual((driver.resolve(), interface.name), wifi.adapter(root))
            (interface.parent / 'idProduct').write_text('0000\n')
            self.assertIsNone(wifi.adapter(root))

    def test_termination_after_unbind_still_rebinds(self):
        with tempfile.TemporaryDirectory() as folder:
            driver = Path(folder)
            with patch.object(wifi.time, 'sleep', side_effect=SystemExit(0)):
                with self.assertRaises(SystemExit):
                    wifi.rebind(driver, '2-1.4:1.0')
            self.assertEqual('2-1.4:1.0\n', (driver / 'unbind').read_text())
            self.assertEqual('2-1.4:1.0\n', (driver / 'bind').read_text())


if __name__ == '__main__':
    unittest.main()
