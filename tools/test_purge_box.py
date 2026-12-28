#!/usr/bin/env python3
"""Exercise purge box preview, validation and explicit saving without a printer."""
import importlib.util
import unittest
from configparser import RawConfigParser
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import Mock

from jinja2 import Environment, StrictUndefined


ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('ad5x_setup', ROOT / 'klipper/extras/ad5x_setup.py')
setup_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(setup_module)


class CommandError(Exception):
    pass


def raise_error(message):
    raise CommandError(message)


def status(values):
    return SimpleNamespace(get_status=lambda eventtime: values)


class PreviewTest(unittest.TestCase):
    def setUp(self):
        self.saved = {'dx': .4, 'dy': -.2, 'x': 52.9, 'y': 228.8}
        self.targets = {'target': 0}
        self.objects = {
            'gcode_macro _PURGE_BOX_POS': status(self.saved),
            'gcode_macro _TRASH_CHECK': status({'preview_supported': 1}),
            'gcode_macro _AD5X_UNIT': status({'x_offset': 0., 'y_offset': .5}),
        }
        self.setup = setup_module.AD5XSetup.__new__(setup_module.AD5XSetup)
        self.setup.printer = SimpleNamespace(lookup_object=self.objects.get,
                                             command_error=CommandError,
                                             is_shutdown=lambda: False)
        self.setup._home = Mock()
        self.setup._heater = lambda name: status(self.targets)
        self.setup._gcode_raw = Mock(side_effect=self.write)
        self.setup._printing = Mock(return_value=False)
        self.setup.step, self.setup.state, self.setup.step_started = 'trash', 'running', 25.
        self.setup.purge_preview = self.setup.purge_request = None
        self.setup.abort_requested, self.setup.guard_hit = False, None
        self.setup.user_timeout = .5
        self.setup.results = {}
        self.now = 0.
        self.events = []
        self.setup.reactor = SimpleNamespace(monotonic=lambda: self.now, pause=self.advance)

    def advance(self, now):
        self.now = now
        if self.events:
            self.events.pop(0)()

    def write(self, script):
        if script.startswith('TRASH_OFFSET'):
            if script.endswith('RESET=1'):
                dx, dy = 0., .5
            else:
                _, x_arg, y_arg = script.split()
                dx, dy = float(x_arg[2:]), float(y_arg[2:])
            self.saved.update(dx=dx, dy=dy, x=52.5 + dx, y=229. + dy)

    def call(self, action, **params):
        params = {'action': action, 'step': 'trash', 'expected_start': 25., **params}
        reply = Mock()
        self.setup._handle_control(SimpleNamespace(get=params.get, send=reply))
        return reply.call_args.args[0]

    def scripts(self):
        return [entry.args[0] for entry in self.setup._gcode_raw.call_args_list]

    def test_preview_moves_at_selected_steps_and_saves_only_on_accept(self):
        def preview_then_save():
            self.assertEqual(self.saved['dx'], .4)
            readout = self.setup._purge_preview_status(self.now)
            self.assertAlmostEqual(readout['preview'][0], 53.)
            self.assertAlmostEqual(readout['preview'][1], 227.8)
            self.call('purge_save')

        self.events = [lambda: self.call('purge_preview', direction='X', delta=.1),
                       lambda: self.call('purge_preview', direction='Y', delta=-1),
                       preview_then_save]
        self.setup._step_trash({'PREVIEW': '1'})
        self.assertEqual(self.scripts(), ['_TRASH_CHECK DX=0.400 DY=-0.200',
                                          '_TRASH_CHECK DX=0.500 DY=-0.200',
                                          '_TRASH_CHECK DX=0.500 DY=-1.200',
                                          'TRASH_OFFSET X=0.500 Y=-1.200'])
        self.assertEqual((self.saved['dx'], self.saved['dy']), (.5, -1.2))
        self.assertIsNone(self.setup.purge_preview)

    def test_factory_preview_and_discard_preserve_the_saved_position(self):
        self.events = [lambda: self.call('purge_preview', direction='factory'),
                       lambda: self.call('abort')]
        with self.assertRaises(setup_module.SetupAborted):
            self.setup._step_trash({'PREVIEW': '1'})
        self.assertEqual(self.scripts()[-1], '_TRASH_CHECK DX=0.000 DY=0.500')
        self.assertEqual((self.saved['dx'], self.saved['dy']), (.4, -.2))

    def test_explicit_factory_save_uses_the_units_reference(self):
        self.events = [lambda: self.call('purge_preview', direction='factory'),
                       lambda: self.call('purge_save')]
        self.setup._step_trash({'PREVIEW': '1'})
        self.assertEqual(self.scripts()[-1], 'TRASH_OFFSET RESET=1')

    def test_stale_out_of_range_and_duplicate_requests_do_not_move(self):
        self.setup.state = 'waiting_user'
        self.setup.purge_preview = (10., 2., False)
        with self.assertRaisesRegex(CommandError, 'stale_step'):
            self.call('purge_preview', expected_start=23., direction='X', delta=-.1)
        with self.assertRaisesRegex(CommandError, 'limit'):
            self.call('purge_preview', direction='Y', delta=.1)
        with self.assertRaisesRegex(CommandError, 'bad_parameter'):
            self.call('purge_preview', direction='X', delta=-.2)
        self.call('purge_preview', direction='X', delta=-.1)
        with self.assertRaisesRegex(CommandError, 'not_waiting'):
            self.call('purge_save')
        self.assertEqual(self.scripts(), [])

    def test_stale_saved_position_is_not_overwritten(self):
        def external_change():
            self.saved.update(dx=0., dy=0., x=52.5, y=229.)
            self.call('purge_save')

        self.events = [external_change]
        with self.assertRaisesRegex(CommandError, 'changed elsewhere'):
            self.setup._step_trash({'PREVIEW': '1'})
        self.assertEqual(self.scripts(), ['_TRASH_CHECK DX=0.400 DY=-0.200'])
        self.assertIsNone(self.setup.purge_preview)

    def test_no_home_or_motion_during_print_or_with_heaters_on(self):
        self.setup._printing.return_value = True
        with self.assertRaisesRegex(CommandError, 'current operation'):
            self.setup._step_trash({'PREVIEW': '1'})
        self.setup._printing.return_value = False
        self.targets['target'] = 55
        with self.assertRaisesRegex(CommandError, 'Turn off the heaters'):
            self.setup._step_trash({'PREVIEW': '1'})
        self.setup._home.assert_not_called()

    def test_timing_out_never_commits_the_preview(self):
        self.events = [lambda: self.call('purge_preview', direction='Y', delta=.1)]
        with self.assertRaises(setup_module.SetupAborted):
            self.setup._step_trash({'PREVIEW': '1'})
        self.assertFalse(any(script.startswith('TRASH_OFFSET') for script in self.scripts()))


