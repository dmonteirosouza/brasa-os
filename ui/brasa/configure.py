#!/usr/bin/env python3
"""Set up the Brasa theme, plugin and launcher before starting the panel."""
import json
from pathlib import Path
import shutil
import sys

from seed_settings import configure_settings, write_settings


def main():
    root = Path("/data/ad5x")
    settings = root / "helixscreen/config/settings.json"
    backup = root / "backups/brasa-before-20261129"
    backup.mkdir(parents=True, exist_ok=True)
    saved = backup / "settings-before-brasa.json"
    if not saved.exists():
        shutil.copy2(settings, saved)
        saved.chmod(0o600)
    manifest = Path(__file__).with_name("helix-plugin") / "brasa/manifest.json"
    config = json.loads(settings.read_text())
    configure_settings(config, json.loads(manifest.read_text()), "--first-run" in sys.argv[1:])
    write_settings(settings, config)
    print("Settings updated; original at", saved)


if __name__ == "__main__":
    main()
