#!/usr/bin/env python3
"""Exercise Klipper's cancel unwind and ordinary G-code errors."""
import importlib.util
import io
from pathlib import Path
import sys
from types import SimpleNamespace
from unittest.mock import MagicMock, Mock


def module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    sys.modules[name] = result
    spec.loader.exec_module(result)
    return result


klippy = Path(sys.argv[1])
gcode = module('gcode', klippy / 'gcode.py')
sdcard = module('virtual_sdcard_fixture', klippy / 'extras/virtual_sdcard.py')
pause_resume = module('pause_resume_fixture', klippy / 'extras/pause_resume.py')
soak = module('ad5x_soak_fixture',
              Path(__file__).resolve().parents[1] / 'klipper/extras/ad5x_soak.py')

request = soak.BedSoak.__new__(soak.BedSoak)
request.cancel = False
request.cmd__PRINT_START_CANCEL_CHECK(None)
request.cancel = True

dispatch = gcode.GCodeDispatch.__new__(gcode.GCodeDispatch)
dispatch.printer = Mock()
dispatch.output_callbacks = [Mock()]
dispatch.is_fileinput = False
dispatch.mutex = MagicMock()
dispatch.mutex.test.return_value = False
cleanup = Mock()


def genuine_fault(command):
    raise gcode.CommandError('Example heater failure')


dispatch.gcode_handlers = {
    '_PRINT_START_CANCEL_CHECK': request.cmd__PRINT_START_CANCEL_CHECK,
    'G28': genuine_fault,
    'TURN_OFF_HEATERS': cleanup,
}


def make_media(line):
    media = sdcard.VirtualSD.__new__(sdcard.VirtualSD)
    media.current_file = io.StringIO(line + '\n')
    media.file_position = 0
    media.work_timer = object()
    media.cancel_pending = False
    media.must_pause_work = False
    media.print_stats = Mock()
    media.reactor = SimpleNamespace(unregister_timer=Mock(), pause=Mock(), NOW=0, NEVER=None)
    media.gcode = dispatch
    media.on_error_gcode = SimpleNamespace(render=lambda: 'TURN_OFF_HEATERS')
    return media


cancelled = make_media('_PRINT_START_CANCEL_CHECK')
cancelled.work_handler(0)
assert cancelled.work_timer is None and not cancelled.cmd_from_sd
assert cancelled.cancel_pending and not cancelled.current_file.closed
dispatch.output_callbacks[0].assert_not_called()
dispatch.printer.send_event.assert_not_called()
cancelled.print_stats.note_error.assert_not_called()
cancelled.print_stats.note_pause.assert_not_called()
cancelled.print_stats.note_complete.assert_not_called()
cleanup.assert_not_called()
operator = pause_resume.PauseResume.__new__(pause_resume.PauseResume)
operator.v_sd = cancelled
operator.sd_paused = False
gcmd = Mock()
file = cancelled.current_file
operator.cmd_CANCEL_PRINT(gcmd)
assert not cancelled.cancel_pending and cancelled.current_file is None and file.closed
operator.cmd_CANCEL_PRINT(gcmd)
cancelled.print_stats.note_cancel.assert_called_once_with()

failure = make_media('G28')
failure.work_handler(0)
dispatch.output_callbacks[0].assert_called_once_with('!! Example heater failure')
dispatch.printer.send_event.assert_called_once_with('gcode:command_error')
failure.print_stats.note_error.assert_called_once_with('Example heater failure')
cleanup.assert_called_once()
print('PASS: requested cancellation closes through CANCEL_PRINT and real errors remain visible')

# The native Resume button calls this webhook through Moonraker.
ifs = Mock()
ifs.check_resume.side_effect = gcode.CommandError('IFS: automatic refill in progress')
printer = SimpleNamespace(lookup_object=lambda name, default: ifs if name == 'ifs' else default)
operator.printer = printer
operator.gcode = dispatch
operator.is_paused = True
operator.recover_velocity = 50.
operator.send_resume_command = Mock()
restore = Mock()
dispatch.gcode_handlers['RESUME'] = operator.cmd_RESUME
dispatch.gcode_handlers['RESTORE_GCODE_STATE'] = restore
try:
    operator._handle_resume_request(None)
except gcode.CommandError as error:
    assert 'automatic refill' in str(error)
else:
    raise AssertionError('The native Resume webhook bypassed the IFS guard')
restore.assert_not_called()
operator.send_resume_command.assert_not_called()
assert operator.is_paused

media = make_media('')
media.printer = printer
media.print_stats.state = 'paused'
media.do_resume = Mock()
try:
    media.cmd_M24(None)
except gcode.CommandError:
    pass
else:
    raise AssertionError('M24 bypassed the IFS guard')
media.do_resume.assert_not_called()

ifs.check_resume.side_effect = None
operator._handle_resume_request(None)
assert not operator.is_paused
restore.assert_called_once()
operator.send_resume_command.assert_called_once()
print('PASS: native Resume and M24 refuse the IFS lock before motion; normal Resume works')
