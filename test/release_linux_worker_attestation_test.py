"""Controleer de hostgrens en de overdracht van één Linux-workerbewijs."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from scripts import attest_linux_worker as host


ROOT = Path(__file__).resolve().parents[1]
CID = 'a' * 64
IMAGE = 'pawprint.vigilis.online/librekat/ocideck-ci:flutter-3@sha256:' + 'b' * 64


def valid():
    return {
        'Id': CID, 'Config.Image': IMAGE, 'Config.Hostname': 'builder',
        'Name': '/FORGEJO-ACTIONS-TASK-123_WORKFLOW-' + 'e' * 64 + '_JOB-linux-worker',
        'State.Status': 'running', 'State.Pid': 42,
        'HostnamePath': '/var/lib/docker/containers/' + CID + '/hostname',
        'HostsPath': '/var/lib/docker/containers/' + CID + '/hosts',
        'HostConfig.Memory': host.MEMORY, 'HostConfig.NanoCpus': host.NANO_CPUS,
        'HostConfig.CpuPeriod': 0, 'HostConfig.CpuQuota': 0, 'HostConfig.Privileged': False,
        'HostConfig.PidMode': '', 'HostConfig.IpcMode': 'private', 'HostConfig.UTSMode': '',
        'HostConfig.NetworkMode': 'bridge', 'HostConfig.Devices': [], 'HostConfig.CapAdd': None,
        'HostConfig.VolumesFrom': None,
        'Mounts': [{'Type': 'volume', 'Driver': 'local', 'Destination': path}
                   for path in ('/workspace/LibreKAT/Ocideck', '/var/run/act')],
    }


class WorkerTests(unittest.TestCase):
    def check(self, first, final=None, kernel=(False, True)):
        with patch.object(host, 'inspect', side_effect=[first, final or first]), \
                patch.object(host, 'kernel_limits', side_effect=[kernel, (False, True)]):
            return host.check_container(CID, IMAGE)

    @patch.object(host, 'docker')
    def test_only_update_an_unlimited_worker(self, docker):
        self.assertEqual(self.check(valid())['task'], 123)
        docker.assert_not_called()
        first = {**valid(), 'HostConfig.NanoCpus': 0}
        self.check(first, valid(), (True, False))
        docker.assert_called_once_with('update', '--cpus=4', CID)
        with self.assertRaises(ValueError):
            self.check(valid(), {**valid(), 'State.Pid': 43})

    @patch.object(host, 'docker')
    def test_reject_unknown_identity_and_existing_limits_before_update(self, docker):
        for key, value in [
            ('Id', 'b' * 64), ('Config.Image', IMAGE + 'x'),
            ('Name', valid()['Name'] + '-other'), ('State.Status', 'exited'),
            ('HostsPath', '/other'), ('HostConfig.Privileged', True),
            ('HostConfig.IpcMode', 'host'), ('HostConfig.NetworkMode', 'container:other'),
            ('HostConfig.CapAdd', ['SYS_ADMIN']), ('HostConfig.Memory', 4096),
            ('HostConfig.CpuQuota', 100000), ('HostConfig.NanoCpus', 2000000000),
            ('Mounts', [{'Type': 'bind', 'Destination': '/var/run/docker.sock'}]),
            ('Mounts', [{'Type': 'volume', 'Driver': 'local', 'Destination': '/workspace/../run'}]),
        ]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.check({**valid(), 'HostConfig.NanoCpus': 0, key: value}, kernel=(True, False))
        with self.assertRaises(ValueError):
            self.check({**valid(), 'HostConfig.NanoCpus': 0}, kernel=(False, False))
        docker.assert_not_called()
        self.assertNotIn('.Config.Env', host.INSPECT)

    def test_mount_order_may_change_but_volume_identity_must_match(self):
        swapped = valid()
        swapped['Mounts'].reverse()
        self.assertEqual(self.check(valid(), swapped)['task'], 123)
        swapped['Mounts'][0]['Source'] = '/other'
        with self.assertRaises(ValueError):
            self.check(valid(), swapped)

    def test_kernel_belongs_to_inspected_process(self):
        for scope in (CID, 'docker-' + CID + '.scope'):
            with patch.object(Path, 'read_text', side_effect=[
                    '0::/system.slice/' + scope, str(host.MEMORY), '400000 100000']):
                self.assertEqual(host.kernel_limits(42, CID), (False, True))
        with patch.object(Path, 'read_text', return_value='0::/unrelated'), self.assertRaises(ValueError):
            host.kernel_limits(42, CID)

    def test_signed_handoff(self):
        # Alleen een wegwerpsleutel. Geen verbinding met de daemon of Pawprint.
        with tempfile.TemporaryDirectory() as tmp:
            key = Path(tmp) / 'worker.key'
            host.command('openssl', 'genpkey', '-algorithm', 'ED25519', '-out', str(key))
            key.chmod(0o600)
            public = host.command('openssl', 'pkey', '-in', str(key), '-pubout')
            receipt = self.check(valid())
            with patch.object(host, 'check_container', return_value=receipt), \
                    patch.object(host, 'docker') as docker:
                host.attest(CID, IMAGE, key)
            args = docker.call_args
            self.assertEqual(args.args[:4], ('exec', '-i', '--user=0', CID))
            self.assertNotIn(str(key), str(args))
            envelope = args.kwargs['data'].decode()
            result = host.command('node', '-e', '''
                const envelope = JSON.parse(process.argv[2]);
                const data = Buffer.from(envelope.payload, 'base64');
                if (!require('node:crypto').verify(null, data, process.argv[1],
                        Buffer.from(envelope.signature, 'base64'))) process.exit(1);
                process.stdout.write(data);
            ''', '--', public.decode(), envelope)
            self.assertEqual(json.loads(result), receipt)
            key.chmod(0o644)
            with self.assertRaises(ValueError):
                host.sign(receipt, key)

    def test_retry_after_interruption_stops_on_success_or_after_four_attempts(self):
        attempts = {}
        with patch.object(host, 'attest', side_effect=[TimeoutError(), None]) as issue:
            with self.assertRaises(TimeoutError):
                host.poll([CID], attempts, IMAGE, None)
            for _ in range(6):
                host.poll([CID], attempts, IMAGE, None)
            self.assertEqual(issue.call_count, 2)
        host.poll([], attempts, IMAGE, None)
        self.assertEqual(attempts, {})
        with patch.object(host, 'attest', side_effect=TimeoutError()) as issue:
            for _ in range(4):
                with self.assertRaises(TimeoutError):
                    host.poll([CID], attempts, IMAGE, None)
            host.poll([CID], attempts, IMAGE, None)
            self.assertEqual(issue.call_count, 4)

    def test_worker_verifier(self):
        result = subprocess.run(['node', '--test', 'test/release_linux_worker_attestation_test.cjs'],
                                cwd=ROOT, capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
