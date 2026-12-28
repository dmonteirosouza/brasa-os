import importlib.util
import tempfile
import unittest
from collections import namedtuple
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import Mock


MODULE = (Path(__file__).resolve().parents[1] / 'klipper/plugins/brasa-timelapse'
          / 'extras/brasa_timelapse.py')
spec = importlib.util.spec_from_file_location('brasa_timelapse', MODULE)
timelapse = importlib.util.module_from_spec(spec)
spec.loader.exec_module(timelapse)
Position = namedtuple('Position', 'x y z e')


def status(**values):
    return SimpleNamespace(get_status=lambda now: values)


class ParkedTimelapseTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.frame = Path(scratch.name) / 'frame000001.jpg'
        self.now = 0.
        self.sd = SimpleNamespace(current_file=object(), is_cmd_from_sd=lambda: True)
        self.macro = status(enable=True, park={'enable': False})
        position = Position(110., 100., 10.2, 23.)
        self.head = status(position=position, axis_minimum=Position(-20, -20, -10, 0),
                           axis_maximum=Position(225, 232, 220, 0), homed_axes='xyz')
        self.head.get_extruder = lambda: SimpleNamespace(
            get_heater=lambda: SimpleNamespace(can_extrude=True))
        self.run = Mock()
        objects = {
            'gcode': SimpleNamespace(register_command=Mock(), run_script_from_command=self.run),
            'gcode_macro TIMELAPSE_TAKE_FRAME': self.macro,
            'gcode_macro HYPERLAPSE': status(run=False),
            'gcode_macro _PURGE_BOX_POS': status(x=54.5, y=230., dx=2., dy=1.),
            'toolhead': self.head,
            'ifs': status(busy=False),
            'configfile': status(settings={'stepper_z': {'position_endstop': 220.}}),
            'print_stats': status(state='printing'),
            'gcode_move': status(position=position, gcode_position=Position(111., 99., 10., 23.)),
            'virtual_sdcard': self.sd,
        }
        reactor = SimpleNamespace(monotonic=lambda: self.now, pause=self.advance)
        self.printer = SimpleNamespace(lookup_object=objects.get, is_shutdown=lambda: False,
                                       get_reactor=lambda: reactor)
        config = SimpleNamespace(get_printer=lambda: self.printer,
                                 get=lambda name, default: str(self.frame.parent))
        self.camera = timelapse.load_config(config)
        self.command = SimpleNamespace(get_int=lambda name, default, **bounds: 6 if name == 'LAYER' else default)

    def advance(self, target):
        self.now = target
        return self.now

    def test_photo_after_park_and_before_return(self):
        def pause(target):
            self.assertEqual(self.run.call_count, 2)
            self.assertEqual(self.camera.phase, 'capturing')
            if target >= .1:
                self.frame.write_bytes(b'\xff\xd8data\xff\xd9')
            else:
                self.frame.write_bytes(b'\xff\xd8partial')
            return self.advance(target)

        self.camera.reactor.pause = pause
        self.camera.capture(self.command)
        park, photo, back = [call.args[0] for call in self.run.call_args_list]
        self.assertIn('G92 X110.000000 Y100.000000', park)
        self.assertIn('G1 E-3 F1800\nG1 Z15.000000 F600\n_PURGE_BOX', park)
        self.assertEqual([line for line in park.splitlines() if line.startswith('G1 E')], ['G1 E-3 F1800'])
        self.assertTrue(park.endswith('_PURGE_WIPE\n_NOZZLE_BRUSH\n_PURGE_BOX'))
        self.assertEqual(photo, 'TIMELAPSE_TAKE_FRAME')
        self.assertTrue(back.startswith('_PURGE_WIPE\n_NOZZLE_BRUSH\nG1 Y100.000000 F12000\n'
                                        'G1 X110.000000 F12000\nG1 Z10.000000 F600'))
        self.assertTrue(back.endswith('G1 E3 F1800\nRESTORE_GCODE_STATE NAME=BRASA_TIMELAPSE MOVE=0\nM400'))
        self.assertEqual(self.camera.get_status(0),
                         {'phase': 'idle', 'layer': 6, 'frames': 1, 'missed': 0})
        self.camera.capture(self.command)
        self.assertEqual(self.run.call_count, 3)

    def test_slicer_retraction_keeps_recovery_and_final_brush_over_the_box(self):
        def pause(target):
            self.frame.write_bytes(b'\xff\xd8data\xff\xd9')
            return self.advance(target)

        self.camera.reactor.pause = pause
        command = SimpleNamespace(get_int=lambda name, default, **bounds: {'LAYER': 6, 'RETRACTED': 1}.get(name, default))
        self.camera.capture(command)
        park, photo, back = [call.args[0] for call in self.run.call_args_list]
        self.assertEqual([line for line in park.splitlines() if line.startswith('G1 E')], ['G1 E-2 F1800'])
        self.assertEqual(photo, 'TIMELAPSE_TAKE_FRAME')
        self.assertEqual([line for line in back.splitlines() if line.startswith('G1 E')], ['G1 E2 F300'])
        self.assertTrue(back.startswith('G1 E2 F300\n_PURGE_WIPE\n_NOZZLE_BRUSH\nG1 Y100.000000 F12000'))
        self.assertTrue(back.endswith('G1 Z10.000000 F600\nRESTORE_GCODE_STATE NAME=BRASA_TIMELAPSE MOVE=0\nM400'))
        self.assertEqual(self.camera.frames, 1)

    def test_partial_jpeg_times_out_and_restores_state(self):
        self.frame.write_bytes(b'\xff\xd8partial')
        command = SimpleNamespace(get_int=lambda name, default, **bounds: {'LAYER': 6, 'RETRACTED': 1}.get(name, default))
        self.camera.capture(command)
        self.assertEqual(self.now, 3.)
        self.assertEqual(self.camera.missed, 1)
        self.assertEqual(self.camera.frames, 0)
        self.assertTrue(self.run.call_args.args[0].startswith('G1 E2 F300\n_PURGE_WIPE\n_NOZZLE_BRUSH\n'))
        self.assertIn('RESTORE_GCODE_STATE', self.run.call_args.args[0])

    def test_return_retract_is_repaid_once_at_the_next_slicer_unretract(self):
        def command(**params):
            return SimpleNamespace(get_int=lambda name, default, **bounds: params.get(name, default))

        self.camera.capture(command(LAYER=6, RETRACTED=1, TRAVEL_RETRACT=1))
        self.assertEqual(self.camera.return_retract_layer, 6)
        self.assertEqual(self.run.call_args.args[0].splitlines()[0], 'G1 E1.2 F300')
        self.macro.get_status = lambda now: {'enable': False}
        self.camera.capture(command(LAYER=5, RECOVER=1))
        self.sd.is_cmd_from_sd = lambda: False
        self.camera.capture(command(LAYER=6, RECOVER=1))
        self.assertEqual(self.run.call_count, 3)
        self.sd.is_cmd_from_sd = lambda: True
        self.camera.capture(command(LAYER=6, RECOVER=1))
        self.camera.capture(command(LAYER=6, RECOVER=1))
        self.assertEqual(self.run.call_count, 4)
        self.assertIn('G1 E0.8 F600', self.run.call_args.args[0])
        self.assertIsNone(self.camera.return_retract_layer)

        self.macro.get_status = lambda now: {'enable': True, 'park': {'enable': False}}
        self.camera.capture(command(LAYER=7, RETRACTED=1, TRAVEL_RETRACT=1))
        self.assertEqual(self.camera.return_retract_layer, 7)
        self.sd.current_file = object()
        self.camera.capture(command(LAYER=7, RECOVER=1))
        self.assertEqual(self.run.call_count, 7)
        self.assertIsNone(self.camera.return_retract_layer)

    def test_no_motion_from_console_or_when_recording_off(self):
        self.sd.is_cmd_from_sd = lambda: False
        self.camera.capture(self.command)
        self.sd.is_cmd_from_sd = lambda: True
        self.macro.get_status = lambda now: {'enable': False}
        self.camera.capture(self.command)
        self.run.assert_not_called()

    def test_no_motion_with_native_park_or_a_low_z_ceiling(self):
        self.macro.get_status = lambda now: {'enable': True, 'park': {'enable': True}}
        self.camera.capture(self.command)
        self.sd.current_file = object()
        self.macro.get_status = lambda now: {'enable': True, 'park': {'enable': False}}
        self.head.get_status = lambda now: {
            'position': Position(110, 100, 219, 23),
            'axis_maximum': Position(225, 232, 220, 0), 'homed_axes': 'xyz'}
        self.camera.capture(self.command)
        self.run.assert_not_called()
        self.assertEqual(self.camera.missed, 1)

    def test_no_motion_if_the_brush_exceeds_the_x_limit(self):
        self.head.get_status = status(
            position=Position(55, 100, 10, 23),
            axis_minimum=Position(-20, -20, -10, 0),
            axis_maximum=Position(77, 232, 220, 0), homed_axes='xyz').get_status
        self.camera.capture(self.command)
        self.run.assert_not_called()
        self.assertEqual(self.camera.missed, 1)


if __name__ == '__main__':
    unittest.main()
