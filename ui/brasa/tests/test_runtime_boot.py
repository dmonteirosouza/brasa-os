from contextlib import ExitStack
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import call, patch


sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import runtime_boot


class RuntimeBootTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name).resolve()
        self.data = root / "data"
        self.plugins = self.data / "plugins-root"
        self.runtime = self.plugins / "brasa-ui" / "runtime"
        self.profile = self.runtime / "test-profile"
        self.profile.mkdir(parents=True)
        self.enabled = self.runtime / "enabled"
        self.enabled.write_text("test-profile\n")
        self.run = root / "run"
        self.run.mkdir()
        self.proc = root / "proc"
        (self.proc / "self").mkdir(parents=True)
        (self.proc / "self/mountinfo").write_text("")
        self.targets = root / "system"
        self.targets.mkdir()
        self.state = self.run / "brasa-runtime.json"
        entries = []
        for name in ("panel", "klipper"):
            installed = self.targets / name
            installed.write_bytes(b"base")
            candidate = self.profile / name
            candidate.write_bytes(b"profile")
            entries.append({
                "file": name,
                "target": str(installed),
                "original": hashlib.sha256(installed.read_bytes()).hexdigest(),
                "candidate": hashlib.sha256(candidate.read_bytes()).hexdigest(),
            })
        (self.profile / "manifest.json").write_text(json.dumps(entries))
        mocks = ExitStack()
        self.addCleanup(mocks.close)
        self.mount = mocks.enter_context(patch.object(runtime_boot.subprocess, "run"))
        mocks.enter_context(patch.object(runtime_boot, "TARGET_ROOTS", (self.targets,)))
        mocks.enter_context(patch.object(runtime_boot, "require_protected"))

    def prepare(self):
        return runtime_boot.prepare(self.data, self.run, self.proc)

    def test_mounts_once_and_records_the_profile_for_the_late_hook(self):
        self.assertEqual(self.prepare(), "test-profile")
        self.assertEqual(json.loads(self.state.read_text()),
                         {"profile": "test-profile", "prepared_at": "boot"})
        self.assertEqual(self.mount.call_args_list, [
            call(["mount", "--bind", self.profile / "panel", self.targets / "panel"], check=True),
            call(["mount", "--bind", self.profile / "klipper", self.targets / "klipper"], check=True),
        ])
        self.assertIsNone(self.prepare())
        self.assertEqual(self.mount.call_count, 2)

    def test_checks_the_whole_profile_before_mounting(self):
        (self.profile / "klipper").write_bytes(b"wrong")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            self.prepare()
        self.mount.assert_not_called()
        self.assertFalse(self.state.exists())

    def test_unmounts_partial_profile_after_a_failed_mount(self):
        self.mount.side_effect = [None, subprocess.CalledProcessError(1, "mount"), None]
        with self.assertRaises(subprocess.CalledProcessError):
            self.prepare()
        self.assertEqual(self.mount.call_args_list[-1],
                         call(["umount", self.targets / "panel"], check=True))
        self.assertFalse(self.state.exists())

    def test_refuses_to_mount_after_a_service_has_started(self):
        (self.run / "klipper.pid").touch()
        with self.assertRaisesRegex(RuntimeError, "já foram iniciados"):
            self.prepare()
        self.mount.assert_not_called()

    def test_respects_recovery_disable_marker(self):
        (self.plugins / ".off").touch()
        self.assertIsNone(self.prepare())
        self.mount.assert_not_called()


if __name__ == "__main__":
    unittest.main()
