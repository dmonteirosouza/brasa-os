# Power-loss recovery: resume a print that a power cut (or a crash) ended
#
# While a print from the virtual SD card runs, its state is sampled at
# `interval`-second intervals between G-code lines. Each checkpoint is
# written to `state_file` in the background once its planned moves have
# executed, so the file position, G-code state and toolhead position match:
#   file identity and byte position, G-code position and offsets, coordinate modes,
#   speed and flow factors, feed rate, heater targets, part fan, pressure
#   advance, velocity limits, the bed mesh in use, the toolhead position
#   (bed mesh applied: the real Z), the IFS slot and tool map.
# A print that completes or is cancelled removes the file. One that ends
# any other way (power cut, shutdown, error) leaves it, and after the next
# start `printer.ad5x_resume.available` is true.
#
# RESUME_INTERRUPTED CONFIRM=1 continues it. The nozzle must still be over
# the print where it stopped (the Z axis holds its position without power;
# don't move the bed or the toolhead in between):
#   heat the bed; Z is set to where it stopped (no Z homing: that would
#   probe into the print), lifted, X and Y homed; the bed mesh, offsets,
#   limits, pressure advance and IFS state restored; the nozzle moved to
#   the purge box, heated, primed and wiped there,
#   moved above the resume point and lowered; the file continues from the
#   saved position (moves made since the last checkpoint can be printed again).
# CLEAR_INTERRUPTED forgets it.
#
# [ad5x_resume]
# state_file: /home/klipper/printer_data/print_resume.json
# interval: 3           # seconds between saves while printing
# lift: 5               # mm Z lift before homing X and Y
# prime: 3              # mm extruded before continuing
#
# Written for Kiln OS (AD5X). This file may be distributed under the terms
# of the GNU GPLv3 license.
from concurrent.futures import ThreadPoolExecutor
import json
import logging
import math
import os
import stat
import threading
import time
from types import SimpleNamespace

from gcode import PrintCancelled

FORMAT = 1
MAX_PENDING_CHECKPOINTS = 8
COUNTERS = ('total_duration', 'print_duration', 'filament_used')
LAYER_FIELDS = ('total_layer', 'current_layer')
STAGE_COMMAND = '_BRASA_RESUME_STAGE STEP='


def _print_stats(value):
    stats = value if isinstance(value, dict) else {}
    info = stats.get('info')
    info = info if isinstance(info, dict) else {}
    result = {'info': {key: info.get(key) for key in LAYER_FIELDS
                       if type(info.get(key)) is int and info[key] > 0}}
    for key in COUNTERS:
        number = stats.get(key)
        result[key] = (max(0., number) if type(number) in (int, float)
                       and math.isfinite(number) else 0.)
    return result


def _finite_vector(value, length):
    return (isinstance(value, list) and len(value) == length
            and all(type(item) in (float, int) and math.isfinite(item)
                    for item in value))

def _checkpoint_id(state):
    position = state.get('position')
    if type(position) is int and position > 0:
        return '%x-%x' % (int(state['time'] * 1_000_000), position)
    return None


