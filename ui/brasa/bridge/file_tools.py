"""Read the tool commands of a saved Kiln G-code file for the touch screen."""
import math
from pathlib import Path
import re
from stat import S_ISREG

GCODE_ROOT = Path('/data/ad5x/printer_data/gcodes')
TOOL = re.compile(rb'T(\d+)(?:\s|$)', re.I)
START_TOOL = re.compile(rb'(?:^|\s)TOOL=(-?\d+)(?=\s|$)', re.I)
HINT = re.compile(rb'^; brasa_tool: T([0-3]) ([A-Za-z0-9_-]+) (#[0-9A-Fa-f]{6})\s*$')
COLOR = re.compile(r'#[0-9a-fA-F]{6}')
SPECIAL = (b'IFS_LOAD', b'IFS_SWAP', b'IFS_MAP_TOOL', b'IFS_MAP_MODE', b'START_PRINT')


def split_comment(value, delimiter):
    return [part.strip().strip('"') for part in value.decode('utf-8', 'replace').strip().split(delimiter)]


def library_path(filename, root=GCODE_ROOT):
    if not isinstance(filename, str) or not 0 < len(filename) < 512:
        raise ValueError('path')
    if any(part in ('', '.', '..') or part.startswith('.') for part in filename.split('/')):
        raise ValueError('path')
    path = (root / filename).resolve(strict=True)
    if root.resolve() not in path.parents or not S_ISREG(path.stat().st_mode):
        raise ValueError('path')
    return path


def gcode_path(filename, root=GCODE_ROOT):
    path = library_path(filename, root)
    if path.suffix.lower() != '.gcode':
        raise ValueError('format')
    return path


def scan(filename, root=GCODE_ROOT):
    path = gcode_path(filename, root)
    tools, hints, used = set(), {}, {}
    start = False
    universal = False
    with path.open('rb') as source:
        stat = path.stat()
        for raw in source:
            line = raw.lstrip()
            # Moves and ordinary machine commands cannot affect the tool plan.
            if not line.startswith((b';', b'T', b't', b'P', b'p', b'I', b'i',
                                    b'S', b's', b'A', b'a')):
                continue
            if line.startswith(b';'):
                line = line.rstrip()
                if line.startswith(b'; brasa_tool:'):
                    hint = HINT.fullmatch(line)
                    if hint:
                        tool, material, color = hint.groups()
                        hints[int(tool)] = (material.decode().upper(), color.decode().upper())
                elif line.startswith(b'; printer_settings_id '):
                    universal = b'ad5x' in line.lower() and b'universal' in line.lower()
                elif line.startswith((b'; filament_type ', b'; filament_colour ', b'; filament used [mm] ')):
                    key, _, values = line[2:].partition(b'=')
                    used[key.strip()] = split_comment(values, ',' if b'[mm]' in key else ';')
                continue
            command = line.split(b';', 1)[0].strip()
            if not command:
                continue
            if command[:1].upper() == b'T':
                tool = TOOL.match(command)
                if tool:
                    tools.add(int(tool[1]))
            verb = command.split(None, 1)[0].upper()
            if verb == b'PRINT_START':
                selection = START_TOOL.search(command)
                if start or not selection:
                    raise ValueError('native')
                tools.add(int(selection[1]))
                start = True
            elif verb in SPECIAL or verb.startswith(b'AD5X_'):
                raise ValueError('native')

    if any(tool >= 4 for tool in tools):
        raise ValueError('slots')
    if not start or not tools or min(tools) < 0:
        raise ValueError('native')
    lengths = used.get(b'filament used [mm]', [])
    try:
        consuming = [index for index, length in enumerate(lengths) if math.isfinite(float(length)) and float(length) > 0]
    except ValueError:
        consuming = []
    types = used.get(b'filament_type', [])
    colors = used.get(b'filament_colour', [])
    slots = []
    for tool in sorted(tools):
        # Older Universal uploads can encode a physical T number different from
        # the slicer index. A single consumed filament is unambiguous.
        index = consuming[0] if len(tools) == len(consuming) == 1 else tool
        material = types[index].upper() if index < len(types) else ''
        color = colors[index] if index < len(colors) else ''
        material, color = hints.get(tool, (material, color))
        if not re.fullmatch(r'[A-Z0-9_-]{1,20}', material):
            raise ValueError('intent')
        slots.append({'tool':tool, 'material':material, 'color':color.upper() if COLOR.fullmatch(color) else ''})
    if len(tools) > 1 and (universal or consuming and set(consuming) != tools) and not tools <= hints.keys():
        raise ValueError('intent')
    latest = path.stat()
    if (latest.st_mtime_ns, latest.st_size) != (stat.st_mtime_ns, stat.st_size):
        raise ValueError('changed')
    return {'tools': slots, 'size': stat.st_size, 'modified': stat.st_mtime}
