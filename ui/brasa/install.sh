#!/bin/sh
# Run on the printer as root from the extracted ui/brasa directory.
set -eu
umask 022
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
D=/data/ad5x
B=$D/backups/brasa-before-20261129
python3 - <<'PY'
import json,urllib.request
s=json.load(urllib.request.urlopen('http://127.0.0.1:7125/printer/objects/query?print_stats&extruder&heater_bed&ifs&ad5x_setup'))['result']['status']
assert s['print_stats']['state'] not in ('printing','paused'), 'Printer is busy'
assert s['extruder']['target']==0 and s['heater_bed']['target']==0, 'Heaters active'
assert not s['ifs'].get('busy'), 'IFS is busy'
assert s.get('ad5x_setup', {}).get('state') not in ('running', 'waiting_user'), 'Calibration is active'
PY
mkdir -p "$B"
if [ ! -s "$B/interface.tar" ]; then
 tar -cf "$B/interface.tar" /usr/lib/helixscreen /data/ad5x/helixscreen/config /etc/init.d/S70helixscreen
 sha256sum "$B/interface.tar" > "$B/interface.sha256"
fi
# Preserve the currently installed Brasa version before this upgrade.
UPGRADE=$D/backups/brasa-before-0.2-20261129
mkdir -p "$UPGRADE"
if [ ! -s "$UPGRADE/interface-0.1.tar" ] && [ -d "$D/printer_data/config/helixscreen/plugins/brasa" ]; then
 tar -cf "$UPGRADE/interface-0.1.tar" -C /data/ad5x helixscreen/config printer_data/config/helixscreen/plugins/brasa helixscreen/cache/plugins/default/brasa
 sha256sum "$UPGRADE/interface-0.1.tar" > "$UPGRADE/interface-0.1.sha256"
fi
HISTORY=$D/backups/brasa-before-0.3
mkdir -p "$HISTORY"
chmod 700 "$HISTORY"
if [ ! -s "$HISTORY/interface-0.2.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.2.0")'     "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$HISTORY/interface-0.2.tar.new" -C "$D"    helixscreen/config printer_data/config/helixscreen/plugins/brasa    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$HISTORY/interface-0.2.tar.new" "$HISTORY/interface-0.2.tar"
 sha256sum "$HISTORY/interface-0.2.tar" > "$HISTORY/interface-0.2.sha256"
fi
PREVIOUS=$D/backups/brasa-before-0.4
mkdir -p "$PREVIOUS"
chmod 700 "$PREVIOUS"
if [ ! -s "$PREVIOUS/interface-0.3.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.3.0")'     "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$PREVIOUS/interface-0.3.tar.new" -C "$D"    helixscreen/config printer_data/config/helixscreen/plugins/brasa    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$PREVIOUS/interface-0.3.tar.new" "$PREVIOUS/interface-0.3.tar"
 sha256sum "$PREVIOUS/interface-0.3.tar" > "$PREVIOUS/interface-0.3.sha256"
