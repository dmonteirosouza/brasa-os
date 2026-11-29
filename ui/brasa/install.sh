#!/bin/sh
# Run on the printer as root from the extracted ui/brasa directory.
set -eu
umask 022
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
D=/data/ad5x
B=$D/backups/brasa-before-20261129
python3 - <<'PY'
import json,urllib.request
s=json.load(urllib.request.urlopen('http://127.0.0.1:7125/printer/objects/query?print_stats&extruder&heater_bed&ifs'))['result']['status']
assert s['print_stats']['state'] not in ('printing','paused'), 'Printer is busy'
assert s['extruder']['target']==0 and s['heater_bed']['target']==0, 'Heaters active'
assert not s['ifs'].get('busy'), 'IFS is busy'
PY
mkdir -p "$B"
if [ ! -s "$B/interface.tar" ]; then
 tar -cf "$B/interface.tar" /usr/lib/helixscreen /data/ad5x/helixscreen/config /etc/init.d/S70helixscreen
 sha256sum "$B/interface.tar" > "$B/interface.sha256"
fi
/etc/init.d/S70helixscreen stop
# On an installation error, return to the saved settings and restart only UI.
failed() {
 if [ -s "$B/settings-before-brasa.json" ]; then
  cp "$B/settings-before-brasa.json" "$D/helixscreen/config/settings.json"
 fi
 /etc/init.d/S70helixscreen start
 echo 'Brasa installation failed; previous settings restored.' >&2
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
python3 "$HERE/configure.py"
/etc/init.d/S70helixscreen start
trap - EXIT
echo "Brasa installed. Rollback: sh $HERE/rollback.sh"
