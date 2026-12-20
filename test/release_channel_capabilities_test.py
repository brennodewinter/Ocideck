"""Phase-scoped readiness and bounded factual progress, without network mutations."""
import sys
import re
from pathlib import Path
from unittest import TestCase, main
from unittest.mock import patch
from types import SimpleNamespace
import tempfile
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tool'))
import release_channel_capabilities as subject


class CapabilitiesTest(TestCase):
    def api(self, channel='linux-rpm', secrets=()):
        wanted = {'channel': channel, 'source': 'a' * 40, 'frozen_ref': 'frozen'}
        responses = {'': {'permissions': {'push': True}},
                     '/actions/runners?visible=true&limit=100&page=1': [{'status': 'active', 'labels': ['docker:docker://pinned']}],
                     '/actions/secrets?page=1&limit=100': [{'name': name} for name in secrets],
                     '/git/refs/heads/frozen': {'object': {'sha': 'a' * 40}}}
        return SimpleNamespace(get=lambda path: responses[path]), wanted

    def test_linux_needs_no_windows_or_mac_credentials(self):
        api, wanted = self.api()
        self.assertTrue(subject.inspect(api, wanted)['ready'])

    def test_serial_slot_is_reserved_for_short_native_checks(self):
        serial = {'status': 'idle', 'labels': ['linux-serial:docker://pinned']}
        api = SimpleNamespace(get=lambda _: [{'status': 'active', 'labels': ['docker']}, serial])
        for channel in ('linux-tar', 'linux-deb', 'linux-rpm', 'linux-flatpak', 'linux-appimage',
                        'linux-debian13', 'web', 'windows'):
            with self.subTest(channel=channel):
                self.assertEqual(subject.verification_runner(api, channel), 'docker')
        for state, native_label in [('idle', 'linux-serial'), ('active', 'docker')]:
            with self.subTest(state=state):
                serial['status'] = state
                self.assertEqual(subject.verification_runner(api, 'macos'), native_label)
                self.assertEqual(subject.verification_runner(api, 'windows', continuation=True), native_label)

    def test_dedicated_appimage_runner_even_when_active_and_serial_is_idle(self):
        for state in ('idle', 'active'):
            for label in ('ocideck-appimage', 'ocideck-appimage:docker://pinned'):
                with self.subTest(state=state, label=label):
                    api = SimpleNamespace(get=lambda _: [
                        {'status': 'idle', 'labels': ['linux-serial']},
                        {'status': state, 'labels': [label]}])
                    self.assertEqual(subject.verification_runner(api, 'linux-appimage'), 'ocideck-appimage')
                    for channel in ('linux-tar', 'linux-deb', 'linux-rpm', 'linux-debian13',
                                    'linux-flatpak', 'web', 'windows'):
                        self.assertEqual(subject.verification_runner(api, channel), 'docker')
                    self.assertEqual(subject.verification_runner(api, 'macos'), 'linux-serial')

    def test_appimage_falls_back_to_docker_before_dispatch_for_uncertain_inventory(self):
        runner = {'status': 'idle', 'labels': ['ocideck-appimage']}
        serial = {'status': 'idle', 'labels': ['linux-serial']}
        for inventory in ([serial], [dict(runner, status='offline'), serial],
                          [dict(runner, labels=['ocideck-appimage-copy'])],
                          [dict(runner, labels=['ocideck-appimage:host'])],
                          [dict(runner, labels=['ocideck-appimage', 'docker'])],
                          [runner, runner], [runner] + [serial] * 99):
            with self.subTest(inventory=inventory):
                api = SimpleNamespace(get=lambda _: inventory)
                self.assertEqual(subject.verification_runner(api, 'linux-appimage'), 'docker')

    def test_appimage_runner_is_limited_to_its_probe_and_evidence(self):
        root = Path(__file__).resolve().parents[1]
        text = (root / '.forgejo/workflows/release-channel.yml').read_text()
        self.assertIn('options: [docker, linux-serial, ocideck-appimage]\n        default: docker', text)
        jobs = dict(re.findall(r'^  ([a-z0-9-]+):\n(.*?)(?=^  [a-z0-9-]+:\n|\Z)',
                               text.split('\njobs:\n', 1)[1], re.M | re.S))
        selected = {name: re.search(r'^    runs-on: (.+)$', job, re.M).group(1)
                    for name, job in jobs.items() if 'ocideck-appimage' in job}
        route = ("inputs.channel == 'linux-appimage' && "
                 "inputs.verification_runner == 'ocideck-appimage' && 'ocideck-appimage'")
        fallback = ("github.repository == 'LibreKAT/Ocideck' && vars.OCIDECK_RELEASE_POOL == 'enabled' "
                    "&& 'ocideck-release-pool' || 'docker' }}")
        self.assertEqual(text.count(fallback), 8)
        # Keep the shared Linux bundle cache and Debian 13 builder on their
        # own Docker daemon. An isolated slot has no Docker API in the job.
        self.assertIn("|| inputs.channel == 'web' && " + fallback, jobs['build'])
        self.assertIn('runs-on: ocideck-macos-release-local', text)
        self.assertEqual(selected, {
            'consumer-appimage': "${{ " + route + " || " + fallback,
            'evidence': "${{ " + route + " || inputs.channel != 'linux-appimage' && "
                        "inputs.verification_runner == 'linux-serial' && 'linux-serial' || " + fallback,
        })
        self.assertIn("needs.consumer-appimage.result == 'success'", jobs['evidence'])
        self.assertIn('bash controller/scripts/probe_linux_package.sh appimage ', jobs['consumer-appimage'])

    def test_unavailable_serial_runner_leaves_release_verification_on_docker(self):
        for inventory in (None, [], [{'status': 'idle', 'labels': ['linux-serial-copy']}],
                          [{'status': 'offline', 'labels': ['linux-serial']}],
                          [{'status': 'idle', 'labels': ['linux-serial']}] * 100,
                          [{'status': 'idle', 'labels': None}],
                          [{'status': 'idle', 'labels': {'linux-serial': 'invalid'}}],
                          [{'status': 'idle', 'labels': [True]}]):
            with self.subTest(inventory=inventory):
                api = SimpleNamespace(get=lambda _: inventory)
                self.assertEqual(subject.verification_runner(api, 'linux-appimage'), 'docker')
                self.assertEqual(subject.verification_runner(api, 'macos'), 'docker')
                self.assertEqual(subject.verification_runner(api, 'windows', continuation=True), 'docker')
        api = SimpleNamespace(get=lambda _: (_ for _ in ()).throw(OSError('unreachable')))
        self.assertEqual(subject.verification_runner(api, 'linux-appimage'), 'docker')

    def test_mac_requires_local_signing_runner_instead_of_other_laptop(self):
        api, wanted = self.api('macos')
        original = api.get
        inventory = '/actions/runners?visible=true&limit=100&page=1'
        api.get = lambda path: [{'status': 'idle', 'labels': ['macos', 'ocideck-macos-arm64']}] if path == inventory else original(path)
        self.assertEqual(subject.inspect(api, wanted)['blockers'],
                         ['no online runner with label ocideck-macos-release-local'])
        api.get = lambda path: [{'status': 'idle', 'labels': ['ocideck-macos-release-local:host']}] if path == inventory else original(path)
        self.assertTrue(subject.inspect(api, wanted)['ready'])

    def test_both_mac_release_routes_select_the_capability_runner(self):
        root = Path(__file__).resolve().parents[1]
        for name, job in [('release.yml', 'gate'), ('release.yml', 'macos'), ('release-channel.yml', 'build-macos'),
                          ('macos-signing-preflight.yml', 'signing')]:
            text = (root / '.forgejo/workflows' / name).read_text()
            section = re.split(r'\n  [^ \n]', text.split('\n  ' + job + ':\n', 1)[1], maxsplit=1)[0]
            self.assertIn('    runs-on: ocideck-macos-release-local', section)

    def test_windows_missing_secret_blocks(self):
        api, wanted = self.api('windows')
        self.assertEqual(subject.inspect(api, wanted)['blockers'], ['missing repository secret GH_DISPATCH_TOKEN'])

    def test_unknown_metadata_blocks(self):
        api, wanted = self.api()
        api.get = lambda _: (_ for _ in ()).throw(OSError('unreachable'))
        self.assertFalse(subject.inspect(api, wanted)['ready'])

    def test_asset_publish_needs_no_build_runner_or_github_secret(self):
        api, wanted = self.api('windows')
        original = api.get
        api.get = lambda path: self.fail('irrelevant prerequisite queried') if '/actions/' in path else original(path)
        self.assertTrue(subject.inspect(api, wanted, 'assets')['ready'])

    def test_website_requires_only_selected_deploy_credentials(self):
        api, wanted = self.api()
        result = subject.inspect(api, wanted, 'website')
        self.assertEqual(result['required_secret_names'], ['WEBSITE_REPO_KEY_V1', 'WEBSITE_REPO_KNOWN_HOSTS_V1'])
        self.assertFalse(result['ready'])

    def test_website_reserves_its_own_runner_even_when_docker_is_idle(self):
        api, wanted = self.api(secrets=['WEBSITE_REPO_KEY_V1', 'WEBSITE_REPO_KNOWN_HOSTS_V1'])
        self.assertFalse(subject.inspect(api, wanted, 'website')['ready'])
        api.get('/actions/runners?visible=true&limit=100&page=1').append(
            {'status': 'idle', 'labels': ['ocideck-publication:docker://pinned']})
        self.assertTrue(subject.inspect(api, wanted, 'website')['ready'])

    def test_first_error_is_found_before_long_successful_tail(self):
        self.assertEqual(subject.first_failure('before\n::error::first\n' + 'ok\n' * 10000)['line'], 2)
        self.assertEqual(subject.first_failure('2026-11-03T17:29:35Z Traceback (most recent call last):\n' + 'cleanup\n' * 10000)['line'], 1)

    def test_missing_times_are_unknown_not_zero(self):
        self.assertIsNone(subject.timing({})['queue_seconds'])
        self.assertEqual(subject.timing({'created': '2026-11-03T10:00:00Z', 'started': '2026-11-03T10:00:02Z'})['queue_seconds'], 2)

    def test_phase_wall_time_preserves_original_start_and_unknown_wait(self):
        events = [{'phase': 'build', 'state': 'started', 'at': '2026-11-03T10:00:00+00:00'},
                  {'phase': 'build', 'state': 'failed', 'at': '2026-11-03T10:02:00+00:00'},
                  {'phase': 'build', 'state': 'started', 'at': '2026-11-03T11:00:00+00:00'}]
        value = subject.history_timing(events)
        self.assertEqual(value['original_start'], events[0]['at'])
        self.assertEqual(value['phases'][0]['wall_seconds'], 120)
        self.assertEqual(value['phases'][0]['state'], 'failed')
        self.assertIsNone(value['phases'][1]['wall_seconds'])
        self.assertIsNone(value['manual_wait_seconds'])
        self.assertIsNone(value['active_machine_seconds'])

    def test_space_and_symlink_rejected_before_writing(self):
        with tempfile.TemporaryDirectory() as directory:
            directory = str(Path(directory).resolve())
            path = Path(directory) / 'not-created'
            with patch.object(subject.shutil, 'disk_usage', return_value=SimpleNamespace(free=1)):
                with self.assertRaisesRegex(ValueError, 'insufficient'):
                    subject.require_space(path, 100)
            self.assertFalse(path.exists())
            link = Path(directory) / 'link'
            link.symlink_to(directory)
            with self.assertRaisesRegex(ValueError, 'symlink'):
                subject.require_space(link / 'child', 1)


if __name__ == '__main__':
    main()
