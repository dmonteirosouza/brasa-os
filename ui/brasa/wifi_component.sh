#!/bin/sh
# Register the companion as a supported Kiln Moonraker plugin.
set -eu
D=/data/ad5x
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PLUGIN=$D/plugins/brasa-wifi
CONFIG=$D/printer_data/config/plugins.cfg
changed=0
case "${1:-}" in
 install)
  for file in plugin.cfg plugin.json moonraker.conf moonraker/components/brasa_wifi.py; do
   if ! cmp -s "$HERE/brasa-wifi/$file" "$PLUGIN/$file"; then changed=1; fi
  done
  if [ "$changed" = 1 ]; then
   mkdir -p "$PLUGIN"
   cp -R "$HERE/brasa-wifi/." "$PLUGIN/"
   chown -R root:root "$PLUGIN"
   find "$PLUGIN" -type d -exec chmod 755 {} +
   find "$PLUGIN" -type f -exec chmod 644 {} +
  fi
  ;;
 remove) ;;
 *) exit 2 ;;
esac
if python3 - "$CONFIG" "$1" "$PLUGIN" <<'PY'
import os, sys, tempfile
from pathlib import Path

config = Path(sys.argv[1])
enable = sys.argv[2] == 'install'
plugin = sys.argv[3]
needle = f'[include {plugin}/plugi[n].cfg]'
before = config.read_text()
lines = before.splitlines(keepends=True)
if enable:
    if any(line.strip() == needle for line in lines):
        sys.exit(3)
    updated = before.rstrip('\n') + '\n' + needle + '\n'
else:
    updated = ''.join(line for line in lines if line.strip() != needle)
    if updated == before:
        sys.exit(3)
owner = config.stat()
with tempfile.NamedTemporaryFile(mode='w', dir=config.parent, delete=False) as handle:
    temporary = handle.name
    handle.write(updated)
os.chmod(temporary, owner.st_mode & 0o777)
os.chown(temporary, owner.st_uid, owner.st_gid)
os.replace(temporary, config)
PY
then
 [ "${2:-}" = --at-boot ] || /etc/init.d/S62moonraker restart
else
 case "$?" in
  3) [ "$changed" = 0 ] || [ "${2:-}" = --at-boot ] || /etc/init.d/S62moonraker restart ;;
  *) exit 1 ;;
 esac
fi
