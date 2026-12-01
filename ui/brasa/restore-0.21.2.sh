#!/bin/sh
# Restore the Brasa 0.21.2 panel, settings and local companion.
set -eu
D=/data/ad5x
B=$D/backups/brasa-before-0.21.3/interface-0.21.2
test -s "$B.tar" || { echo 'Brasa 0.21.2 backup missing'; exit 1; }
sha256sum -c "$B.sha256"
test "${1:-}" = --already-stopped || /etc/init.d/S70helixscreen stop
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then
 sh "$D/plugins-root/init.d/S48brasa-ui" stop
fi
rm -rf "$D/printer_data/config/helixscreen/plugins/brasa" "$D/helixscreen/cache/plugins/default/brasa" "$D/plugins-root/brasa-ui"
tar -xf "$B.tar" -C "$D"
sh "$D/plugins-root/init.d/S48brasa-ui" start
/etc/init.d/S70helixscreen start
echo 'Previous Brasa 0.21.2 UI and settings restored.'
