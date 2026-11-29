#!/usr/bin/env python3
"""Build a source-only, standalone relay deployment directory and ZIP.
No network calls, no deployment and no player account files are read.
"""
import argparse
import hashlib
import json
import shutil
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FILES = {
    "services/relay/project.godot": "project.godot",
    "services/relay/Dockerfile": "Dockerfile",
    "services/relay/compose.yml": "compose.yml",
    "services/relay/README.md": "README.md",
    "services/relay/server.gd": "services/relay/server.gd",
    "services/relay/relay_server.gd": "services/relay/relay_server.gd",
    "scripts/net/coop_protocol.gd": "scripts/net/coop_protocol.gd",
}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    output = args.out.resolve()
    if output == ROOT or ROOT in output.parents and output.parts[-1] in ["scripts", "services"]:
        raise SystemExit("Use a dedicated output directory")
    output.mkdir(parents=True, exist_ok=True)
    manifest = {"version": "4.0", "protocol": "hw-coop-40-1", "source_only": True, "files": {}}
    for source, target in FILES.items():
        destination = output / target
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / source, destination)
        manifest["files"][target] = hashlib.sha256(destination.read_bytes()).hexdigest()
    (output / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    archive = output.parent / (output.name + ".zip")
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as bundle:
        for relative in [*FILES.values(), "manifest.json"]:
            bundle.write(output / relative, output.name + "/" + relative)
    print(json.dumps({"directory": str(output), "archive": str(archive), "files": len(FILES) + 1}))

if __name__ == "__main__":
    main()
