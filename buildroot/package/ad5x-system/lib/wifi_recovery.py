#!/usr/bin/python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Recover the observed RTL8821CU TX-report stall, not ordinary Wi-Fi loss."""
import logging
import os
from pathlib import Path
import re
import signal
import subprocess
import time


class RecoveryGate:
    """All times are monotonic; a wall-clock/NTP step cannot trigger a reset."""
    def __init__(self):
        self.seen_connected = False
        self.offline_since = None
        self.watermark = -1.0
        self.pending = set()
        self.attempts = 0
        self.last_attempt = None

    def observe(self, now, connected, enabled, reports):
        if enabled is not True or connected is None:
            self.offline_since = None
            self.pending.clear()
            self.watermark = max([self.watermark] + reports)
            self.seen_connected = False
            return False
        if connected:
            self.seen_connected = True
            self.offline_since = None
            self.pending.clear()
            self.watermark = max([self.watermark] + reports)
            return False
        if not self.seen_connected:
            self.watermark = max([self.watermark] + reports)
            return False
        if self.offline_since is None:
            self.offline_since = now
        self.pending = set(sorted(self.pending.union(
            t for t in reports if t > self.watermark))[-3:])
        if (now - self.offline_since < 15 or len(self.pending) < 3
                or self.attempts >= 3
                or (self.last_attempt is not None and now - self.last_attempt < 120)):
            return False
        self.attempts += 1
        self.last_attempt = now
        self.watermark = max([self.watermark] + reports)
        self.pending.clear()
        self.offline_since = None
        return True


def command(*argv):
    try:
        result = subprocess.run(argv, capture_output=True, text=True, timeout=4,
                                env={**os.environ, 'LC_ALL': 'C'})
        return result.stdout if result.returncode == 0 else None
    except (OSError, subprocess.TimeoutExpired):
        return None


def adapter(sysroot=Path('/sys')):
    """Only the built-in Realtek interface; never reset its hub or other USBs."""
    device = sysroot / 'class/net/wlan0/device'
    try:
        interface = device.resolve(strict=True)
        driver = (device / 'driver').resolve(strict=True)
        if driver.name != 'rtw_8821cu':
            return None
        if ((interface.parent / 'idVendor').read_text().strip() != '0bda'
                or (interface.parent / 'idProduct').read_text().strip() != 'c811'):
            return None
        if not re.fullmatch(r'[0-9]+-[0-9.]+:[0-9]+\.[0-9]+', interface.name):
            return None
        if not (driver / interface.name).is_symlink():
            return None
        return driver, interface.name
    except (OSError, RuntimeError):
        return None


def tx_reports(text, interface):
    pattern = (r'^\[\s*([0-9.]+)\]\s+rtw_8821cu\s+' + re.escape(interface)
               + r': failed to get tx report from firmware$')
    return [float(m.group(1)) for m in re.finditer(pattern, text, re.MULTILINE)]


def rebind(driver, interface):
    # If stopped during the delay, the finally block still reattaches the driver.
    detached = False
    try:
        (driver / 'unbind').write_text(interface + '\n')
        detached = True
        time.sleep(2)
    finally:
        if detached:
            (driver / 'bind').write_text(interface + '\n')


def stop(*_):
    raise SystemExit(0)


def main():
    log_path = Path('/data/ad5x/printer_data/logs/wifi-recovery.log')
    log_path.parent.mkdir(parents=True, exist_ok=True)
    logging.basicConfig(filename=log_path, level=logging.INFO,
                        format='%(asctime)s %(message)s')
    gate = RecoveryGate()
    recovering_since = None
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    logging.info('started; RTL8821CU only, maximum 3 recoveries per service start')
    while True:
        if Path('/data/ad5x/wifi-recovery.disable').exists():
            return
        if Path('/data/ad5x/wifi.disable').exists():
            gate.observe(time.monotonic(), None, False, [])
            time.sleep(5)
            continue
        selected = adapter()
        if selected is None:
            gate.observe(time.monotonic(), None, None, [])
            time.sleep(5)
            continue
        driver, interface = selected
        radio = command('nmcli', 'radio', 'wifi')
        link = command('iw', 'dev', 'wlan0', 'link')
        kernel = command('dmesg')
        enabled = None if radio is None else radio.strip() == 'enabled'
        connected = None
        if link is not None:
            if link.startswith('Connected to '):
                connected = True
            elif link.strip() == 'Not connected.':
                connected = False
        # Failed diagnostics must not be mistaken for a disconnected interface.
        if kernel is None:
            connected = None
        reports = tx_reports(kernel or '', interface)
        if connected is True and recovering_since is not None:
            logging.info('association restored after %.1f seconds',
                         time.monotonic() - recovering_since)
            recovering_since = None
        if gate.observe(time.monotonic(), connected, enabled, reports):
            # Recheck the owner's radio switch immediately before touching sysfs.
            if (command('nmcli', 'radio', 'wifi') or '').strip() == 'enabled':
                if adapter() != selected:
                    continue
                logging.warning('TX-report stall; rebinding %s (attempt %d/3)',
                                interface, gate.attempts)
                try:
                    recovering_since = time.monotonic()
                    rebind(driver, interface)
                except OSError:
                    logging.exception('rebind failed; stopping recovery service')
                    return
        time.sleep(5)


if __name__ == '__main__':
    main()
