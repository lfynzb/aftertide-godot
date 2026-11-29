"""Run release cleanup only against temporary fixture files, never real builds."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
import hashlib

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/package_archives.py'
spec = importlib.util.spec_from_file_location('package_fixture', SCRIPT)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class Preserve33(unittest.TestCase):
    def test_cleanup_retains_previous_version(self):
        with tempfile.TemporaryDirectory(prefix='release40-', dir='/tmp') as temp:
            root = Path(temp); build = root / 'builds'; (build / 'macOS').mkdir(parents=True)
            module.ROOT, module.BUILD, module.VERSION = root, build, '4.0'
            for version in ['3.2', '3.3', '4.0']:
                (build / f'归途雾岸-{version}-macOS.zip').write_bytes(('fixture ' + version).encode())
                (build / f'SHA256SUMS-{version}.txt').write_text('fixture')
                (build / f'release-{version}-archives.json').write_text('[]')
                app = build / 'macOS' / f'归途雾岸 {version}.app'; app.mkdir(); (app / 'fixture').write_text(version)
            old = build / '归途雾岸-3.3-macOS.zip'; before = hashlib.sha256(old.read_bytes()).hexdigest()
            module.cleanup_previous()
            self.assertEqual(hashlib.sha256(old.read_bytes()).hexdigest(), before)
            self.assertTrue((build / 'macOS/归途雾岸 3.3.app/fixture').is_file())
            self.assertTrue((build / 'SHA256SUMS-3.3.txt').is_file())
            self.assertTrue((build / 'release-3.3-archives.json').is_file())
            self.assertTrue((build / '归途雾岸-4.0-macOS.zip').is_file())
            self.assertFalse((build / '归途雾岸-3.2-macOS.zip').exists())
            self.assertFalse((build / 'macOS/归途雾岸 3.2.app').exists())
            self.assertIn('3.3', (build / 'cleanup-4.0.json').read_text())

if __name__ == '__main__': unittest.main()
