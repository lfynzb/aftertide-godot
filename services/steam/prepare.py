#!/usr/bin/env python3
"""Generate LOCAL SteamPipe preview scripts. Never logs in, uploads or publishes."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re


def identifier(value: str) -> str:
    if not value.isdecimal() or int(value) <= 0:
        raise argparse.ArgumentTypeError('App/Depot ID must be a real positive numeric identifier')
    return value


def vdf_path(path: Path) -> str:
    resolved = str(path.expanduser().resolve()).replace('\\', '/')
    if any(c in resolved for c in ['"', '\n', '\r']):
        raise ValueError('Path contains characters not supported by this template')
    return resolved


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app-id', required=True, type=identifier)
    parser.add_argument('--mac-depot-id', required=True, type=identifier)
    parser.add_argument('--mac-content', required=True, type=Path, help='Dedicated staging directory containing one release .app')
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--windows-depot-id', type=identifier)
    parser.add_argument('--windows-content', type=Path)
    args = parser.parse_args()
    source = args.mac_content.expanduser().resolve()
    bundles = list(source.glob('*.app'))
    if len(bundles) != 1 or not (bundles[0] / 'Contents/Info.plist').is_file():
        parser.error('--mac-content must contain exactly one complete .app with Contents/Info.plist')
    if bool(args.windows_depot_id) != bool(args.windows_content):
        parser.error('Windows content and Depot ID must be specified together')
    if args.windows_content and not list(args.windows_content.glob('*.exe')):
        parser.error('Windows staging directory must contain an .exe; no build is generated here')
    output = args.output.expanduser().resolve()
    if output == source or source in output.parents:
        parser.error('Output/cache must be outside the uploaded content directory')
    output.mkdir(parents=True, exist_ok=True)
    values = {
        'APP_ID': args.app_id, 'MAC_DEPOT_ID': args.mac_depot_id,
        'MAC_CONTENT_ROOT': vdf_path(source), 'MAC_BUNDLE': bundles[0].name,
        'BUILD_OUTPUT': vdf_path(output / 'build_cache'),
    }
    # Bundle names are used inside VDF strings, so reject unsafe characters too.
    vdf_path(bundles[0])
    templates = Path(__file__).parent / 'templates'
    targets = [('app_build_mac', 'app_mac'), ('depot_mac', 'depot_mac')]
    if args.windows_content:
        values.update(WINDOWS_DEPOT_ID=args.windows_depot_id, WINDOWS_CONTENT_ROOT=vdf_path(args.windows_content))
        targets += [('app_build_windows', 'app_windows'), ('depot_windows', 'depot_windows')]
    paths = []
    for template, destination in targets:
        text = (templates / (template + '.vdf.in')).read_text()
        for key, value in values.items():
            text = text.replace('@' + key + '@', value)
        if re.search(r'@[A-Z_]+@', text):
            raise ValueError('Unresolved template field')
        path = output / (destination + '.vdf')
        path.write_text(text)
        paths.append(str(path))
    report = {'preview_only': True, 'logged_in': False, 'uploaded': False, 'published': False,
              'app_id': args.app_id, 'mac_depot_id': args.mac_depot_id,
              'launch_bundle': bundles[0].name, 'scripts': paths,
              'unverified': ['Steam credentials and app ownership', 'depot OS configuration',
                             'signing and notarization', 'Steam installation/launch', 'content rights and review']}
    (output / 'local-preparation.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
