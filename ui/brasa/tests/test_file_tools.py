import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'bridge'))
from file_tools import scan


class FileTools(unittest.TestCase):
    def test_saved_file_used_tool_differs_from_slicer_index(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / 'one.gcode').write_text(
                'PRINT_START BED=80 EXTRUDER=255 TOOL=1\n'
                '; filament_type = PETG\n; filament_colour = #FF0000\n'
                '; filament used [mm] = 20\n')
            self.assertEqual(scan('one.gcode', root)['tools'],
                             [{'tool': 1, 'material': 'PETG', 'color': '#FF0000'}])

    def test_remapped_upload_uses_its_per_tool_intent(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / 'two.gcode').write_text(
                '; brasa_tool: T2 PLA #FF0000\n; brasa_tool: T0 PLA #000000\n'
                'PRINT_START BED=60 EXTRUDER=220 TOOL=2\n T0 ;change\n'
                '; filament_type = PLA;PLA\n; filament_colour = #FF0000;#000000\n'
                '; filament used [mm] = 20, 30\n')
            self.assertEqual(scan('two.gcode', root)['tools'], [
                {'tool': 0, 'material': 'PLA', 'color': '#000000'},
                {'tool': 2, 'material': 'PLA', 'color': '#FF0000'},
            ])

    def test_no_partial_mapping_for_unrecognized_commands(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / 'custom.gcode').write_text(
                'PRINT_START TOOL=0\nIFS_LOAD SLOT=2\n'
                '; filament_type = PLA\n; filament_colour = #FF0000\n')
            with self.assertRaisesRegex(ValueError, 'native'):
                scan('custom.gcode', root)
            with self.assertRaisesRegex(ValueError, 'path'):
                scan('../custom.gcode', root)

    def test_tool_changes_and_native_commands_after_a_long_move_sequence(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            path = root / 'long.gcode'
            moves = b'G1 X180.23 E.04 ; PRINT_START TOOL=3\n m106 s128\n' * 8192
            path.write_bytes(
                b' print_start TOOL=0\n' + moves
                + b'\t t2 ; change\r\n; brasa_tool: T0 PLA #FF8800\n'
                b'; brasa_tool: T2 PLA #0000FF\n')
            self.assertEqual(scan(path.name, root)['tools'], [
                {'tool': 0, 'material': 'PLA', 'color': '#FF8800'},
                {'tool': 2, 'material': 'PLA', 'color': '#0000FF'},
            ])
            with path.open('ab') as source:
                source.write(b' ifs_swap SLOT=2 ; native command\n')
            with self.assertRaisesRegex(ValueError, 'native'):
                scan(path.name, root)

    def test_legacy_universal_multicolor_file_needs_explicit_tool_intent(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / 'legacy.gcode').write_text(
                'PRINT_START TOOL=1\nT0\n'
                '; printer_settings_id = "AD5X - Universal"\n'
                '; filament_type = PLA;PLA\n; filament_colour = #FF0000;#000000\n'
                '; filament used [mm] = 20, 30\n')
            with self.assertRaisesRegex(ValueError, 'intent'):
                scan('legacy.gcode', root)

    def test_plan_distinguishes_archives_missing_metadata_and_five_colors(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / 'archive.3mf').write_bytes(b'test archive')
            (root / 'needs-metadata.gcode').write_text('PRINT_START TOOL=0\n')
            (root / 'five-colors.gcode').write_text('PRINT_START TOOL=0\nT1\nT2\nT3\nT4\n')
            for filename, code in (('archive.3mf', 'format'), ('needs-metadata.gcode', 'intent'),
                                   ('five-colors.gcode', 'slots')):
                with self.subTest(filename=filename), self.assertRaisesRegex(ValueError, code):
                    scan(filename, root)


if __name__ == '__main__':
    unittest.main()
