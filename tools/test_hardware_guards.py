"""Exercise the nozzle guard and board fan with simulated hardware state."""

import collections
from pathlib import Path
import runpy
from types import SimpleNamespace
import unittest
from unittest.mock import Mock


KLIPPER = Path(__file__).resolve().parents[1] / 'klipper'
NOZZLE = KLIPPER / 'plugins/nozzle-guard/extras/ad5x_nozzle_guard.py'
NozzleGuard = runpy.run_path(str(NOZZLE))['NozzleGuard']
PCBFanWatch = runpy.run_path(str(KLIPPER / 'extras/pcb_fan_watch.py'))['PCBFanWatch']


class HardwareGuardTests(unittest.TestCase):
    def test_nozzle_hit_only_pauses_the_active_print(self):
        guard = NozzleGuard.__new__(NozzleGuard)
        guard.armed = guard.enabled = True
        guard._print_state = Mock(return_value='printing')
        guard.reactor = SimpleNamespace(monotonic=lambda: 10.0, register_callback=Mock())
        guard.printer = SimpleNamespace(lookup_object=Mock(return_value=SimpleNamespace(
            get_position=lambda: [0., 0., 2.0, 0.])))
        guard.ifs = SimpleNamespace(busy=False)
        guard.pause_resume = SimpleNamespace(is_paused=False, send_pause_command=Mock())
        guard.gcode = SimpleNamespace(respond_raw=Mock(), run_script=Mock())
        guard.weight = SimpleNamespace(monitor_rebase=Mock())
        guard.homing = guard.count = guard.trips = 0
        guard.settle_time, guard.settle_until = 2.0, 0.0
        guard.history, guard.suspended = collections.deque(), None
        guard.print_peak, guard.threshold, guard.samples = 0.0, 300.0, 3

        for force in (350.0, 350.0, 250.0, 350.0, 350.0):
            guard._handle_sample(10.0, 0, force)
        guard.reactor.register_callback.assert_not_called()
        guard._handle_sample(10.0, 0, 350.0)
        callback = guard.reactor.register_callback.call_args.args[0]
        guard._print_state.return_value = 'complete'
        callback(10.0)
        guard.gcode.run_script.assert_not_called()
        guard._print_state.return_value = 'printing'
        guard.ifs.busy = True
        callback(10.0)
        guard.gcode.run_script.assert_not_called()
        guard.ifs.busy = False
        callback(10.0)
        guard.pause_resume.send_pause_command.assert_called_once_with()
        guard.gcode.run_script.assert_called_once_with('PAUSE')

    def test_board_fan_stays_on_until_motor_heat_and_print_are_idle(self):
        board = PCBFanWatch.__new__(PCBFanWatch)
        board.reactor = SimpleNamespace(NEVER=float('inf'))
        board.printer = SimpleNamespace(is_shutdown=Mock(return_value=False))
        board.fan = SimpleNamespace(get_status=Mock(return_value={'speed': 0.0}), set_speed=Mock())
        motor = SimpleNamespace(is_motor_enabled=Mock(return_value=True))
        board.stepper_enable = SimpleNamespace(get_steppers=lambda: ['stepper_x'], lookup_enable=lambda _: motor)
        heater = SimpleNamespace(get_temp=Mock(return_value=(30., 0.)))
        board.heaters = [heater]
        board.idle_obj = SimpleNamespace(get_status=Mock(return_value={'state': 'Ready'}))
        board.idle_limit, board.poll, board.idle_start = 30., 1., None

        self.assertEqual(board.callback(1.), 2.)
        board.fan.set_speed.assert_called_once_with(1.)
        board.fan.get_status.return_value = {'speed': 1.0}
        motor.is_motor_enabled.return_value = False
        heater.get_temp.return_value = (32., 60.)
        board.callback(2.)
        self.assertIsNone(board.idle_start)
        heater.get_temp.return_value = (40., 0.)
        board.idle_obj.get_status.return_value = {'state': 'Printing'}
        board.callback(3.)
        self.assertIsNone(board.idle_start)
        board.idle_obj.get_status.return_value = {'state': 'Ready'}
        board.callback(4.)
        board.callback(33.)
        self.assertEqual(board.fan.set_speed.call_count, 1)
        board.callback(34.)
        board.fan.set_speed.assert_called_with(0.)
        board.printer.is_shutdown.return_value = True
        self.assertEqual(board.callback(35.), board.reactor.NEVER)


if __name__ == '__main__':
    unittest.main()
