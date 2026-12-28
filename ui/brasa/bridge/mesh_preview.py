"""Read model geometry for Brasa's isometric file previews."""
from array import array
from dataclasses import dataclass, field
import json
import math
from pathlib import PurePosixPath
import re
import struct
from urllib.parse import unquote
from xml.etree import ElementTree as ET


DEFAULT_COLOR = 0x1000000
IDENTITY = (1., 0., 0., 0., 1., 0., 0., 0., 1., 0., 0., 0.)
MAX_MODEL_BYTES = 96 * 1024 * 1024
MAX_VERTICES = 1_500_000
MAX_FACES = 2_000_000
STL_FACE = struct.Struct('<12fH')
MODEL_REL = 'http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel'
PRODUCTION_PATH = '{http://schemas.microsoft.com/3dmanufacturing/production/2015/06}path'
HEX_COLOR = re.compile(r'#[\da-fA-F]{6}(?:[\da-fA-F]{2})?')


def rgb(value):
    if isinstance(value, str) and HEX_COLOR.fullmatch(value):
        return int(value[1:7], 16)
    return DEFAULT_COLOR


@dataclass
class Mesh:
    vertices: array = field(default_factory=lambda: array('f'))
    faces: array = field(default_factory=lambda: array('I'))
    low: list = field(default_factory=lambda: [math.inf] * 3)
    high: list = field(default_factory=lambda: [-math.inf] * 3)

    def vertex(self, xyz):
        if len(self.vertices) >= MAX_VERTICES * 3 or any(abs(v) > 1e7 or not math.isfinite(v) for v in xyz):
            raise ValueError('invalid mesh vertex')
        self.vertices.extend(xyz)
        for axis, value in enumerate(xyz):
            self.low[axis] = min(self.low[axis], value)
            self.high[axis] = max(self.high[axis], value)

    def face(self, indices, color=DEFAULT_COLOR):
        if len(self.faces) >= MAX_FACES * 4 or any(i < 0 or 3*i >= len(self.vertices) for i in indices):
            raise ValueError('invalid mesh face')
        self.faces.extend((*indices, color))


def matrix(value):
    if value is None:
        return IDENTITY
    values = tuple(map(float, value.split()))
    if len(values) != 12 or any(not math.isfinite(v) or abs(v) > 1e7 for v in values):
        raise ValueError('invalid 3MF transform')
    return values


def transform(point, m):
    x, y, z = point
    return (x*m[0] + y*m[3] + z*m[6] + m[9],
            x*m[1] + y*m[4] + z*m[7] + m[10],
            x*m[2] + y*m[5] + z*m[8] + m[11])


def compose(child, parent):
    if child == IDENTITY:
        return parent
    if parent == IDENTITY:
        return child
    return tuple(child[i]*parent[j] + child[i+1]*parent[j+3] + child[i+2]*parent[j+6]
                 + (parent[9+j] if i == 9 else 0.)
                 for i in (0, 3, 6, 9) for j in range(3))


def member_path(value):
    path = PurePosixPath(unquote(value).lstrip('/'))
    if not path.parts or '..' in path.parts or '\\' in str(path):
        raise ValueError('invalid package path')
    return str(path)


def optional_member(archive, name, limit):
    try:
        member = archive.getinfo(name)
    except KeyError:
        return b''
    return archive.read(member) if member.file_size <= limit else b''


def optional_xml(archive, name):
    data = optional_member(archive, name, 4 * 1024 * 1024)
    if data and b'<!DOCTYPE' not in data.replace(b'\0', b'').upper():
        try:
            return ET.fromstring(data)
        except ET.ParseError:
            pass
    return ()


def project_palette(archive):
    try:
        config = json.loads(optional_member(archive, 'Metadata/project_settings.config', 4 * 1024 * 1024))
    except ValueError:
        return {}
    palette = {}
    if isinstance(config, dict):
        for key in ('extruder_colour', 'filament_colour'):
            colors = config.get(key)
            if isinstance(colors, list):
                palette.update((i, value[:7]) for i, value in enumerate(colors) if rgb(value) != DEFAULT_COLOR)
    return palette


