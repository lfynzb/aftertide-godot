"""No Steam client, network, credentials, or product depots are used."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

PREPARE = Path(__file__).resolve().parents[1] / 'services/steam/prepare.py'

class SteamPreparation(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='steam40-', dir='/tmp')
        self.path = Path(self.temporary.name)
        self.content = self.path / 'staging'
        (self.content / 'Fixture.app/Contents').mkdir(parents=True)
        (self.content / 'Fixture.app/Contents/Info.plist').write_text('<plist/>')
        self.output = self.path / 'preview'
        self.command = [sys.executable, str(PREPARE), '--app-id', '123456', '--mac-depot-id', '123457', '--mac-content', str(self.content), '--output', str(self.output)]
    def tearDown(self):
        self.temporary.cleanup()
    def run_command(self, command=None):
        return subprocess.run(command or self.command, text=True, capture_output=True)
    def test_preview_only(self):
        result = self.run_command()
        self.assertEqual(result.returncode, 0, result.stderr)
        report = json.loads((self.output / 'local-preparation.json').read_text())
        self.assertTrue(report['preview_only'])
        self.assertFalse(report['uploaded'])
        self.assertFalse(report['logged_in'])
        self.assertFalse(report['published'])
        app = (self.output / 'app_mac.vdf').read_text()
        self.assertIn('"Preview" "1"', app)
        self.assertIn('"SetLive" ""', app)
        self.assertNotIn('@APP_ID@', app)
        self.assertIn('"LocalPath" "Fixture.app/*"', (self.output / 'depot_mac.vdf').read_text())
    def test_non_numeric_id_rejected(self):
        command = self.command.copy(); command[command.index('123456')] = 'YOUR_APP_ID'
        self.assertNotEqual(self.run_command(command).returncode, 0)
    def test_output_not_in_content(self):
        command = self.command.copy(); command[command.index(str(self.output))] = str(self.content / 'cache')
        self.assertNotEqual(self.run_command(command).returncode, 0)
    def test_incomplete_bundle_rejected(self):
        (self.content / 'Fixture.app/Contents/Info.plist').unlink()
        self.assertNotEqual(self.run_command().returncode, 0)
    def test_windows_is_explicit_optional(self):
        self.assertNotEqual(self.run_command(self.command + ['--windows-depot-id', '123458']).returncode, 0)
        windows = self.path / 'windows'; windows.mkdir(); (windows / 'Fixture.exe').write_bytes(b'fixture only')
        self.assertEqual(self.run_command(self.command + ['--windows-depot-id', '123458', '--windows-content', str(windows)]).returncode, 0)
        self.assertIn('"Preview" "1"', (self.output / 'app_windows.vdf').read_text())

if __name__ == '__main__':
    unittest.main()
