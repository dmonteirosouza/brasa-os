"""Park over the AD5X purge box for a Moonraker layer photo."""

import logging
from pathlib import Path


PARK_RETRACT = 3.0
RETRACT_AFTER_SLICER = 2.0
RETURN_RETRACT = 0.8


class BrasaTimelapse:
    def __init__(self, config):
        self.printer = config.get_printer()
        self.reactor = self.printer.get_reactor()
        self.gcode = self.printer.lookup_object('gcode')
        self.frame_dir = Path(config.get(
            'frame_path', '/home/klipper/printer_data/timelapse_frames'))
        self.job = None
        self.layer = self.frames = self.missed = 0
        self.return_retract_layer = None
        self.phase = 'idle'
        self.frame_number = 0
        self.gcode.register_command('BRASA_TIMELAPSE_FRAME', self.capture,
                                    desc='Clean, park and capture a layer photo')

    def get_status(self, eventtime):
        return {'phase': self.phase, 'layer': self.layer,
                'frames': self.frames, 'missed': self.missed}

    def _last_frame(self):
        frames = self.frame_dir.glob('frame[0-9][0-9][0-9][0-9][0-9][0-9].jpg')
        return max((int(path.stem[5:]) for path in frames
                    if self._complete_jpeg(path)), default=0)

    @staticmethod
    def _complete_jpeg(path):
        try:
            with path.open('rb') as frame:
                if frame.read(2) != b'\xff\xd8':
                    return False
                frame.seek(-2, 2)
                return frame.tell() > 2 and frame.read(2) == b'\xff\xd9'
        except OSError:
            return False

    def _wait_for_photo(self, path):
        # Moonraker's capture is asynchronous and its native release timer
        # can fire before the JPEG has been written. Wait for the actual file
        # without blocking Klipper's reactor or waiting on another G-code.
        now = self.reactor.monotonic()
        deadline = now + 3.
        while not self.printer.is_shutdown():
            if self._complete_jpeg(path):
                return True
            if now >= deadline:
                break
            now = self.reactor.pause(min(deadline, now + .05))
        return False

    def capture(self, gcmd):
        lookup = self.printer.lookup_object
        macro = lookup('gcode_macro TIMELAPSE_TAKE_FRAME', None)
        sd = lookup('virtual_sdcard', None)
        now = self.reactor.monotonic()
        if sd is None or not sd.is_cmd_from_sd():
            return
        if self.job is not sd.current_file:
            self.job = sd.current_file
            self.layer = self.frames = self.missed = 0
            self.return_retract_layer = None
            self.frame_number = self._last_frame()
        layer = gcmd.get_int('LAYER', self.layer + 1, minval=1)
        if gcmd.get_int('RECOVER', 0, minval=0, maxval=1):
            if layer == self.return_retract_layer and not self.printer.is_shutdown():
                self.gcode.run_script_from_command(
                    'SAVE_GCODE_STATE NAME=BRASA_TIMELAPSE_RECOVER\nM83\nM220 S100\nM221 S100\n'
                    f'G1 E{RETURN_RETRACT:g} F600\nRESTORE_GCODE_STATE NAME=BRASA_TIMELAPSE_RECOVER MOVE=0')
                self.return_retract_layer = None
            return
        if macro is None or not macro.get_status(now).get('enable'):
            return
        if layer <= self.layer:
            return
        if self.return_retract_layer is not None:
            self.missed += 1
            logging.warning('Brasa timelapse: skipped layer %d with a pending return retract', layer)
            return
        self.layer = layer
        slicer_retracted = gcmd.get_int('RETRACTED', 0, minval=0, maxval=1)
        travel_retract = slicer_retracted and gcmd.get_int('TRAVEL_RETRACT', 0, minval=0, maxval=1)
        retract = RETRACT_AFTER_SLICER if slicer_retracted else PARK_RETRACT

        head = lookup('toolhead')
        th = head.get_status(now)
        box = lookup('gcode_macro _PURGE_BOX_POS').get_status(now)
        ifs = lookup('ifs', None)
        z_limit = min(th['axis_maximum'].z, lookup('configfile').get_status(now)
                      ['settings']['stepper_z']['position_endstop'])
        lift = min(5., z_limit - th['position'].z - .25)
        entry_y = 220. + box['dy']
        brush_min_x, brush_max_x = 65. + box['dx'], 78. + box['dx']
        if (macro.get_status(now)['park']['enable']
                or lookup('gcode_macro HYPERLAPSE').get_status(now)['run']
                or lookup('print_stats').get_status(now)['state'] != 'printing'
                or th['homed_axes'] != 'xyz' or not head.get_extruder().get_heater().can_extrude
                or (ifs is not None and ifs.get_status(now)['busy'])
                or lift < 2.
                or not th['axis_minimum'].x <= box['x'] <= brush_min_x <= brush_max_x <= th['axis_maximum'].x
                or not th['axis_minimum'].y <= entry_y <= box['y'] <= th['axis_maximum'].y):
            self.missed += 1
            logging.warning('Brasa timelapse: unsafe or unavailable park on layer %d', layer)
            return

        move = lookup('gcode_move').get_status(now)
        x, y = move['position'][:2]
        z = move['gcode_position'].z
        run = self.gcode.run_script_from_command
        self.phase = 'parking'
        try:
            # Normalize XY to machine coordinates for the purge box macros.
            # The origin, feed rate and logical E are restored on return.
            # Keep the filament retracted for the photo. For older G-code
            # without a slicer retract, restore pressure at the print point.
            run('SAVE_GCODE_STATE NAME=BRASA_TIMELAPSE\nG90\nM83\n'
                f'G92 X{x:.6f} Y{y:.6f}\nM220 S100\nM221 S100\n'
                f'G1 E-{retract:g} F1800\nG1 Z{z + lift:.6f} F600\n_PURGE_BOX\n'
                '_PURGE_WIPE\n_NOZZLE_BRUSH\n_PURGE_BOX')
            self.phase = 'capturing'
            frame = self.frame_dir / f'frame{self.frame_number + 1:06d}.jpg'
            run('TIMELAPSE_TAKE_FRAME')
            if self._wait_for_photo(frame):
                self.frame_number += 1
                self.frames += 1
                logging.info('Brasa timelapse: layer %d captured at X%.2f Y%.2f',
                             layer, box['x'], box['y'])
            else:
                self.missed += 1
                logging.warning('Brasa timelapse: camera timeout on layer %d', layer)

            if not self.printer.is_shutdown():
                self.phase = 'returning'
                # Keep extra clearance in the nozzle through the final brush
                # and the IFS-style Y, X, then Z return. Repay it only at the
                # slicer's next explicit unretract.
                box_amount = retract - RETURN_RETRACT if travel_retract else retract
                box_recover = f'G1 E{box_amount:g} F300\n' if slicer_retracted else ''
                legacy_recover = '' if slicer_retracted else f'G1 E{retract:g} F1800\n'
                run(f'{box_recover}_PURGE_WIPE\n_NOZZLE_BRUSH\nG1 Y{y:.6f} F12000\n'
                    f'G1 X{x:.6f} F12000\nG1 Z{z:.6f} F600\n{legacy_recover}'
                    'RESTORE_GCODE_STATE NAME=BRASA_TIMELAPSE MOVE=0\nM400')
                if travel_retract and not self.printer.is_shutdown():
                    self.return_retract_layer = layer
        finally:
            self.phase = 'idle'


def load_config(config):
    return BrasaTimelapse(config)
