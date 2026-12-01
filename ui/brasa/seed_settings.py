"""Shared panel settings for the standalone installer and the firmware image."""
import json
import os
from pathlib import Path
from tempfile import NamedTemporaryFile


def configure_settings(config, manifest, first_run):
    config.setdefault("display", {})["theme"] = "brasa"
    config.setdefault("dark_mode", False)
    config["completion_alert"] = 1
    plugins = config.setdefault("plugins", {})
    plugins.setdefault("enabled", {})["brasa"] = {
        "version": manifest["version"], "permissions": manifest["permissions"],
    }
    printers = config["printers"]
    printer = printers["default"]
    printer.setdefault("printer_name", "AD5X")
    active_printer = printers.get(config.get("active_printer_id"), printer)
    # Brasa's IFS keeps showing the operation. Its Edit button opens the slot editor.
    active_printer.setdefault("filament", {})["auto_open_editor"] = False
    brasa = plugins.setdefault("settings", {}).setdefault("brasa", {})
    brasa.setdefault("printer_display_name", printer["printer_name"])
    if first_run:
        brasa.setdefault("setup_step", "language")
    for layout in printer.get("panel_widgets", {}).values():
        if not isinstance(layout, dict):
            continue
        for page in layout.get("pages", []):
            widgets = page.get("widgets", [])
            if any(widget.get("id") == "brasa__tile" for widget in widgets):
                continue
            # Unload is still available in the native Filament screen and Brasa IFS.
            for widget in widgets:
                if widget.get("id") == "favorite_macro" and widget.get("enabled"):
                    widget["id"] = "brasa__tile"
                    widget.pop("config", None)
                    break


def write_settings(path, config):
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(mode="w", dir=path.parent, encoding="utf-8", delete=False) as output:
        temporary = Path(output.name)
        try:
            json.dump(config, output, indent=2, ensure_ascii=False)
            output.write("\n")
            output.flush()
            os.fsync(output.fileno())
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)
