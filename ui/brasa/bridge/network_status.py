#!/usr/bin/env python3
"""Network metadata and a local appearance request handler for Brasa UI.

Publishes network and saved-file information in Brasa's database namespace.
Runs independently from Klipper's real-time process.
"""
import json
import logging
import os
import subprocess
import threading
import time
import urllib.request
from collections import deque
from concurrent.futures import ThreadPoolExecutor

from appearance import apply_pending
from alerts import read_journal
from discovery import Discovery
from file_tools import scan
from print_preview import LayerPreview, thumbnail
from wifi_control import start as start_wifi

API = 'http://127.0.0.1:7125'
GALLERY_PAGE_SIZE = 8
GALLERY_PREFETCH_LIMIT = 64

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
            value = request_value('file_request')
            if isinstance(value, dict) and value != last:
                last = value
                if isinstance(value.get('nonce'), int) and isinstance(value.get('filename'), str):
                    job = {'nonce': value['nonce'], 'filename': value['filename']}
                    pending = pool.submit(scan, job['filename'])
        except (OSError, ValueError, KeyError):
            pass
        yield


def watch_file_requests():
    # Network and preview lookups can block independently of file preparation.
    with ThreadPoolExecutor(max_workers=1) as pool:
        for _ in file_requests(pool):
            time.sleep(.4)


def request_value(key):
    url = API + '/server/database/item?namespace=brasa-ui&key=' + key
    with urllib.request.urlopen(url, timeout=2) as response:
        return json.load(response)['result']['value']


def file_thumbnail(name, *, cache_only=False):
    try:
        return thumbnail(name, cache_only=cache_only)
    except (OSError, ValueError):
        return None


def file_thumbnails(value):
    files = value.get('files')
    result = {}
    if isinstance(files, list):
        for name in files[:3]:
            if not isinstance(name, str):
                continue
            if image := file_thumbnail(name):
                result[name] = image
    return {'images': result}


def preview_prefetch_idle():
    query = ('/printer/objects/query?webhooks=state&print_stats=state'
             '&virtual_sdcard=is_active&extruder=target&heater_bed=target'
             '&ifs=busy&ad5x_setup=state')
    with urllib.request.urlopen(API + query, timeout=2) as response:
        status = json.load(response)['result']['status']
    return (status['webhooks']['state'] == 'ready'
            and status['print_stats']['state'] in ('standby', 'complete', 'cancelled')
            and not status['virtual_sdcard']['is_active']
            and status['extruder']['target'] == status['heater_bed']['target'] == 0
            and not status['ifs']['busy'] and status['ad5x_setup']['state'] == 'idle')


def gallery_names(value, limit):
    if not isinstance(value, list):
        return ()
    return tuple(dict.fromkeys(name for name in value[:limit] if isinstance(name, str)))


