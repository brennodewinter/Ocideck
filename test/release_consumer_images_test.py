"""Consumer-image contract tests; Docker is replaced, never contacted."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
PROFILES = ('deb', 'rpm', 'tar', 'debian13', 'appimage', 'flatpak')
IMAGE_PROFILES = tuple(profile for profile in PROFILES if profile != 'appimage')


class ConsumerImagesTest(unittest.TestCase):
    def test_flatpak_reuses_the_prepared_image_without_sharing_the_linux_bundle(self):
        workflow = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        build = workflow.split('\n  build:\n', 1)[1]
        image = re.search(r'^      image: (.+)$', build, re.M).group(1)
        self.assertIn('"linux-flatpak"', image)
        self.assertRegex(image, r'/ocideck-release-linux@sha256:[0-9a-f]{64}')
        self.assertIn('EXPECTED_IMAGE: ' + image, build)
        bundle = build.split('- name: Exacte gedeelde Linux-bundelsleutel bepalen', 1)[1]
        self.assertNotIn('linux-flatpak', bundle.split('env:', 1)[0])
        self.assertIn('package_linux.sh --check-flatpak-sources', build)

    def test_published_image_receipt_matches_workflow_and_recipes(self):
        import hashlib
        receipt = json.loads((ROOT / 'scripts/release_consumers/images.json').read_text())
        self.assertEqual(receipt['schema'], 1)
        self.assertEqual(set(receipt['images']), set(PROFILES))
        self.assertRegex(receipt['source'], r'^[0-9a-f]{40}$')
        self.assertRegex(receipt['provenance']['helper_sha256'], r'^[0-9a-f]{64}$')
        workflow = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        for profile in PROFILES:
            with self.subTest(profile=profile):
                section = re.search(r'  consumer-' + profile + r':\n(.*?)(?=\n  [a-z][a-z0-9-]*:|\Z)', workflow, re.S).group(1)
                self.assertIn('image: ' + receipt['images'][profile], section)
                base_profile = 'deb' if profile == 'appimage' else profile
                self.assertEqual(receipt['images'][profile], receipt['images'][base_profile])
                self.assertRegex(receipt['images'][profile],
                                 rf'^pawprint\.vigilis\.online/librekat/ocideck-consumer-{base_profile}@sha256:[0-9a-f]{{64}}$')
                recipe = (ROOT / 'scripts/release_consumers' / (base_profile + '.Dockerfile')).read_bytes()
                self.assertEqual(hashlib.sha256(recipe).hexdigest(), receipt['provenance']['recipes_sha256'][base_profile])
                self.assertNotIn('Node voor de artefactactie', section)
                if profile == 'flatpak':
                    self.assertIn('flatpak --system install -y --noninteractive --no-deps --no-related --bundle', section)
                    self.assertIn('FILES.sha256', section)
                    self.assertIn('components.cdx.json', section)
                else:
                    self.assertIn(f'probe_linux_package.sh {profile}', section)

    def test_pinned_bases_and_captured_tool_versions(self):
        for profile in IMAGE_PROFILES:
            with self.subTest(profile=profile):
                text = (ROOT / 'scripts/release_consumers' / (profile + '.Dockerfile')).read_text()
                self.assertRegex(text, r'FROM [^\n]+@sha256:[0-9a-f]{64}\n')
                self.assertIn('packages.txt', text)
                self.assertIn('SOURCE_REVISION', text)
                self.assertNotIn('--no-gpg-verify', text)
        for profile in ('deb', 'rpm'):
            text = (ROOT / 'scripts/release_consumers' / (profile + '.Dockerfile')).read_text()
            for library in ('libgtk', 'libsecret', 'libayatana', 'libpulse'):
                self.assertNotIn(library, text)
        flatpak = (ROOT / 'scripts/release_consumers/flatpak.Dockerfile').read_text()
        self.assertIn('org.gnome.Platform/x86_64/50', flatpak)
        self.assertIn('--show-commit', flatpak)

    def test_image_probe_rejects_corrupt_bytes_before_docker_and_preserves_checks(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            artifact = directory / 'archive'
            artifact.write_bytes(b'existing verified fixture')
            docker = directory / 'docker'
            calls = directory / 'calls'
            docker.write_text('#!/bin/sh\ncase " $* " in *" --interactive "*) cat > "$DOCKER_CALLS";; *) exit 0;; esac\n')
            docker.chmod(0o700)
            env = dict(os.environ, PATH=str(directory) + os.pathsep + os.environ['PATH'], DOCKER_CALLS=str(calls))
            command = ['bash', str(ROOT / 'scripts/probe_release_consumer_image.sh'), 'deb',
                       'registry.invalid/consumer@sha256:' + 'a' * 64, '9.9.9', str(artifact), '0' * 64]
            result = subprocess.run(command, env=env, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(calls.exists())
            import hashlib
            command[-1] = hashlib.sha256(artifact.read_bytes()).hexdigest()
            result = subprocess.run(command, env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            probe = calls.read_text()
            self.assertLess(probe.index('ldconfig -p'), probe.index('probe_linux_package.sh'))
            self.assertIn('--no-deps --no-related --bundle', probe)
            self.assertIn('FILES.sha256', probe)

    def test_debian13_uses_existing_builder_without_other_format_builds(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            (directory / 'scripts').mkdir()
            (directory / 'bin').mkdir()
            (directory / 'pubspec.yaml').write_text('version: 9.9.9+1\n')
            sha = 'b' * 40
            builder = directory / 'scripts/build_debian13_release.sh'
            builder.write_text('#!/bin/sh\nset -eu\nmkdir dist\nprintf "%s" "$1" > dist/debian13-called\n')
            builder.chmod(0o700)
            git = directory / 'bin/git'
            git.write_text('#!/bin/sh\ncase "$1" in rev-parse) echo ' + sha
                           + ';; -c) printf "%s\\t%s\\n" "' + sha + '" "$8";; *) exit 2;; esac\n')
            git.chmod(0o700)
            env = dict(os.environ, PATH=str(directory / 'bin') + os.pathsep + os.environ['PATH'])
            command = ['bash', str(ROOT / 'scripts/build_release_channel.sh'), 'v9.9.9', sha,
                       'codex/release-candidate-v9.9.9-' + sha, 'linux-debian13']
            result = subprocess.run(command, cwd=directory, env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual((directory / 'dist/debian13-called').read_text(), '9.9.9')
            repeated = subprocess.run(command, cwd=directory, env=env, capture_output=True, text=True)
            self.assertNotEqual(repeated.returncode, 0)
            self.assertIn('dist moet afwezig', repeated.stderr)

    def test_build_receipt_contains_registry_readback_digests(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            docker = directory / 'docker'
            docker.write_text('''#!/usr/bin/env python3
import json,os,sys,pathlib
if sys.argv[1]=='push' and not pathlib.Path(os.environ['MUTATE_MARKER']).exists():
 pathlib.Path(os.environ['MUTATE_RECIPE']).write_text('# MUTATED AFTER SOURCE CHECK\\n')
 pathlib.Path(os.environ['MUTATE_MARKER']).touch()
if sys.argv[1]=='build':
 context=pathlib.Path(sys.argv[-1])
 assert 'MUTATED' not in (context/'rpm.Dockerfile').read_text()
with open(os.environ['DOCKER_CALLS'],'a') as f:f.write(json.dumps(sys.argv[1:])+'\\n')
if sys.argv[1:3]==['image','inspect']:
 print(json.dumps([sys.argv[3].rsplit(':',1)[0]+'@sha256:'+'a'*64]))
''')
            docker.chmod(0o700)
            calls = directory / 'calls'
            output = directory / 'images.json'
            env = dict(os.environ, PATH=str(directory) + os.pathsep + os.environ['PATH'], DOCKER_CALLS=str(calls))
            source = directory / 'source'
            (source / 'scripts').mkdir(parents=True)
            shutil.copyfile(ROOT / 'scripts/build_release_consumer_images.sh', source / 'scripts/build_release_consumer_images.sh')
            shutil.copytree(ROOT / 'scripts/release_consumers', source / 'scripts/release_consumers')
            def git(*args):
                return subprocess.check_output(['git', '-C', str(source), *args], stderr=subprocess.DEVNULL, text=True).strip()
            git('init', '-q')
            git('add', '.')
            git('-c', 'user.name=fixture', '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', 'verified source')
            revision = git('rev-parse', 'HEAD')
            env.update(MUTATE_RECIPE=str(source / 'scripts/release_consumers/rpm.Dockerfile'), MUTATE_MARKER=str(directory / 'mutated'))
            command = ['bash', str(source / 'scripts/build_release_consumer_images.sh'), 'registry.invalid/test', revision, str(output)]
            result = subprocess.run(command, env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            receipt = json.loads(output.read_text())
            self.assertEqual(set(receipt['images']), set(PROFILES))
            self.assertEqual(receipt['images']['appimage'], receipt['images']['deb'])
            self.assertTrue(all(re.fullmatch(r'registry.invalid/test/ocideck-consumer-[a-z0-9]+@sha256:a{64}', image) for image in receipt['images'].values()))
            self.assertEqual(receipt['source'], revision)
            self.assertIn('MUTATED', (source / 'scripts/release_consumers/rpm.Dockerfile').read_text())
            git('checkout', '--', 'scripts/release_consumers/rpm.Dockerfile')
            recorded = [json.loads(line) for line in calls.read_text().splitlines()]
            self.assertEqual(sum(call[0] == 'push' for call in recorded), len(IMAGE_PROFILES))
            for call in recorded:
                if call[0] == 'build':
                    self.assertIn('--cpu-quota', call)
                    self.assertEqual(call[call.index('--cpu-quota') + 1], '200000')
                    self.assertEqual(call[call.index('--memory') + 1], '4g')
            before = calls.read_bytes()
            self.assertNotEqual(subprocess.run(command, env=env, capture_output=True).returncode, 0)
            self.assertEqual(calls.read_bytes(), before)
            output.unlink()
            command[-2] = 'b' * 40
            self.assertNotEqual(subprocess.run(command, env=env, capture_output=True).returncode, 0)
            command[-2] = revision
            recipe = source / 'scripts/release_consumers/deb.Dockerfile'
            recipe.write_text(recipe.read_text() + '\n# modified context\n')
            self.assertNotEqual(subprocess.run(command, env=env, capture_output=True).returncode, 0)
            git('checkout', '--', 'scripts/release_consumers/deb.Dockerfile')
            (source / 'scripts/release_consumers/untracked').write_text('extra input')
            self.assertNotEqual(subprocess.run(command, env=env, capture_output=True).returncode, 0)
            (source / 'scripts/release_consumers/untracked').unlink()
            (source / '.git/info/exclude').write_text('scripts/release_consumers/ignored\n')
            (source / 'scripts/release_consumers/ignored').write_text('hidden Docker context input')
            self.assertNotEqual(subprocess.run(command, env=env, capture_output=True).returncode, 0)
            self.assertFalse(output.exists())
            self.assertEqual(calls.read_bytes(), before)



if __name__ == '__main__':
    unittest.main()
