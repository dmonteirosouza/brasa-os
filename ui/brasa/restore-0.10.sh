#!/bin/sh
# Restore the 0.10 UI, settings and local companion.
set -eu
D=/data/ad5x
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
B=$D/backups/brasa-before-0.11/interface-0.10.tar
test -s "$B" || { echo 'Brasa 0.10 backup missing'; exit 1; }
test "${1:-}" = --already-stopped || /etc/init.d/S70helixscreen stop
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then
 sh "$D/plugins-root/init.d/S48brasa-ui" stop
fi
rm -rf "$D/printer_data/config/helixscreen/plugins/brasa" "$D/helixscreen/cache/plugins/default/brasa" "$D/plugins-root/brasa-ui"
tar -xf "$B" -C "$D"
sh "$HERE/wifi_component.sh" remove
sh "$D/plugins-root/init.d/S48brasa-ui" start
/etc/init.d/S70helixscreen start
echo 'Previous Brasa 0.10 UI and settings restored.'
