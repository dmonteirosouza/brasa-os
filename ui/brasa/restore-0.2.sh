#!/bin/sh
# Restore the 0.2 interface, assets, settings and SSID reader.
set -eu
D=/data/ad5x
B=$D/backups/brasa-before-0.3/interface-0.2.tar
test -s "$B" || { echo 'Brasa 0.2 backup missing'; exit 1; }
test "${1:-}" = --already-stopped || /etc/init.d/S70helixscreen stop
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then
 sh "$D/plugins-root/init.d/S48brasa-ui" stop
fi
rm -rf "$D/printer_data/config/helixscreen/plugins/brasa" "$D/helixscreen/cache/plugins/default/brasa"
tar -xf "$B" -C "$D"
sh "$D/plugins-root/init.d/S48brasa-ui" start
/etc/init.d/S70helixscreen start
echo 'Previous Brasa 0.2 UI and settings restored.'
