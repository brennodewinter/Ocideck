"""Desktop CI image refresh. Tests use a disposable Git source and no registry."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RECIPE = '.forgejo/ci-image/linux-desktop.Dockerfile'
FILES = (RECIPE, 'scripts/prepare_linux_probe.sh', 'scripts/verify_linux_ci_image.sh')
BUILDER = 'scripts/build_linux_ci_images.sh'
RECEIPT = '.forgejo/ci-image/linux-desktop.json'


class DesktopImageTests(unittest.TestCase):
    def test_pinned_flutter_base_and_exact_build_inputs(self):
        receipt = json.loads((ROOT / RECEIPT).read_text())
        self.assertEqual(receipt['schema'], 1)
        self.assertRegex(receipt['source'], r'^[0-9a-f]{40}$')
        self.assertEqual(receipt['sha256'], {
            name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in FILES})
        base = re.search(r'^FROM (\S+) AS session$', (ROOT / RECIPE).read_text(), re.M).group(1)
        version = re.search(r'^flutter ([0-9.]+)-stable$', (ROOT / '.tool-versions').read_text(), re.M).group(1)
        self.assertRegex(base, r'^pawprint\.vigilis\.online/librekat/ocideck-ci:flutter-'
                         + re.escape(version) + r'@sha256:[0-9a-f]{64}$')
        self.assertEqual(set(receipt['images']), {'build', 'session'})
        release = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        for profile, image in receipt['images'].items():
            self.assertRegex(image, r'^pawprint\.vigilis\.online/librekat/ocideck-linux-'
                             + profile + r'@sha256:[0-9a-f]{64}$')
            self.assertNotIn(image, release)

    def test_publish_only_missing_tags_and_read_back_both_digests(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            for name in (*FILES, BUILDER, '.tool-versions'):
                (work / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, work / name)

            def git(*args):
                return subprocess.check_output(['git', *args], cwd=work, text=True).strip()

            git('init', '-q')
            git('add', '.')
            git('-c', 'user.name=fixture', '-c', 'user.email=fixture@example.invalid',
                'commit', '--signoff', '-qm', 'Build inputs')
            revision = git('rev-parse', 'HEAD')
            docker = work / 'docker'
            docker.write_text(r"""#!/usr/bin/env python3
import hashlib, json, os, pathlib, sys
args = sys.argv[1:]
with open(os.environ['CALLS'], 'a') as calls:
    print(json.dumps(args), file=calls)
if args[:2] == ['buildx', 'build']:
    profile = args[args.index('--target') + 1]
    metadata = pathlib.Path(args[args.index('--metadata-file') + 1])
    digest = hashlib.sha256(profile.encode()).hexdigest()
    metadata.write_text(json.dumps({'containerimage.digest': 'sha256:' + digest}))
elif args[:2] == ['manifest', 'inspect'] and 'linux-build:' in args[-1]:
    print('manifest unknown', file=sys.stderr)
    sys.exit(1)
elif args[:2] == ['buildx', 'imagetools']:
    profile = 'build' if 'linux-build:' in args[-1] else 'session'
    print('other' if os.environ.get('BAD_MANIFEST') else profile, end='')
elif args[:2] == ['image', 'inspect']:
    print(os.environ['REVISION'])
""")
            docker.chmod(0o700)
            calls = work / 'calls'
            env = dict(os.environ, PATH=str(work) + os.pathsep + os.environ['PATH'],
                       REVISION=revision, CALLS=str(calls))
            output = work / 'receipt.json'
            cmd = ['bash', str(work / BUILDER), revision, str(output)]
            result = subprocess.run(cmd, capture_output=True, text=True, env=env)
            self.assertEqual(result.returncode, 0, result.stderr)
            receipt = json.loads(output.read_text())
            self.assertEqual(receipt['source'], revision)
            recorded = [json.loads(line) for line in calls.read_text().splitlines()]
            pushes = [args[-1] for args in recorded if args[0] == 'push']
            self.assertEqual(len(pushes), 1)
            self.assertIn('linux-build:', pushes[0])
            self.assertEqual([args[-1] for args in recorded if args[0] == 'pull'],
                             [receipt['images'][key] for key in ('session', 'build')])
            before = calls.read_bytes()
            self.assertNotEqual(subprocess.run(cmd, env=env).returncode, 0)
            self.assertEqual(calls.read_bytes(), before)
            calls.unlink()
            output.unlink()
            result = subprocess.run(cmd, env=dict(env, BAD_MANIFEST='yes'),
                                    capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('does not match', result.stderr)
            self.assertNotIn('"push"', calls.read_text())
            self.assertFalse(output.exists())
