#!/bin/sh
# Brasa interface rollback only. Keeps the kernel, printer and thermal config.
set -eu
B=/data/ad5x/backups/brasa-before-20261129
[ -s "$B/settings-before-brasa.json" ] || { echo 'Original settings missing'; exit 1; }
/etc/init.d/S70helixscreen stop
if [ -f /data/ad5x/plugins-root/init.d/S48brasa-ui ]; then
 sh /data/ad5x/plugins-root/init.d/S48brasa-ui stop
fi
rm -f /data/ad5x/plugins-root/init.d/S48brasa-ui
rm -rf /data/ad5x/plugins-root/brasa-ui
cp "$B/settings-before-brasa.json" /data/ad5x/helixscreen/config/settings.json
rm -rf /data/ad5x/printer_data/config/helixscreen/plugins/brasa /data/ad5x/helixscreen/cache/plugins/default/brasa
rm -f /data/ad5x/helixscreen/config/themes/brasa.json
/etc/init.d/S70helixscreen start
echo 'Previous interface restored. No reboot required.'
