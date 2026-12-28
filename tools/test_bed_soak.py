#!/usr/bin/env python3
"""Exercise the measurement and setup endpoint without a printer."""
import importlib.util
import sys
import unittest
from pathlib import Path
from types import ModuleType, SimpleNamespace
from unittest.mock import Mock, patch


def load_extra(name):
    path = Path(__file__).resolve().parents[1] / 'klipper/extras' / (name + '.py')
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class CommandError(Exception):
    pass


gcode_module = ModuleType('gcode')
gcode_module.PrintCancelled = CommandError
with patch.dict(sys.modules, {'gcode': gcode_module}):
    soak_module = load_extra('ad5x_soak')
setup_module = load_extra('ad5x_setup')


class MeasurementTest(unittest.TestCase):
    def setUp(self):
        self.soak = soak_module.BedSoak.__new__(soak_module.BedSoak)
        self.soak.abort = self.soak.running = False
        self.soak.calibration_phase = ''
        self.soak.calibration = {'60': {'settle': 120}}
        self.now = 0.
        self.phase_on_pause = []
        self.bed_temperature = 25.
        self.nozzle = Mock()
        self.nozzle.check_busy.return_value = False
        self.objects = {
            'heaters': SimpleNamespace(lookup_heater=lambda name: self.nozzle),
            'toolhead': Mock(),
            'print_stats': SimpleNamespace(get_status=lambda now: {'state': 'standby'}),
        }
        self.soak.printer = SimpleNamespace(
            lookup_object=self.objects.get, is_shutdown=lambda: False,
            get_start_args=lambda: {}, command_error=CommandError,
        )
        self.soak.reactor = SimpleNamespace(monotonic=lambda: self.now, pause=self.pause)
        self.soak.gcode = SimpleNamespace(error=CommandError, run_script_from_command=Mock(side_effect=self.apply))
        self.soak._temp = lambda name: self.bed_temperature
        self.soak._probe_at = Mock(return_value=1.)
        self.soak._save = Mock()
        self.args = {'BED': 80., 'NOZZLE_SOAK': 2., 'INTERVAL': 10., 'WINDOW': 30., 'MAX': 30.}
        self.cmd = SimpleNamespace(get_float=self.get_float, get_int=self.args.get,
                                   error=CommandError, respond_info=Mock())

    def get_float(self, name, default=None, **limits):
        return self.args.get(name, default)

    def pause(self, until):
        self.phase_on_pause.append(self.soak.calibration_phase)
        self.now = until

    def apply(self, line):
        if line == 'M140 S80':
            self.bed_temperature = 80.

    def actions(self):
        return [entry.args[0] for entry in self.soak.gcode.run_script_from_command.call_args_list]

    def test_success_measures_and_saves_only_selected_temperature(self):
        self.soak._save.side_effect = lambda: self.assertEqual(self.soak.calibration_phase, 'saving')
        self.soak.cmd_BED_SOAK_CALIBRATE(self.cmd)
        self.assertIn('soak_nozzle_wait', self.phase_on_pause)
        self.assertIn('probing', self.phase_on_pause)
        self.assertEqual(self.soak._probe_at.call_count, 20)
        self.assertEqual(self.soak.calibration['60'], {'settle': 120})
        self.assertTrue(self.soak.calibration['80']['stable'])
        self.assertIn('M140 S0\nM104 S0', self.actions())
        self.soak._save.assert_called_once()
        self.assertFalse(self.soak.running)

    def test_print_soak_publishes_skipped_waiting_and_done(self):
        self.soak.enabled = True
        self.soak.last = self.soak.cancel = None
        command = SimpleNamespace(get=self.args.get, get_int=self.args.get,
                                  get_float=self.get_float, error=CommandError, respond_info=Mock())
        self.args['SECONDS'] = 0.
        self.soak.cmd_BED_SOAK_START(command)
        self.soak.cmd_BED_SOAK_WAIT(command)
        self.assertEqual(self.soak.get_status(self.now)['soak_state'], 'skipped')
        self.args['SECONDS'] = 8.
        self.soak.cmd_BED_SOAK_START(command)
        self.assertEqual(self.soak.get_status(self.now)['soak_state'], 'pending')

        countdown = []

        def advance(seconds, start):
            status = self.soak.get_status(self.now)
            self.assertEqual(status['soak_state'], 'waiting')
            countdown.append(status['soak_remaining'])
            self.now += seconds

        self.soak._status = Mock()
        self.soak._sleep = advance
        self.soak.cmd_BED_SOAK_WAIT(command)
        self.assertEqual(countdown, [8., 3.])
        self.assertEqual(self.soak.get_status(self.now)['soak_state'], 'done')
        self.soak._reset_print_soak()
        self.assertIsNone(self.soak.get_status(self.now)['soak_state'])

    def test_abort_while_nozzle_heats_keeps_previous_measurements(self):
        self.nozzle.check_busy.return_value = True

        def stop_while_heating(until):
            self.assertEqual(self.soak.calibration_phase, 'soak_nozzle_heating')
            self.soak._handle_abort(SimpleNamespace(send=Mock()))
            self.pause(until)

        self.soak.reactor.pause = stop_while_heating
        with self.assertRaisesRegex(CommandError, 'calibration stopped'):
            self.soak.cmd_BED_SOAK_CALIBRATE(self.cmd)
        self.assertNotIn('M140 S80', self.actions())
        self.assertIn('M140 S0\nM104 S0', self.actions())
        self.assertEqual(self.soak.calibration, {'60': {'settle': 120}})
        self.soak._save.assert_not_called()
        self.assertFalse(self.soak.running)

    def test_refuses_a_print_before_homing(self):
        self.objects['print_stats'].get_status = lambda now: {'state': 'printing'}
        with self.assertRaisesRegex(CommandError, 'current operation'):
            self.soak.cmd_BED_SOAK_CALIBRATE(self.cmd)
        self.assertEqual(self.actions(), [])

    def test_abort_during_bed_heating_never_probes(self):
        self.soak.gcode.run_script_from_command.side_effect = None

        def stop_while_heating(until):
            if self.soak.calibration_phase == 'soak_bed_heating':
                self.soak._handle_abort(SimpleNamespace(send=Mock()))
            self.pause(until)

        self.soak.reactor.pause = stop_while_heating
        with self.assertRaisesRegex(CommandError, 'calibration stopped'):
            self.soak.cmd_BED_SOAK_CALIBRATE(self.cmd)
        self.soak._probe_at.assert_not_called()
        self.soak._save.assert_not_called()
        self.assertIn('M140 S0\nM104 S0', self.actions())

    def test_abort_between_probe_points_does_not_save_a_partial_measurement(self):
        def stop_at_point(xy):
            self.soak._handle_abort(SimpleNamespace(send=Mock()))
            return 1.

        self.soak._probe_at.side_effect = stop_at_point
        with self.assertRaisesRegex(CommandError, 'calibration stopped'):
            self.soak.cmd_BED_SOAK_CALIBRATE(self.cmd)
        self.soak._probe_at.assert_called_once()
        self.soak._save.assert_not_called()
        self.assertIn('M140 S0\nM104 S0', self.actions())

    def test_save_error_keeps_previous_profile(self):
        old_profile = {'settle': 83}
        self.soak.calibration['80'] = old_profile
        self.soak._save.side_effect = CommandError('disk failure')
        with self.assertRaisesRegex(CommandError, 'disk failure'):
            self.soak.cmd_BED_SOAK_CALIBRATE(self.cmd)
        self.assertEqual(self.soak.calibration['80'], old_profile)
        self.assertFalse(self.soak.running)


