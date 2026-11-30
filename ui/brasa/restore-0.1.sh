#!/bin/sh
# Restore the precise previous Brasa UI/settings snapshot; no Klipper restart.
set -eu
D=/data/ad5x
B=$D/backups/brasa-before-0.2-20261129/interface-0.1.tar
[ -s "$B" ] || { echo 'Brasa 0.1 backup missing'; exit 1; }
/etc/init.d/S70helixscreen stop
if [ -f "$D/plugins-root/init.d/S48brasa-ui" ]; then sh "$D/plugins-root/init.d/S48brasa-ui" stop; fi
rm -f "$D/plugins-root/init.d/S48brasa-ui"
rm -rf "$D/plugins-root/brasa-ui" "$D/printer_data/config/helixscreen/plugins/brasa" "$D/helixscreen/cache/plugins/default/brasa"
tar -xf "$B" -C "$D"
/etc/init.d/S70helixscreen start
echo 'Previous Brasa 0.1 UI and settings restored.'
