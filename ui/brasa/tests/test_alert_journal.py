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
        load = normalize(self.event('gcode_error',
                                  text='IFS: load channel 3: filament did not reach the toolhead'))
        self.assertEqual((load['code'], load['slot']), ('ifs_load', 3))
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

    def test_ifs_faults_and_operator_stop_have_distinct_history(self):
        with TemporaryDirectory() as directory:
            journal = Path(directory) / 'event_journal.json'
            inputs = [
                self.event('gcode_error', text='IFS: load channel 4 faulted (stall 1)'),
                self.event('gcode_error', text='IFS: unload channel 1 timed out'),
                self.event('pause', detail='runout'),
                self.event('job_end', detail='cancelled'),
            ]
            journal.write_text(json.dumps({'entries': [
                dict(entry, time=1760000000 + i, id=i) for i, entry in enumerate(inputs)
            ]}))
            events = read_journal(journal)['events']
            self.assertEqual([(e['code'], e.get('slot')) for e in events],
                             [('cancelled', None), ('runout', None), ('ifs', 1), ('ifs', 4)])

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

    def test_repeated_load_fault_is_one_entry_without_hiding_other_slots(self):
        with TemporaryDirectory() as directory:
            journal = Path(directory) / 'event_journal.json'
            entries = [
                dict(self.event('gcode_error'), time=1760000000 + delta, id=index,
                     text=f'IFS: load channel {slot}: filament did not reach the toolhead')
                for index, (delta, slot) in enumerate([(0, 3), (.09, 3), (.11, 3), (.2, 4), (2, 3)])
            ]
            journal.write_text(json.dumps({'entries': entries}))
            self.assertEqual([item['slot'] for item in read_journal(journal)['events']], [3, 4, 3])


if __name__ == '__main__':
    unittest.main()
