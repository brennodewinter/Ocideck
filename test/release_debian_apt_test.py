"""Public APT proof and publication recovery, using local fixtures only."""
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tool'))
import release_apt_control as control
import release_debian_apt as apt

DEB = b'public sealed deb bytes'
SHA = sha256(DEB).hexdigest()
SOURCE = 'a' * 40
NAME = 'ocideck-linux-amd64-1.2.3.deb'
FILE = 'pool/stable/main/ocideck_1.2.3_amd64.deb'
ROW = f"""Package: ocideck
Architecture: amd64
Version: 1.2.3
Description: A package
 wrapped description
Filename: {FILE}
SHA256: {SHA}
Size: {len(DEB)}
"""


def signed_index(packages):
    return f"""Suite: stable
Codename: stable
Components: main
Architectures: amd64
SHA256:
 {sha256(packages).hexdigest()} {len(packages)} main/binary-amd64/Packages
"""


class AptTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()
        self.package = self.work / NAME
        self.package.write_bytes(DEB)
        self.proof = dict(channel='linux-deb', tag='v1.2.3', version='1.2.3',
                          source=SOURCE, controller_sha='d' * 40, schema=1, run_id='11', files={NAME: SHA})
        self.manifest = json.dumps(self.proof).encode()
        self.manifest_sha = sha256(self.manifest).hexdigest()

    def test_exact_package_only(self):
        def read(row):
            payload = row.encode()
            return apt.index_entry(signed_index(payload), payload, '1.2.3', SHA, len(DEB))
        self.assertEqual(read(ROW), FILE)
        self.assertIsNone(read(ROW.replace('1.2.3', '1.2.30')))
        for bad in (ROW + '\n' + ROW, ROW + 'sha256: ' + SHA,
                    ROW.replace(SHA, 'b' * 64), ROW.replace('amd64', 'arm64'),
                    ROW.replace('main/', 'other/'), ROW.replace('Size: ', 'Size: 1')):
            with self.subTest(row=bad), self.assertRaises(ValueError):
                read(bad)
        release = signed_index(ROW.encode())
        for bad in (release.replace('stable', 'testing'), release.replace('main', 'x'),
                    release.replace('amd64', 'all'), release.replace('SHA256', 'SHA1'),
                    release.replace(sha256(ROW.encode()).hexdigest(), '0' * 64)):
            with self.assertRaises(ValueError):
                apt.index_entry(bad, ROW.encode(), '1.2.3', SHA, len(DEB))

    def test_signature_fingerprint_and_authenticated_plaintext(self):
        for result, fingerprint in ((1, apt.FINGERPRINT), (0, '0' * 40), (0, apt.FINGERPRINT)):
            with self.subTest(result=result, fingerprint=fingerprint), patch.object(apt, 'download'), \
                 patch.object(apt.subprocess, 'run', side_effect=[
                    Mock(returncode=0), Mock(returncode=result, stdout=b'authenticated data',
                                            stderr=(b'[GNUPG:] NOTATION_DATA IN$C?B\xed\xd8%18\xa8^\xd3\n'
                                                    + f'[GNUPG:] VALIDSIG {fingerprint} ... {fingerprint}\n'.encode()))]):
                if result or fingerprint != apt.FINGERPRINT:
                    with self.assertRaisesRegex(ValueError, 'signature'):
                        apt.authenticated_release(self.work)
                else:
                    self.assertEqual(apt.authenticated_release(self.work), 'authenticated data')

    def test_release_signature_source_manifest_and_public_bytes(self):
        assets = {'metadata': json.dumps({'tag_name': 'v1.2.3', 'commit': {'sha': SOURCE},
                                          'draft': False, 'prerelease': False}).encode(),
                  'channel-manifest-linux-deb.json': self.manifest,
                  'SHA256SUMS.linux-deb': f'{SHA}  {NAME}\n'.encode(), NAME: DEB}
        for change in (None, 'metadata', 'channel-manifest-linux-deb.json', 'SHA256SUMS.linux-deb', NAME, 'minisign'):
            def download(url, target, _limit):
                self.assertTrue(url.startswith(apt.HOST + '/'))
                target.write_bytes(b'{}' if change == target.name else assets.get(target.name, b'sig'))
            with self.subTest(change=change), patch.object(apt, 'download', download), \
                 patch.object(apt.subprocess, 'run', return_value=Mock(returncode=int(change == 'minisign'))):
                if change is not None:
                    with self.assertRaises(ValueError):
                        apt.verified_package(self.work, 'v1.2.3', SOURCE, self.manifest_sha)
                else:
                    self.assertEqual(apt.verified_package(self.work, 'v1.2.3', SOURCE, self.manifest_sha),
                                     (self.package, '1.2.3', SHA))

    def test_one_upload_even_if_response_lost_and_no_success_without_signed_readback(self):
        for initial, final, code, success in ((True, True, 0, True), (False, True, 1, True),
                                              (False, False, 0, False), (False, False, 1, False)):
            with self.subTest(initial=initial, final=final, code=code), \
                 patch.object(apt, 'verified_package', return_value=(self.package, '1.2.3', SHA)), \
                 patch.object(apt, 'registry_contains', side_effect=[initial] + [final] * 5), \
                 patch.object(apt.time, 'sleep'), patch.object(apt.subprocess, 'run', return_value=Mock(returncode=code)) as put:
                args = ('package-only-fixture', self.work, 'v1.2.3', SOURCE, self.manifest_sha)
                if success:
                    apt.publish(*args)
                else:
                    with self.assertRaisesRegex(ValueError, 'signed APT'):
                        apt.publish(*args)
                self.assertEqual(put.call_count, int(not initial))
                if not initial:
                    self.assertNotIn(args[0], put.call_args.args[0])
                    env = put.call_args.kwargs['env']
                    self.assertNotIn('FORGEJO_TOKEN', env)
                    self.assertEqual(env['EXPECTED_DEB_SHA256'], SHA)
                    self.assertEqual(env['EXPECTED_DEB_VERSION'], '1.2.3')

    def test_wrong_version_or_digest_stops_before_put(self):
        script = ROOT / 'scripts/publish_debian_package.sh'
        for name, text in {
            'dpkg-deb': 'case "$3" in Package) echo ocideck;; Architecture) echo amd64;; Version) echo 1.2.3;; esac',
            'sha256sum': 'echo ' + SHA,
            'curl': 'echo invoked > "$MARKER"; printf 201',
        }.items():
            command = self.work / name
            command.write_text('#!/bin/sh\n' + text)
            command.chmod(0o700)
        marker = self.work / 'put'
        for version, digest in [('1.2.4', SHA), ('1.2.3', '0' * 64), ('1.2.3', SHA)]:
            env = dict(PATH=f'{self.work}:/bin:/usr/bin', PACKAGE_TOKEN='package-only-fixture',
                       MARKER=str(marker), EXPECTED_DEB_VERSION=version, EXPECTED_DEB_SHA256=digest)
            result = subprocess.run(['bash', script, self.package], env=env, capture_output=True, timeout=15)
            self.assertEqual(result.returncode == 0, version == '1.2.3' and digest == SHA)
            self.assertEqual(marker.exists(), result.returncode == 0)

    def test_dispatch_reconciles_lost_response_and_failed_job_without_second_post(self):
        (self.work / 'dist').mkdir()
        self.package.rename(self.work / 'dist' / NAME)
        (self.work / 'evidence').mkdir()
        (self.work / 'evidence' / 'channel-manifest-linux-deb.json').write_bytes(self.manifest)
        args = SimpleNamespace(verify_only=False, tag='v1.2.3', sha=SOURCE)
        post = Mock(side_effect=ValueError('lost response'))
        main = 'e' * 40
        status = 'failure'

        def data(path):
            inputs = post.call_args.kwargs['payload']['inputs']
            self.assertEqual(inputs['manifest_sha256'], self.manifest_sha)
            self.assertEqual(inputs['source_sha'], SOURCE)
            self.assertEqual(inputs['publisher_sha'], main)
            if path.endswith('/jobs'):
                return [{'name': 'publish-apt', 'status': 'success'}]
            if path.startswith('/actions/runs?'):
                return {'workflow_runs': [{'id': 42}]}
            self.assertEqual(path, '/actions/runs/42')
            return {'id': 42, 'commit_sha': main, 'event_payload': json.dumps({'inputs': inputs}),
                    'trigger_event': 'workflow_dispatch', 'prettyref': 'main',
                    'workflow_id': 'publish-apt.yml', 'status': status}

        with patch.object(control, 'reviewed_main', return_value=main), \
             patch.object(control, 'registry_contains', side_effect=[False, False, False, False, True, True, False]):
            with self.assertRaisesRegex(ValueError, 'run 42'):
                control.ensure(args, self.proof, self.work, data, post)
            status = 'success'
            with self.assertRaisesRegex(ValueError, 'missing'):
                control.ensure(args, self.proof, self.work, data, post)
            control.ensure(args, self.proof, self.work, data, post)
            control.ensure(args, self.proof, self.work, data, post)
            args.verify_only = True
            with self.assertRaisesRegex(ValueError, 'does not contain'):
                control.ensure(args, self.proof, self.work, data, post)
            post.assert_called_once()
            self.assertEqual(post.call_args.args[0], '/actions/workflows/publish-apt.yml/dispatches')

    def test_retry_only_after_explicit_refusal_or_skipped_job_on_advanced_main(self):
        (self.work / 'dist').mkdir()
        self.package.rename(self.work / 'dist' / NAME)
        (self.work / 'evidence').mkdir()
        (self.work / 'evidence' / 'channel-manifest-linux-deb.json').write_bytes(self.manifest)
        args = SimpleNamespace(verify_only=False, tag='v1.2.3', sha=SOURCE)
        post = Mock(side_effect=[control.DispatchNotStarted('HTTP 403'), None, None])
        main = 'e' * 40
        advanced = 'f' * 40
        task = 0

        def data(path):
            inputs = post.call_args.kwargs['payload']['inputs']
            if path.startswith('/actions/runs?'):
                self.assertNotIn('head_sha=', path)
                return {'workflow_runs': [{'id': 42}]}
            if path.endswith('/jobs'):
                return [{'name': 'publish-apt', 'status': 'skipped', 'task_id': task}]
            return {'id': 42, 'commit_sha': advanced, 'event_payload': json.dumps({'inputs': inputs}),
                    'trigger_event': 'workflow_dispatch', 'prettyref': 'main',
                    'workflow_id': 'publish-apt.yml', 'status': 'success'}

        with patch.object(control, 'reviewed_main', return_value=main), \
                patch.object(control, 'registry_contains', return_value=False):
            for message in ('HTTP 403', 'main moved'):
                with self.assertRaisesRegex(ValueError, message):
                    control.ensure(args, self.proof, self.work, data, post)
                self.assertFalse((self.work / 'apt-dispatch.json').exists())
            self.assertEqual(len(list(self.work.glob('apt-not-started-*.json'))), 2)
            task = 124
            for _ in range(2):
                with self.assertRaisesRegex(ValueError, 'source differs'):
                    control.ensure(args, self.proof, self.work, data, post)
                self.assertTrue((self.work / 'apt-dispatch.json').is_file())
            self.assertEqual(post.call_count, 3)

    def test_separate_main_only_workflow_holds_package_credential(self):
        workflow = (ROOT / '.forgejo/workflows/publish-apt.yml').read_text()
        self.assertIn('runs-on: ocideck-publication', workflow)
        self.assertIn("github.ref == 'refs/heads/main' && github.sha == inputs.publisher_sha", workflow)
        self.assertIn('PACKAGE_TOKEN: ${{ secrets.CI_IMAGE_TOKEN }}', workflow)
        self.assertIn('persist-credentials: false', workflow)
        self.assertNotIn('CI_IMAGE_TOKEN', (ROOT / '.forgejo/workflows/release-channel.yml').read_text())
