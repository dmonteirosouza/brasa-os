#!/usr/bin/env python3
"""Network metadata and a local appearance request handler for Brasa UI.

Publishes network and saved-file information in Brasa's database namespace.
Runs independently from Klipper's real-time process.
"""
import json
import logging
from concurrent.futures import ThreadPoolExecutor
import subprocess
import time
import urllib.request

from appearance import apply_pending
from alerts import read_journal
from discovery import Discovery
from file_tools import scan
from wifi_control import start as start_wifi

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

def publish(value, key='network'):
    body = json.dumps({'namespace': 'brasa-ui', 'key': key, 'value': value}).encode()
    request = urllib.request.Request(API + '/server/database/item', data=body,
                                     headers={'Content-Type': 'application/json'}, method='POST')
    with urllib.request.urlopen(request, timeout=4) as response:
        response.read(4096)

def file_requests(pool):
    last, pending, job = None, None, None
    while True:
        try:
            if pending is not None:
                if pending.done():
                    try:
                        result = pending.result()
                    except OSError:
                        result = {'error': 'file'}
                    except ValueError as error:
                        result = {'error': str(error)}
                    publish({**job, **result}, key='file_plan')
                    pending = None
                yield
                continue
            url = API + '/server/database/item?namespace=brasa-ui&key=file_request'
            with urllib.request.urlopen(url, timeout=2) as response:
                value = json.load(response)['result']['value']
            if isinstance(value, dict) and value != last:
                last = value
                if isinstance(value.get('nonce'), int) and isinstance(value.get('filename'), str):
                    job = {'nonce': value['nonce'], 'filename': value['filename']}
                    pending = pool.submit(scan, job['filename'])
        except (OSError, ValueError, KeyError):
            pass
        yield

def main():
    log = logging.getLogger(__name__)
    try:
        start_wifi()
    except OSError:
        log.warning("Brasa Wi-Fi control unavailable")
    next_network = 0
    last_mode = None
    last_journal = None
    pool = ThreadPoolExecutor(max_workers=1)
    requests = file_requests(pool)
    discovery = Discovery()
    while True:
        try:
            next(requests)
            mode = apply_pending()
            now = time.monotonic()
            if now >= next_network or mode != last_mode:
                network = read_network()
                network['appearance'] = mode
                publish(network)
                next_network = now + 10
                last_mode = mode
                journal = read_journal()
                if journal != last_journal:
                    publish(journal, key='alerts')
                    last_journal = journal
                discovery.update()
        except OSError:
            pass  # UI rejects stale heartbeats and never controls networking.
        except (ValueError, KeyError, subprocess.SubprocessError) as error:
            log.warning('Brasa preferences temporarily unavailable: %s', error)
        time.sleep(1)


if __name__ == '__main__':
    main()