def project_materials(archive, palette):
    def extruder(element):
        for entry in element.findall('metadata'):
            if entry.get('key') == 'extruder':
                value = entry.get('value', '')
                if value.isascii() and value.isdecimal() and len(value) <= 4:
                    return rgb(palette.get(int(value)-1))
        return DEFAULT_COLOR

    colors = {}
    for obj in optional_xml(archive, 'Metadata/model_settings.config'):
        if obj.tag == 'object':
            identifier = obj.get('id')
            colors[identifier, None] = extruder(obj)
            for part in obj.findall('part'):
                colors[identifier, part.get('id')] = extruder(part)
    return colors


def painted_color(value, palette):
    # Orca's simple paint leaves encode the extruder in the final nibble.
    # Subdivided paint is approximated by the model's assigned filament.
    if value and len(value) <= 3 and re.fullmatch(r'[\da-fA-F]+', value):
        bits = int(value[-1], 16)
        if bits & 3 == 0:
            index = bits >> 2
            if index < 3 and len(value) == 1:
                return rgb(palette.get(index-1))
            if index == 3 and len(value) == 2:
                return rgb(palette.get(2 + int(value[0], 16)))
            if index == 3 and len(value) == 3 and value[-2].lower() == 'f':
                return rgb(palette.get(17 + int(value[0], 16)))
    return DEFAULT_COLOR


def model_part(archive, name, palette):
    objects, build, colors = {}, [], {}
    stack = []
    mesh = None
    with archive.open(name) as source:
        if b'<!DOCTYPE' in source.peek(4096).replace(b'\0', b'').upper():
            raise ValueError('invalid 3MF XML')
        for event, element in ET.iterparse(source, events=('start', 'end')):
            if event == 'end':
                stack.pop()
            tag = element.tag.rsplit('}', 1)[-1]
            parent = stack[-1] if stack else None
            parent_tag = parent.tag.rsplit('}', 1)[-1] if parent is not None else ''
            if event == 'start':
                stack.append(element)
                if len(stack) > 32:
                    raise ValueError('invalid 3MF XML nesting')
                if tag == 'object' and parent_tag == 'resources':
                    mesh, components = Mesh(), []
                elif parent_tag == 'resources' and tag in ('basematerials', 'colorgroup'):
                    colors[element.get('id')] = []
                continue

            if tag == 'vertex' and parent_tag == 'vertices' and mesh is not None:
                mesh.vertex(tuple(float(element.attrib[axis]) for axis in ('x', 'y', 'z')))
            elif tag == 'triangle' and parent_tag == 'triangles' and mesh is not None:
                color = painted_color(element.get('paint_color'), palette)
                if color == DEFAULT_COLOR and element.get('pid') in colors:
                    color = property_color(colors, element.get('pid'), element.get('p1'))
                mesh.face(tuple(int(element.attrib[index]) for index in ('v1', 'v2', 'v3')), color)
            elif tag == 'object' and parent_tag == 'resources' and mesh is not None:
                color = property_color(colors, element.get('pid'), element.get('pindex'))
                objects[element.attrib['id']] = mesh, components, color
                mesh = None
            elif tag == 'component' and parent_tag == 'components' and mesh is not None:
                components.append(reference(element, name))
            elif tag == 'item' and parent_tag == 'build':
                build.append(reference(element, name))
            elif tag in ('base', 'color') and parent_tag in ('basematerials', 'colorgroup'):
                colors[parent.get('id')].append(rgb(element.get('displaycolor') or element.get('color')))
            if parent is not None:
                parent.remove(element)
    return objects, build


def property_color(colors, group, number):
    if group in colors and number and number.isascii() and number.isdecimal() and len(number) <= 7:
        index = int(number)
        if index < len(colors[group]):
            return colors[group][index]
    return DEFAULT_COLOR


