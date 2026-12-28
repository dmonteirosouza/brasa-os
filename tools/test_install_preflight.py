#!/usr/bin/env python3
"""Run the read-only installer check against regular files in a Linux fixture."""

import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile


PARTITIONS = {
    "kernel": (2048, 16384),
    "rootfs": (18432, 204800),
    "kernel2": (223232, 16384),
    "rootfs2": (239616, 204800),
    "ota": (444416, 2048),
    "usershare": (446464, 2097152),
    "userdata": (2543616, 12238848),
}


def checksum(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("stock", type=Path, help="The stock backup with rootfs.squashfs and kernel.img")
    parser.add_argument("--installer", type=Path,
                        default=Path(__file__).resolve().with_name("install") / "ad5x-install.sh")
    args = parser.parse_args()
    bundle = args.bundle.resolve()
    zip_path, = bundle.glob("ad5x-main-*.zip")
    recovery = bundle / "recovery.squashfs"

    with tempfile.TemporaryDirectory(prefix="ad5x-install-check-") as temp:
        root = Path(temp)
        dev = root / "dev"
        dt = root / "device-tree"
        stock_root = root / "stock-system"
        for directory in (dev, dt, stock_root / "etc/ota_bin", root / "userdata"):
            directory.mkdir(parents=True)
        (dt / "compatible").write_bytes(b"ingenic,x2600\0")
        (stock_root / "etc/ota_bin/ota_local_method.sh").touch()
        (root / "app_startup.sh").write_text("MACHINE=AD5X\n")
        (root / "mounts").touch()
        (root / "meminfo").write_text("MemTotal: 240000 kB\n")
        for name, (start, size) in PARTITIONS.items():
            block = root / "sys/class/block" / name
            block.mkdir(parents=True)
            (block / "uevent").write_text(f"PARTNAME={name}\nDEVNAME={name}\n")
            (block / "start").write_text(str(start))
            (block / "size").write_text(str(size))
            (dev / name).touch()
        for name in ("rootfs", "rootfs2"):
            shutil.copyfile(args.stock / "rootfs.squashfs", dev / name)
        for name in ("kernel", "kernel2"):
            shutil.copyfile(args.stock / "kernel.img", dev / name)

        env = dict(os.environ, AD5X_SYS=str(root / "sys"), AD5X_DEV=str(dev),
                   AD5X_CMDLINE=str(root / "cmdline"), AD5X_MOUNTS=str(root / "mounts"),
                   AD5X_DT=str(dt), AD5X_USERDATA=str(root / "userdata"),
                   AD5X_ROOT=str(stock_root), AD5X_APP_STARTUP=str(root / "app_startup.sh"),
                   AD5X_MEMINFO=str(root / "meminfo"), AD5X_TMP=str(root / "log"))
        env.pop("MACHINE_ARG", None)

        def verify(label, expected, message, *options):
            before = {entry: checksum(entry) for entry in dev.iterdir()}
            result = subprocess.run(
                ["sh", str(args.installer.resolve()), "--check", "--dir", str(bundle), *options],
                env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False)
            assert result.returncode == expected and message in result.stdout, result.stdout
            assert before == {entry: checksum(entry) for entry in dev.iterdir()}, result.stdout
            assert not any((root / "userdata").iterdir()), result.stdout
            print(f"PASS {label}: {message}")

        (root / "cmdline").write_text("root=/dev/rootfs mem=256M\n")
        (dev / "ota").write_text("ota:kernel\n")
        verify("stock em A", 0, "write the main OS into slot B")
        (root / "cmdline").write_text("root=/dev/rootfs2 mem=256M\n")
        (dev / "ota").write_text("ota:kernel2\n")
        verify("stock em B", 0, "write the recovery OS into slot A")
        env["MACHINE_ARG"] = "AD5M"
        verify("modelo incorreto", 3, "not an AD5X")
        del env["MACHINE_ARG"]
        verify("pacote incompleto", 3, "missing recovery image", "--recovery",
               str(root / "missing.squashfs"))
        bad_sums = root / "bad-sums"
        bad_sums.write_text(f"{'0' * 64}  {recovery.name}\n")
        verify("checksum externo incompatível", 3, "is damaged", "--sums", str(bad_sums))
        with zipfile.ZipFile(zip_path) as source, zipfile.ZipFile(root / "inner.zip", "w") as target:
            target.writestr("rootfs.squashfs", b"changed rootfs bytes")
            target.writestr("SHA256SUMS", source.read("SHA256SUMS"))
        inner = root / "inner.zip"
        inner_sums = root / "inner-sums"
        inner_sums.write_text(f"{checksum(recovery)}  {recovery.name}\n{checksum(inner)}  {inner.name}\n")
        verify("conteúdo interno incompatível", 3, "internal SHA256 differs",
               "--main", str(inner), "--sums", str(inner_sums))


if __name__ == "__main__":
    main()
