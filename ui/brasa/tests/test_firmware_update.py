"""Exercise the panel updater with a local package and a simulated printer."""

import asyncio
import hashlib
import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "moonraker/components/kiln_os.py"
SYSTEM = ROOT / "buildroot/package/ad5x-system"
VERSION = "v1.0.2"
PACKAGE = f"brasa-os-{VERSION}-update.zip"

spec = importlib.util.spec_from_file_location("moonraker.components.kiln_os", SOURCE)
kiln = importlib.util.module_from_spec(spec)
with patch.dict(sys.modules, {
    "moonraker.common": SimpleNamespace(RequestType=object),
    "moonraker.utils.exceptions": SimpleNamespace(AgentError=Exception),
    "moonraker.components.update_manager.base_deploy": SimpleNamespace(BaseDeploy=object),
}):
    spec.loader.exec_module(kiln)


class PanelUpdateTest(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.work = Path(temporary.name)
        downloads = patch.object(kiln, "WORK_DIR", self.work / "downloads")
        kernel_status = patch.object(kiln, "safe_kernel_status", dict)
        for fixture in (downloads, kernel_status):
            fixture.start()
            self.addCleanup(fixture.stop)
        self.job = "standby"
        self.resume = {}
        self.ready = True
        self.target = 0
        self.validation = False
        self.sums_ready = asyncio.Event()
        self.send_sums = asyncio.Event()
        self.staging = asyncio.Event()
        self.finish_staging = asyncio.Event()
        self.handoffs = []
        self.notifications = []
        self.update_info = None
        self.components = {
            "klippy_connection": SimpleNamespace(is_ready=lambda: self.ready),
            "klippy_apis": SimpleNamespace(query_objects=self.query),
            "machine": SimpleNamespace(validation_enabled=lambda: self.validation),
            "http_client": SimpleNamespace(get=self.fetch_sums),
        }
        server = SimpleNamespace(lookup_component=self.components.get)
        source = kiln.Source(server, "https://github.com", kiln.BRASA_REPO, self.work / "token")
        source._download = self.download
        source.hand_over = self.hand_over
        self.panel = object.__new__(kiln.KilnOS)
        self.panel.server = server
        self.panel.um = SimpleNamespace(
            cmd_request_lock=asyncio.Lock(),
            cmd_helper=SimpleNamespace(set_update_info=self.set_update_info,
                                       clear_update_info=self.clear_update_info),
        )
        self.panel.panel_update_task = None
        self.deploy = object.__new__(kiln.KilnDeploy)
        self.panel.deploy = self.deploy
        self.deploy.__dict__.update(
            src=source, version="v1.0.1", remote_version=VERSION, channel="stable",
            zip_url="package", zip_name=PACKAGE, zip_size=-1, sums_url="sums",
            release_url=source.releases_url, notes="", warnings=[],
            panel_update={"state": "idle"}, notify=lambda *args, **kw: self.notifications.append(args),
        )
        self.payload = b"Brasa test fixture"
        self.checksum = hashlib.sha256(self.payload).hexdigest()

    async def query(self, objects, default):
        return {
            "print_stats": {"state": self.job}, "virtual_sdcard": {"is_active": False},
            "idle_timeout": {"state": "Ready"}, "ad5x_resume": self.resume,
            "extruder": {"target": self.target}, "heater_bed": {"target": 0},
        }

    def set_update_info(self, name, uid):
        self.update_info = (name, uid)

    def clear_update_info(self):
        self.update_info = None

    def download(self, url, destination, size, loop, notify):
        self.assertEqual(url, "package")
        destination.write_bytes(self.payload)

    async def fetch_sums(self, url, **kwargs):
        self.assertEqual(url, "sums")
        self.sums_ready.set()
        await self.send_sums.wait()
        return SimpleNamespace(text=f"{self.checksum}  {PACKAGE}\n",
                               raise_for_status=lambda: None)

    async def hand_over(self, name, checksum, done):
        self.handoffs.append((name, checksum, done))
        self.staging.set()
        await self.finish_staging.wait()
        return "rebooting"

    async def install(self, version=VERSION, channel="stable"):
        args = {"version": version, "channel": channel}
        return await self.panel._handle_install_update(
            SimpleNamespace(get_str=lambda name, default: args.get(name, default)))

    async def refused(self, reason, **params):
        with self.assertRaises(kiln.KilnError) as error:
            await self.install(**params)
        self.assertEqual(error.exception.reason, reason)

    def status(self):
        return self.deploy.get_update_status()["panel_update"]

    async def test_confirmed_package_and_shared_lock(self):
        self.assertEqual(await self.install(), {"state": "downloading", "version": VERSION})
        task = self.panel.panel_update_task
        self.assertEqual(self.update_info[0], kiln.BRASA_OS)
        await asyncio.wait_for(self.sums_ready.wait(), 3)
        await self.refused("update_busy")
        self.send_sums.set()
        await asyncio.wait_for(self.staging.wait(), 3)
        self.assertEqual(self.status()["state"], "staging")
        self.assertEqual(self.handoffs, [(PACKAGE, self.checksum, ("rebooting",))])
        self.finish_staging.set()
        await task
        self.assertEqual(self.status()["state"], "rebooting")
        self.assertFalse(self.panel.um.cmd_request_lock.locked())
        self.assertIsNone(self.update_info)
        await self.refused("update_busy")

    async def test_refuses_unsafe_or_stale_requests(self):
        for job in ("printing", "paused"):
            self.job = job
            await self.refused("printing")
        self.job = "standby"
        self.resume = {"interrupted": {"checkpoint": "1-3"}}
        await self.refused("resume_pending")
        self.resume = {"preparing": True}
        await self.refused("resume_pending")
        self.resume = {}
        self.ready = False
        await self.refused("print_state_unknown")
        self.ready = True
        self.target = 200
        await self.refused("printer_busy")
        self.target = 0
        self.validation = True
        await self.refused("starting_up")
        self.validation = False
        await self.refused("update_changed", version="v1.0.3")
        await self.refused("update_changed", channel="test")
        await self.refused("bad_parameter", version="package.zip")
        self.deploy.warnings = ["The last check failed"]
        await self.refused("update_changed")
        self.deploy.src.repo = "other/firmware"
        await self.refused("not_available")
        self.assertIsNone(self.panel.panel_update_task)
        self.assertFalse(self.sums_ready.is_set())
        self.assertFalse(self.panel.um.cmd_request_lock.locked())

    async def fail_after_download(self, reason, change):
        await self.install()
        task = self.panel.panel_update_task
        await asyncio.wait_for(self.sums_ready.wait(), 3)
        change()
        self.send_sums.set()
        with self.assertLogs(level="ERROR"):
            await task
        self.assertEqual(self.status(), {"state": "failed", "version": VERSION,
                                        "reason": reason})
        self.assertEqual(self.handoffs, [])
        self.assertFalse(self.panel.um.cmd_request_lock.locked())
        self.assertIsNone(self.update_info)

    async def test_print_starts_during_download(self):
        await self.fail_after_download("printing", lambda: setattr(self, "job", "printing"))

    async def test_channel_changes_during_download(self):
        await self.fail_after_download("update_changed",
                                       lambda: setattr(self.deploy, "channel", "test"))

    async def test_checksum_mismatch_never_reaches_agent(self):
        await self.fail_after_download("download_failed", lambda: setattr(self, "checksum", "0" * 64))
        self.assertFalse((kiln.WORK_DIR / PACKAGE).exists())


class RecoveryStagingTest(unittest.TestCase):
    def test_last_print_check_precedes_boot_flag(self):
        with tempfile.TemporaryDirectory() as temporary:
            area = Path(temporary)
            script = area / "ad5x-update"
            script.write_text((SYSTEM / "bin/ad5x-update").read_text()
                              .replace("/run/ad5x-target", str(area / "target"))
                              .replace("/run/ad5x-recovery-write.pid", str(area / "lock"))
                              .replace("/data/ad5x/update", str(area / "stage")))
            (area / "slot.sh").write_text("""
SLOT=B
read_flag() { echo B; }
start_done() { return 0; }
rootfs_of() { echo dummy; }
kernel_of() { echo dummy; }
uimage_data_ok() { return 0; }
set_flag() { printf '%s' "$1" > "$FIXTURE_FLAG"; }
mount() { mkdir -p "$6/etc"; touch "$6/etc/ad5x-recovery"; }
umount() { return 0; }
sync() { return 0; }
sha256sum() {
    "$FIXTURE_PYTHON" -c 'import hashlib, sys; print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())'
}
wget() {
    [ -f "$FIXTURE_PACKAGE" ] && [ -n "$FIXTURE_JOB" ] || return 1
    printf '{"result":{"status":{"print_stats":{"state":"%s"}}}}\n' "$FIXTURE_JOB"
}
""")
            (area / "uboot.sh").touch()
            (area / "klipper-status.sh").write_bytes((SYSTEM / "lib/klipper-status.sh").read_bytes())
            with ZipFile(area / PACKAGE, "w") as archive:
                archive.writestr("fixture", "No firmware")
            checksum = hashlib.sha256((area / PACKAGE).read_bytes()).hexdigest()
            flag = area / "flag"
            for state in ("printing", "paused", "", "standby"):
                with self.subTest(state=state):
                    fixture_env = dict(os.environ, AD5X_LIB=str(area), FIXTURE_PYTHON=sys.executable,
                                       FIXTURE_FLAG=str(flag), FIXTURE_JOB=state,
                                       FIXTURE_PACKAGE=str(area / "stage" / PACKAGE))
                    proc = subprocess.run(["sh", str(script), "--no-wait", "--require-idle",
                                           str(area / PACKAGE), checksum],
                                          env=fixture_env, capture_output=True, text=True)
                    self.assertEqual(proc.returncode, 0 if state == "standby" else 5,
                                     proc.stderr)
                    self.assertEqual(flag.exists(), state == "standby")
                    self.assertEqual((area / "stage" / PACKAGE).exists(), state == "standby")


if __name__ == "__main__":
    unittest.main()
