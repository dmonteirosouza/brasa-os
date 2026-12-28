"""Render isometric previews from a file's toolpaths or model geometry."""
from array import array
import hashlib
from itertools import chain, product
import math
from pathlib import Path
import re
import struct
import threading
from xml.etree import ElementTree
from zipfile import BadZipFile, ZipFile

from PIL import Image, ImageColor, ImageDraw, ImageFilter

from file_tools import COLOR, GCODE_ROOT, HINT, START_TOOL, TOOL, gcode_path, library_path, split_comment
from mesh_preview import DEFAULT_COLOR, IDENTITY, MAX_MODEL_BYTES, obj_mesh, package_meshes, project_palette, stl_mesh, transform


AXES = re.compile(rb'([XYZEIJR])\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+))', re.I)
MOVE = re.compile(rb'^G0*([0-3])(?=\s|[XYZEIJR]|$)(.*)', re.I)
STATS_LAYER = re.compile(rb'^SET_PRINT_STATS_INFO\b.*?\bCURRENT_LAYER=(\d+)', re.I)
COMMENT_LAYER = re.compile(rb'^;\s*LAYER\s*:\s*(\d+)\s*$', re.I)
FEATURE = re.compile(rb'^;\s*(?:TYPE|FEATURE)\s*:\s*(.+)', re.I)
MAX_SEGMENTS = 12000
MAX_DRAWN_FACES = 48000
MAX_TOOLPATH_BYTES = 160 * 1024 * 1024
THUMBNAIL_SIZE = (196, 152)
THUMBNAIL_VERSION = 5
NEUTRAL = '#A9B8C8'
TOOLPATH_FORMATS = {'.gcode', '.gco', '.g', '.nc'}
PLATE_FILE = re.compile(r'Metadata/plate_(\d+)\.gcode', re.I)
SIN_45 = math.sqrt(.5)
WALL, SKIN, AUXILIARY = 1, 2, 3
FEATURES = {
    b'outer wall': WALL, b'wall-outer': WALL, b'external perimeter': WALL,
    b'top surface': SKIN, b'top solid infill': SKIN, b'skin': SKIN,
    b'skirt': AUXILIARY, b'brim': AUXILIARY, b'skirt/brim': AUXILIARY,
    b'prime tower': AUXILIARY, b'wipe tower': AUXILIARY,
}
_render_lock = threading.Lock()


def arc_points(start, end, values, clockwise):
    if 'I' not in values and 'J' not in values:
        return [end]
    center = (start[0] + values.get('I', 0), start[1] + values.get('J', 0))
    radius = math.dist(start[:2], center)
    if radius < .001:
        return [end]
    first = math.atan2(start[1] - center[1], start[0] - center[0])
    last = math.atan2(end[1] - center[1], end[0] - center[0])
    sweep = (first - last if clockwise else last - first) % math.tau or math.tau
    count = max(2, min(120, math.ceil(radius * sweep / .7)))
    sign = -1 if clockwise else 1
    return [(center[0] + radius * math.cos(first + sign*sweep*i/count),
             center[1] + radius * math.sin(first + sign*sweep*i/count), end[2])
            for i in range(1, count)] + [end]