class SetupTest(unittest.TestCase):
    def setUp(self):
        self.setup = setup_module.AD5XSetup.__new__(setup_module.AD5XSetup)
        self.setup.step, self.setup.state, self.setup.step_started = 'soak', 'running', 31.5
        self.soak = SimpleNamespace(calibration_phase='soak_bed_heating')
        self.setup.printer = SimpleNamespace(
            command_error=CommandError, lookup_object=lambda name, default=None: self.soak,
        )
        self.setup.reactor = SimpleNamespace(monotonic=lambda: 0.)
        self.temperature, self.target = 26., 0.
        heater = SimpleNamespace(get_status=lambda now: {'temperature': self.temperature, 'target': self.target})
        self.setup._heater = Mock(return_value=heater)
        self.setup._gcode = Mock()
        self.setup.results = {}

    def test_explicit_target_and_legacy_wizard_default(self):
        def observe(command):
            self.assertEqual(self.setup.action_fn(0.), 'soak_bed_heating')
            self.assertEqual(self.setup.progress_fn(), .48)

        self.setup._gcode.side_effect = observe
        self.setup._step_soak({'BED': '80'})
        self.setup._gcode.assert_called_once_with('BED_SOAK_CALIBRATE BED=80')
        self.assertEqual(self.setup.action_arg, 80)
        self.assertIsNone(self.setup.action_fn)
        self.setup._gcode.reset_mock()
        self.setup._step_soak({})
        self.setup._gcode.assert_called_once_with('BED_SOAK_CALIBRATE BED=60')

    def test_explicit_target_checks_initial_conditions(self):
        with self.assertRaisesRegex(CommandError, 'supported bed temperature'):
            self.setup._step_soak({'BED': '999'})
        self.target = 60.
        with self.assertRaisesRegex(CommandError, 'Turn off the heaters'):
            self.setup._step_soak({'BED': '80'})
        self.target, self.temperature = 0., 40.
        with self.assertRaisesRegex(CommandError, 'cool below 40 C'):
            self.setup._step_soak({'BED': '80'})
        self.setup._gcode.assert_not_called()

    def test_stale_abort_does_not_stop_next_step(self):
        self.setup._abort = Mock(return_value='aborting')
        params = {'step': 'soak', 'action': 'abort', 'expected_start': 30.}
        request = SimpleNamespace(get=params.get, send=Mock())
        with self.assertRaisesRegex(CommandError, 'stale_step'):
            self.setup._handle_control(request)
        self.setup._abort.assert_not_called()
        params['expected_start'] = 31.5
        self.setup._handle_control(request)
        self.setup._abort.assert_called_once()


if __name__ == '__main__':
    unittest.main()
