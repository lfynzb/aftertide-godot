#!/usr/bin/env python3
"""Test an isolated snapshot and export macOS/Windows ZIPs without touching player saves."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

from verify import verify

ROOT = Path(__file__).resolve().parents[2]
SUITES = ["test_inventory_sections421", "test_inventory_reflow421", "test_equipment_slots422",
          "test_ammo_ui422", "test_inventory_workflow41", "test_migration42", "test_tutorial33",
          "test_save_io40"]
ENGINE = "4.5.1.stable.official.f62fdbde1"


def file_hash(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def project_inputs(root):
    files = [root / "project.godot", root / "main.tscn"]
    for folder in ("assets", "scripts", "tests"):
        for p in (root / folder).rglob("*"):
            if p.is_symlink():
                raise ValueError(f"Refusing symlink in cloud input: {p}")
            if p.is_file() and not any(part in ("__pycache__", ".DS_Store") for part in p.parts) and p.suffix not in (".pyc", ".tmp"):
                files.append(p)
    return sorted(files)


def run(command, label, logs, environment, timeout=300):
    start = time.monotonic()
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, errors="replace", env=environment, timeout=timeout)
    text = result.stdout
    (logs / (label + ".log")).write_text(text)
    lines = text.splitlines()
    failures, warnings = [], []
    for index, line in enumerate(lines):
        if not re.search(r"SCRIPT ERROR:|Parse Error:|^ERROR:|Built-in CodeSign failed", line):
            continue
        # A known macOS sandbox CA-keychain read denial does not affect these
        # offline tests/exports. Keep it visible; never suppress game errors.
        if (platform.system() == "Darwin" and line == 'ERROR: Condition "ret != noErr" is true. Returning: ""'
                and index + 1 < len(lines) and 'get_system_ca_certificates (platform/macos/os_macos.mm:' in lines[index + 1]):
            warnings.append(line + lines[index + 1])
        else:
            failures.append(line)
    record = {"name": label, "exit_code": result.returncode, "seconds": round(time.monotonic() - start, 2), "errors": failures, "environment_warnings": warnings}
    if result.returncode or failures:
        raise RuntimeError(f"{label} failed (exit {result.returncode}); inspect {logs / (label + '.log')}\n" + "\n".join(text.splitlines()[-25:]))
    print(f"PASS {label} ({record['seconds']}s)", flush=True)
    return record


def preset(version, templates):
    path = json.dumps(str(templates / "macos.zip"), ensure_ascii=False)
    return f'''[preset.0]
name="macOS Cloud"
platform="macOS"
runnable=true
advanced_options=true
export_filter="all_resources"
include_filter="assets/weapons/*.json"
exclude_filter="tests/*,scripts/package_*,*.py,*.sh,*.md,*.command"
export_path=""
script_export_mode=2

[preset.0.options]
custom_template/debug={path}
custom_template/release={path}
application/bundle_identifier="games.homebound.fogshore.v40"
application/short_version="{version}"
application/version="{version}"
application/icon="res://assets/Homebound.icns"
application/app_category="Games"
application/min_macos_version_x86_64="12.0"
application/min_macos_version_arm64="12.0"
codesign/codesign=1
notarization/notarization=0
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, default=ROOT / ".tools/cloud/godot")
    parser.add_argument("--templates", type=Path, default=ROOT / ".tools/cloud/templates")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--tests-only", action="store_true")
    parser.add_argument("--stage-only", action="store_true", help="Validate/copy inputs without launching Godot")
    args = parser.parse_args()
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    output = (args.output or ROOT / "builds/cloud" / stamp).resolve()
    output.mkdir(parents=True, exist_ok=False)
    logs = output / "logs"
    logs.mkdir()
    config = (ROOT / "project.godot").read_text()
    version = re.search(r'config/version="([0-9.]+)"', config).group(1)
    if 'config/name="归途：雾岸"' not in config:
        raise RuntimeError("Application name changed; stop to protect existing save location")
    profiles = (ROOT / "scripts/profile_manager.gd").read_text()
    if 'SAVE_GENERATION:String="v40_r2"' not in profiles:
        raise RuntimeError("Existing three-slot save namespace changed")
    source = {str(p.relative_to(ROOT)): file_hash(p) for p in project_inputs(ROOT)}
    report = {"version": version, "engine_required": ENGINE, "source_files": source,
              "save_namespace": "homebound_extraction_v40_r2", "player_saves_copied": False,
              "tests": [], "cloud_execution_verified": False, "native_playtest": False}
    # Staging deliberately copies runtime resources + synthetic fixtures only.
    # Actual Library/AppData saves, .git, .tools, backups, builds and credentials are not inputs.
    with tempfile.TemporaryDirectory(prefix="homeward-cloud-") as temporary:
        temp = Path(temporary)
        stage = temp / "project"
        stage.mkdir()
        for relative in source:
            target = stage / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / relative, target)
        # Official Universal 2 export validates both desktop texture families.
        # Configure their import in the disposable snapshot, not the working copy.
        staged_config = re.sub(r"^textures/vram_compression/import_(?:s3tc_bptc|etc2_astc)=.*\n", "", config, flags=re.M)
        staged_config = staged_config.replace("[rendering]\n", "[rendering]\ntextures/vram_compression/import_s3tc_bptc=true\ntextures/vram_compression/import_etc2_astc=true\n", 1)
        (stage / "project.godot").write_text(staged_config)
        report["source_manifest_sha256"] = hashlib.sha256(json.dumps(source, sort_keys=True).encode()).hexdigest()
        if args.stage_only:
            report["staging_verified"] = True
        else:
            binary = args.godot.resolve()
            detected = subprocess.check_output([str(binary), "--version"], text=True).strip()
            if not detected.startswith(ENGINE):
                raise RuntimeError(f"Godot version mismatch: {detected}")
            # Portable editor mode isolates editor settings too (XDG alone does not
            # isolate macOS editor settings). The copied executable is disposable.
            portable = temp / "engine"
            portable.mkdir()
            shutil.copy2(binary, portable / "godot")
            (portable / "_sc_").touch()
            binary = portable / "godot"
            if platform.system() == "Darwin":
                # Copying a binary out of the app can invalidate its bundle-based
                # signature on macOS. Only sign this disposable editor copy.
                subprocess.run(["codesign", "--force", "--sign", "-", str(binary)], check=True, capture_output=True)
            environment = os.environ.copy()
            # No HOME override. Linux engine data/settings/cache stay within this isolated job.
            environment.update({"XDG_DATA_HOME": str(temp / "userdata"), "XDG_CONFIG_HOME": str(temp / "config"),
                                "XDG_CACHE_HOME": str(temp / "cache")})
            base = [str(binary), "--headless", "--path", str(stage)]
            report["tests"].append(run(base + ["--log-file", str(logs / "import-engine.log"), "--import"], "import", logs, environment))
            for suite in SUITES:
                report["tests"].append(run(base + ["--log-file", str(logs / (suite + "-engine.log")), "--script", f"res://tests/{suite}.gd"], suite, logs, environment))
            if not args.tests_only:
                templates = args.templates.resolve()
                for filename in ("macos.zip", "windows_release_x86_64.exe"):
                    if not (templates / filename).is_file():
                        raise RuntimeError(f"Missing {filename}; run tools/cloud/setup.py")
                (stage / "export_presets.cfg").write_text(preset(version, templates))
                mac = output / f"归途雾岸-{version}-macOS.zip"
                windows = output / f"归途雾岸-{version}-Windows.zip"
                report["export"] = run(base + ["--log-file", str(logs / "export-engine.log"), "--export-release", "macOS Cloud", str(mac)], "export-macos", logs, environment, 600)
                with zipfile.ZipFile(mac) as z:
                    pcks = [n for n in z.namelist() if n.endswith(".pck")]
                    if len(pcks) != 1:
                        raise RuntimeError("Expected one exported game PCK")
                    pack = z.read(pcks[0])
                # This is the same runner + same-pack method used by existing Windows builds.
                prefix = f"归途雾岸 {version}/"
                with zipfile.ZipFile(windows, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
                    z.write(templates / "windows_release_x86_64.exe", prefix + "Homebound.exe")
                    z.writestr(prefix + "Homebound.pck", pack)
                    for name in ("Godot-LICENSE.txt", "NotoSans-LICENSE.txt"):
                        z.write(ROOT / "assets" / name, prefix + name)
                    z.writestr(prefix + "开始游戏.txt", ("完整解压后双击 Homebound.exe，保留同目录的 Homebound.pck。\n"
                        "本次继承 homebound_extraction_v40_r2 三槽存档，不清档。更新前退出旧版。\n"
                        "测试记录和 SHA256 校验随发布提供；不同电脑的本机存档不会自动同步。\n").encode("utf-8-sig"))
                report["verification"] = verify(mac, windows)
                (output / "SHA256SUMS.txt").write_text("".join(f"{row['sha256']}  {row['file']}\n" for row in report["verification"]["artifacts"]))
    changed = [p for p, digest in source.items() if not (ROOT / p).is_file() or file_hash(ROOT / p) != digest]
    report["source_changed_during_job"] = changed
    (output / "build-report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    if changed:
        raise RuntimeError("Source changed during the job; rebuild from a stable commit")
    print(json.dumps({"output": str(output), "version": version, "test_suites": len(report['tests']),
                      "zip_exported": "verification" in report, "source_unchanged": True}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
