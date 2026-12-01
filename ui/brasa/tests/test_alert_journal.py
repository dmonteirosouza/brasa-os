import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'bridge'))
from alerts import MAX_EVENTS, normalize, read_journal


class AlertJournalTests(unittest.TestCase):
    def event(self, kind, **extra):
        return {'time': 1760000000, 'id': 1, 'kind': kind, **extra}

    def test_firmware_categories_and_incident_states(self):
        heater = normalize(self.event('klippy_shutdown', **{'class': 'heater'},
                                     text='Heater extruder not heating at expected rate'))
        self.assertEqual((heater['code'], heater['component']), ('heater', 'nozzle'))
        ifs = normalize(self.event('gcode_error', text='IFS: slot 3 stalled'))
        self.assertEqual((ifs['code'], ifs['slot']), ('ifs', 3))
        self.assertEqual(normalize(self.event('pause', detail='runout'))['code'], 'runout')
        self.assertEqual(normalize(self.event('pause'))['code'], 'pause')
        self.assertEqual(normalize(self.event('klippy_disconnect'))['code'], 'offline')
        self.assertEqual(normalize(self.event('klippy_ready'))['code'], 'reconnected')
        self.assertEqual(normalize(self.event('job_end', detail='cancelled'))['code'], 'cancelled')
        self.assertEqual(normalize(self.event('job_end', detail='error'))['code'], 'job_error')

    def test_backfilled_entry_is_not_a_resolved_fault_or_raw_log(self):
        record = normalize(self.event('gcode_error', text='example private console text',
                                      job='private filename.gcode', recovered=True))
        self.assertEqual(set(record), {'id', 'time', 'code'})
        self.assertEqual(record['code'], 'command')

    def test_distinguishes_ifs_sensor_and_link_failures(self):
        cases = (
            ('IFS: load channel 2: filament did not reach the toolhead', 'ifs_load', 2),
            ('IFS: load channel 2: no filament at the toolhead after 700 mm', 'ifs_load', 2),
            ('IFS: unload channel 4: filament still in the toolhead', 'ifs_retract', 4),
            ('IFS: IFS link lost', 'ifs_offline', None),
            ('IFS: slot 3: filament ran out', 'runout', 3),
            ('IFS: load channel 1 timed out (state 7, stall 0)', 'ifs', 1),
            ('IFS: load channel 1: no filament at the toolhead after 700 mm '
             '(length limit; no head_sensor to stop it)', 'ifs', 1),
            ('IFS: load channel 2: filament did not reach the toolhead '
             '(reset failed: IFS not connected)', 'ifs_load', 2),
            ('IFS: load channel 1 stopped by IFS_STOP', 'ifs', 1),
        )
        for message, code, slot in cases:
            with self.subTest(code=code, slot=slot, message=message):
                alert = normalize(self.event('gcode_error', text=message))
                self.assertEqual((alert['code'], alert.get('slot')), (code, slot))
                self.assertNotIn('text', alert)
                if code.startswith('ifs_'):
                    self.assertTrue(alert['id'].endswith(':ifs'))

    def test_missing_empty_invalid_and_bounded_journal(self):
        with TemporaryDirectory() as directory:
            journal = Path(directory) / 'event_journal.json'
            self.assertFalse(read_journal(journal)['available'])
            journal.write_text('{"entries":[]}')
            self.assertEqual(read_journal(journal), {'available': True, 'events': []})
            journal.write_text('{')
            self.assertFalse(read_journal(journal)['available'])
            entries = [dict(self.event('pause'), time=1760000000 + i, id=i)
                       for i in range(MAX_EVENTS + 4)]
            entries.extend([entries[-1], None, dict(self.event('pause'), time='bad')])
            journal.write_text(json.dumps({'entries': entries}))
            data = read_journal(journal)
            self.assertEqual(len(data['events']), MAX_EVENTS)
            self.assertEqual(data['events'][0]['time'], 1760000000 + MAX_EVENTS + 3)


if __name__ == '__main__':
    unittest.main()
