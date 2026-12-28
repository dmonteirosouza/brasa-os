#!/bin/sh
# Stage only the Brasa runtime files into an AD5X main filesystem tree.
set -eu
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
target=${1:?target filesystem directory required}
bundle=$target/usr/share/ad5x/brasa
install -d "$bundle/themes" "$bundle/helix-plugin" "$bundle/bridge" "$bundle/init.d" "$target/etc/init.d"
cp -R "$source_dir/helix-plugin/brasa" "$bundle/helix-plugin/"
cp -R "$source_dir/brasa-wifi" "$bundle/"
install -m 0644 "$source_dir/brasa.json" "$bundle/themes/brasa.json"
install -m 0644 "$source_dir/seed.py" "$source_dir/seed_settings.py" "$source_dir/runtime_boot.py" \
	"$source_dir/wifi_component.sh" "$bundle/"
install -m 0600 "$source_dir/bridge/"*.py "$bundle/bridge/"
install -m 0700 "$source_dir/bridge/S48brasa-ui" "$bundle/init.d/S48brasa-ui"
install -m 0755 "$source_dir/S59brasa-image" "$target/etc/init.d/S59brasa-image"
python3 - "$bundle" <<'PY'
import hashlib
from pathlib import Path
import sys

bundle = Path(sys.argv[1])
identity = bundle / "payload.sha256"
digest = hashlib.sha256()
for path in sorted(bundle.rglob("*")):
    if path == identity or not path.is_file():
        continue
    digest.update(path.relative_to(bundle).as_posix().encode("utf-8"))
    digest.update(b"\0")
    digest.update(hashlib.sha256(path.read_bytes()).digest())
identity.write_text(digest.hexdigest() + "\n", encoding="ascii")
PY