def deposition(path, archive=None):
    """Yield (layer, byte offset, start XYZ, end XYZ, tool, feature)."""
    position = [0., 0., 0., 0.]
    xyz_absolute = e_absolute = True
    extruder_origin = 0.
    layer_hint = 0
    seen_layer = 0
    previous_z = None
    tool = 0
    feature = 0
    with (archive.open(path) if archive is not None else path.open('rb')) as source:
        offset = 0
        for raw in source:
            offset += len(raw)
            line = raw.strip()
            if line.startswith(b';'):
                if number := COMMENT_LAYER.match(line):
                    layer_hint = int(number[1]) + 1
                elif line.replace(b' ', b'') in (b';LAYER_CHANGE', b';CHANGE_LAYER'):
                    layer_hint = max(layer_hint, seen_layer) + 1
                elif match := FEATURE.match(line):
                    feature = FEATURES.get(match[1].lower(), 0)
                continue
            line = line.split(b';', 1)[0].strip().upper()
            if selection := TOOL.match(line):
                tool = int(selection[1])
                continue
            if line.startswith(b'PRINT_START '):
                selection = START_TOOL.search(line)
                if selection and int(selection[1]) >= 0:
                    tool = int(selection[1])
                continue
            if layer := STATS_LAYER.match(line):
                layer_hint = int(layer[1])
                continue
            if line in (b'G90', b'G91'):
                xyz_absolute = line == b'G90'
                continue
            if line in (b'M82', b'M83'):
                e_absolute = line == b'M82'
                continue
            if line.startswith(b'G92') and (len(line) == 3 or line[3:4] in b' \tE'):
                for axis, value in AXES.findall(line[3:]):
                    if axis == b'E':
                        extruder_origin = position[3] - float(value)
                continue
            match = MOVE.match(line)
            if not match:
                continue
            values = {axis.decode(): float(value) for axis, value in AXES.findall(match[2])}
            if any(not math.isfinite(value) for value in values.values()):
                continue
            start = tuple(position[:3])
            for index, axis in enumerate('XYZ'):
                if axis in values:
                    position[index] = values[axis] if xyz_absolute else position[index] + values[axis]
            old_e = position[3]
            if 'E' in values:
                position[3] = (values['E'] + extruder_origin if xyz_absolute and e_absolute
                               else old_e + values['E'])
            if any(abs(value)>10000 for value in position[:3]):
                continue
            if position[3] <= old_e + .00001:
                continue
            end = tuple(position[:3])
            arc = match[1] in (b'2', b'3')
            if not arc and start[:2] == end[:2]:
                continue
            if layer_hint:
                seen_layer = layer_hint
            elif previous_z is None or abs(end[2] - previous_z) >= .015:
                seen_layer += 1
            previous_z = end[2]
            for point in arc_points(start, end, values, match[1] == b'2') if arc else [end]:
                yield seen_layer, offset, start, point, tool, feature
                start = point


def sample(moves, project, surfaces=False):
    """Reserve more segments for the visible walls and top surfaces."""
    limits = (3000, 16000, 6000) if surfaces else (MAX_SEGMENTS,)
    buffers = [[] for _ in limits]
    counts, strides = [0]*len(limits), [1]*len(limits)
    bounds = [math.inf, math.inf, -math.inf, -math.inf]
    for _, _, start, end, tool, feature in moves:
        if surfaces and feature == AUXILIARY:
            continue
        group = feature if surfaces else 0
        index = counts[group]
        counts[group] += 1
        x1, y1, depth1 = project(start)
        x2, y2, depth2 = project(end)
        bounds = [min(bounds[0], x1, x2), min(bounds[1], y1, y2),
                  max(bounds[2], x1, x2), max(bounds[3], y1, y2)]
        if index % strides[group] == 0:
            if len(buffers[group]) == limits[group]:
                buffers[group] = buffers[group][::2]
                strides[group] *= 2
            if index % strides[group] == 0:
                buffers[group].append((x1, y1, depth1, x2, y2, depth2, tool, feature))
    return [line for lines in buffers for line in lines], bounds


def merged_walls(moves):
    """Keep curved wall contours continuous when fitting the thumbnail budget."""
    previous = None
    for move in moves:
        if previous is not None:
            layer, _, start, join, tool, feature = previous
            if (feature == WALL and move[5] == WALL and move[0] == layer
                    and move[4] == tool and move[2] == join):
                end = move[3]
                x, y = end[0]-start[0], end[1]-start[1]
                u, v = join[0]-start[0], join[1]-start[1]
                squared = x*x+y*y
                # At thumbnail scale the chord follows the same edge.
                if (end[2] == join[2] == start[2] and squared <= 16
                        and 0 < u*x+v*y < squared and (u*y-v*x)**2 <= .07**2*squared):
                    previous = (layer, move[1], start, end, tool, feature)
                    continue
            yield previous
        previous = move
    if previous is not None:
        yield previous


def isometric_view(point):
    # Default Z-up camera in HelixScreen's GCodeCamera::reset at
    # v1.2.0-alpha.1 (GPL-3.0-or-later). Kiln uses the same -45°/+45°
    # orthographic view to match the OrcaSlicer thumbnail.
    x, y, z = point
    toward_camera = (y - x) * SIN_45
    return (-(x + y) * SIN_45, (toward_camera - z) * SIN_45,
            (toward_camera + z) * SIN_45)


def frame(bounds, size):
    left, top, right, bottom = bounds
    width, height = size
    scale = min((width-24)/max(.01, right-left), (height-20)/max(.01, bottom-top))
    return scale, (width-scale*(left+right))/2, (height-scale*(top+bottom))/2


