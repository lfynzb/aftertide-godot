#!/usr/bin/env python3
"""Verify two cloud ZIPs, matching game packs, architectures and macOS signature presence."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import stat
import struct
import zipfile


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def macho_architectures(data):
    if data[:4] != b"\xca\xfe\xba\xbe":
        raise ValueError("macOS executable must be Universal 2 (fat Mach-O)")
    architectures = []
    count = struct.unpack_from(">I", data, 4)[0]
    for i in range(count):
        cpu, subtype, offset, length, alignment = struct.unpack_from(">IIIII", data, 8 + 20 * i)
        if data[offset:offset + 4] != b"\xcf\xfa\xed\xfe":
            raise ValueError("Expected 64-bit little-endian Mach-O slice")
        ncmds = struct.unpack_from("<I", data, offset + 16)[0]
        cursor, signed = offset + 32, False
        for _ in range(ncmds):
            command, command_size = struct.unpack_from("<II", data, cursor)
            if command_size < 8 or cursor + command_size > offset + length:
                raise ValueError("Invalid Mach-O load command")
            if command == 0x1D:  # LC_CODE_SIGNATURE
                signature_offset, signature_size = struct.unpack_from("<II", data, cursor + 8)
                signed = signature_size > 0 and signature_offset + signature_size <= length
            cursor += command_size
        if not signed:
            raise ValueError("Missing embedded code signature in a macOS architecture")
        architectures.append(cpu)
    if set(architectures) != {0x1000007, 0x100000C}:
        raise ValueError("macOS executable must include x86_64 and arm64")
    return ["x86_64", "arm64"]


def read_archive(path):
    with zipfile.ZipFile(path) as z:
        if z.testzip() is not None:
            raise ValueError(f"ZIP CRC failed: {path}")
        for item in z.infolist():
            p = PurePosixPath(item.filename)
            if p.is_absolute() or ".." in p.parts:
                raise ValueError("Unsafe path in ZIP")
        entries = {i.filename: z.read(i) for i in z.infolist() if not i.is_dir()}
        modes = {i.filename: i.external_attr >> 16 for i in z.infolist()}
    return entries, modes


def verify(mac, windows):
    mac_files, modes = read_archive(mac)
    win_files, _ = read_archive(windows)
    info_names = [n for n in mac_files if n.endswith(".app/Contents/Info.plist")]
    if len(info_names) != 1:
        raise ValueError("Expected exactly one macOS application")
    info_name = info_names[0]
    info = plistlib.loads(mac_files[info_name])
    if info["CFBundleIdentifier"] != "games.homebound.fogshore.v40":
        raise ValueError("Bundle identity changed from the existing player release")
    executable = info_name.removesuffix("Info.plist") + "MacOS/" + info["CFBundleExecutable"]
    if not modes[executable] & stat.S_IXUSR:
        raise ValueError("macOS executable permissions missing from ZIP")
    architectures = macho_architectures(mac_files[executable])
    if not any(n.endswith("Contents/_CodeSignature/CodeResources") for n in mac_files):
        raise ValueError("Missing macOS resource signature")
    mac_packs = [b for n, b in mac_files.items() if n.endswith(".pck")]
    win_packs = [b for n, b in win_files.items() if n.endswith(".pck")]
    if len(mac_packs) != 1 or len(win_packs) != 1 or mac_packs[0] != win_packs[0]:
        raise ValueError("Platforms must contain the exact same game PCK")
    if mac_packs[0][:4] != b"GDPC":
        raise ValueError("Invalid Godot PCK")
    exes = [(n, b) for n, b in win_files.items() if n.endswith(".exe")]
    if len(exes) != 1:
        raise ValueError("Expected one Windows executable")
    exe_name, exe = exes[0]
    pe = struct.unpack_from("<I", exe, 0x3C)[0]
    if exe[:2] != b"MZ" or exe[pe:pe+4] != b"PE\0\0" or struct.unpack_from("<H", exe, pe+4)[0] != 0x8664:
        raise ValueError("Invalid Windows x64 executable")
    if exe_name[:-4] + ".pck" not in win_files:
        raise ValueError("Windows executable and PCK names must match")
    return {"zip_crc": "passed", "mac_architectures": architectures, "windows_architecture": "x86_64",
            "game_pack_sha256": sha256(mac_packs[0]), "same_game_pack": True,
            "mac_signature_structure": "present; cryptographic codesign verification requires macOS",
            "mac_notarized": False, "native_playtest": False,
            "artifacts": [{"file": p.name, "bytes": p.stat().st_size, "sha256": sha256(p.read_bytes())} for p in (mac, windows)]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mac", type=Path)
    parser.add_argument("windows", type=Path)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    report = verify(args.mac, args.windows)
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.report:
        args.report.write_text(text)
    print(text)


if __name__ == "__main__":
    main()
