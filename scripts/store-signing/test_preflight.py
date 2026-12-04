"""Unsigned file allowlist and encrypted handoff tests using synthetic data only."""
import hashlib
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
INNER = [
    'StillDock.exe', 'StillDockVideo.exe', 'StillDockCheckout.dll',
    'skiko-windows-x64.dll', 'jnidispatch-x86.dll', 'jnidispatch-x64.dll',
    'jnidispatch-arm64.dll',
]
STAGES = {'Inner': INNER, 'CheckoutHost': ['StillDockCheckout.exe'],
          'Outer': ['StillDock-Setup.exe']}


def powershell(script, *args, env=None):
    return subprocess.run(
        ['pwsh', '-NoProfile', '-File', str(HERE / script), *args],
        capture_output=True, text=True, env=env,
    )


class Preflight(unittest.TestCase):
    def test_exact_paths_and_digest(self):
        for stage, names in STAGES.items():
            for mutation in ('valid', 'changed', 'extra', 'renamed', 'bad-source', 'link'):
                with self.subTest(stage=stage, mutation=mutation), tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    files = root / 'unsigned'
                    files.mkdir()
                    for name in names:
                        (files / name).write_bytes(name.encode())
                    plan = {'source': '1' * 40, 'files': {
                        name: hashlib.sha256(name.encode()).hexdigest() for name in names
                    }}
                    first = files / names[0]
                    if mutation == 'changed':
                        first.write_bytes(b'changed')
                    elif mutation == 'extra':
                        (files / 'other.dll').touch()
                    elif mutation == 'renamed':
                        first.rename(files / 'renamed.exe')
                    elif mutation == 'bad-source':
                        plan['source'] = 'invalid'
                    elif mutation == 'link':
                        substitute = root / 'substitute'
                        first.rename(substitute)
                        first.symlink_to(substitute)
                    pins = root / 'plan.json'
                    pins.write_text(json.dumps(plan))
                    result = powershell(
                        'Assert-StoreSigningInputs.ps1', '-Stage', stage, '-Phase', 'Before',
                        '-Directory', str(files), '-Pins', str(pins),
                    )
                    self.assertEqual(0 == result.returncode, mutation == 'valid', result.stderr)

    def test_ciphertext_only_round_trip_and_reject_wrong_name(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            plain, encrypted, decoded = (root / leaf for leaf in ('plain', 'encrypted', 'decoded'))
            plain.mkdir()
            gpg_home = root / 'gnupg'
            gpg_home.mkdir(mode=0o700)
            env = dict(os.environ, GNUPGHOME=str(gpg_home), SD_ARTIFACT_PASS=secrets.token_hex(32))
            leaf = STAGES['Outer'][0]
            data = b'synthetic unsigned payload'
            (plain / leaf).write_bytes(data)

            def run(mode, source, destination):
                return powershell(
                    'Transfer-StoreStage.ps1', '-Stage', 'Outer', '-Mode', mode,
                    '-InputDirectory', str(source), '-OutputDirectory', str(destination), env=env,
                )

            result = run('Encrypt', plain, encrypted)
            self.assertEqual(0, result.returncode, result.stderr)
            self.assertEqual([f'{leaf}.gpg'], [p.name for p in encrypted.iterdir()])
            self.assertNotIn(data, (encrypted / f'{leaf}.gpg').read_bytes())
            result = run('Decrypt', encrypted, decoded)
            self.assertEqual(0, result.returncode, result.stderr)
            self.assertEqual(data, (decoded / leaf).read_bytes())
            (encrypted / 'extra.gpg').touch()
            result = run('Decrypt', encrypted, root / 'reject')
            self.assertNotEqual(0, result.returncode)
            self.assertFalse((root / 'reject').exists())


if __name__ == '__main__':
    unittest.main(verbosity=2)
