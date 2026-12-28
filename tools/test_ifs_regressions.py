import importlib.util
import unittest
from contextlib import nullcontext
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import Mock, call


IFS_PATH = Path(__file__).resolve().parents[1] / "klipper" / "extras" / "ifs.py"
spec = importlib.util.spec_from_file_location("brasa_ifs", IFS_PATH)
ifs_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ifs_module)


class CommandError(Exception):
    pass


class IfsRegressions(unittest.TestCase):
    def setUp(self):
        self.ifs = ifs_module.IFS.__new__(ifs_module.IFS)
        self.ifs.refill_preferred = {}

    def test_default_map_permits_empty_slot_but_cross_map_does_not(self):
        self.ifs.tool_map = [1, 2, 4, 4]
        self.ifs.last_status = {"silk_state": 0b1011}
        params = {"TOOL": 2, "SLOT": 3}
        command = SimpleNamespace(
            get_int=lambda key, default=None, **kw: params.get(key, default),
            error=CommandError,
            respond_info=Mock(),
        )
        self.ifs.cmd_IFS_MAP_TOOL(command)
        self.assertEqual(self.ifs.tool_map, [1, 2, 3, 4])
        params["TOOL"] = 1
        with self.assertRaisesRegex(CommandError, "slot 3 has no filament"):
            self.ifs.cmd_IFS_MAP_TOOL(command)
        self.assertEqual(self.ifs.tool_map, [1, 2, 3, 4])

    def test_stopped_serial_prefeed_acknowledges_insert_and_survives_link_loss(self):
        self.ifs.is_mcu_mode = False
        self.ifs.channel = 1
        self.ifs.mutex = nullcontext()
        self.ifs.gcode = SimpleNamespace(error=CommandError, respond_info=Mock())
        self.ifs._request = Mock()
        self.ifs._clear_inserted = Mock()
        self.ifs._prefeed_channel = Mock(side_effect=ifs_module.IfsError("stopped"))
        self.ifs._query_status = Mock(side_effect=ifs_module.IfsError("link down"))
        self.ifs._prefeed_channels([3])
        self.ifs._request.assert_called_once_with("F15")
        self.ifs._clear_inserted.assert_called_once_with(3)
        self.assertFalse(self.ifs.busy)
        self.assertEqual(self.ifs.operation, "")
        self.assertEqual(self.ifs.channel, 1)

    def test_faster_serial_prefeed_leaves_sensor_stop_and_backoff_unchanged(self):
        self.ifs.is_mcu_mode = False
        self.ifs.prefeed_length = 600
        self.ifs.prefeed_backoff = 100
        self.ifs.prefeed_speed = 2100
        self.ifs.load_timeout = 45
        self.ifs.select_timeout = 5
        self.ifs.unload_timeout = 45
        self.ifs.reactor = SimpleNamespace(monotonic=lambda: 0.)
        self.ifs._head_has_filament = Mock()
        self.ifs._select = Mock()
        self.ifs._track = Mock()
        self.ifs._command = Mock()
        self.ifs._check_stop = Mock()
        self.ifs._query_status = Mock(return_value={'FFS_state': ifs_module.STATE_READY})
        self.ifs._request = Mock()
        self.ifs._wait_ready = Mock()
        self.ifs._clear_inserted = Mock()
        self.ifs._release = Mock()

        for speed in (2400, 3000):
            with self.subTest(speed=speed):
                self.ifs.prefeed_advance_speed = speed
                self.ifs._head_has_filament.side_effect = [False, True]
                self.ifs._command.reset_mock()
                self.ifs._request.reset_mock()
                self.ifs._release.reset_mock()
                self.ifs._prefeed_channel(1)
                self.assertEqual(self.ifs._command.call_args_list,
                                 [call(f'F10 C1 L600 S{speed}'), call('F11 C1 L100 S2100')])
                self.ifs._request.assert_called_once_with('F112')
                self.ifs._release.assert_called_once_with(1)

    def test_next_operation_keeps_runout_suppressed_until_its_own_timer(self):
        self.ifs.is_mcu_mode = True
        self.ifs.runout_holds = 0
        self.ifs.runout_timer = None
        sensor = SimpleNamespace(runout_helper=SimpleNamespace(sensor_enabled=True))
        self.ifs.printer = SimpleNamespace(lookup_object=Mock(return_value=sensor))
        self.ifs.reactor = SimpleNamespace(
            monotonic=lambda: 10.0,
            register_timer=Mock(side_effect=lambda callback, when: callback),
            unregister_timer=Mock(),
            NEVER=float("inf"),
        )
        first_restore = self.ifs._runout_off()
        first_restore()
        first_timer = self.ifs.runout_timer
        second_restore = self.ifs._runout_off()
        self.ifs.reactor.unregister_timer.assert_called_once_with(first_timer)
        self.assertFalse(sensor.runout_helper.sensor_enabled)
        second_restore()
        self.ifs.runout_timer(12.0)
        self.assertTrue(sensor.runout_helper.sensor_enabled)

    def test_raw_mcu_moves_do_not_disable_runout_for_a_print_job(self):
        self.ifs.is_mcu_mode = True
        self.ifs._print_holds_printer = Mock(return_value=True)
        self.ifs._runout_off = Mock()
        self.ifs._run = Mock()
        operation = Mock()
        self.ifs._run_runout_off(operation)
        self.ifs._runout_off.assert_not_called()
        self.ifs._run.assert_called_once_with(operation)

    def test_mcu_feed_requires_toolhead_sensor(self):
        self.ifs.is_mcu_mode = True
        self.ifs.head_sensor = None
        self.ifs._get_channel = Mock(return_value=3)
        self.ifs._run = Mock()
        with self.assertRaisesRegex(CommandError, "without the toolhead sensor"):
            self.ifs.cmd_IFS_FEED(SimpleNamespace(error=CommandError))
        self.ifs._run.assert_not_called()

    def test_waits_for_existing_temperature_target_without_changing_it(self):
        heater = SimpleNamespace(
            min_extrude_temp=170.0,
            get_status=lambda now: {"target": 220.0, "temperature": 100.0},
        )
        self.ifs.printer = SimpleNamespace(
            lookup_object=lambda name, fallback: SimpleNamespace(get_heater=lambda: heater)
        )
        self.ifs.reactor = SimpleNamespace(monotonic=lambda: 10.0)
        self.ifs.gcode = SimpleNamespace(run_script_from_command=Mock())
        self.ifs.phase = "feeding"
        command = SimpleNamespace(get_float=Mock(return_value=None), respond_info=Mock())
        self.assertIsNone(self.ifs._heat(command, [3]))
        self.ifs.gcode.run_script_from_command.assert_not_called()
        self.ifs._ensure_hot()
        self.ifs.gcode.run_script_from_command.assert_called_once_with("M109 S220")
        self.assertEqual(self.ifs.phase, "feeding")

    def test_clears_motor_fault_before_releasing_stock_ifs_lane(self):
        self.ifs.is_mcu_mode = False
        self.ifs.select_timeout = 4.0
        commands = Mock()
        self.ifs._request = commands.request
        self.ifs._wait_ready = commands.wait_ready
        self.ifs._release = commands.release
        self.ifs._release_after_error(3)
        self.assertEqual(commands.mock_calls, [
            call.request("F15"),
            call.wait_ready(4.0, "release channel 3"),
            call.release(3),
        ])

    def _tail_fixture(self):
        controller = self.ifs
        controller.load_length = 1200.
        controller.push_speed = 450.
        controller.purge_start_template = object()
        controller._release = Mock()
        controller._track = Mock()
        controller._check_stop = Mock()
        controller._run_template = Mock()
        controller._ensure_hot = Mock()
        controller._head_settled = Mock()
        controller._set_channel = Mock()
        controller.gcode = SimpleNamespace(run_script_from_command=Mock())
        return controller

    def test_runout_uses_the_box_and_stops_feeding_on_head_clear(self):
        controller = self._tail_fixture()
        controller.head_state = Mock(side_effect=[True, True, True, False])

        controller._flush_runout_tail(1, 4)

        controller._release.assert_called_once_with(1)
        controller._run_template.assert_called_once_with(
            controller.purge_start_template, OLD=1, NEW=4, ROUND=1, ROUNDS=1)
        self.assertEqual(controller.gcode.run_script_from_command.call_args_list, [
            call("M220 S100\nM221 S100\nM83"),
            call("G1 E15 F300"),
            call("G1 E15 F300"),
        ])
        self.assertEqual(controller._head_settled.call_count, 2)
        controller._set_channel.assert_called_once_with(0)

    def test_runout_leaves_the_old_slot_recorded_when_the_head_never_clears(self):
        controller = self._tail_fixture()
        controller.head_state = Mock(return_value=True)
        with self.assertRaisesRegex(ifs_module.HeadNotClear, "still in the toolhead"):
            controller._flush_runout_tail(1, 4)
        moves = controller.gcode.run_script_from_command.call_args_list[1:]
        lengths = [float(move.args[0].split()[1][1:]) for move in moves]
        self.assertEqual(sum(lengths), 1000.)
        self.assertTrue(all(length <= 15. for length in lengths))
        controller._set_channel.assert_not_called()

    def test_runout_stops_if_the_head_sensor_goes_offline(self):
        controller = self._tail_fixture()
        controller.head_state = Mock(side_effect=[True, True, None])
        with self.assertRaisesRegex(ifs_module.IfsError, "sensor unavailable"):
            controller._flush_runout_tail(1, 4)
        controller._head_settled.assert_called_once()
        controller._set_channel.assert_not_called()

    def test_runout_normalizes_flow_even_when_the_head_is_already_empty(self):
        controller = self._tail_fixture()
        controller.head_state = Mock(return_value=False)
        controller._flush_runout_tail(1, 4)
        controller.gcode.run_script_from_command.assert_called_once_with(
            "M220 S100\nM221 S100\nM83")
        controller._run_template.assert_not_called()
        controller._set_channel.assert_called_once_with(0)

    def _refill_fixture(self):
        controller = self.ifs
        controller.auto_refill = controller.refill_busy = True
        controller.refill_resuming = False
        controller.tube_blocked = False
        controller.channel = 1
        controller.tool_map = [1, 2, 3, 4]
        controller._in_print = Mock(return_value=True)
        controller._print_holds_printer = Mock(return_value=True)
        controller.head_state = Mock(return_value=True)
        pause = SimpleNamespace(is_paused=False, send_pause_command=Mock())
        controller.printer = SimpleNamespace(lookup_object=Mock(return_value=pause))
        command = object()

        def execute(line):
            if line == "PAUSE":
                pause.is_paused = True
            elif line == "RESUME":
                self.assertTrue(controller.refill_resuming)
                controller.check_resume()
                pause.is_paused = False

        controller.gcode = SimpleNamespace(
            get_mutex=nullcontext, create_gcode_command=Mock(return_value=command),
            error=CommandError, respond_info=Mock(),
            run_script_from_command=Mock(side_effect=execute),
        )
        return controller, pause, command

    def test_auto_refill_confirms_the_reserve_before_remapping_and_resuming(self):
        controller, pause, command = self._refill_fixture()

        def swap(*args, **kwargs):
            self.assertTrue(pause.is_paused)
            self.assertEqual(controller._refill_status(), {
                "from_slot": 1, "to_slot": 4, "step": "pause", "blocked": "active",
            })
            with self.assertRaisesRegex(CommandError, "automatic refill in progress"):
                controller.check_resume()
            controller.channel = 4

        controller._tool_change = Mock(side_effect=swap)
        controller._do_refill(0., 1, 4)

        pause.send_pause_command.assert_called_once()
        controller._tool_change.assert_called_once_with(command, 4, runout=True)
        self.assertEqual(controller.gcode.run_script_from_command.call_args_list, [
            call("PAUSE"), call("IFS_MAP_TOOL TOOL=0 SLOT=4"), call("RESUME"),
        ])
        self.assertFalse(pause.is_paused)
        self.assertFalse(controller.refill_busy)
        self.assertFalse(controller.refill_resuming)
        self.assertIsNone(controller.refill_transfer)
        self.assertIn("continued with slot 4", controller.refill_note)

    def test_auto_refill_does_not_resume_after_the_tail_fails_to_clear(self):
        controller, pause, _ = self._refill_fixture()
        controller._tool_change = Mock(side_effect=CommandError("head still occupied"))
        with self.assertLogs(level="ERROR"):
            controller._do_refill(0., 1, 4)

        controller.gcode.run_script_from_command.assert_called_once_with("PAUSE")
        self.assertTrue(pause.is_paused)
        self.assertFalse(controller.refill_busy)
        self.assertIn("head still occupied", controller.refill_note)

    def test_refill_failure_requires_a_verified_load_and_correct_mapping(self):
        controller, _, _ = self._refill_fixture()
        controller.refill_busy = False
        controller.busy = False
        controller.is_mcu_mode = False
        controller.fd = object()
        controller.channel_source = "kiln"
        controller.last_status = {"silk_state": 0b1001}
        transfer = {"failure": "tail", "step": "clear", "tools": (0,), "from_slot": 1, "to_slot": 4}
        controller.refill_transfer = transfer
        with self.assertRaisesRegex(CommandError, "filament is still in the path"):
            controller.check_resume()
        transfer["recovered_slot"] = 4
        controller.channel = 4
        with self.assertRaises(CommandError):
            controller.check_resume()
        controller.tool_map[0] = 4
        controller.check_resume()
        controller.tube_blocked = True
        with self.assertRaises(CommandError):
            controller.check_resume()
        controller.tube_blocked = False
        controller.head_state.return_value = None
        with self.assertRaises(CommandError):
            controller.check_resume()
        self.assertEqual(controller._refill_status()["blocked"], "tail")

    def test_auto_refill_stays_paused_if_the_reserve_disappears_during_purge(self):
        controller, pause, _ = self._refill_fixture()
        _, operations = self._swap_tail_fixture()
        objects = {"pause_resume": pause, "toolhead": SimpleNamespace(wait_moves=Mock())}
        controller.printer.lookup_object.side_effect = objects.get
        controller._tool_change = lambda command, new, runout: controller._swap(
            1, new, runout=runout)

        def run_template(template, **params):
            if template == "purge_finish":
                controller._query_status.return_value = {
                    "silk_state": 0b0010, "FFS_state": ifs_module.STATE_READY,
                }

        operations.template.side_effect = run_template
        with self.assertLogs(level="ERROR"):
            controller._do_refill(0., 1, 4)

        controller.gcode.run_script_from_command.assert_called_once_with("PAUSE")
        self.assertEqual(controller.tool_map, [1, 2, 3, 4])
        self.assertTrue(pause.is_paused)
        self.assertFalse(controller.refill_busy)
        self.assertIn("inlet did not confirm slot 4", controller.refill_note)
        operations.record.assert_not_called()
        self.assertNotIn(call.template("after", OLD=1, NEW=4), operations.mock_calls)

    def _swap_tail_fixture(self):
        controller = self.ifs
        operations = Mock()
        controller.refill_transfer = {}
        controller.printer = SimpleNamespace(
            lookup_object=Mock(return_value=SimpleNamespace(wait_moves=Mock())))
        controller._query_status = Mock(
            return_value={"silk_state": 0b1010, "ffs_channels_insert": 0b1000,
                          "FFS_state": ifs_module.STATE_READY})
        controller.refill_match = "any"
        controller.materials = [
            {"type": "PLA", "color": "#FF8000"},
            {"type": "PETG", "color": "#000000"},
            {"type": "PLA", "color": "#808080"},
            {"type": "PLA", "color": "#FF0000"},
        ]
        controller.last_status = controller._query_status.return_value
        controller._head_has_filament = Mock(return_value=True)
        controller.head_state = operations.head
        controller.head_state.return_value = True
        controller._check_stop = Mock()
        controller._track = Mock()
        controller._run_template = operations.template
        controller._flush_runout_tail = operations.clear_tail
        controller._prefeed_channel = operations.prefeed
        controller._select = operations.select
        controller._load = operations.load
        controller._unload = operations.unload
        controller._ensure_hot = Mock()
        controller._release = operations.release
        controller._set_channel = operations.record
        controller._clear_inserted = Mock()
        controller.before_template = "before"
        controller.cut_template = "cut"
        controller.after_template = "after"
        controller.purge_start_template = "purge_start"
        controller.purge_template = "purge_finish"
        controller._purge_rounds = Mock(return_value=(1, 100))
        controller.tuned = {"flush": None}
        controller.flush_length = 90.
        controller.flush_speed = 300.
        controller.sensor_purge = False
        controller.push_length = 0.
        controller.load_length = 1000.
        controller.load_speed = 1200.
        return controller, operations

    def test_swap_prefeeds_and_loads_only_after_the_old_tail_is_clear(self):
        controller, operations = self._swap_tail_fixture()
        controller._swap(1, 4, runout=True)
        self.assertEqual(operations.mock_calls, [
            call.template("before", OLD=1, NEW=4),
            call.clear_tail(1, 4), call.prefeed(4), call.select(4),
            call.load(4, 1000., 1200.),
            call.template("purge_start", OLD=1, NEW=4, ROUND=1, ROUNDS=1),
            call.release(4),
            call.template("purge_finish", OLD=1, NEW=4, ROUND=1, ROUNDS=1,
                          FLUSH=90., FLUSH_SPEED=300., REFILL_RESUME=1),
            call.head(), call.record(4),
            call.template("after", OLD=1, NEW=4),
        ])

    def test_refill_reprimes_only_on_the_last_purge_round(self):
        controller, operations = self._swap_tail_fixture()
        controller._swap(1, 4, rounds=2, runout=True)
        purges = [entry.kwargs for entry in operations.template.call_args_list
                  if entry.args == ("purge_finish",)]
        self.assertEqual([purge.get("REFILL_RESUME") for purge in purges], [None, 1])
        operations.head.assert_called_once()

    def test_refill_keeps_the_head_parked_if_the_reserve_fails_confirmation(self):
        for state, mask, head, message in (
            (ifs_module.STATE_READY, 0b1010, False, "toolhead sensor"),
            (ifs_module.STATE_READY, 0b1010, None, "toolhead sensor"),
            (ifs_module.STATE_READY, 0b0010, True, "inlet"),
            (ifs_module.STATE_READY, None, True, "inlet"),
            (ifs_module.STATE_FAULT, 0b1010, True, "not ready"),
        ):
            with self.subTest(state=state, mask=mask, head=head):
                controller, operations = self._swap_tail_fixture()
                valid = controller._query_status.return_value
                controller._query_status.side_effect = [
                    valid, {"silk_state": mask, "FFS_state": state},
                ]
                controller.head_state.return_value = head
                with self.assertRaisesRegex(ifs_module.IfsError, message):
                    controller._swap(1, 4, runout=True)
                operations.record.assert_not_called()
                self.assertNotIn(call.template("after", OLD=1, NEW=4), operations.mock_calls)
                self.assertEqual(controller.swap_open, (1, 4))

    def test_refill_rechecks_slot_compatibility_before_moving(self):
        controller, operations = self._swap_tail_fixture()
        controller._query_status.return_value["silk_state"] = 0b0010
        with self.assertRaisesRegex(ifs_module.IfsError, "detected slots changed"):
            controller._swap(1, 4, runout=True)
        self.assertEqual(operations.mock_calls, [])

    def test_reserve_selection_during_print_persists_without_motion(self):
        controller, _ = self._swap_tail_fixture()
        controller.last_status = {"silk_state": 0b1111}
        controller.is_mcu_mode = True
        controller.refill_busy = controller.auto_refill = False
        controller.refill_match = "exact"
        controller.refill_noticed = {1}
        controller.tool_map = [1, 2, 3, 4]
        controller._print_holds_printer = Mock(return_value=True)
        controller.printer.lookup_object.return_value = SimpleNamespace(
            file_path=lambda: 'bench.gcode')
        controller.file_filaments_cache = (
            ('bench.gcode', 10, 1), ([], [], ['500', '0', '25', '0']))
        controller.gcode = SimpleNamespace(run_script_from_command=Mock())
        command = SimpleNamespace(get_int=lambda key, **kwargs: {'SLOT': 1, 'BACKUP': 4}[key],
                                  error=CommandError, respond_info=Mock())
        self.assertEqual(controller._refill_choices()['1'], [4])
        controller.cmd_IFS_SET_REFILL_BACKUP(command)
        self.assertEqual(controller.refill_preferred, {1: 4})
        controller.gcode.run_script_from_command.assert_called_once_with(
            'SAVE_VARIABLE VARIABLE=ifs_refill_preferred VALUE="{1: 4}"')
        controller._query_status.assert_not_called()
        self.assertTrue(controller._refill_enabled(1))
        self.assertFalse(controller._refill_enabled(4))
        self.assertEqual(controller._refill_target(1, [2, 3, 4]), 4)
        self.assertIsNone(controller._refill_target(1, [2, 3]))
        # The next job uses the red spool itself, so the saved preference
        # cannot take that slot. The incoming material must still match.
        controller.file_filaments_cache[1][2][3] = '10'
        self.assertIsNone(controller._refill_target(1, [2, 3, 4]))
        with self.assertRaisesRegex(CommandError, 'reserve is unavailable'):
            controller.cmd_IFS_SET_REFILL_BACKUP(command)
        command.get_int = lambda key, **kwargs: {'SLOT': 1, 'BACKUP': 0}[key]
        controller.cmd_IFS_SET_REFILL_BACKUP(command)
        self.assertFalse(controller._refill_enabled(1))

    def test_selected_reserve_starts_the_existing_runout_sequence(self):
        controller, _, _ = self._refill_fixture()
        controller.auto_refill = controller.refill_busy = controller.busy = False
        controller.last_status = {"silk_state": 0b1010}
        controller.refill_preferred = {1: 4}
        controller._refill_manual_choices = Mock(return_value=[4])
        controller.printer.lookup_object.return_value = SimpleNamespace(
            get_status=lambda now: {'state': 'printing'})
        controller.reactor = SimpleNamespace(register_callback=Mock())
        controller._do_refill = Mock()
        controller._check_refill(0.)
        self.assertTrue(controller.refill_busy)
        controller.reactor.register_callback.call_args.args[0](1.)
        controller._do_refill.assert_called_once_with(1., 1, 4)

    def test_a_tail_that_does_not_clear_reports_where_the_refill_failed(self):
        controller, operations = self._swap_tail_fixture()
        operations.clear_tail.side_effect = ifs_module.HeadNotClear("still at the head")
        with self.assertRaises(ifs_module.HeadNotClear):
            controller._swap(1, 4, runout=True)
        self.assertEqual(controller.refill_transfer, {"step": "clear", "failure": "tail"})
        operations.load.assert_not_called()


if __name__ == "__main__":
    unittest.main()
