"""Prepare a saved Brasa test profile before the printer services start."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import stat
import subprocess
import sys


TARGET_ROOTS = tuple(Path(path) for path in (
    "/usr/lib/helixscreen",
    "/usr/lib/klipper",
    "/usr/lib/moonraker",
    "/usr/share/ad5x/config",
))
SERVICE_PIDS = ("klipper.pid", "moonraker.pid", "helixscreen.pid")


def require_protected(path, kind):
    metadata = path.lstat()
    if stat.S_IFMT(metadata.st_mode) != kind or metadata.st_uid != 0 or metadata.st_mode & 0o022:
        raise ValueError(f"Arquivo do perfil sem proteção: {path}")


def verify_digest(path, expected):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(256 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != expected:
        raise ValueError(f"SHA-256 incorreto: {path}")


def profile_items(directory, mounted):
    require_protected(directory, stat.S_IFDIR)
    manifest = directory / "manifest.json"
    require_protected(manifest, stat.S_IFREG)
    entries = json.loads(manifest.read_text())
    if not isinstance(entries, list) or not entries:
        raise ValueError("O perfil não tem arquivos para montar.")
    items = []
    seen = set()
    for entry in entries:
        source = directory / entry["file"]
        target = Path(entry["target"])
        if source.parent != directory:
            raise ValueError(f"Arquivo fora do perfil: {source}")
        if (not any(target.is_relative_to(root) for root in TARGET_ROOTS)
                or target.resolve(strict=True) != target or not target.is_file()
                or target in mounted or target in seen):
            raise ValueError(f"Destino inválido ou já montado: {target}")
        require_protected(source, stat.S_IFREG)
        verify_digest(source, entry["candidate"])
        verify_digest(target, entry["original"])
        seen.add(target)
        items.append((source, target))
    return items


def prepare(data, run_dir=Path("/run"), process_dir=Path("/proc")):
    plugins = data / "plugins-root"
    runtime = plugins / "brasa-ui" / "runtime"
    enabled = runtime / "enabled"
    state = run_dir / "brasa-runtime.json"
    if (plugins / ".off").exists() or not enabled.exists() or state.exists():
        return None
    if any((run_dir / name).exists() for name in SERVICE_PIDS):
        raise RuntimeError("Os serviços da impressora já foram iniciados.")

    for directory in (data, plugins, runtime.parent, runtime):
        require_protected(directory, stat.S_IFDIR)
    require_protected(enabled, stat.S_IFREG)
    profile = enabled.read_text().strip()
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]*", profile):
        raise ValueError("Perfil automático inválido.")
    mounted = {Path(line.split()[4])
               for line in (process_dir / "self" / "mountinfo").read_text().splitlines()}
    items = profile_items(runtime / profile, mounted)

    applied = []
    pending = state.with_suffix(".tmp")
    try:
        for source, target in items:
            subprocess.run(["mount", "--bind", source, target], check=True)
            applied.append(target)
        pending.write_text(json.dumps({"profile": profile, "prepared_at": "boot"}) + "\n")
        pending.replace(state)
    except (OSError, subprocess.SubprocessError):
        try:
            for target in reversed(applied):
                subprocess.run(["umount", target], check=True)
        finally:
            pending.unlink(missing_ok=True)
        raise
    return profile


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("data", type=Path)
    args = parser.parse_args()
    try:
        profile = prepare(args.data)
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as error:
        print(f"Brasa: preparação do perfil falhou: {error}", file=sys.stderr)
        sys.exit(1)
    if profile:
        print(f"Brasa runtime preparado antes dos serviços: {profile}.")
