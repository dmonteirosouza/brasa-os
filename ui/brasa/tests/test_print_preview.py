"""Exercise the G-code previews without connecting to the printer."""
import io
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from zipfile import ZipFile

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'bridge'))
from print_preview import LayerPreview, PreviewSurface, THUMBNAIL_SIZE, deposition, isometric_view, thumbnail


CORE = 'http://schemas.microsoft.com/3dmanufacturing/core/2015/02'
PRODUCTION = 'http://schemas.microsoft.com/3dmanufacturing/production/2015/06'
MATERIAL = 'http://schemas.microsoft.com/3dmanufacturing/material/2015/02'
MODEL_REL = 'http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel'
TETRAHEDRON = (
    '<mesh><vertices><vertex x="0" y="0" z="0"/><vertex x="12" y="0" z="0"/>'
    '<vertex x="0" y="12" z="0"/><vertex x="3" y="3" z="9"/></vertices><triangles>'
    '<triangle v1="0" v2="2" v3="1"/><triangle v1="0" v2="1" v3="3"/>'
    '<triangle v1="1" v2="2" v3="3"/><triangle v1="2" v2="0" v3="3"/></triangles></mesh>'
)


class PreviewTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.path = self.root / 'nested' / 'part.gcode'
        self.path.parent.mkdir()
        self.path.write_bytes(
            b'G90\nM82\nG1 X10 Y10 Z.2\n;LAYER_CHANGE\n'
            b'SET_PRINT_STATS_INFO CURRENT_LAYER=1\nG92 E0\nG1 X60 E1\n'
            b'G1 Y60 E2\nG1 E1.5\nG1 X40\nG1 Z.8\nG1 Z.4\n'
            b';LAYER_CHANGE\nSET_PRINT_STATS_INFO CURRENT_LAYER=2\n'
            b'M83\nG2 X20 Y60 I-10 J0 E1\nG1 Y40 E1\n')
        self.name = 'nested/part.gcode'

    def test_lines_use_deposition_and_keep_arcs_in_their_layer(self):
        moves = list(deposition(self.path))
        first = [(start, end) for n, _, start, end, _, _ in moves if n == 1]
        self.assertEqual(first, [((10., 10., .2), (60., 10., .2)),
                                 ((60., 10., .2), (60., 60., .2))])
        self.assertGreater(len([move for move in moves if move[0] == 2]), 5)
        self.assertEqual(moves[-1][3], (20., 40., .4))

    def test_generates_a_cached_thumbnail_and_follows_layers_in_both_directions(self):
        thumb = thumbnail(self.name, self.root)
        self.assertEqual(thumbnail(self.name, self.root), thumb)
        viewer = LayerPreview(self.root)
        first = viewer.load(self.name, 1)
        second = viewer.load(self.name, 2)
        self.assertNotEqual(first, second)
        self.assertEqual(viewer.load(self.name, 1), first)
        for name, size in ((thumb, THUMBNAIL_SIZE), (first, (640, 276)), (second, (640, 276))):
            with Image.open(self.root / '.thumbs' / name) as image:
                self.assertEqual(image.size, size)
                self.assertIsNotNone(image.getbbox())
        self.assertEqual(viewer.at_offset(self.name, self.path.stat().st_size), 2)
        self.assertEqual(viewer.at_offset(self.name, 0), 0)
        self.path.write_bytes(self.path.read_bytes() + b'; Changed\n')
        self.assertNotEqual(thumbnail(self.name, self.root), thumb)

    def test_preserves_slicer_colors_in_thumbnail_and_current_layer(self):
        self.path.write_bytes(
            b'; brasa_tool: T3 PLA #0000FF\nPRINT_START TOOL=3\n'
            b'G90\nM83\n;LAYER_CHANGE\nG1 X10 Y10 Z.2\nG1 X40 E1\n'
            b'T1\nG1 X10 Y40\nG1 X40 E1\n'
            b'; filament_colour = #FF0000;#00FF00\n')
        self.assertEqual([move[4] for move in deposition(self.path)], [3, 1])
        for name in (thumbnail(self.name, self.root), LayerPreview(self.root).load(self.name, 1)):
            with Image.open(self.root / '.thumbs' / name) as image:
                colors = set(image.getdata())
                self.assertTrue(any(r == g == 0 and b > 190 and a == 255 for r, g, b, a in colors))
                self.assertTrue(any(r == b == 0 and g > 190 and a == 255 for r, g, b, a in colors))
                self.assertFalse(any(g == b == 0 and r > 190 and a == 255 for r, g, b, a in colors))

    def test_near_faces_cover_far_faces_regardless_of_draw_order(self):
        positions = ((2, 2, 6), (14, 2, 6), (2, 14, 6))
        far = tuple((x, y, z - 3) for x, y, z in positions)
        surface = PreviewSurface((16, 16))
        surface.triangle(*positions, (244, 95, 54, 255))
        surface.triangle(*far, (46, 100, 206, 255))
        self.assertEqual(surface.image.getpixel((4, 4)), (244, 95, 54, 255))

    def test_isometric_view_uses_the_helix_front_left_camera(self):
        left = isometric_view((1, 0, 0))
        right = isometric_view((0, 1, 0))
        self.assertAlmostEqual(left[0], right[0])
        self.assertAlmostEqual(left[1], -.5)
        self.assertAlmostEqual(right[1], .5)
        self.assertLess(left[2], right[2])
        self.assertLess(isometric_view((0, 0, 1))[1], 0)

    def test_renders_3mf_placements_and_colors_even_with_a_flat_thumbnail(self):
        name = 'nested/project.3mf'
        flat = io.BytesIO()
        Image.new('RGB', (140, 110), '#0000FF').save(flat, 'PNG')
        colored = TETRAHEDRON.replace('<triangle v1="1" v2="2" v3="3"/>',
                                     '<triangle v1="1" v2="2" v3="3" pid="2" p1="1"/>')
        with ZipFile(self.root / name, 'w') as project:
            project.writestr('_rels/.rels',
                             f'<Relationships><Relationship Type="{MODEL_REL}"'
                             ' Target="/3D/project.model"/></Relationships>')
            project.writestr('3D/project.model', f'<model xmlns="{CORE}" xmlns:p="{PRODUCTION}">'
                             '<resources><object id="7"><components><component objectid="3"'
                             ' p:path="/3D/child.model"/></components></object></resources>'
                             '<build><item objectid="7"/><item objectid="7"'
                             ' transform="1 0 0 0 1 0 0 0 1 24 0 0"/></build></model>')
            project.writestr('3D/child.model', f'<model xmlns="{CORE}" xmlns:m="{MATERIAL}">'
                             '<resources><m:colorgroup id="2"><m:color color="#FF0000"/>'
                             '<m:color color="#00FF00"/></m:colorgroup>'
                             f'<object id="3" pid="2" pindex="0">{colored}'
                             '</object></resources><build/></model>')
            project.writestr('Metadata/plate_1.png', flat.getvalue())
        output = thumbnail(name, self.root)
        with Image.open(self.root / '.thumbs' / output) as preview:
            self.assertEqual(preview.size, THUMBNAIL_SIZE)
            self.assertTrue(any(g > 100 and not r and not b and a == 255 for r,g,b,a in preview.getdata()))
            self.assertTrue(any(r > 100 and not g and not b and a == 255 for r,g,b,a in preview.getdata()))
            opaque = [any(preview.getpixel((x, y))[3] >= 240 for y in range(preview.height))
                      for x in range(preview.width)]
            self.assertEqual(sum(current and not previous
                                 for current, previous in zip(opaque, [False] + opaque)), 2)
        self.assertFalse((self.root / '3D').exists())

    def test_renders_first_sliced_plate_instead_of_its_embedded_picture(self):
        name = 'sliced.gcode.3mf'
        with ZipFile(self.root / name, 'w') as project:
            project.writestr('Metadata/plate_10.gcode', 'G90\nM83\nG1 X10 Y10\nG1 X60 E1\n')
            project.writestr('Metadata/plate_2.gcode', 'G90\nM83\nG1 X10 Y10\nG1 Y60 E1\n'
                             '; filament_colour = #0000FF\n')
            project.writestr('Metadata/plate_2.png', b'Not used')
        with Image.open(self.root / '.thumbs' / thumbnail(name, self.root)) as preview:
            self.assertTrue(any(b > 150 and not r and not g for r,g,b,_ in preview.getdata()))

    def test_renders_binary_stl_and_obj_with_negative_indices(self):
        vertices = (0., 0., 0., 10., 0., 0., 0., 10., 8.)
        binary = bytes(80) + struct.pack('<I12fH', 1, 0., 0., 1., *vertices, 0)
        for name, data in (('mesh.stl', binary), ('mesh.obj', b'v 0 0 0\nv 10 0 0\nv 0 10 8\nf -3 -2 -1\n')):
            (self.root / name).write_bytes(data)
            with Image.open(self.root / '.thumbs' / thumbnail(name, self.root)) as preview:
                self.assertEqual(preview.size, THUMBNAIL_SIZE)
                self.assertIsNotNone(preview.getbbox())

    def test_missing_or_invalid_package_geometry_has_no_preview(self):
        name = 'empty.3mf'
        (self.root / name).write_bytes(b'invalid package')
        self.assertIsNone(thumbnail(name, self.root))
        with ZipFile(self.root / name, 'w') as project:
            project.writestr('Metadata/thumbnail.png', b'invalid image')
        self.assertIsNone(thumbnail(name, self.root))

    def test_refuses_paths_outside_the_library(self):
        with self.assertRaises((OSError, ValueError)):
            thumbnail('../example.gcode', self.root)


if __name__ == '__main__':
    unittest.main()
