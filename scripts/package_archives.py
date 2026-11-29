#!/usr/bin/env python3
"""Ship macOS by default; explicitly requested Windows via --with-windows.

After native release validation, --cleanup-only removes older generated releases outside the release archive retention list.
Project source, documentation, tools and player save data are never cleanup targets.
"""
from pathlib import Path
import hashlib
import json
import struct
import subprocess
import sys
import zipfile
import argparse
import re
import shutil

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / 'builds'
VERSION = re.search(r'config/version="([0-9.]+)"',(ROOT/'project.godot').read_text()).group(1)
if VERSION.count('.')==2 and VERSION.endswith('.0'): VERSION=VERSION[:-2]
RETAINED = {"3.3", "5.0", "9.1", "0.1", "0.2", "0.2.1", "0.2.2", "0.2.3", "0.2.4", "0.2.5", "0.2.7", VERSION}
MAC_APP = BUILD / 'macOS' / f'余潮信标 {VERSION}.app'
WINDOWS = BUILD / 'Windows' / f'余潮信标 {VERSION}'
MAC_ZIP = BUILD / f'余潮信标-{VERSION}-macOS.zip'
WIN_ZIP = BUILD / f'余潮信标-{VERSION}-Windows.zip'
SOURCE_ZIP = BUILD / f'余潮信标-{VERSION}-Godot源码.zip'