class PreviewSurface:
    """Rasterize against the camera depth so near surfaces hide far ones."""

    def __init__(self, size):
        self.width, self.height = size
        self.image = Image.new('RGBA', size)
        self.pixels = self.image.load()
        self.depth = array('f', [-math.inf]) * (self.width*self.height)

    def bounds(self, xs, ys, padding=0):
        return (max(0, math.floor(min(xs)-padding)),
                max(0, math.floor(min(ys)-padding)),
                min(self.width-1, math.ceil(max(xs)+padding)),
                min(self.height-1, math.ceil(max(ys)+padding)))

    def bead(self, start, end, radius, shades):
        x1, y1, z1 = start
        x2, y2, z2 = end
        dx, dy, dz = x2-x1, y2-y1, z2-z1
        length_squared = max(dx*dx + dy*dy, 1e-8)
        length = math.sqrt(length_squared)
        left, top, right, bottom = self.bounds((x1, x2), (y1, y2), radius+.5)
        edge_squared = (radius+.5)**2
        for y in range(top, bottom+1):
            row = y*self.width
            for x in range(left, right+1):
                tx, ty = x+.5-x1, y+.5-y1
                t = max(0., min(1., (tx*dx + ty*dy)/length_squared))
                rx, ry = tx-t*dx, ty-t*dy
                distance_squared = rx*rx + ry*ry
                if distance_squared >= edge_squared:
                    continue
                crown = math.sqrt(max(0., radius*radius-distance_squared))
                depth = z1+t*dz+crown
                if depth < self.depth[row+x]:
                    continue
                # Camera-relative light rounds the strand without changing its hue.
                side = (ry*dx-rx*dy)/length
                light = max(0., min(1., (crown*.9 + side*.36)/radius))
                rgb = shades[round(31*light)]
                alpha = min(255, round((radius+.5-math.sqrt(distance_squared))*255))
                if alpha == 0:
                    continue
                if alpha < 255:
                    old = self.pixels[x, y]
                    opacity = alpha+(old[3]*(255-alpha)+127)//255
                    if opacity:
                        rgb = tuple((c*alpha*255+p*old[3]*(255-alpha))//(opacity*255) for c,p in zip(rgb, old))
                    alpha = opacity
                self.pixels[x, y] = (*rgb, alpha)
                self.depth[row+x] = depth

    def triangle(self, a, b, c, color):
        x1, y1, z1 = a
        ux, uy, uz = (b[i]-a[i] for i in range(3))
        vx, vy, vz = (c[i]-a[i] for i in range(3))
        area = ux*vy-uy*vx
        if abs(area) < 1e-5:
            return
        left, top, right, bottom = self.bounds((a[0], b[0], c[0]), (a[1], b[1], c[1]))
        for y in range(top, bottom+1):
            row = y*self.width
            for x in range(left, right+1):
                dx, dy = x+.5-x1, y+.5-y1
                u, v = (dx*vy-dy*vx)/area, (dy*ux-dx*uy)/area
                if u < -1e-6 or v < -1e-6 or u+v > 1.000001:
                    continue
                depth = z1+u*uz+v*vz
                if depth >= self.depth[row+x]:
                    self.depth[row+x] = depth
                    self.pixels[x, y] = color


def with_shadow(image):
    bounds = image.getbbox()
    if not bounds:
        return None
    left, _, right, bottom = bounds
    span = right-left
    height = max(2, span*.045)
    mask = Image.new('L', image.size)
    ImageDraw.Draw(mask).ellipse((left+span*.08, bottom-height,
                                 right-span*.08, bottom+height), fill=88)
    shadow = Image.new('RGBA', image.size, (4, 13, 20))
    shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(3)))
    shadow.alpha_composite(image)
    return shadow


def strand_shades(color):
    index = ImageColor.getrgb(color)
    if max(index) < 35:
        index = tuple(channel+42 for channel in index)
    return [tuple(round(channel*(.80+.20*shade/31)) for channel in index)
            for shade in range(32)]