fi
LAST=$D/backups/brasa-before-0.5
mkdir -p "$LAST"
chmod 700 "$LAST"
if [ ! -s "$LAST/interface-0.4.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.4.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$LAST/interface-0.4.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$LAST/interface-0.4.tar.new" "$LAST/interface-0.4.tar"
 sha256sum "$LAST/interface-0.4.tar" > "$LAST/interface-0.4.sha256"
fi
LATEST=$D/backups/brasa-before-0.6
mkdir -p "$LATEST"
chmod 700 "$LATEST"
if [ ! -s "$LATEST/interface-0.5.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.5.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$LATEST/interface-0.5.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$LATEST/interface-0.5.tar.new" "$LATEST/interface-0.5.tar"
 sha256sum "$LATEST/interface-0.5.tar" > "$LATEST/interface-0.5.sha256"
fi
CURRENT=$D/backups/brasa-before-0.7
mkdir -p "$CURRENT"
chmod 700 "$CURRENT"
if [ ! -s "$CURRENT/interface-0.6.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.6.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$CURRENT/interface-0.6.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$CURRENT/interface-0.6.tar.new" "$CURRENT/interface-0.6.tar"
 sha256sum "$CURRENT/interface-0.6.tar" > "$CURRENT/interface-0.6.sha256"
fi
PREVIOUS_UI=$D/backups/brasa-before-0.8
mkdir -p "$PREVIOUS_UI"
chmod 700 "$PREVIOUS_UI"
if [ ! -s "$PREVIOUS_UI/interface-0.7.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.7.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$PREVIOUS_UI/interface-0.7.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$PREVIOUS_UI/interface-0.7.tar.new" "$PREVIOUS_UI/interface-0.7.tar"
 sha256sum "$PREVIOUS_UI/interface-0.7.tar" > "$PREVIOUS_UI/interface-0.7.sha256"
fi
HISTORY_UI=$D/backups/brasa-before-0.9
mkdir -p "$HISTORY_UI"
chmod 700 "$HISTORY_UI"
if [ ! -s "$HISTORY_UI/interface-0.8.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.8.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$HISTORY_UI/interface-0.8.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$HISTORY_UI/interface-0.8.tar.new" "$HISTORY_UI/interface-0.8.tar"
 sha256sum "$HISTORY_UI/interface-0.8.tar" > "$HISTORY_UI/interface-0.8.sha256"
fi
MESH_UI=$D/backups/brasa-before-0.10
mkdir -p "$MESH_UI"
chmod 700 "$MESH_UI"
if [ ! -s "$MESH_UI/interface-0.9.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.9.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$MESH_UI/interface-0.9.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$MESH_UI/interface-0.9.tar.new" "$MESH_UI/interface-0.9.tar"
 sha256sum "$MESH_UI/interface-0.9.tar" > "$MESH_UI/interface-0.9.sha256"
fi
MAINTENANCE_UI=$D/backups/brasa-before-0.11
mkdir -p "$MAINTENANCE_UI"
chmod 700 "$MAINTENANCE_UI"
if [ ! -s "$MAINTENANCE_UI/interface-0.10.tar" ] &&
   [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.10.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 (umask 077; tar -cf "$MAINTENANCE_UI/interface-0.10.tar.new" -C "$D" \
    helixscreen/config printer_data/config/helixscreen/plugins/brasa \
    helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
 mv "$MAINTENANCE_UI/interface-0.10.tar.new" "$MAINTENANCE_UI/interface-0.10.tar"
 sha256sum "$MAINTENANCE_UI/interface-0.10.tar" > "$MAINTENANCE_UI/interface-0.10.sha256"
fi
DETAILS_UI=$D/backups/brasa-before-0.12
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.11.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$DETAILS_UI"
 chmod 700 "$DETAILS_UI"
 if [ ! -s "$DETAILS_UI/interface-0.11.tar" ]; then
  (umask 077; tar -cf "$DETAILS_UI/interface-0.11.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$DETAILS_UI/interface-0.11.tar.new" "$DETAILS_UI/interface-0.11.tar"
  sha256sum "$DETAILS_UI/interface-0.11.tar" > "$DETAILS_UI/interface-0.11.sha256"
 fi
 sha256sum -c "$DETAILS_UI/interface-0.11.sha256"
fi
WIFI_UI=$D/backups/brasa-before-0.13
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.12.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$WIFI_UI"
 chmod 700 "$WIFI_UI"
 if [ ! -s "$WIFI_UI/interface-0.12.tar" ]; then
  (umask 077; tar -cf "$WIFI_UI/interface-0.12.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui plugins/brasa-wifi)
  mv "$WIFI_UI/interface-0.12.tar.new" "$WIFI_UI/interface-0.12.tar"
  sha256sum "$WIFI_UI/interface-0.12.tar" > "$WIFI_UI/interface-0.12.sha256"
 fi
 sha256sum -c "$WIFI_UI/interface-0.12.sha256"
fi
CALIBRATION_UI=$D/backups/brasa-before-0.14
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.13.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$CALIBRATION_UI"
 chmod 700 "$CALIBRATION_UI"
 if [ ! -s "$CALIBRATION_UI/interface-0.13.tar" ]; then
  (umask 077; tar -cf "$CALIBRATION_UI/interface-0.13.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$CALIBRATION_UI/interface-0.13.tar.new" "$CALIBRATION_UI/interface-0.13.tar"
  sha256sum "$CALIBRATION_UI/interface-0.13.tar" > "$CALIBRATION_UI/interface-0.13.sha256"
 fi
 sha256sum -c "$CALIBRATION_UI/interface-0.13.sha256"
fi
ALIGNMENT_UI=$D/backups/brasa-before-0.14.1
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.14.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$ALIGNMENT_UI"
 chmod 700 "$ALIGNMENT_UI"
 if [ ! -s "$ALIGNMENT_UI/interface-0.14.tar" ]; then
  (umask 077; tar -cf "$ALIGNMENT_UI/interface-0.14.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$ALIGNMENT_UI/interface-0.14.tar.new" "$ALIGNMENT_UI/interface-0.14.tar"
  sha256sum "$ALIGNMENT_UI/interface-0.14.tar" > "$ALIGNMENT_UI/interface-0.14.sha256"
 fi
 sha256sum -c "$ALIGNMENT_UI/interface-0.14.sha256"
fi
THERMAL_UI=$D/backups/brasa-before-0.14.2
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.14.1")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$THERMAL_UI"
 chmod 700 "$THERMAL_UI"
 if [ ! -s "$THERMAL_UI/interface-0.14.1.tar" ]; then
  (umask 077; tar -cf "$THERMAL_UI/interface-0.14.1.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$THERMAL_UI/interface-0.14.1.tar.new" "$THERMAL_UI/interface-0.14.1.tar"
  sha256sum "$THERMAL_UI/interface-0.14.1.tar" > "$THERMAL_UI/interface-0.14.1.sha256"
 fi
 sha256sum -c "$THERMAL_UI/interface-0.14.1.sha256"
fi
SAMPLE_UI=$D/backups/brasa-before-0.15
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.14.2")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$SAMPLE_UI"
 chmod 700 "$SAMPLE_UI"
 if [ ! -s "$SAMPLE_UI/interface-0.14.2.tar" ]; then
  (umask 077; tar -cf "$SAMPLE_UI/interface-0.14.2.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$SAMPLE_UI/interface-0.14.2.tar.new" "$SAMPLE_UI/interface-0.14.2.tar"
  sha256sum "$SAMPLE_UI/interface-0.14.2.tar" > "$SAMPLE_UI/interface-0.14.2.sha256"
 fi
 sha256sum -c "$SAMPLE_UI/interface-0.14.2.sha256"
fi
DIALOG_UI=$D/backups/brasa-before-0.15.1
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ] &&
   python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["version"] != "0.15.0")' \
    "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json"; then
 mkdir -p "$DIALOG_UI"
 chmod 700 "$DIALOG_UI"
 if [ ! -s "$DIALOG_UI/interface-0.15.tar" ]; then
  (umask 077; tar -cf "$DIALOG_UI/interface-0.15.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$DIALOG_UI/interface-0.15.tar.new" "$DIALOG_UI/interface-0.15.tar"
  sha256sum "$DIALOG_UI/interface-0.15.tar" > "$DIALOG_UI/interface-0.15.sha256"
 fi
 sha256sum -c "$DIALOG_UI/interface-0.15.sha256"
fi
INSTALLED_VERSION=$(python3 - "$D/printer_data/config/helixscreen/plugins/brasa/manifest.json" <<'PY_VERSION'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
print(json.loads(path.read_text())["version"] if path.is_file() else "")
PY_VERSION
)
case "$INSTALLED_VERSION" in
 0.15.1) RECENT_VERSION=0.15.1; RECENT_UI=$D/backups/brasa-before-0.16 ;;
 0.16.0) RECENT_VERSION=0.16.0; RECENT_UI=$D/backups/brasa-before-0.16.1 ;;
 0.16.1) RECENT_VERSION=0.16.1; RECENT_UI=$D/backups/brasa-before-0.16.2 ;;
 0.16.2) RECENT_VERSION=0.16.2; RECENT_UI=$D/backups/brasa-before-0.17 ;;
 0.18.0) RECENT_VERSION=0.18.0; RECENT_UI=$D/backups/brasa-before-0.19 ;;
 0.19.0) RECENT_VERSION=0.19.0; RECENT_UI=$D/backups/brasa-before-0.19.1 ;;
 0.19.1) RECENT_VERSION=0.19.1; RECENT_UI=$D/backups/brasa-before-0.20 ;;
 0.20.0) RECENT_VERSION=0.20.0; RECENT_UI=$D/backups/brasa-before-0.20.1 ;;
 0.20.1) RECENT_VERSION=0.20.1; RECENT_UI=$D/backups/brasa-before-0.20.2 ;;
 0.20.2) RECENT_VERSION=0.20.2; RECENT_UI=$D/backups/brasa-before-0.20.3 ;;
 0.20.3) RECENT_VERSION=0.20.3; RECENT_UI=$D/backups/brasa-before-0.20.4 ;;
 0.20.4) RECENT_VERSION=0.20.4; RECENT_UI=$D/backups/brasa-before-0.20.5 ;;
 0.20.5) RECENT_VERSION=0.20.5; RECENT_UI=$D/backups/brasa-before-0.21.0 ;;
 0.21.0) RECENT_VERSION=0.21.0; RECENT_UI=$D/backups/brasa-before-0.21.1 ;;
 0.21.1) RECENT_VERSION=0.21.1; RECENT_UI=$D/backups/brasa-before-0.21.2 ;;
 0.21.2) RECENT_VERSION=0.21.2; RECENT_UI=$D/backups/brasa-before-0.21.3 ;;
 0.21.3|0.21.4) RECENT_VERSION=0.21.3; RECENT_UI=$D/backups/brasa-before-0.21.4 ;;
 *) RECENT_VERSION=0.17.0; RECENT_UI=$D/backups/brasa-before-0.18 ;;