class MacroTest(unittest.TestCase):
    def test_refill_restores_the_wipe_retract_at_the_box_before_leaving(self):
        config = RawConfigParser()
        config.read(ROOT / 'klipper/ifs.cfg')
        env = Environment(variable_start_string='{', variable_end_string='}', undefined=StrictUndefined)
        template = env.from_string(config['ifs']['purge_gcode'])
        box = SimpleNamespace(x=53.0, y=229.4)
        printer = {'gcode_macro _PURGE_BOX_POS': box}
        params = {'FLUSH': 90, 'FLUSH_SPEED': 300}

        def extrusion_positions(refill):
            if refill:
                params['REFILL_RESUME'] = 1
            code = template.render(printer=printer, params=params)
            x = y = None
            positions = []
            for line in code.splitlines():
                command = line.split()
                if not command or command[0] != 'G1':
                    continue
                move = {arg[0]: float(arg[1:]) for arg in command[1:]}
                x, y = move.get('X', x), move.get('Y', y)
                if 'E' in move:
                    positions.append((x, y, move['E']))
            self.assertEqual(y, 220)
            return positions

        self.assertEqual(extrusion_positions(False), [(53.0, 229.4, 90), (53.0, 229.4, -3)])
        self.assertEqual(extrusion_positions(True), [(53.0, 229.4, 90), (53.0, 229.4, -3),
                                                     (53.0, 229.4, 3)])

    def test_macro_moves_within_limits_without_persisting(self):
        config = RawConfigParser()
        config.read(ROOT / 'klipper/ad5x.cfg')
        env = Environment(variable_start_string='{', variable_end_string='}', undefined=StrictUndefined)
        check = env.from_string(config['gcode_macro _TRASH_CHECK']['gcode'])
        printer = {'gcode_macro _PURGE_BOX_POS': SimpleNamespace(dx=.4, dy=-.2),
                   'toolhead': SimpleNamespace(axis_minimum=SimpleNamespace(x=-20, y=-20, z=0),
                                               axis_maximum=SimpleNamespace(x=225, y=232, z=220))}
        params = {'DX': .5, 'DY': 1.9}
        preview = check.render(printer=printer, params=params, action_raise_error=raise_error)
        self.assertIn('G1 X53.0 Y221.9 F12000', preview)
        self.assertIn('G1 Y230.9 F3000', preview)
        self.assertNotIn('SAVE_VARIABLE', preview)
        with self.assertRaisesRegex(CommandError, 'axis limits'):
            printer['toolhead'].axis_maximum.y = 230
            check.render(printer=printer, params=params, action_raise_error=raise_error)
        with self.assertRaisesRegex(CommandError, 'adjustment range'):
            check.render(printer=printer, params={'DX': float('nan')}, action_raise_error=raise_error)
        legacy = check.render(printer=printer, params={}, action_raise_error=raise_error)
        self.assertIn('G1 Y228.8 F3000', legacy)


if __name__ == '__main__':
    unittest.main()
