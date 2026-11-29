"""Exercise release cleanup on throwaway directories, never real builds/saves."""
import importlib.util
import json
from pathlib import Path
import tempfile


root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('release31', root / 'scripts/package_archives.py')
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)
checks = 0


def check(value):
    global checks
    assert value
    checks += 1


with tempfile.TemporaryDirectory(prefix='homeward-release31-') as temp:
    build = Path(temp) / 'builds'
    build.mkdir()
    release.ROOT = Path(temp)
    release.BUILD = build
    release.VERSION = '3.1'
    old = ['归途雾岸-1.0-Godot源码.zip', '归途雾岸-2.0-macOS.zip',
           '归途雾岸-3.0-Windows.zip', '归途雾岸-3.0-Godot源码.zip',
           'SHA256SUMS-3.0.txt', 'release-3.0-archives.json', 'cleanup-2.0.json']
    keep = ['归途雾岸-3.1-macOS.zip', '归途雾岸-3.1-Windows.zip',
            '归途雾岸-3.2-macOS.zip', 'notes.txt', 'homebound.pck', 'extraction.json']
    for name in old + keep:
        (build / name).write_text(name)
    for name in ['macOS/归途雾岸 1.0.app', 'Windows/归途雾岸 3.0', 'macOS/归途雾岸 3.1.app']:
        (build / name).mkdir(parents=True)
        (build / name / 'sentinel').write_text('unchanged')
    source = Path(temp) / 'scripts/main.gd'
    source.parent.mkdir(); source.write_text('source remains')
    save = Path(temp) / 'formal-save.json'
    save.write_text('formal remains')
    release.cleanup_previous()
    for name in old: check(not (build / name).exists())
    for name in keep: check((build / name).read_text() == name)
    check(not (build / 'macOS/归途雾岸 1.0.app').exists())
    check(not (build / 'Windows/归途雾岸 3.0').exists())
    check((build / 'macOS/归途雾岸 3.1.app/sentinel').read_text() == 'unchanged')
    check(source.read_text() == 'source remains' and save.read_text() == 'formal remains')
    log = json.loads((build / 'cleanup-3.1.json').read_text())
    check(len(log['removed']) == len(old) + 2 and not log['major_releases_preserved'])
    (build / '归途雾岸-2.0-macOS.zip').symlink_to(save)
    rejected = False
    try: release.cleanup_previous()
    except RuntimeError: rejected = True
    check(rejected and save.read_text() == 'formal remains')

with tempfile.TemporaryDirectory(prefix='homeward-release31-parent-') as temp:
    release.ROOT = Path(temp)
    release.BUILD = Path(temp) / 'builds'
    release.BUILD.mkdir()
    outside = Path(temp) / 'external'
    outside.mkdir()
    external_app = outside / '归途雾岸 1.0.app'
    external_app.mkdir(); (external_app / 'sentinel').write_text('external remains')
    ordinary_old = release.BUILD / '归途雾岸-2.0-macOS.zip'
    ordinary_old.write_text('preflight must keep me on rejection')
    (release.BUILD / 'macOS').symlink_to(outside, target_is_directory=True)
    rejected = False
    try: release.cleanup_previous()
    except RuntimeError: rejected = True
    check(rejected and (external_app / 'sentinel').read_text() == 'external remains')
    check(ordinary_old.exists())
    (release.BUILD / 'macOS').unlink()
    release.BUILD = Path(temp) / 'linked-builds'
    release.BUILD.symlink_to(outside, target_is_directory=True)
    rejected = False
    try: release.cleanup_previous()
    except RuntimeError: rejected = True
    check(rejected and external_app.exists())

print(f'RELEASE31 {checks} checks, 0 failures (temporary fixtures only)')
