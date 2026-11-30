"""Apply the two built-in Brasa themes through HelixScreen settings."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import urllib.request

SETTINGS = Path('/data/ad5x/helixscreen/config/settings.json')
SERVICE = '/etc/init.d/S70helixscreen'
PID_FILE = Path('/var/run/helixscreen.pid')
API = 'http://127.0.0.1:7125'
MODES = {'light': False, 'dark': True}


def preferences(settings):
    return settings.setdefault('plugins', {}).setdefault('settings', {}).setdefault('brasa', {})


def mode(settings):
    return 'dark' if settings.get('dark_mode') else 'light'


def pending(settings):
    request = preferences(settings).get('appearance_request')
    return request if request in ('light', 'dark') and request != mode(settings) else None


def idle():
    with urllib.request.urlopen(
        API + '/printer/objects/query?print_stats&virtual_sdcard&ifs&toolhead', timeout=3
    ) as response:
        status = json.load(response)['result']['status']
    return (
        status['print_stats']['state'] not in ('printing', 'paused')
        and not status['virtual_sdcard']['is_active']
        and not status['ifs']['busy']
    )


def save(settings_path, settings):
    with tempfile.NamedTemporaryFile(mode='w', dir=settings_path.parent, delete=False) as stream:
        temp = Path(stream.name)
        try:
            json.dump(settings, stream, ensure_ascii=False, indent=2)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
            temp.replace(settings_path)
        finally:
            temp.unlink(missing_ok=True)


def stop_screen():
    try:
        pid = int(PID_FILE.read_text().strip())
    except (OSError, ValueError):
        pid = None
    subprocess.run([SERVICE, 'stop'], check=True, timeout=6)
    if pid:
        for attempt in range(20):
            try:
                if not Path(f'/proc/{pid}/cmdline').read_bytes():
                    break  # exited processes can briefly remain as zombies
            except FileNotFoundError:
                break
            time.sleep(.05)


def apply_pending(settings_path=SETTINGS):
    settings = json.loads(settings_path.read_text())
    request = pending(settings)
    if not request or not idle():
        return mode(settings)
    try:
        stop_screen()
        settings = json.loads(settings_path.read_text())
        # Save only a request still present after HelixScreen finishes its
        # own writes, so its calibration and other preferences survive.
        request = pending(settings)
        if request:
            settings.setdefault('display', {})['theme'] = 'brasa'
            settings['dark_mode'] = MODES[request]
            preferences(settings)['appearance_request'] = 'none'
            save(settings_path, settings)
        return mode(settings)
    finally:
        subprocess.run([SERVICE, 'start'], check=True, timeout=8)
