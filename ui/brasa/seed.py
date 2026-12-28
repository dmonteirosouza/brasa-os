#!/usr/bin/env python3
"""Install the bundled Brasa interface before Klipper, Moonraker and the panel start."""
import json
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory

from seed_settings import configure_settings, write_settings

BUNDLE = Path(__file__).resolve().parent


def plugin_manifest(directory):
    path = directory / "manifest.json"
    return json.loads(path.read_text()) if path.is_file() else None


def version(manifest):
    return tuple(map(int, manifest["version"].split(".")))


def replace_plugin(source, destination, owner=None):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=destination.parent, prefix=".brasa-") as directory:
        staging = Path(directory)
        payload = staging / "payload"
        previous = staging / "previous"
        shutil.copytree(source, payload)
        if owner:
            for path in (payload, *payload.rglob("*")):
                shutil.chown(path, *owner)

        had_previous = destination.exists() or destination.is_symlink()
        if had_previous:
            destination.replace(previous)
        try:
            payload.replace(destination)
        except OSError:
            if had_previous:
                previous.replace(destination)
            raise


def copy_files(source, destination):
    destination.mkdir(parents=True, exist_ok=True)
    if destination.is_symlink():
        raise ValueError(f"Unexpected symlink in Brasa destination: {destination}")
    with TemporaryDirectory(dir=destination, prefix=".brasa-") as directory:
        for file in source.iterdir():
            staged = Path(directory) / file.name
            shutil.copy2(file, staged)
            staged.replace(destination / file.name)


def seed(data, base_settings, owner):
    source = BUNDLE / "helix-plugin/brasa"
    bundled = plugin_manifest(source)
    plugin = data / "printer_data/config/helixscreen/plugins/brasa"
    installed = plugin_manifest(plugin)
    if installed is not None and version(installed) > version(bundled):
        return False

    settings = data / "helixscreen/config/settings.json"
    original = settings if settings.exists() else base_settings
    config = json.loads(original.read_text())
    active_id = config.get("active_printer_id", "default")
    if active_id in ("", ".", "..") or Path(active_id).name != active_id:
        raise ValueError("Invalid active panel profile")

    panel = data / "helixscreen"
    stamp = panel / "config/brasa-image-version"
    # Firmware builds can ship new panel or bridge files with the same plugin version.
    payload_id = (BUNDLE / "payload.sha256").read_text(encoding="ascii").strip()
    if (installed == bundled and settings.is_file() and stamp.is_file()
            and stamp.read_text().strip() == payload_id):
        return True

    replace_plugin(source, plugin, owner)
    for profile in {"default", active_id}:
        replace_plugin(source, panel / "cache/plugins" / profile / "brasa")
    copy_files(BUNDLE / "themes", panel / "config/themes")
    root_plugins = data / "plugins-root"
    copy_files(BUNDLE / "bridge", root_plugins / "brasa-ui")
    copy_files(BUNDLE / "init.d", root_plugins / "init.d")
    (root_plugins / "brasa-ui").chmod(0o700)

    configure_settings(config, bundled, installed is None)
    write_settings(settings, config)
    stamp.write_text(payload_id + "\n")
    return True


if __name__ == "__main__":
    if not seed(Path(sys.argv[1]), Path(sys.argv[2]), ("klipper", "klipper")):
        sys.exit(3)