def reference(element, local_part):
    name = member_path(element.get(PRODUCTION_PATH, local_part))
    return name, element.attrib['objectid'], matrix(element.get('transform'))


def package_meshes(archive, palette):
    name = '3D/3dmodel.model'
    for rel in optional_xml(archive, '_rels/.rels'):
        if rel.get('Type') == MODEL_REL and rel.get('TargetMode', 'Internal') == 'Internal':
            name = member_path(rel.attrib['Target'])
            break
    parsed = {}
    total_bytes = 0
    overrides = project_materials(archive, palette)

    def load(part):
        nonlocal total_bytes
        if part not in parsed:
            total_bytes += archive.getinfo(part).file_size
            if total_bytes > MAX_MODEL_BYTES:
                raise ValueError('3MF model data too large')
            parsed[part] = model_part(archive, part, palette)
        return parsed[part]

    remaining_parts = 4096

    def walk(part, object_id, placement, color, root_id, parents):
        nonlocal remaining_parts
        key = (part, object_id)
        remaining_parts -= 1
        if remaining_parts < 0 or key in parents or len(parents) >= 16:
            raise ValueError('invalid 3MF assembly')
        mesh, children, own_color = load(part)[0][object_id]
        candidate = overrides.get((root_id, object_id), DEFAULT_COLOR)
        if candidate != DEFAULT_COLOR:
            color = candidate
        elif own_color != DEFAULT_COLOR:
            color = own_color
        if mesh.faces:
            yield mesh, placement, color
        for child_part, child, child_matrix in children:
            yield from walk(child_part, child, compose(child_matrix, placement), color, root_id, (*parents, key))

    for part, object_id, placement in load(name)[1]:
        color = overrides.get((object_id, None), DEFAULT_COLOR)
        yield from walk(part, object_id, placement, color, object_id, ())


def stl_mesh(path):
    mesh = Mesh()
    with path.open('rb') as stream:
        header = stream.read(84)
        count = int.from_bytes(header[80:84], 'little')
        if len(header) == 84 and path.stat().st_size == 84 + count * STL_FACE.size:
            while block := stream.read(STL_FACE.size * 1024):
                for facet in STL_FACE.iter_unpack(block):
                    start = len(mesh.vertices) // 3
                    for vertex in (facet[3:6], facet[6:9], facet[9:12]):
                        mesh.vertex(vertex)
                    mesh.face((start, start+1, start+2))
        else:
            stream.seek(0)
            for raw in stream:
                fields = raw.split()
                if len(fields) == 4 and fields[0] == b'vertex':
                    mesh.vertex(tuple(map(float, fields[1:])))
                    count = len(mesh.vertices) // 3
                    if count % 3 == 0:
                        mesh.face((count-3, count-2, count-1))
    return mesh


def obj_mesh(path):
    mesh = Mesh()
    colors = array('I')
    with path.open('rb') as stream:
        for raw in stream:
            fields = raw.partition(b'#')[0].split()
            if not fields:
                continue
            if fields[0] == b'v' and len(fields) >= 4:
                mesh.vertex(tuple(map(float, fields[1:4])))
                channels = tuple(map(float, fields[4:7])) if len(fields) == 7 else ()
                color = DEFAULT_COLOR
                if channels and all(0 <= value <= 1 for value in channels):
                    r, g, b = (round(value * 255) for value in channels)
                    color = (r << 16) | (g << 8) | b
                colors.append(color)
            elif fields[0] == b'f' and len(fields) >= 4:
                indices = [int(value.split(b'/', 1)[0]) for value in fields[1:]]
                size = len(colors)
                indices = [index-1 if index > 0 else size+index if index < 0 else -1 for index in indices]
                for first, second in zip(indices[1:], indices[2:]):
                    face = (indices[0], first, second)
                    mesh.face(face, colors[indices[0]] if 0 <= indices[0] < size else DEFAULT_COLOR)
    return mesh
