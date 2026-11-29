#!/usr/bin/env python3
"""Install official Godot 4.5.1 Linux x86_64 and two export templates.

Uses Python's standard library; never changes the game's project or user saves.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import urllib.request
import zipfile

VERSION = "4.5.1"
BASE = f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}-stable"
EDITOR = f"Godot_v{VERSION}-stable_linux.x86_64.zip"
TEMPLATES = f"Godot_v{VERSION}-stable_export_templates.tpz"
# Verified provenance of the templates already used for the shipped 4.2.2 build.
TEMPLATE_SHA512 = "8a65c73541184fbcf1a7afedb37c9c15ed0f3babdaafe36ff47ccc515548ac84bc7563ba5b94c253e6085b121ac608b7e03d35dfc0b2c8c690a646a8755b57e5"


def digest(path):
    h = hashlib.sha512()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def download(name, directory, expected=None):
    target = directory / name
    if target.is_file() and expected and digest(target) == expected:
        return target
    temp = target.with_suffix(target.suffix + ".partial")
    request = urllib.request.Request(f"{BASE}/{name}", headers={"User-Agent": "Homeward-Cloud-Setup/1"})
    with urllib.request.urlopen(request, timeout=90) as source, temp.open("wb") as dest:
        shutil.copyfileobj(source, dest, 1024 * 1024)
    if expected and digest(temp) != expected:
        temp.unlink()
        raise RuntimeError(f"Official SHA-512 verification failed: {name}")
    temp.replace(target)
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install-dir", type=Path, default=Path(__file__).resolve().parents[2] / ".tools/cloud")
    args = parser.parse_args()
    if platform.system() != "Linux" or platform.machine() not in ("x86_64", "AMD64"):
        raise SystemExit("Run setup.py on Linux x86_64. Existing macOS Godot can be passed to build.py --godot.")
    destination = args.install_dir.resolve()
    cache = destination / "downloads"
    cache.mkdir(parents=True, exist_ok=True)
    sums = download("SHA512-SUMS.txt", cache)
    expected = {}
    for line in sums.read_text().splitlines():
        parts = line.split()
        if len(parts) == 2:
            expected[parts[1].lstrip("*")] = parts[0].lower()
    if expected.get(TEMPLATES) != TEMPLATE_SHA512 or EDITOR not in expected:
        raise RuntimeError("Official checksums do not match the locked Godot release")
    archives = {name: download(name, cache, expected[name]) for name in (EDITOR, TEMPLATES)}
    binary = destination / "godot"
    with zipfile.ZipFile(archives[EDITOR]) as z:
        member = f"Godot_v{VERSION}-stable_linux.x86_64"
        with z.open(member) as source, binary.open("wb") as dest:
            shutil.copyfileobj(source, dest)
    binary.chmod(0o755)
    templates = destination / "templates"
    templates.mkdir(exist_ok=True)
    with zipfile.ZipFile(archives[TEMPLATES]) as z:
        for filename in ("macos.zip", "windows_release_x86_64.exe"):
            with z.open("templates/" + filename) as source, (templates / filename).open("wb") as dest:
                shutil.copyfileobj(source, dest)
    version = subprocess.check_output([str(binary), "--version"], text=True).strip()
    if not version.startswith("4.5.1.stable.official.f62fdbde1"):
        raise RuntimeError(f"Unexpected Godot binary: {version}")
    report = {"engine": version, "binary": str(binary), "templates": str(templates),
              "downloads": [{"file": name, "url": f"{BASE}/{name}", "sha512": expected[name]} for name in archives]}
    (destination / "installation.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