class Ad5xResume:
    def __init__(self, config):
        self.printer = config.get_printer()
        self.reactor = self.printer.get_reactor()
        self.gcode = self.printer.lookup_object('gcode')
        self.state_file = os.path.expanduser(config.get(
            'state_file', '/home/klipper/printer_data/print_resume.json'))
        self.interval = config.getfloat('interval', 3., minval=1.)
        self.lift = config.getfloat('lift', 5., minval=0.)
        self.prime = config.getfloat('prime', 3., minval=0.)
        self.saved = None          # state of an interrupted print
        self.checkpoints = []      # states waiting for the MCU to reach them
        self.writer = ThreadPoolExecutor(max_workers=1,
                                         thread_name_prefix="ad5x_resume")
        self.write_lock = threading.Lock()
        self.write_generation = 0
        self.writing = None
        self.print_file = None
        self.last_pos = None       # file position of the last save
        self.saved_at = None
        self.last_state = None     # print_stats state seen last
        self.recovery = None       # status for the resumed job, including its report
        self.recovery_failed = False
        self.pending = None
        self.cancel_requested = False
        self.timer = None
        self.printer.register_event_handler("klippy:ready", self._ready)
        self.printer.register_event_handler("klippy:disconnect", self._disconnect)
        self.printer.register_event_handler("virtual_sdcard:line_dispatched",
                                            self._on_sd_line)
        self.printer.register_event_handler("virtual_sdcard:reset_file",
                                            self._on_sd_reset)
        self.printer.register_event_handler("ad5x:cancel_print",
                                            self._request_cancel)
        for cmd, desc in (
                ("RESUME_INTERRUPTED", "Continue the print a power cut "
                 "ended: CONFIRM=1 (the nozzle must still be where it "
                 "stopped)"),
                ("CLEAR_INTERRUPTED", "Forget the interrupted print"),
                ("_BRASA_RESUME_CANCEL", "Discard a cancelled recovery")):
            self.gcode.register_command(cmd, getattr(self, "cmd_" + cmd),
                                        desc=desc)

    # --- state file ---------------------------------------------------------
    def _load(self):
        try:
            with open(self.state_file) as f:
                st = json.load(f)
            if (isinstance(st, dict) and st.get('format') == FORMAT
                    and isinstance(st.get('file'), str) and st['file']
                    and _finite_vector(st.get('gcode_position'), 4)
                    and type(st.get('time')) in (float, int)):
                time.localtime(st['time'])
                return st
        except (OSError, ValueError, OverflowError):
            pass
        return None

    def _sync_state_directory(self):
        folder = os.path.dirname(self.state_file) or '.'
        fd = os.open(folder, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)

    def _write(self, payload, generation):
        tmp = self.state_file + ".tmp"
        try:
            with open(tmp, "w") as f:
                f.write(payload)
                f.flush()
                os.fsync(f.fileno())
            # Invalidation and publication share this lock. Neither disk
            # sync runs under it, so the reactor can invalidate a slow write.
            with self.write_lock:
                if generation != self.write_generation:
                    return False
                os.replace(tmp, self.state_file)
                tmp = None
            self._sync_state_directory()
        except OSError as e:
            logging.info("ad5x_resume: can't save %s: %s",
                         self.state_file, e)
            return False
        finally:
            if tmp is not None:
                try:
                    os.unlink(tmp)
                except OSError:
                    pass
        return True

    def _invalidate_checkpoints(self):
        with self.write_lock:
            self.write_generation += 1
        self.checkpoints.clear()

    def _remove(self):
        # A submitted checkpoint can no longer publish after this point.
        self._invalidate_checkpoints()
        self.saved = None
        self.recovery_failed = False
        try:
            os.unlink(self.state_file)
            self._sync_state_directory()
        except FileNotFoundError:
            pass
        except OSError as e:
            logging.info("ad5x_resume: can't remove %s: %s",
                         self.state_file, e)
            return False
        return True

    # --- recording ----------------------------------------------------------
    def _ready(self):
        self.saved = self._load()
        if self.saved is not None:
            self.gcode.respond_info(
                "Interrupted print: %s at Z %.2f (%s). RESUME_INTERRUPTED "
                "CONFIRM=1 continues it, CLEAR_INTERRUPTED forgets it." % (
                    os.path.basename(self.saved['file']),
                    self.saved['gcode_position'][2],
                    time.strftime("%Y-%m-%d %H:%M",
                                  time.localtime(self.saved['time']))))
        self.timer = self.reactor.register_timer(self._tick,
                                                 self.reactor.NOW)

    def _disconnect(self):
        # Klipper calls this after the reactor stops. Drain the one write
        # before a new instance can open the same temporary file.
        self.writer.shutdown()

    def _tick(self, eventtime):
        try:
            self._check(eventtime)
        except Exception:
            logging.exception("ad5x_resume")
        return eventtime + (1. if self.last_state == "printing"
                            else self.interval)

    def _on_sd_line(self):
        # The recurring timer can wake only while a motion command is blocked
        # in the planner. The SD worker also offers a boundary between commands.
        now = self.reactor.monotonic()
        if self._checkpoint_due(now):
            self._tick(now)

    def _on_sd_reset(self):
        self._invalidate_checkpoints()
        if self.pending is None:
            self.recovery = None

    def _checkpoint_due(self, eventtime):
        if len(self.checkpoints) >= MAX_PENDING_CHECKPOINTS:
            return False
        captured_at = (self.checkpoints[-1].captured_at
                       if self.checkpoints else self.saved_at)
        return captured_at is None or eventtime - captured_at >= self.interval

    def _save_completed_checkpoint(self, toolhead, eventtime):
        if self.writing is not None:
            future, candidate, generation = self.writing
            if not future.done():
                return
            self.writing = None
            if future.result() and generation == self.write_generation:
                self.saved = None
                self.last_pos = candidate.state['position']
                self.saved_at = candidate.captured_at
                while (self.checkpoints
                       and self.checkpoints[0].captured_at <= self.saved_at):
                    del self.checkpoints[0]
        if not self.checkpoints:
            return
        reached = toolhead.check_busy(eventtime)[1]
        completed = 0
        for candidate in self.checkpoints:
            if candidate.move_end is None or candidate.move_end > reached:
                break
            completed += 1
        if not completed:
            return
        candidate = self.checkpoints[completed - 1]
        generation = self.write_generation
        # Send only the serialized snapshot; the worker never reads Klipper
        # objects. Keep one write in flight and retain candidates until it
        # completes, and choose the newest reached point when it frees up.
        future = self.writer.submit(self._write, json.dumps(candidate.state),
                                    generation)
        self.writing = future, candidate, generation

    def _check(self, eventtime):
        ps = self.printer.lookup_object('print_stats')
        state = ps.get_status(eventtime)['state']
        prev, self.last_state = self.last_state, state
        if state in ("complete", "cancelled") and prev != state:
            self._remove()
            self.print_file = None
            self.last_pos = self.saved_at = None
            return
        if state == "standby" and self.recovery and self.recovery['stage'] == 'printing':
            if self.pending is None and not self.printer.lookup_object('virtual_sdcard').is_active():
                self.recovery = None
        if state != "printing" or self.printer.is_shutdown():
            self.checkpoints.clear()
            return
        vsd = self.printer.lookup_object('virtual_sdcard')
        if not vsd.is_active() or vsd.current_file is None:
            self.checkpoints.clear()
            return
        if vsd.current_file is not self.print_file:
            self.print_file = vsd.current_file
            self._invalidate_checkpoints()
            self.last_pos = self.saved_at = None
        toolhead = self.printer.lookup_object('toolhead')
        self._save_completed_checkpoint(toolhead, eventtime)
        if vsd.is_cmd_from_sd() or not self._checkpoint_due(eventtime):
            return
        pos = vsd.get_status(eventtime)['file_position']
        last_candidate = (self.checkpoints[-1].state['position']
                          if self.checkpoints else self.last_pos)
        if not pos or pos == last_candidate:
            return
        st = self.snapshot(eventtime)
        if st is None:
            return
        candidate = SimpleNamespace(state=st, captured_at=eventtime, move_end=None)

        def note_move_end(print_time):
            candidate.move_end = print_time

        toolhead.register_lookahead_callback(note_move_end)
        self.checkpoints.append(candidate)

    def snapshot(self, eventtime):
        lookup = self.printer.lookup_object
        vsd = lookup('virtual_sdcard')
        path = vsd.file_path()
        if not path:
            return None
        try:
            file_stat = os.stat(path)
        except OSError:
            return None
        position = vsd.get_status(eventtime)['file_position']
        if not 0 < position < file_stat.st_size:
            return None
        gm = lookup('gcode_move').get_status(eventtime)
        toolhead = lookup('toolhead')
        th = toolhead.get_status(eventtime)
        if th.get('homed_axes') != 'xyz':
            return None
        heaters = {}
        for name in ('extruder', 'heater_bed'):
            obj = lookup(name, None)
            if obj is not None:
                heaters[name] = obj.get_status(eventtime)['target']
        if heaters.get('extruder', 0.) <= 0.:
            return None
        ext = lookup('extruder', None)
        pa = None
        if ext is not None:
            es = ext.get_status(eventtime)
            pa = [es.get('pressure_advance'), es.get('smooth_time')]
        fan = lookup('fan_generic fanM106', None) or lookup('fan', None)
        mesh = None
        bm = lookup('bed_mesh', None)
        if bm is not None and bm.get_mesh() is not None:
            zm = bm.get_mesh()
            mesh = {'name': bm.get_status(eventtime).get('profile_name') or
                    "resume", 'params': zm.get_mesh_params(),
                    'points': zm.get_probed_matrix()}
        ifs = lookup('ifs', None)
        ifs_st = None
        if ifs is not None:
            s = ifs.get_status(eventtime)
            ifs_st = {'channel': ifs.channel,
                      'tool_map': [s['tool_map'][str(t)] for t in range(4)]}
        job = lookup('print_stats').get_status(eventtime)
        counters = _print_stats(job)
        if self.recovery and self.recovery['filename'] == job.get('filename'):
            for key in COUNTERS:
                counters[key] += self.recovery['print_stats'][key]
        return {
            'format': FORMAT,
            'time': time.time(),
            'file': path,
            'file_size': file_stat.st_size,
            'file_mtime_ns': file_stat.st_mtime_ns,
            'position': position,
            'print_stats': counters,
            'gcode_position': list(gm['gcode_position']),
            'homing_origin': list(gm['homing_origin']),
            'absolute_coordinates': gm['absolute_coordinates'],
            'absolute_extrude': gm['absolute_extrude'],
            'speed_factor': gm['speed_factor'],
            'extrude_factor': gm['extrude_factor'],
            'speed': gm['speed'],
            'toolhead_position': list(toolhead.get_position()[:3]),
            'axis_maximum': list(th['axis_maximum'])[:3],
            'velocity': [th['max_velocity'], th['max_accel'],
                         th['square_corner_velocity'],
                         th.get('minimum_cruise_ratio')],
            'heaters': heaters,
            'pressure_advance': pa,
            'fan': fan.get_status(eventtime)['speed'] if fan else 0.,
            'mesh': mesh,
            'ifs': ifs_st,
        }

    def get_status(self, eventtime):
        s = self.saved
        checkpoint = _checkpoint_id(s) if s else None
        interrupted = None
        if checkpoint and self.pending is None and self.recovery is None:
            size = s.get('file_size')
            interrupted = {'checkpoint': checkpoint,
                           'filename': os.path.basename(s['file']),
                           'print_stats': _print_stats(s.get('print_stats'))}
            if type(size) is int and size > s['position']:
                interrupted['progress'] = s['position'] / size
        return {
            'available': s is not None,
            'file': os.path.basename(s['file']) if s else "",
            'z': s['gcode_position'][2] if s else 0.,
            'time': s['time'] if s else 0.,
            'interrupted': interrupted,
            'failed': self.recovery_failed,
            'preparing': self.pending is not None,
            'recovery': dict(self.recovery) if self.recovery else None,
        }

    # --- resuming -----------------------------------------------------------
    def _resume_file(self, st, sd_path):
        path = os.path.abspath(st['file'])
        directory = os.path.abspath(sd_path)
        position = st.get('position')
        if os.path.commonpath((path, directory)) != directory:
            raise self.printer.command_error(
                "RESUME_INTERRUPTED: the saved file is outside the G-code folder")
        try:
            if not os.path.isfile(path):
                raise OSError("Not a regular file")
            with open(path, 'rb') as source:
                info = os.fstat(source.fileno())
                if (not stat.S_ISREG(info.st_mode)
                        or st.get('file_size', info.st_size) != info.st_size
                        or st.get('file_mtime_ns', info.st_mtime_ns) != info.st_mtime_ns):
                    raise OSError("The file has changed")
                if type(position) is int and 0 < position < info.st_size:
                    source.seek(position - 1)
                    if source.read(1) == b'\n':
                        return os.path.relpath(path, directory)
        except (OSError, ValueError):
            raise self.printer.command_error(
                "RESUME_INTERRUPTED: the saved file is missing or changed")
        raise self.printer.command_error(
            "RESUME_INTERRUPTED: the saved byte position is invalid")

    def resume_script(self, st, sd_path):
        """The G-code that continues saved state st (a list of lines)."""
        self._resume_file(st, sd_path)
        for field, length in (('toolhead_position', 3), ('gcode_position', 4),
                              ('homing_origin', 4), ('axis_maximum', 3)):
            if not _finite_vector(st.get(field), length):
                raise self.printer.command_error("Saved %s is invalid" % (field,))
        f = lambda v: "%.4f" % (v,)
        tx, ty, tz = st['toolhead_position']
        gx, gy, gz, ge = st['gcode_position']
        ox, oy, oz = st['homing_origin'][:3]
        maxz = st['axis_maximum'][2]
        toolhead = self.printer.lookup_object('toolhead')
        travel = toolhead.get_status(self.reactor.monotonic())
        for i, (axis, position) in enumerate(zip('XYZ', (tx, ty, tz))):
            if not travel['axis_minimum'][i] <= position <= travel['axis_maximum'][i]:
                raise self.printer.command_error(
                    "Saved %s is outside the current travel limits" % (axis,))
        maxz = min(maxz, travel['axis_maximum'][2])
        homed_z = 'z' in travel.get('homed_axes', '')
        start_z = toolhead.get_position()[2] if homed_z else tz
        lift = max(0., min(tz + self.lift, maxz - 1.) - start_z)
        bed = st['heaters'].get('heater_bed', 0.)
        nozzle = st['heaters'].get('extruder', 0.)
        interruptible_heat = self.printer.lookup_object('ad5x_soak', None) is not None
        # Keep the nozzle off while heating the bed and referencing the axes.
        out = ["M104 S0"]
        if bed:
            out.append(STAGE_COMMAND + 'bed')
            if interruptible_heat:
                out += ["M140 S%s" % f(bed), "_PRINT_START_HEAT HEATER=heater_bed"]
            else:
                out.append("M190 S%s" % f(bed))
        # After power loss the saved position supplies the Z reference.
        # A retry can retain the position established by a prior attempt.
        out += [STAGE_COMMAND + 'home', "BED_MESH_CLEAR"]
        if not homed_z:
            out.append("SET_KINEMATIC_POSITION X=%s Y=%s Z=%s" % (
                f(tx), f(ty), f(tz)))
        if lift:
            out += ["G91", "G1 Z%s F600" % f(lift), "G90"]
        else:
            out.append("G90")
        # Back off a pressed Y endstop before homing the horizontal axes.
        out += ["QUERY_ENDSTOPS", "_BRASA_RESUME_Y_BACKOFF", "G28 X", "G28 Y"]
        v = st['velocity']
        lim = "SET_VELOCITY_LIMIT VELOCITY=%s ACCEL=%s " \
              "SQUARE_CORNER_VELOCITY=%s" % (f(v[0]), f(v[1]), f(v[2]))
        if v[3] is not None:
            lim += " MINIMUM_CRUISE_RATIO=%s" % (f(v[3]),)
        out.append(lim)
        pa = st.get('pressure_advance')
        if pa and pa[0] is not None:
            out.append("SET_PRESSURE_ADVANCE ADVANCE=%s SMOOTH_TIME=%s" % (
                f(pa[0]), f(pa[1])))
        ifs = st.get('ifs')
        # Saved with Kiln's IFS module, resumed with it off (a plugin that
        # drives the IFS was enabled since): no IFS_SET_CHANNEL to send
        if ifs and self.printer.lookup_object('ifs', None) is not None:
            out.append("IFS_SET_CHANNEL CHANNEL=%d" % (ifs['channel'],))
        retract = min(.6, self.prime) if nozzle else 0.
        if nozzle:
            # _PURGE_BOX waits for the move to finish before heating starts.
            out += [STAGE_COMMAND + 'park', "_PURGE_BOX",
                    STAGE_COMMAND + 'nozzle']
            if interruptible_heat:
                out += ["M104 S%s" % f(nozzle), "_PRINT_START_HEAT HEATER=extruder"]
            else:
                out.append("M109 S%s" % f(nozzle))
            if self.prime:
                out += [STAGE_COMMAND + 'purge', "M83", "M221 S100",
                        "G1 E%s F300" % f(self.prime), "_PURGE_WIPE",
                        "G1 E-%s F1200" % f(retract)]
        out.append(STAGE_COMMAND + 'return')
        if st.get('mesh'):
            out.append("_BRASA_RESUME_MESH")
        out.append("SET_GCODE_OFFSET X=%s Y=%s Z=%s" % (f(ox), f(oy), f(oz)))
        # Travel at the raised height, then lower onto the saved point.
        out += ["G90", "G1 X%s Y%s F6000" % (f(gx), f(gy))]
        if retract:
            # Relieve pressure for the travel and restore it above the print.
            out.append("G1 E%s F1200" % f(retract))
        out.append("G1 Z%s F600" % f(gz))
        if st['absolute_extrude']:
            out += ["M82", "G92 E%s" % f(ge)]
        else:
            out.append("M83")
        if not st['absolute_coordinates']:
            out.append("G91")
        out += ["M220 S%s" % f(st['speed_factor'] * 100.),
                "M221 S%s" % f(st['extrude_factor'] * 100.),
                "M106 S%d" % round(st['fan'] * 255.),
                "G1 F%s" % f(st['speed'])]
        # Select through the saved state so file names are never G-code arguments.
        out.append("_BRASA_RESUME_SELECT")
        info = _print_stats(st.get('print_stats'))['info']
        if 'total_layer' in info:
            out.append("SET_PRINT_STATS_INFO TOTAL_LAYER=%d CURRENT_LAYER=%d" %
                       (info['total_layer'], info.get('current_layer', 0)))
        out += ["M26 S%d" % (st['position'],), STAGE_COMMAND + 'printing', "M24"]
        return out

    def cmd_RESUME_INTERRUPTED(self, gcmd):
        st = self.saved or self._load()
        if st is None:
            raise gcmd.error("RESUME_INTERRUPTED: no interrupted print")
        expected = gcmd.get('CHECKPOINT', None)
        if expected is not None and expected != _checkpoint_id(st):
            raise gcmd.error("RESUME_INTERRUPTED: the saved checkpoint changed")
        now = self.reactor.monotonic()
        ps = self.printer.lookup_object('print_stats')
        vsd = self.printer.lookup_object('virtual_sdcard')
        if (self.pending is not None or vsd.is_active()
                or ps.get_status(now)['state'] in ("printing", "paused")):
            raise gcmd.error("RESUME_INTERRUPTED: a print or recovery is running")
        setup = self.printer.lookup_object('ad5x_setup', None)
        if setup is not None and setup.state in ("running", "waiting_user"):
            raise gcmd.error("RESUME_INTERRUPTED: calibration is running")
        ifs = self.printer.lookup_object('ifs', None)
        if ifs is not None and ifs.get_status(now).get('busy'):
            raise gcmd.error("RESUME_INTERRUPTED: the IFS is busy")
        if ifs is not None and getattr(ifs, 'tube_blocked', False):
            # A strand left in the tube by an unload or find that didn't
            # finish: the script's IFS_SET_CHANNEL would be refused, or
            # (CHANNEL=0) lift the block with the strand still there
            raise gcmd.error(
                "RESUME_INTERRUPTED: filament sits in the IFS tube above the "
                "toolhead sensor: IFS_FIND_HEAD_SLOT SLOT=n (the slot it is "
                "from) pulls it back, or IFS_SET_CHANNEL CHANNEL=0 once it "
                "is pulled out by hand; then resume")
        try:
            script = self.resume_script(st, vsd.sdcard_dirname)
            file_size = os.path.getsize(st['file'])
            if file_size <= st['position']:
                raise ValueError("Saved position is outside the current file")
        except (KeyError, TypeError, ValueError, OverflowError, OSError):
            raise gcmd.error("RESUME_INTERRUPTED: invalid saved print state")
        if not gcmd.get_int('CONFIRM', 0):
            gcmd.respond_info(
                "RESUME_INTERRUPTED: %s at Z %.2f, byte %d. The bed must not "
                "have moved and the nozzle must still be over the print. "
                "RESUME_INTERRUPTED CONFIRM=1 to continue." % (
                    os.path.basename(st['file']), st['gcode_position'][2],
                    st['position']))
            return
        self.recovery_failed = False
        if gcmd.get_int('BACKGROUND', 0):
            # A panel request must return before the heater waits complete.
            self.pending = st
            self.reactor.register_callback(
                lambda _: self._resume_in_background(_checkpoint_id(st)))
            return
        steps = [line[len(STAGE_COMMAND):] for line in script
                 if line.startswith(STAGE_COMMAND)]
        self.recovery = {
            'checkpoint': _checkpoint_id(st),
            'filename': os.path.relpath(st['file'], vsd.sdcard_dirname),
            'stage': steps[0],
            'steps': steps,
            'progress': st['position'] / file_size,
            'print_stats': _print_stats(st.get('print_stats')),
        }
        self.pending = st
        logging.info("ad5x_resume: %s", "\n".join(script))
        gcmd.respond_info("Resuming %s from Z %.2f" % (
            os.path.basename(st['file']), st['gcode_position'][2]))
        try:
            for line in script:
                if self.cancel_requested:
                    break
                self.gcode.run_script_from_command(line)
        except PrintCancelled:
            # The waiting CANCEL_PRINT owns heater shutdown and cleanup.
            self.cancel_requested = True
        except self.gcode.error:
            self.recovery = None
            self.gcode.run_script_from_command("TURN_OFF_HEATERS\nM106 S0")
            raise
        finally:
            if not self.cancel_requested:
                self.pending = None

    def _resume_in_background(self, checkpoint):
        with self.gcode.get_mutex():
            if (self.cancel_requested or self.pending is None
                    or _checkpoint_id(self.pending) != checkpoint):
                return
            self.pending = None
            command = self.gcode.create_gcode_command(
                'RESUME_INTERRUPTED', 'RESUME_INTERRUPTED',
                {'CONFIRM': '1', 'CHECKPOINT': checkpoint})
            try:
                self.cmd_RESUME_INTERRUPTED(command)
            except self.gcode.error as exc:
                self.recovery_failed = True
                self.gcode.respond_info(str(exc))

    def _request_cancel(self):
        if self.pending is not None:
            self.cancel_requested = True

    def cmd__BRASA_RESUME_CANCEL(self, gcmd):
        # Called by CANCEL_PRINT with the G-code lock, after the heaters
        # are off and the recovery script has stopped sending commands.
        if self.pending is None:
            return
        self.pending = self.recovery = None
        self.cancel_requested = False
        if not self._remove():
            raise gcmd.error("Unable to remove the saved recovery point")

    def restore_mesh(self):
        """_BRASA_RESUME_MESH: the bed mesh of the interrupted print (an
        adaptive mesh isn't a saved profile)."""
        st = self.pending
        mesh = st and st.get('mesh')
        if not mesh:
            return
        from . import bed_mesh
        zm = bed_mesh.ZMesh(mesh['params'], mesh['name'])
        zm.build_mesh(mesh['points'])
        self.printer.lookup_object('bed_mesh').set_mesh(zm)

    def cmd_CLEAR_INTERRUPTED(self, gcmd):
        if self.pending is not None:
            raise gcmd.error("CLEAR_INTERRUPTED: a recovery is running")
        self._remove()
        gcmd.respond_info("Interrupted print forgotten")