def mark_utf8(path):
    # ditto writes UTF-8 names without bit 11; other ZIP readers need the flag.
    raw = bytearray(path.read_bytes())
    with zipfile.ZipFile(path, metadata_encoding='utf-8') as archive:
        records = archive.infolist()
    for item in records:
        offset = item.header_offset + 6
        struct.pack_into('<H', raw, offset, struct.unpack_from('<H', raw, offset)[0] | 0x800)
    eocd = raw.rfind(b'PK\x05\x06')
    cursor = struct.unpack_from('<I', raw, eocd + 16)[0]
    count = struct.unpack_from('<H', raw, eocd + 10)[0]
    for _ in range(count):
        assert raw[cursor:cursor + 4] == b'PK\x01\x02'
        offset = cursor + 8
        struct.pack_into('<H', raw, offset, struct.unpack_from('<H', raw, offset)[0] | 0x800)
        lengths = struct.unpack_from('<HHH', raw, cursor + 28)
        cursor += 46 + sum(lengths)
    path.write_bytes(raw)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--with-windows',action='store_true',help='Include Windows in this release.')
    parser.add_argument('--source',action='store_true',help='Also create an optional source archive.')
    parser.add_argument('--source-only',action='store_true',help='Refresh only the optional source archive.')
    parser.add_argument('--cleanup-previous',action='store_true',help='After successful ZIP checks, remove older generated releases outside the retention list.')
    parser.add_argument('--cleanup-only',action='store_true',help='After native validation, check current ZIPs and remove older release artifacts outside the retention list.')
    args=parser.parse_args()
    with_windows=args.with_windows
    with_source=args.source or args.source_only
    assert MAC_APP.is_dir()
    if with_windows:
        assert (WINDOWS/'Aftertide.exe').is_file()
        assert (MAC_APP/'Contents/Resources/homebound.pck').read_bytes()==(WINDOWS/'Aftertide.pck').read_bytes()
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(MAC_APP)], check=True)
    if args.cleanup_only:
        for path in [MAC_ZIP,WIN_ZIP] if with_windows else [MAC_ZIP]:
            with zipfile.ZipFile(path) as archive:assert archive.testzip() is None
        cleanup_previous()
        return
    if not args.source_only:
        MAC_ZIP.unlink(missing_ok=True)
        subprocess.run(['ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', str(MAC_APP), str(MAC_ZIP)], check=True)
        mark_utf8(MAC_ZIP)
        if with_windows:
            with zipfile.ZipFile(WIN_ZIP, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
                for path in sorted(WINDOWS.rglob('*')):
                    if path.is_file():archive.write(path,path.relative_to(WINDOWS.parent))
    if with_source:
        excluded = {'.git', '.godot', '.tools', 'builds', '.agents', '.codex', '__pycache__', '发行工具', 'backups', '.cloud-local'}
        with zipfile.ZipFile(SOURCE_ZIP, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
            for path in sorted(ROOT.rglob('*')):
                relative = path.relative_to(ROOT)
                if not path.is_file() or any(part in excluded for part in relative.parts) or path.name == '.DS_Store' or path.suffix.lower() in {'.tmp','.key','.pem','.p12','.pfx'}:continue
                archive.write(path,Path(f'余潮信标-{VERSION}-Godot源码')/relative)
    manifests = []
    for path in [MAC_ZIP]+([WIN_ZIP] if with_windows else [])+([SOURCE_ZIP] if with_source else []):
        with zipfile.ZipFile(path) as archive:
            assert archive.testzip() is None, f'Corrupt ZIP: {path}'
            count = len(archive.infolist())
        manifests.append({'file': path.name, 'bytes': path.stat().st_size, 'entries': count, 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), 'crc': 'passed'})
    (BUILD / f'SHA256SUMS-{VERSION}.txt').write_text(''.join(f'{item["sha256"]}  {item["file"]}\n' for item in manifests))
    (BUILD / f'release-{VERSION}-archives.json').write_text(json.dumps(manifests, ensure_ascii=False, indent=2) + '\n')
    if args.cleanup_previous:cleanup_previous()
    print(json.dumps(manifests, ensure_ascii=False, indent=2))


def cleanup_previous():
    removed=[]
    if BUILD.is_symlink():raise RuntimeError(f'Refusing symlink build root: {BUILD}')
    build_root=BUILD.resolve()
    if build_root==ROOT.resolve() or not build_root.is_relative_to(ROOT.resolve()):
        raise RuntimeError('Build cleanup root must be a real child of the project.')
    candidates=[]
    version_pattern = r'([0-9]+[.][0-9]+(?:[.][0-9]+)?)'
    title = r'(?:归途雾岸|余潮信标)'
    patterns = [
        (BUILD, title + '-' + version_pattern + r'-(?:Windows|macOS|Godot源码|中继部署包)(?:-[^/]+)?[.]zip'),
        (BUILD, title + '-' + version_pattern + r'-正式兑换码清单[.]txt'),
        (BUILD, title + ' ' + version_pattern),
        (BUILD, r'relay-' + version_pattern),
        (BUILD, r'SHA256SUMS-' + version_pattern + r'[.]txt'),
        (BUILD, r'release-' + version_pattern + r'-(?:archives|validation)[.]json'),
        (BUILD, r'cleanup-' + version_pattern + r'[.]json'),
        (BUILD/'macOS', title + ' ' + version_pattern + r'[.]app'),
        (BUILD/'Windows', title + ' ' + version_pattern)
    ]
    for directory,pattern in patterns:
        if directory.is_symlink():raise RuntimeError(f'Refusing symlink release directory: {directory}')
        if not directory.is_dir():continue
        if not directory.resolve().is_relative_to(build_root):raise RuntimeError(f'Outside build root: {directory}')
        for path in directory.iterdir():
            match=re.fullmatch(pattern,path.name)
            if not match:continue
            version = match.group(1)
            if version.count('.') == 2 and version.endswith('.0'):
                version = version[:-2]
            if version in RETAINED:
                continue
            if path.is_symlink():raise RuntimeError(f'Refusing symlink cleanup: {path}')
            if not path.resolve().is_relative_to(build_root):raise RuntimeError(f'Outside build root: {path}')
            candidates.append(path)
    # Validate the whole target list before removing any release. Never follow a linked parent.
    for path in candidates:
        if BUILD.is_symlink() or path.parent.is_symlink() or path.is_symlink() or not path.resolve().is_relative_to(build_root):
            raise RuntimeError(f'Cleanup path changed: {path}')
        if path.is_dir():shutil.rmtree(path)
        else:path.unlink()
        removed.append(str(path.relative_to(ROOT)))
    (BUILD/f'cleanup-{VERSION}.json').write_text(json.dumps({'removed':removed,'retained_versions':sorted(RETAINED)},ensure_ascii=False,indent=2)+'\n')


if __name__ == '__main__':
    main()