def image_for(moves, size, palette, layer=False):
    def top_view(point):
        x, y, _ = point
        return x, -y, 0

    if not layer:
        moves = merged_walls(moves)
    lines, bounds = sample(moves, top_view if layer else isometric_view, surfaces=not layer)
    if not lines:
        return None
    scale, shift_x, shift_y = frame(bounds, size)
    if layer:
        image = Image.new('RGBA', size)
        draw = ImageDraw.Draw(image)
        for x1, y1, _, x2, y2, _, tool, _ in lines:
            draw.line((shift_x+x1*scale, shift_y+y1*scale,
                       shift_x+x2*scale, shift_y+y2*scale), fill=palette.get(tool, NEUTRAL), width=2)
        return image
    surface = PreviewSurface(size)
    shades = {tool: strand_shades(color) for tool, color in palette.items()}
    neutral = strand_shades(NEUTRAL)
    radius = max(1.05, min(4., scale*.225))
    for x1, y1, z1, x2, y2, z2, tool, feature in lines:
        surface.bead((shift_x+x1*scale, shift_y+y1*scale, z1*scale),
                     (shift_x+x2*scale, shift_y+y2*scale, z2*scale),
                     radius*1.16 if feature == SKIN else radius,
                     shades.get(tool, neutral))
    return with_shadow(surface.image)