def load_config(config):
    obj = Ad5xResume(config)
    gcode = obj.gcode

    def mesh(gcmd):
        obj.restore_mesh()

    def backoff(gcmd):
        q = obj.printer.lookup_object('query_endstops', None)
        last = q.get_status(0.)['last_query'] if q else {}
        if last.get('y', last.get('stepper_y')):
            gcode.run_script_from_command("G91\nG1 Y-20 F600\nG90")
    def select(gcmd):
        if obj.pending is None:
            raise gcmd.error("No print recovery is in progress")
        toolhead = obj.printer.lookup_object('toolhead')
        current_z = toolhead.get_position()[2]
        if abs(current_z - obj.pending['toolhead_position'][2]) > .1:
            raise gcmd.error("Recovered Z does not match the saved print position")
        vsd = obj.printer.lookup_object('virtual_sdcard')
        filename = obj._resume_file(obj.pending, vsd.sdcard_dirname)
        vsd._reset_file()
        vsd._load_file(gcmd, filename, check_subdirs=True)
    def set_stage(gcmd):
        step = gcmd.get('STEP')
        if obj.pending is not None and step in obj.recovery['steps']:
            obj.recovery['stage'] = step
    gcode.register_command("_BRASA_RESUME_SELECT", select)
    gcode.register_command("_BRASA_RESUME_MESH", mesh)
    gcode.register_command("_BRASA_RESUME_Y_BACKOFF", backoff)
    gcode.register_command("_BRASA_RESUME_STAGE", set_stage)
    return obj