def gallery_requests(pool, prefetch_pool=None):
    """Publish visible tiles and warm the rest of the folder while idle."""
    request_id, task = None, None
    files, images = deque(), {}
    prefetch, warming = deque(), None
    processed, changed = 0, False
    last_published, next_idle_check = 0, 0
    while True:
        try:
            value = request_value('thumbnails_request')
            identifier = value.get('id') if isinstance(value, dict) else None
            if isinstance(identifier, str) and 0 < len(identifier) <= 80 and identifier != request_id:
                request_id = identifier
                names = gallery_names(value.get('files'), GALLERY_PAGE_SIZE)
                queued = gallery_names(value.get('prefetch'), GALLERY_PREFETCH_LIMIT)
                prefetch = deque(name for name in queued if name not in names)
                files, images = deque(), {}
                for name in names:
                    if cached := file_thumbnail(name, cache_only=True):
                        images[name] = cached
                    else:
                        files.append(name)
                processed, changed = len(images), True
                if task is not None and task[2].cancel():
                    task = None
            if task is not None and task[2].done():
                owner, filename, future = task
                task = None
                if owner == request_id:
                    if image := future.result():
                        images[filename] = image
                    processed += 1
                    changed = True
            now = time.monotonic()
            pending = bool(files) or (task is not None and task[0] == request_id)
            if changed or (pending and now - last_published >= 5):
                result = {'id': request_id, 'images': images, 'processed': processed, 'pending': pending}
                if pending:
                    result['heartbeat'] = int(now)
                publish(result, key='thumbnails')
                last_published = now
                changed = False
            if task is None and files:
                filename = files.popleft()
                if warming is not None and warming[0] == filename:
                    future = warming[1]
                else:
                    future = pool.submit(file_thumbnail, filename)
                task = request_id, filename, future
            if warming is not None and warming[1].done():
                warming = None
            if prefetch_pool is not None and task is None and warming is None and prefetch and now >= next_idle_check:
                next_idle_check = now + 4
                if preview_prefetch_idle():
                    next_idle_check = now
                    while prefetch:
                        filename = prefetch.popleft()
                        if not file_thumbnail(filename, cache_only=True):
                            warming = filename, prefetch_pool.submit(file_thumbnail, filename)
                            break
        except (OSError, ValueError, KeyError):
            pass
        yield


def active_layer(renderer, value):
    key = ('/printer/objects/query?print_stats=filename,state,info'
           '&virtual_sdcard=is_active,file_position')
    with urllib.request.urlopen(API+key, timeout=2) as response:
        status = json.load(response)['result']['status']
    job = status['print_stats']
    name = job.get('filename')
    if not name or name != value.get('filename') or job['state'] not in ('printing', 'paused'):
        return {}
    info = job.get('info') or {}
    layer = info.get('current_layer')
    position = status['virtual_sdcard'].get('file_position', 0)
    if not isinstance(layer, int) or not 0 < layer <= 100000:
        layer = renderer.at_offset(name, position) if position > 0 else 0
    if not layer:
        return {}
    image = renderer.load(name, layer)
    return {'filename': name, 'layer': layer, 'total': info.get('total_layer') or 0,
            'image': image}


def preview_requests(pool, key, render, *, keep_alive=False):
    last, pending = None, None
    next_heartbeat = 0
    while True:
        try:
            if pending is None or keep_alive:
                value = request_value(key + '_request')
                if (isinstance(value, dict) and isinstance(value.get('id'), str)
                        and 0 < len(value['id']) <= 80 and value != last):
                    if pending is not None:
                        pending.cancel()
                    last = value
                    pending = pool.submit(render, value)
                    next_heartbeat = 0
            if pending is not None:
                if pending.done():
                    try:
                        value = pending.result()
                    except (OSError, ValueError, KeyError):
                        value = {}
                    publish({'id': last['id'], **value}, key=key)
                    pending = None
                elif keep_alive:
                    now = time.monotonic()
                    if now >= next_heartbeat:
                        publish({'id': last['id'], 'pending': True, 'heartbeat': int(now)}, key=key)
                        next_heartbeat = now + 5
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
    threading.Thread(target=watch_file_requests, name='brasa-file-plans', daemon=True).start()
    renderer = LayerPreview()
    thumbnail_pool = ThreadPoolExecutor(max_workers=1)
    thumbnails = [
        preview_requests(thumbnail_pool, key, file_thumbnails, keep_alive=(key == 'job_thumbnail'))
        for key in ('job_thumbnail', 'file_thumbnail')
    ]
    prefetch_pool = ThreadPoolExecutor(max_workers=1, initializer=os.nice, initargs=(12,))
    thumbnails.append(gallery_requests(thumbnail_pool, prefetch_pool))
    layer = preview_requests(ThreadPoolExecutor(max_workers=1), 'current_layer',
                             lambda value: active_layer(renderer, value))
    discovery = Discovery()
    while True:
        try:
            for request in thumbnails:
                next(request)
            next(layer)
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
