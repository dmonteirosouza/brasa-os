"""Read the printer's existing event journal for the Brasa panel."""
import json
import math
from pathlib import Path
import re

JOURNAL = Path('/data/ad5x/helixscreen/config/event_journal.json')
MAX_BYTES = 512 * 1024
MAX_EVENTS = 48

KINDS = {
    'klippy_shutdown': 'klipper',
    'klippy_disconnect': 'offline',
    'klippy_ready': 'reconnected',
    'mcu_disconnect': 'mcu',
    'firmware_restart': 'restart',
    'runout': 'runout',
    'pause': 'pause',
    'gcode_error': 'command',
}
FAULTS = {
    'heater': 'heater', 'homing': 'homing', 'move': 'motion',
    'filament': 'filament', 'command': 'command', 'ifs': 'ifs',
    'mcu': 'mcu', 'temperature': 'heater',
}


def event_code(kind, category, text, detail):
    if kind == 'job_end':
        return {
            'completed': 'finished', 'cancelled': 'cancelled',
            'klippy_shutdown': 'interrupted', 'klippy_disconnect': 'interrupted',
            'interrupted': 'interrupted', 'server_exit': 'interrupted',
        }.get(detail, 'job_error')
    if kind == 'pause':
        return 'runout' if detail == 'runout' else 'pause'
    if kind in ('gcode_error', 'klippy_shutdown'):
        if re.search(r'load channel [1-4]: filament did not reach the toolhead', text):
            return 'ifs_load'
        if re.search(r'\brun[ -]?out\b|\bfilament ran out\b', text):
            return 'runout'
        if re.search(r'\bifs\b|\bslot [1-4]\b', text):
            return 'ifs'
        if category in FAULTS:
            return FAULTS[category]
    return KINDS.get(kind, 'event')


def normalize(entry):
    if not isinstance(entry, dict):
        return None
    stamp = entry.get('time')
    kind = entry.get('kind')
    if (not isinstance(stamp, (int, float)) or isinstance(stamp, bool)
            or not 0 < stamp < 4102444800 or not math.isfinite(stamp)
            or not isinstance(kind, str) or not kind):
        return None
    text = entry.get('text')
    text = text[:1024].lower() if isinstance(text, str) else ''
    category = entry.get('class')
    detail = entry.get('detail')
    code = event_code(kind, category if isinstance(category, str) else '',
                      text, detail if isinstance(detail, str) else '')
    native_id = entry.get('id')
    if isinstance(native_id, bool) or not isinstance(native_id, int):
        native_id = 0
    result = {'id': f'{int(stamp * 1000)}:{native_id}:{code}',
              'time': int(stamp), 'code': code}
    if code in ('ifs', 'ifs_load'):
        slot = re.search(r'\b(?:slot|channel) ([1-4])\b', text)
        if slot:
            result['slot'] = int(slot.group(1))
    elif code == 'heater':
        if any(term in text for term in ('extruder', 'nozzle', 'hotend')):
            result['component'] = 'nozzle'
        elif 'heater_bed' in text or 'bed heater' in text:
            result['component'] = 'bed'
    return result


def read_journal(path=JOURNAL):
    try:
        with path.open('rb') as source:
            data = source.read(MAX_BYTES + 1)
        if len(data) > MAX_BYTES:
            raise ValueError('journal size')
        payload = json.loads(data)
    except (OSError, ValueError):
        return {'available': False, 'events': []}
    if not isinstance(payload, dict) or not isinstance(payload.get('entries'), list):
        return {'available': False, 'events': []}

    events = {}
    for entry in payload['entries']:
        event = normalize(entry)
        if event:
            events[event['id']] = event
    def millis(event):
        return int(event['id'].split(':', 1)[0])

    newest = sorted(events.values(), key=millis, reverse=True)
    visible = []
    last_load_by_slot = {}
    for event in newest:
        if event['code'] == 'ifs_load':
            slot = event.get('slot')
            stamp = millis(event)
            if slot in last_load_by_slot and last_load_by_slot[slot] - stamp <= 1000:
                continue
            last_load_by_slot[slot] = stamp
        visible.append(event)
        if len(visible) == MAX_EVENTS:
            break
    return {'available': True, 'events': visible}
