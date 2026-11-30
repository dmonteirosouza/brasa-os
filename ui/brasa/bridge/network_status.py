#!/usr/bin/env python3
"""Network metadata and a local appearance request handler for Brasa UI.

Only its own Moonraker database key is published. No passwords or saved profiles
are enumerated. Runs independently from Klipper's real-time process.
"""
import json
import logging
import subprocess
import time
import urllib.request

from appearance import apply_pending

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
    log = logging.getLogger(__name__)
    next_network = 0
    last_mode = None
    while True:
        try:
            mode = apply_pending()
            now = time.monotonic()
            if now >= next_network or mode != last_mode:
                network = read_network()
                network['appearance'] = mode
                publish(network)
                next_network = now + 10
                last_mode = mode
        except OSError:
            pass  # UI rejects stale heartbeats and never controls networking.
        except (ValueError, KeyError, subprocess.SubprocessError) as error:
            log.warning('Brasa preferences temporarily unavailable: %s', error)
        time.sleep(1)


if __name__ == '__main__':
    main()
