#!/usr/bin/env python3
"""Read-only network metadata bridge for Brasa UI. Never scans or controls Wi-Fi.

Only its own Moonraker database key is written. No passwords or saved profiles
are enumerated. Runs independently from Klipper's real-time process.
"""
import json
import subprocess
import time
import urllib.request

API = 'http://127.0.0.1:7125'

def nmcli(*args):
    return subprocess.check_output(['nmcli', '--terse', '--escape', 'no', *args],
                                   text=True, timeout=4, stderr=subprocess.DEVNULL).strip()

def read_network():
    result = {'ssid': '', 'connected': False, 'updated_at': int(time.time())}
    try:
        state = nmcli('-g', 'GENERAL.STATE', 'device', 'show', 'wlan0')
        if state.startswith('100'):
            # Query the actual SSID, since the connection profile can have a
            # different friendly name. No wireless scan or password field.
            profile = nmcli('-g', 'GENERAL.CON-UUID', 'device', 'show', 'wlan0')
            ssid = nmcli('-g', '802-11-wireless.ssid', 'connection', 'show', 'uuid', profile)
            result.update(ssid=ssid[:128], connected=True)
    except (subprocess.SubprocessError, OSError):
        result['unavailable'] = True
    return result

def publish(value):
    body = json.dumps({'namespace': 'brasa-ui', 'key': 'network', 'value': value}).encode()
    request = urllib.request.Request(API + '/server/database/item', data=body,
                                     headers={'Content-Type': 'application/json'}, method='POST')
    with urllib.request.urlopen(request, timeout=4) as response:
        response.read(4096)

def main():
    while True:
        try:
            publish(read_network())
        except (OSError, ValueError):
            pass  # UI rejects stale heartbeats; never controls networking.
        time.sleep(10)

if __name__ == '__main__':
    main()
