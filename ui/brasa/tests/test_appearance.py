import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'bridge'))
import appearance


class AppearanceTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.settings = Path(work.name) / 'settings.json'
        self.config = {'display': {'theme': 'brasa', 'dim_sec': 25}, 'dark_mode': False,
                       'input': {'calibration': {'valid': True}},
                       'plugins': {'settings': {'brasa': {'language': 'pt', 'appearance_request': 'dark'}}}}
        self.settings.write_text(json.dumps(self.config))

    def test_defers_while_busy(self):
        with patch.object(appearance, 'idle', return_value=False), patch.object(appearance, 'stop_screen') as stop:
            self.assertEqual(appearance.apply_pending(self.settings), 'light')
        stop.assert_not_called()
        self.assertEqual(json.loads(self.settings.read_text()), self.config)

    def test_changes_theme_and_preserves_other_settings(self):
        with patch.object(appearance, 'idle', return_value=True), patch.object(appearance, 'stop_screen') as stop, \
             patch.object(appearance.subprocess, 'run') as start:
            self.assertEqual(appearance.apply_pending(self.settings), 'dark')
        stop.assert_called_once()
        start.assert_called_once_with([appearance.SERVICE, 'start'], check=True, timeout=8)
        self.config['dark_mode'] = True
        self.config['plugins']['settings']['brasa']['appearance_request'] = 'none'
        self.assertEqual(json.loads(self.settings.read_text()), self.config)


if __name__ == '__main__':
    unittest.main()