def mesh_image(parts):
    parts = [(mesh, matrix, color) for mesh, matrix, color in parts if mesh.faces]
    if not parts:
        return None
    corners = [isometric_view(transform(point, matrix))
               for mesh, matrix, _ in parts
               for point in product(*zip(mesh.low, mesh.high))]
    xs, ys, _ = zip(*corners)
    scale, shift_x, shift_y = frame((min(xs), min(ys), max(xs), max(ys)), THUMBNAIL_SIZE)
    total = sum(len(mesh.faces)//4 for mesh, _, _ in parts)
    surface = PreviewSurface(tuple(2*s for s in THUMBNAIL_SIZE))
    neutral = int(NEUTRAL[1:], 16)
    for mesh, matrix, material in parts:
        count = len(mesh.faces)//4
        budget = max(12, MAX_DRAWN_FACES*count//total)
        step = max(1, math.ceil(count/budget))
        projected = {}
        for i in range(0, len(mesh.faces), 4*step):
            v1, v2, v3, face_color = mesh.faces[i:i+4]
            points = []
            for vertex in (v1, v2, v3):
                if vertex not in projected:
                    offset = 3*vertex
                    p = mesh.vertices[offset:offset+3]
                    projected[vertex] = isometric_view(transform(p, matrix))
                points.append(projected[vertex])
            a, b, c = points
            ux, uy, uz = (b[i]-a[i] for i in range(3))
            vx, vy, vz = (c[i]-a[i] for i in range(3))
            nx, ny, nz = uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx
            length = math.hypot(nx, ny, nz)
            if length == 0:
                continue
            facing = 1 if nz >= 0 else -1
            light = .59 + .41 * max(0., facing*(-nx-2*ny+2*nz)/(3*length))
            color = face_color if face_color != DEFAULT_COLOR else material
            if color == DEFAULT_COLOR:
                color = neutral
            fill = tuple(round(((color >> bits) & 255)*light) for bits in (16, 8, 0))
            triangle = ((2*(x*scale+shift_x), 2*(y*scale+shift_y), 2*z*scale) for x, y, z in points)
            surface.triangle(*triangle, (*fill, 255))
    return with_shadow(surface.image.resize(THUMBNAIL_SIZE, Image.Resampling.LANCZOS))


def identity(path):
    stat = path.stat()
    return str(path), stat.st_mtime_ns, stat.st_size


def render_cached(directory, kind, key, render, capacity):
    name = 'brasa-' + kind + '-' + hashlib.sha256(repr(key).encode()).hexdigest()[:24] + '.png'
    path = directory / name
    with _render_lock:
        if path.is_file():
            path.touch()
            return name
    if render is None:
        return None
    image = render()
    if image is None:
        return None
    with _render_lock:
        directory.mkdir(exist_ok=True)
        temporary = path.with_suffix('.tmp')
        image.save(temporary, 'PNG')
        temporary.replace(path)
        for old in sorted(directory.glob('brasa-' + kind + '-*.png'),
                          key=lambda file: file.stat().st_mtime_ns, reverse=True)[capacity:]:
            old.unlink(missing_ok=True)
    return name


def filament_palette(path, archive=None):
    # Slicers write the palette in the header or the settings footer.
    # Brasa's tool annotations preserve the slicer color after a tool is remapped.
    metadata, hints = {}, {}
    with (archive.open(path) if archive is not None else path.open('rb')) as source:
        header = source.read(64 * 1024)
        footer_start = source.seek(0, 2) - 256 * 1024
        source.seek(max(len(header), footer_start))
        if footer_start > len(header):
            source.readline()
        for raw in chain(header.splitlines(), source):
            line = raw.strip()
            if hint := HINT.fullmatch(line):
                hints[int(hint[1])] = hint[3].decode()
            elif line.startswith(b';'):
                key, _, value = line[1:].partition(b'=')
                key = key.strip().replace(b'color', b'colour')
                if key in (b'extruder_colour', b'filament_colour'):
                    delimiter = ';' if b';' in value or b',' not in value else ','
                    metadata[key] = split_comment(value, delimiter)
    palette = {}
    for key in (b'extruder_colour', b'filament_colour'):
        for tool, color in enumerate(metadata.get(key, ())):
            if COLOR.fullmatch(color):
                palette[tool] = color
    return palette | hints


def package_thumbnail(path):
    with ZipFile(path) as archive:
        palette = project_palette(archive)
        if path.suffix.lower() == '.ufp':
            gcode = '3D/model.gcode'
        else:
            plates = [(int(match[1]), name) for name in archive.namelist()
                      if (match := PLATE_FILE.fullmatch(name)) and len(match[1]) <= 4]
            gcode = min(plates, default=(0, None))[1]
        if gcode and archive.getinfo(gcode).file_size <= MAX_TOOLPATH_BYTES:
            palette = palette | filament_palette(gcode, archive)
            if image := image_for(deposition(gcode, archive), THUMBNAIL_SIZE, palette):
                return image
        if path.suffix.lower() == '.3mf':
            return mesh_image(package_meshes(archive, palette))


def thumbnail(filename, root=GCODE_ROOT, *, cache_only=False):
    path = library_path(filename, root)
    suffix = path.suffix.lower()
    def render():
        if suffix in TOOLPATH_FORMATS:
            return image_for(deposition(path), THUMBNAIL_SIZE, filament_palette(path))
        if suffix in ('.3mf', '.ufp'):
            try:
                return package_thumbnail(path)
            except (BadZipFile, ElementTree.ParseError, KeyError, RuntimeError):
                return None
        if suffix in ('.stl', '.obj') and path.stat().st_size <= MAX_MODEL_BYTES:
            reader = stl_mesh if suffix == '.stl' else obj_mesh
            try:
                return mesh_image(((reader(path), IDENTITY, DEFAULT_COLOR),))
            except struct.error:
                return None

    return render_cached(root/'.thumbs', 'thumb', (THUMBNAIL_VERSION, identity(path)),
                         None if cache_only else render, 256)


class LayerPreview:
    def __init__(self, root=GCODE_ROOT):
        self.root = root
        self.key = None
        self.stream = None
        self.next_move = None
        self.last_layer = 0
        self.offset_key = None
        self.offset_stream = None
        self.offset_move = None
        self.last_offset = 0
        self.offset_layer = 0
        self.palette_key = None
        self.palette = {}

    def at_offset(self, filename, offset):
        path = gcode_path(filename, self.root)
        key = identity(path)
        if key != self.offset_key or offset < self.last_offset:
            if self.offset_stream:
                self.offset_stream.close()
            self.offset_stream = deposition(path)
            self.offset_move = next(self.offset_stream, None)
            self.offset_layer = 0
            self.offset_key = key
        while self.offset_move and self.offset_move[1] <= offset:
            self.offset_layer = self.offset_move[0]
            self.offset_move = next(self.offset_stream, None)
        self.last_offset = offset
        return self.offset_layer

    def load(self, filename, layer):
        path = gcode_path(filename, self.root)
        key = identity(path)
        if key != self.palette_key:
            self.palette = filament_palette(path)
            self.palette_key = key
        return render_cached(self.root/'.thumbs', 'layer', (THUMBNAIL_VERSION, key, layer),
                             lambda: image_for(self.moves(path, key, layer), (640, 276), self.palette, True), 16)

    def moves(self, path, key, layer):
        if key != self.key or layer <= self.last_layer or self.stream is None:
            if self.stream:
                self.stream.close()
            self.key = key
            self.stream = deposition(path)
            self.next_move = next(self.stream, None)
        while self.next_move and self.next_move[0] <= layer:
            move = self.next_move
            self.next_move = next(self.stream, None)
            if move[0] == layer:
                yield move
        self.last_layer = layer
