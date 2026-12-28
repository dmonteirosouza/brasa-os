import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

BRASA = Path(__file__).resolve().parents[1]
REPO = BRASA.parents[1]
sys.path.insert(0, str(BRASA))
import seed

BASE = REPO / "buildroot/board/ad5x/rootfs-overlay/usr/share/ad5x/helixscreen-settings.json"


class ImageSeedTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        self.data = root / "data"
        self.settings = self.data / "helixscreen/config/settings.json"
        self.plugin = self.data / "printer_data/config/helixscreen/plugins/brasa"
        target = root / "root"
        subprocess.run(["sh", BRASA / "stage-image.sh", target], check=True)
        self.bundle = target / "usr/share/ad5x/brasa"
        patcher = patch.object(seed, "BUNDLE", self.bundle)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_fresh_image_populates_offline_cache_and_first_setup(self):
        self.assertTrue(seed.seed(self.data, BASE, None))
        config = json.loads(self.settings.read_text())
        self.assertEqual(config["display"]["theme"], "brasa")
        self.assertTrue(config["plugin_install_declined"])
        self.assertEqual(config["plugins"]["settings"]["brasa"]["setup_step"], "language")
        cache = self.data / "helixscreen/cache/plugins/default/brasa"
        self.assertEqual(seed.plugin_manifest(cache), seed.plugin_manifest(self.plugin))
        self.assertTrue((cache / "icons/flame.png").is_file())
        self.assertTrue((self.data / "plugins-root/init.d/S48brasa-ui").is_file())

    def test_existing_preferences_and_other_plugins_survive(self):
        config = json.loads(BASE.read_text())
        config["active_printer_id"] = "saved-printer"
        config["dark_mode"] = True
        config["plugins"] = {
            "settings": {"brasa": {
                "language": "en", "setup_step": "done", "printer_display_name": "Studio AD5X",
            }},
            "enabled": {"another": {"version": "1.0.0"}},
        }
        self.settings.parent.mkdir(parents=True)
        self.settings.write_text(json.dumps(config))
        extra = self.data / "plugins-root/brasa-ui/deps"
        extra.mkdir(parents=True)
        (extra / "kept").touch()
        self.assertTrue(seed.seed(self.data, BASE, None))
        updated = json.loads(self.settings.read_text())
        self.assertTrue(updated["dark_mode"])
        self.assertTrue(updated["plugin_install_declined"])
        self.assertEqual(updated["plugins"]["settings"], config["plugins"]["settings"])
        self.assertEqual(updated["plugins"]["enabled"]["another"], config["plugins"]["enabled"]["another"])
        self.assertTrue((extra / "kept").is_file())
        self.assertTrue((self.data / "helixscreen/cache/plugins/saved-printer/brasa").is_dir())
        boot_settings = self.settings.stat().st_mtime_ns
        self.assertTrue(seed.seed(self.data, BASE, None))
        self.assertEqual(self.settings.stat().st_mtime_ns, boot_settings)

    def test_newer_manual_install_is_left_in_place(self):
        self.plugin.mkdir(parents=True)
        (self.plugin / "manifest.json").write_text('{"version": "9.0.0"}')
        self.assertFalse(seed.seed(self.data, BASE, None))
        self.assertEqual(seed.plugin_manifest(self.plugin)["version"], "9.0.0")
        self.assertFalse(self.settings.exists())

    def test_firmware_updates_payload_with_unchanged_plugin_version(self):
        self.assertTrue(seed.seed(self.data, BASE, None))
        config = json.loads(self.settings.read_text())
        config["plugins"]["settings"]["brasa"]["language"] = "en"
        config["completion_alert"] = 0
        self.settings.write_text(json.dumps(config))
        manifest = seed.plugin_manifest(self.plugin)
        files = self.bundle / "helix-plugin/brasa/files.lua"
        reader = self.bundle / "bridge/file_tools.py"
        tag = self.bundle / "payload.sha256"
        previous = {path: path.read_bytes() for path in (files, reader, tag)}
        files.write_text("-- newer review\n")
        reader.write_text("# newer mapping reader\n")
        tag.write_text("f" * 64 + "\n")
        self.assertTrue(seed.seed(self.data, BASE, None))
        self.assertEqual(seed.plugin_manifest(self.plugin), manifest)
        self.assertEqual((self.plugin / "files.lua").read_text(), "-- newer review\n")
        bridge = self.data / "plugins-root/brasa-ui/file_tools.py"
        self.assertEqual(bridge.read_text(), "# newer mapping reader\n")
        saved = json.loads(self.settings.read_text())
        self.assertEqual(saved["plugins"]["settings"]["brasa"]["language"], "en")
        self.assertEqual(saved["completion_alert"], 0)

        for path, contents in previous.items():
            path.write_bytes(contents)
        self.assertTrue(seed.seed(self.data, BASE, None))
        self.assertEqual((self.plugin / "files.lua").read_bytes(), previous[files])
        self.assertEqual(bridge.read_bytes(), previous[reader])


if __name__ == "__main__":
    unittest.main()
