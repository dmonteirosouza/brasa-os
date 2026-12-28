#!/usr/bin/env python3
"""Exercise the AD5X checkpoint and resume path without machine commands."""

from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager, nullcontext
import json
import os
from pathlib import Path
import stat
import sys
import tempfile
import threading
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

class CommandError(Exception):
    pass


class PrintCancelled(CommandError):
    pass


with patch.dict(sys.modules, gcode=SimpleNamespace(PrintCancelled=PrintCancelled)):
    from klipper.extras import ad5x_resume, ad5x_soak


class PrintRecoveryTests(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.root = Path(workspace.name)
        self.directory = self.root / 'gcodes'
        self.job = self.directory / 'tests' / 'PLA "test".gcode'
        self.job.parent.mkdir(parents=True)
        prefix = '; início\r\nG90\r\nG1 Z0.8\r\n'.encode()
        self.path_data = prefix + b'G1 X100\r\nG1 X110\r\nPRINT_END\r\n'
        self.job.write_bytes(self.path_data)
        self.position = len(prefix)
        self.travel = {
            'axis_minimum': [0, -20, -10], 'axis_maximum': [220, 230, 220],
            'max_velocity': 300, 'max_accel': 5000, 'square_corner_velocity': 5,
            'homed_axes': 'xyz',
        }
        self.print_status = {'state': 'printing', 'filename': 'tests/PLA "test".gcode',
                             'info': {'total_layer': 8, 'current_layer': 4},
                             'total_duration': 480., 'print_duration': 240.,
                             'filament_used': 310.}
        self.sd = Mock(sdcard_dirname=str(self.directory))
        self.sd.current_file = object()
        self.sd.file_path.return_value = str(self.job)
        self.sd.get_status.return_value = {'file_position': self.position}
        self.sd.is_cmd_from_sd.return_value = False
        self.sd.is_active.return_value = True
        self.gcode = Mock(error=CommandError)
        self.reactor = Mock(NOW=0)
        self.reactor.monotonic.return_value = 100
        objects = {
            'gcode': self.gcode, 'virtual_sdcard': self.sd,
            'ad5x_soak': Mock(),
            'print_stats': Mock(get_status=lambda _: self.print_status),
            'gcode_move': Mock(get_status=lambda _: {
                'gcode_position': [90, 100, .8, 9.6],
                'homing_origin': [0, 0, .08, 0],
                'absolute_coordinates': True, 'absolute_extrude': True,
                'speed_factor': 1, 'extrude_factor': 1, 'speed': 40,
            }),
            'toolhead': Mock(get_status=lambda _: self.travel,
                             get_position=lambda: [90, 100, .88, 9.6]),
            'extruder': Mock(get_status=lambda _: {
                'target': 220, 'pressure_advance': .04, 'smooth_time': .04,
            }),
            'heater_bed': Mock(get_status=lambda _: {'target': 60}),
        }
        self.objects = objects
        self.printer = Mock(command_error=CommandError, config_error=ValueError,
                            lookup_object=objects.get)
        self.printer.get_start_args.return_value = {}
        self.printer.is_shutdown.return_value = False
        self.printer.get_reactor.return_value = self.reactor
        self.toolhead = objects['toolhead']
        self.toolhead.register_lookahead_callback.side_effect = lambda callback: callback(101.)
        self.toolhead.check_busy.return_value = (101., 101., True)
        self.state_file = self.root / 'print_resume.json'
        self.config = Mock(get_printer=lambda: self.printer)
        self.config.get.return_value = str(self.state_file)
        self.config.getfloat.side_effect = lambda name, default, **_: default
        self.recorder = ad5x_resume.load_config(self.config)
        self.addCleanup(self.recorder._disconnect)
        self.recorder._check(100)
        self.recorder._check(101)
        self.wait_for_write()
        self.recorder._check(101)
        self.original = json.loads(self.state_file.read_text())
        self.print_status['state'] = 'standby'
        self.recovery = ad5x_resume.load_config(self.config)
        self.addCleanup(self.recovery._disconnect)
        self.recovery._ready()
        self.sd.is_active.side_effect = lambda: self.print_status['state'] == 'printing'
        self.command = Mock(error=CommandError)
        self.command.get.return_value = None
        self.command.get_int.side_effect = lambda key, default: 1 if key == 'CONFIRM' else default

    def wait_for_write(self):
        return self.recorder.writing[0].result(timeout=5)

    def dispatched_lines(self):
        return [call.args[0] for call in self.gcode.run_script_from_command.call_args_list]

    @contextmanager
    def hold_checkpoint_sync(self, *, hold_directory=False):
        file_started, release_file = threading.Event(), threading.Event()
        directory_started, release_directory = threading.Event(), threading.Event()
        if not hold_directory:
            release_directory.set()
        fsync = os.fsync

        def slow_sync(fd):
            # Directory sync on intentional cancellation stays synchronous.
            if threading.current_thread() is not threading.main_thread():
                started, release = ((directory_started, release_directory)
                                    if stat.S_ISDIR(os.fstat(fd).st_mode)
                                    else (file_started, release_file))
                started.set()
                if not release.wait(timeout=5):
                    raise AssertionError("Test did not release disk sync")
            fsync(fd)

        with patch.object(ad5x_resume.os, 'fsync', side_effect=slow_sync):
            try:
                yield file_started, release_file, directory_started, release_directory
            finally:
                release_file.set()
                release_directory.set()

    def test_recover_after_reload(self):
        self.travel['homed_axes'] = ''
        self.assertTrue(self.recovery.get_status(0)['available'])
        self.assertEqual(self.original['file_mtime_ns'], self.job.stat().st_mtime_ns)
        self.command.get_int.side_effect = lambda _, default: default
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.gcode.run_script_from_command.assert_not_called()
        self.command.get_int.side_effect = lambda key, default: 1 if key == 'CONFIRM' else default
        select = next(args[1] for args, _ in reversed(self.gcode.register_command.call_args_list)
                      if args[0] == '_BRASA_RESUME_SELECT')
        self.gcode.run_script_from_command.side_effect = (
            lambda line: select(self.command) if line == '_BRASA_RESUME_SELECT' else None)
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        lines = self.dispatched_lines()
        self.sd._load_file.assert_called_once_with(
            self.command, 'tests/PLA "test".gcode', check_subdirs=True)
        self.assertEqual(lines[-5:], ['_BRASA_RESUME_SELECT',
                                     'SET_PRINT_STATS_INFO TOTAL_LAYER=8 CURRENT_LAYER=4',
                                     f'M26 S{self.position}',
                                     '_BRASA_RESUME_STAGE STEP=printing', 'M24'])
        self.assertIn('SET_KINEMATIC_POSITION X=90.0000 Y=100.0000 Z=0.8800', lines)
        self.assertIn('G1 Z5.0000 F600', lines)
        self.assertIn('G1 F40.0000', lines)
        self.assertEqual(lines[0], 'M104 S0')
        self.assertLess(lines.index('G28 Y'), lines.index('_PURGE_BOX'))
        self.assertEqual(lines[2:4], ['M140 S60.0000',
                                     '_PRINT_START_HEAT HEATER=heater_bed'])
        self.assertLess(lines.index('_PURGE_BOX'), lines.index('M104 S220.0000'))
        self.assertLess(lines.index('_PRINT_START_HEAT HEATER=extruder'),
                        lines.index('G1 E3.0000 F300'))
        self.assertLess(lines.index('_PURGE_BOX'), lines.index('G1 E3.0000 F300'))
        self.assertLess(lines.index('_PURGE_WIPE'), lines.index('G1 X90.0000 Y100.0000 F6000'))
        self.assertLess(lines.index('_PURGE_WIPE'), lines.index('G1 E-0.6000 F1200'))
        self.assertLess(lines.index('G1 E-0.6000 F1200'), lines.index('G1 X90.0000 Y100.0000 F6000'))
        self.assertLess(lines.index('G1 X90.0000 Y100.0000 F6000'), lines.index('G1 E0.6000 F1200'))
        self.assertLess(lines.index('G1 E0.6000 F1200'), lines.index('G1 Z0.8000 F600'))
        self.assertLess(lines.index('G1 Z0.8000 F600'), lines.index('G92 E9.6000'))
        self.assertNotIn('G28 Z', lines)
        self.assertIsNone(self.recovery.pending)
        self.print_status['state'] = 'complete'
        self.recovery._check(101)
        self.assertFalse(self.state_file.exists())

    def test_panel_confirmation_checks_the_point_and_replies_before_heating(self):
        interrupted = self.recovery.get_status(0)['interrupted']
        self.assertEqual(interrupted['filename'], self.job.name)
        self.assertEqual(interrupted['print_stats']['info']['current_layer'], 4)
        self.assertEqual(interrupted['print_stats']['total_duration'], 480.)
        self.assertAlmostEqual(interrupted['progress'], self.position / len(self.path_data))
        self.command.get.return_value = 'deaf-beef'
        with self.assertRaisesRegex(CommandError, 'checkpoint changed'):
            self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.command.get.return_value = interrupted['checkpoint']
        self.command.get_int.side_effect = lambda _, default: 1
        self.gcode.get_mutex.return_value = nullcontext()
        background = Mock(error=CommandError, get=lambda *_: interrupted['checkpoint'],
                          get_int=lambda key, default: 1 if key == 'CONFIRM' else default)
        self.gcode.create_gcode_command.return_value = background
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.gcode.run_script_from_command.assert_not_called()
        self.assertIsNone(self.recovery.get_status(0)['interrupted'])
        with self.assertRaisesRegex(CommandError, 'a print or recovery is running'):
            self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        callback = self.reactor.register_callback.call_args.args[0]
        callback(100.)
        self.gcode.run_script_from_command.assert_any_call('M24')
        self.assertFalse(self.recovery.get_status(0)['failed'])

    def test_background_revalidates_the_idle_state_before_running(self):
        interrupted = self.recovery.get_status(0)['interrupted']
        self.command.get.return_value = interrupted['checkpoint']
        self.command.get_int.side_effect = lambda _, default: 1
        background = Mock(error=CommandError, get=lambda *_: interrupted['checkpoint'],
                          get_int=lambda key, default: 1 if key == 'CONFIRM' else default)
        self.gcode.create_gcode_command.return_value = background
        self.gcode.get_mutex.return_value = nullcontext()
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.print_status['state'] = 'printing'
        callback = self.reactor.register_callback.call_args.args[0]
        callback(100.)
        self.gcode.run_script_from_command.assert_not_called()
        self.assertTrue(self.recovery.get_status(0)['failed'])

    def test_stop_during_bed_reheat(self):
        self.check_stop_while_heating('heater_bed')

    def test_stop_during_nozzle_reheat(self):
        self.check_stop_while_heating('extruder')

    def check_stop_while_heating(self, stop_heater):
        # The heater wait and the cancel endpoint must run concurrently.
        # The endpoint can mark the request before its CANCEL_PRINT owns the mutex.
        mutex = threading.Lock()
        self.gcode.get_mutex.return_value = mutex
        waiting, cancellation_queued = threading.Event(), threading.Event()
        targets = {'heater_bed': 0., 'extruder': 0.}
        self.objects['heaters'] = Mock(lookup_heater=lambda name: Mock(
            get_temp=lambda _: (25., targets[name]),
            check_busy=lambda _: name == stop_heater))
        soak = ad5x_soak.BedSoak(self.config)
        self.objects['ad5x_soak'] = soak
        stage = next(call.args[1] for call in reversed(self.gcode.register_command.call_args_list)
                     if call.args[0] == '_BRASA_RESUME_STAGE')
        notify_cancel = [call.args[1] for call in self.printer.register_event_handler.call_args_list
                         if call.args[0] == 'ad5x:cancel_print'][-1]
        self.printer.send_event.side_effect = lambda event: notify_cancel()

        def pause(_):
            waiting.set()
            self.assertTrue(cancellation_queued.wait(timeout=5))

        def cancel(_):
            cancellation_queued.set()
            with mutex:
                self.assertTrue(self.recovery.get_status(0)['preparing'])
                targets.update(heater_bed=0., extruder=0.)
                self.recovery.cmd__BRASA_RESUME_CANCEL(self.command)

        def run(line):
            if line.startswith('M140 S'):
                targets['heater_bed'] = float(line.split('S')[1])
            if line.startswith('M104 S'):
                targets['extruder'] = float(line.split('S')[1])
            if line.startswith(ad5x_resume.STAGE_COMMAND):
                stage(Mock(get=lambda _: line.split('=')[1]))
            if line.startswith('_PRINT_START_HEAT HEATER='):
                soak.cmd__PRINT_START_HEAT(Mock(
                    get=lambda _: line.split('=')[1],
                    get_float=lambda _, default: default))

        self.objects['webhooks'] = SimpleNamespace(_endpoints={'pause_resume/cancel': cancel})
        soak._hook_cancel()
        endpoint = self.objects['webhooks']._endpoints['pause_resume/cancel']
        self.reactor.pause.side_effect = pause
        self.gcode.run_script_from_command.side_effect = run
        self.command.get_int.side_effect = lambda _, default: 1
        saved = self.recovery.get_status(0)['interrupted']
        self.gcode.create_gcode_command.return_value = Mock(
            error=CommandError, get=lambda *_: saved['checkpoint'],
            get_int=lambda key, default: 1 if key == 'CONFIRM' else default)
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        resume = self.reactor.register_callback.call_args.args[0]
        with ThreadPoolExecutor(max_workers=2) as workers:
            job = workers.submit(resume, 100)
            self.assertTrue(waiting.wait(timeout=5))
            self.assertGreater(targets[stop_heater], 0)
            recovery = self.recovery.get_status(0)['recovery']
            self.assertEqual(recovery['checkpoint'], saved['checkpoint'])
            self.assertEqual(recovery['stage'], 'bed' if stop_heater == 'heater_bed' else 'nozzle')
            workers.submit(endpoint, None).result(timeout=5)
            job.result(timeout=5)

        self.assertEqual(self.dispatched_lines()[-1], '_PRINT_START_HEAT HEATER=' + stop_heater)
        self.assertEqual(targets, {'heater_bed': 0., 'extruder': 0.})
        self.assertFalse(self.state_file.exists())
        self.assertEqual(self.print_status['state'], 'standby')
        status = self.recovery.get_status(0)
        self.assertFalse(status['preparing'] or status['failed'])
        self.assertIsNone(status['recovery'])
        self.assertIsNone(status['interrupted'])
        self.printer.invoke_shutdown.assert_not_called()
        self.sd._load_file.assert_not_called()

    def test_stopping_a_queued_recovery_prevents_late_heat_commands(self):
        self.command.get_int.side_effect = lambda _, default: 1
        self.gcode.get_mutex.return_value = nullcontext()
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        queued = self.reactor.register_callback.call_args.args[0]
        self.recovery._request_cancel()
        queued(100)
        self.recovery.cmd__BRASA_RESUME_CANCEL(self.command)
        queued(100)
        self.gcode.run_script_from_command.assert_not_called()
        self.assertFalse(self.state_file.exists())
        self.assertFalse(self.recovery.get_status(0)['preparing'])

    def test_retry_preserves_homed_z_and_rejects_mismatched_height(self):
        self.travel['homed_axes'] = 'xyz'
        self.printer.lookup_object('toolhead').get_position = lambda: [90, 100, 2, 9.6]
        select = next(args[1] for args, _ in reversed(self.gcode.register_command.call_args_list)
                      if args[0] == '_BRASA_RESUME_SELECT')
        executed = []

        def run(line):
            executed.append(line)
            if line == '_BRASA_RESUME_SELECT':
                select(self.command)

        self.gcode.run_script_from_command.side_effect = run
        with self.assertRaisesRegex(CommandError, 'Recovered Z does not match'):
            self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.assertFalse(any(line.startswith('SET_KINEMATIC_POSITION') for line in executed))
        self.assertIn('G1 Z3.8800 F600', executed)
        self.assertEqual(executed[-1], 'TURN_OFF_HEATERS\nM106 S0')
        self.sd._load_file.assert_not_called()
        self.assertIsNone(self.recovery.pending)

    def test_publish_recovery_stages_and_keep_previous_job_counters(self):
        set_stage = next(args[1] for args, _ in reversed(self.gcode.register_command.call_args_list)
                         if args[0] == '_BRASA_RESUME_STAGE')

        def run(line):
            if line != 'M104 S0':
                return
            earlier = self.recovery.get_status(0)['recovery']
            self.assertEqual(earlier['stage'], 'bed')
            self.assertEqual(earlier['steps'], ['bed', 'home', 'park', 'nozzle', 'purge',
                                                'return', 'printing'])
            self.assertEqual(earlier['print_stats']['info']['current_layer'], 4)
            self.assertEqual(earlier['print_stats']['total_duration'], 480.)
            self.recovery._on_sd_reset()
            self.assertIsNotNone(self.recovery.recovery)
            set_stage(Mock(get=lambda _: 'printing'))
            self.assertEqual(earlier['stage'], 'bed')

        self.gcode.run_script_from_command.side_effect = run
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.assertEqual(self.recovery.get_status(0)['recovery']['stage'], 'printing')
        self.print_status.update(state='printing', total_duration=30., print_duration=28.,
                                 filament_used=10.)
        self.assertEqual(self.recovery.snapshot(100)['print_stats']['total_duration'], 510.)
        self.assertEqual(self.recovery.snapshot(100)['print_stats']['filament_used'], 320.)
        self.recovery._on_sd_reset()
        self.assertIsNone(self.recovery.get_status(0)['recovery'])

    def test_reject_missing_or_replaced_file(self):
        self.job.unlink()
        with self.assertRaisesRegex(CommandError, 'missing or changed'):
            self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.job.write_bytes(self.path_data.replace(b'X100', b'X200'))
        mtime = self.original['file_mtime_ns'] + 1_000_000_000
        os.utime(self.job, ns=(mtime, mtime))
        with self.assertRaisesRegex(CommandError, 'missing or changed'):
            self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.gcode.run_script_from_command.assert_not_called()

    def test_reject_invalid_byte_or_axis_positions(self):
        for position in (-1, True, self.position + 1, len(self.path_data)):
            with self.subTest(position=position):
                self.recovery.saved = dict(self.original, position=position)
                with self.assertRaisesRegex(CommandError, 'byte position is invalid'):
                    self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        for coordinates in ([221, 100, 3], [90, 231, 3], [90, 100, 221]):
            with self.subTest(coordinates=coordinates):
                self.recovery.saved = dict(self.original, toolhead_position=coordinates)
                with self.assertRaisesRegex(CommandError, 'outside the current travel'):
                    self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.gcode.run_script_from_command.assert_not_called()

    def test_compatible_with_older_record_and_reject_malformed_data(self):
        self.recovery.saved.pop('file_mtime_ns')
        self.recovery.saved.pop('file_size')
        self.recovery.saved.pop('print_stats')
        self.recovery.cmd_RESUME_INTERRUPTED(self.command)
        self.gcode.run_script_from_command.assert_any_call('M24')
        self.assertFalse(any(line.startswith('SET_PRINT_STATS_INFO')
                             for line in self.dispatched_lines()))
        self.state_file.write_text('{"format": 1, "file": "fixture.gcode"}')
        self.recovery._ready()
        self.assertFalse(self.recovery.get_status(0)['available'])

    def test_save_when_the_worker_reaches_a_due_command_boundary(self):
        self.print_status['state'] = 'printing'
        self.sd.is_cmd_from_sd.return_value = True
        next_position = self.position + len(b'G1 X100\r\n')
        self.sd.get_status.return_value = {'file_position': next_position}
        self.recorder._check(102)
        self.assertEqual(json.loads(self.state_file.read_text())['position'], self.position)
        self.sd.is_cmd_from_sd.return_value = False
        self.reactor.monotonic.return_value = 103
        planned_moves = []
        self.toolhead.register_lookahead_callback.side_effect = planned_moves.append
        callback = next(args[1] for args, _ in self.printer.register_event_handler.call_args_list
                        if args[0] == 'virtual_sdcard:line_dispatched')
        callback()
        self.assertEqual(len(planned_moves), 1)
        self.recorder._check(112)
        self.assertEqual(json.loads(self.state_file.read_text())['position'], self.position)
        planned_moves[0](120.)
        self.sd.is_cmd_from_sd.return_value = True
        self.toolhead.check_busy.return_value = (125., 119., False)
        self.recorder._check(119)
        self.assertEqual(json.loads(self.state_file.read_text())['position'], self.position)
        self.toolhead.check_busy.return_value = (125., 120., False)
        self.recorder._check(120)
        self.assertTrue(self.wait_for_write())
        self.assertEqual(json.loads(self.state_file.read_text())['position'], next_position)

    def test_pending_checkpoint_cannot_write_into_a_reopened_file(self):
        self.print_status['state'] = 'printing'
        planned_moves = []
        self.toolhead.register_lookahead_callback.side_effect = planned_moves.append
        next_position = self.position + len(b'G1 X100\r\n')
        self.sd.get_status.return_value = {'file_position': next_position}
        self.recorder._check(111)
        self.sd.current_file = object()
        self.sd.is_cmd_from_sd.return_value = True
        self.recorder._check(112)
        planned_moves[0](120.)
        self.toolhead.check_busy.return_value = (125., 121., False)
        self.recorder._check(121)
        self.assertEqual(json.loads(self.state_file.read_text())['position'], self.position)

    def test_prepare_the_next_point_while_waiting_for_a_long_move(self):
        self.print_status['state'] = 'printing'
        moves = []
        self.toolhead.register_lookahead_callback.side_effect = moves.append
        first = self.position + len(b'G1 X100\r\n')
        second = first + len(b'G1 X110\r\n')
        self.sd.get_status.return_value = {'file_position': first}
        self.recorder._check(103.)
        moves[0](111.)
        self.sd.get_status.return_value = {'file_position': second}
        self.recorder._check(106.)
        self.assertEqual(len(moves), 2)
        moves[1](118.)
        self.toolhead.check_busy.return_value = (119., 110., False)
        self.recorder._check(110.)
        self.assertEqual(json.loads(self.state_file.read_text())['position'], self.position)
        self.toolhead.check_busy.return_value = (119., 111., False)
        self.recorder._check(111.)
        self.assertTrue(self.wait_for_write())
        self.assertEqual(json.loads(self.state_file.read_text())['position'], first)
        self.toolhead.check_busy.return_value = (119., 118., False)
        self.recorder._check(118.)
        self.assertTrue(self.wait_for_write())
        self.assertEqual(json.loads(self.state_file.read_text())['position'], second)

    def test_planner_progress_and_atomic_record_during_slow_disk_sync(self):
        self.print_status['state'] = 'printing'
        self.recorder.interval = 1.
        first = self.position + len(b'G1 X100\r\n')
        second = first + len(b'G1 X110\r\n')
        self.sd.get_status.return_value = {'file_position': first}
        self.recorder._check(103)
        with self.hold_checkpoint_sync(hold_directory=True) as (
                file_started, release_file, directory_started, release_directory):
            self.recorder._check(104)
            self.assertTrue(file_started.wait(timeout=5))
            self.sd.get_status.return_value = {'file_position': second}
            self.recorder._check(105)
            self.assertEqual(self.recorder.checkpoints[-1].state['position'], second)
            self.assertEqual(self.recovery._load(), self.original)

            release_file.set()
            self.assertTrue(directory_started.wait(timeout=5))
            self.recorder._check(106)
            self.assertFalse(self.recorder.writing[0].done())
            self.assertEqual(self.recorder.writing[1].state['position'], first)
            self.assertEqual(self.recovery._load()['position'], first)

            release_directory.set()
            self.assertTrue(self.wait_for_write())
            self.recorder._check(107)
            self.assertTrue(self.wait_for_write())

        self.recovery._ready()
        self.assertEqual(self.recovery.saved['position'], second)

    def test_cancelled_job_cannot_publish_a_staged_checkpoint(self):
        self.print_status['state'] = 'printing'
        self.sd.get_status.return_value = {'file_position': self.position + len(b'G1 X100\r\n')}
        self.recorder._check(103)
        with self.hold_checkpoint_sync() as (started, release, _, _):
            self.recorder._check(104)
            self.assertTrue(started.wait(timeout=5))
            self.print_status['state'] = 'cancelled'
            self.recorder._check(105)
            self.assertFalse(self.state_file.exists())
            release.set()
            self.assertFalse(self.wait_for_write())
        self.assertFalse(self.state_file.with_suffix('.json.tmp').exists())
        self.assertIsNone(self.recovery._load())

    def test_reopened_file_invalidates_a_staged_checkpoint(self):
        self.print_status['state'] = 'printing'
        self.sd.get_status.return_value = {'file_position': self.position + len(b'G1 X100\r\n')}
        self.recorder._check(103)
        with self.hold_checkpoint_sync() as (started, release, _, _):
            self.recorder._check(104)
            self.assertTrue(started.wait(timeout=5))
            self.sd.current_file = object()
            self.recorder._on_sd_reset()
            self.sd.is_cmd_from_sd.return_value = True
            self.recorder._check(105)
            release.set()
            self.assertFalse(self.wait_for_write())
        self.recorder._check(106)
        self.assertEqual(self.recovery._load(), self.original)
        self.assertIsNone(self.recorder.last_pos)

    def test_sync_failure_preserves_previous_record_and_can_retry(self):
        self.print_status['state'] = 'printing'
        next_position = self.position + len(b'G1 X100\r\n')
        self.sd.get_status.return_value = {'file_position': next_position}
        self.recorder._check(103)
        with patch.object(ad5x_resume.os, 'fsync', side_effect=OSError("Disk error")):
            self.recorder._check(104)
            self.assertFalse(self.wait_for_write())
            self.assertEqual(self.recovery._load(), self.original)
        self.recorder._check(105)
        self.assertTrue(self.wait_for_write())
        self.assertEqual(self.recovery._load()['position'], next_position)


if __name__ == '__main__':
    unittest.main()