esac
if [ "$INSTALLED_VERSION" = "$RECENT_VERSION" ] && [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then
 mkdir -p "$RECENT_UI"
 chmod 700 "$RECENT_UI"
 archive="$RECENT_UI/interface-$RECENT_VERSION"
 if [ ! -s "$archive.tar" ]; then
  (umask 077; tar -cf "$archive.tar.new" -C "$D" \
     helixscreen/config printer_data/config/helixscreen/plugins/brasa \
     helixscreen/cache/plugins/default/brasa plugins-root/brasa-ui plugins-root/init.d/S48brasa-ui)
  mv "$archive.tar.new" "$archive.tar"
  sha256sum "$archive.tar" > "$archive.sha256"
 fi
 sha256sum -c "$archive.sha256"
 cp "$HERE/restore-$RECENT_VERSION.sh" "$RECENT_UI/"
fi
/etc/init.d/S70helixscreen stop
# On an installation error, restore the previous interface and its companion.
failed() {
 if [ -s "$RECENT_UI/interface-$RECENT_VERSION.tar" ]; then
  sh "$HERE/restore-$RECENT_VERSION.sh" --already-stopped
  return
 fi
 if [ -s "$DIALOG_UI/interface-0.15.tar" ]; then
  sh "$HERE/restore-0.15.sh" --already-stopped
  return
 fi
 if [ -s "$SAMPLE_UI/interface-0.14.2.tar" ]; then
  sh "$HERE/restore-0.14.2.sh" --already-stopped
  return
 fi
 if [ -s "$THERMAL_UI/interface-0.14.1.tar" ]; then
  sh "$HERE/restore-0.14.1.sh" --already-stopped
  return
 fi
 if [ -s "$ALIGNMENT_UI/interface-0.14.tar" ]; then
  sh "$HERE/restore-0.14.sh" --already-stopped
  return
 fi
 if [ -s "$CALIBRATION_UI/interface-0.13.tar" ]; then
  sh "$HERE/restore-0.13.sh" --already-stopped
  return
 fi
 if [ -s "$WIFI_UI/interface-0.12.tar" ]; then
  sh "$HERE/restore-0.12.sh" --already-stopped
  return
 fi
 if [ -s "$DETAILS_UI/interface-0.11.tar" ]; then
  sh "$HERE/restore-0.11.sh" --already-stopped
  return
 fi
 if [ -s "$MAINTENANCE_UI/interface-0.10.tar" ]; then
  sh "$HERE/restore-0.10.sh" --already-stopped
  return
 fi
 if [ -s "$MESH_UI/interface-0.9.tar" ]; then
  sh "$HERE/restore-0.9.sh" --already-stopped
  return
 fi
 if [ -s "$HISTORY_UI/interface-0.8.tar" ]; then
  sh "$HERE/restore-0.8.sh" --already-stopped
  return
 fi
 if [ -s "$PREVIOUS_UI/interface-0.7.tar" ]; then
  sh "$HERE/restore-0.7.sh" --already-stopped
  return
 fi
 if [ -s "$CURRENT/interface-0.6.tar" ]; then
  sh "$HERE/restore-0.6.sh" --already-stopped
  return
 fi
 if [ -s "$LATEST/interface-0.5.tar" ]; then
  sh "$HERE/restore-0.5.sh" --already-stopped
  return
 fi
 if [ -s "$LAST/interface-0.4.tar" ]; then
  sh "$HERE/restore-0.4.sh" --already-stopped
  return
 fi
 if [ -s "$PREVIOUS/interface-0.3.tar" ]; then
  sh "$HERE/restore-0.3.sh" --already-stopped
  return
 fi
 if [ -s "$HISTORY/interface-0.2.tar" ]; then
  sh "$HERE/restore-0.2.sh" --already-stopped
  return
 fi
 if [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then
  sh "$D/plugins-root/init.d/S48brasa-ui" stop || true
 fi
 rm -f "$D/plugins-root/init.d/S48brasa-ui"
 rm -rf "$D/plugins-root/brasa-ui"
 if [ -s "$UPGRADE/interface-0.1.tar" ]; then
  rm -rf "$D/printer_data/config/helixscreen/plugins/brasa" "$D/helixscreen/cache/plugins/default/brasa"
  tar -xf "$UPGRADE/interface-0.1.tar" -C "$D"
 elif [ -s "$B/settings-before-brasa.json" ]; then
  cp "$B/settings-before-brasa.json" "$D/helixscreen/config/settings.json"
 fi
 /etc/init.d/S70helixscreen start
 echo 'Brasa installation failed; previous interface restored.' >&2
}
trap failed EXIT
mkdir -p "$D/printer_data/config/helixscreen/plugins" "$D/helixscreen/cache/plugins/default" "$D/helixscreen/config/themes"
cp -R "$HERE/helix-plugin/brasa" "$D/printer_data/config/helixscreen/plugins/"
cp -R "$HERE/helix-plugin/brasa" "$D/helixscreen/cache/plugins/default/"
# macOS packaging metadata is not a plugin component.
python3 - <<'PY'
from pathlib import Path
for root in [Path('/data/ad5x/printer_data/config/helixscreen/plugins/brasa'),Path('/data/ad5x/helixscreen/cache/plugins/default/brasa')]:
 for p in root.rglob('._*'):
  if p.is_file(): p.unlink()
PY
cp "$HERE/brasa.json" "$D/helixscreen/config/themes/brasa.json"
chown -R klipper:klipper "$D/printer_data/config/helixscreen/plugins/brasa"
mkdir -p "$D/plugins-root/brasa-ui" "$D/plugins-root/init.d"
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then
 sh "$D/plugins-root/init.d/S48brasa-ui" stop
fi
cp "$HERE/bridge/network_status.py" "$HERE/bridge/appearance.py" "$HERE/bridge/file_tools.py" "$HERE/bridge/wifi_control.py" "$HERE/bridge/alerts.py" "$HERE/bridge/discovery.py" "$D/plugins-root/brasa-ui/"
cp "$HERE/bridge/S48brasa-ui" "$D/plugins-root/init.d/S48brasa-ui"
chown -R root:root "$D/plugins-root/brasa-ui"
chown root:root "$D/plugins-root/init.d/S48brasa-ui"
chmod 700 "$D/plugins-root/brasa-ui" "$D/plugins-root/init.d/S48brasa-ui"
chmod 600 "$D/plugins-root/brasa-ui/"*.py
if [ -z "$INSTALLED_VERSION" ]; then
 python3 "$HERE/configure.py" --first-run
else
 python3 "$HERE/configure.py"
fi
sh "$HERE/wifi_component.sh" install
/etc/init.d/S70helixscreen start
sh "$D/plugins-root/init.d/S48brasa-ui" start
trap - EXIT
echo "Brasa installed. Interface rollback: sh $HERE/restore-$RECENT_VERSION.sh"
