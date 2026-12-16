#!/usr/bin/env python3
"""Geef de geïsoleerde Linux-worker in de runner-VM één getekend resourcebewijs."""
import argparse
import base64
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tempfile
import time


IMAGE = re.compile(r'pawprint\.vigilis\.online/librekat/ocideck-ci(?::[A-Za-z0-9._-]+)?@sha256:[a-f0-9]{64}')
NAME = re.compile(r'/FORGEJO-ACTIONS-TASK-([1-9]\d*)_WORKFLOW-[a-f0-9]{64}_JOB-linux-worker')
MEMORY = 8 * 1024**3
NANO_CPUS = 4_000_000_000
# Geen Config.Env, opdrachtregel, omgevingsvariabelen of volledige inspectie uitlezen.
FIELDS = ('Id', 'Name', 'State.Status', 'State.Pid', 'Config.Image', 'Config.Hostname',
          'HostnamePath', 'HostsPath', 'HostConfig.Memory', 'HostConfig.NanoCpus',
          'HostConfig.CpuPeriod', 'HostConfig.CpuQuota', 'HostConfig.Privileged',
          'HostConfig.PidMode', 'HostConfig.IpcMode', 'HostConfig.UTSMode',
          'HostConfig.NetworkMode', 'HostConfig.Devices', 'HostConfig.CapAdd',
          'HostConfig.VolumesFrom', 'Mounts')
INSPECT = '\n'.join('{{json .' + field + '}}' for field in FIELDS)
INSTALL = """
umask 077
file=$(mktemp /run/.ocideck-worker.XXXXXXXX)
trap 'rm -f -- "$file"' EXIT
cat > "$file"
ln -T "$file" /run/ocideck-linux-worker.json
"""


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def command(*args, data=b''):
    return subprocess.run(args, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          check=True, timeout=15).stdout


def docker(*args, data=b''):
    return command('docker', '--host=unix:///var/run/docker.sock', *args, data=data)


def inspect(cid):
    lines = docker('inspect', '--type=container', '--format', INSPECT, cid).splitlines()
    require(len(lines) == len(FIELDS), 'inspectie')
    return dict(zip(FIELDS, map(json.loads, lines)))


def identity(info, cid, image):
    name = NAME.fullmatch(info['Name'])
    require(name and info['Id'] == cid and info['State.Status'] == 'running'
            and info['Config.Image'] == image and info['Config.Hostname'], 'identiteit')
    for key in ('Hostname', 'Hosts'):
        require(info[key + 'Path'].endswith('/containers/' + cid + '/' + key.lower()), 'mount')
    require(info['HostConfig.Privileged'] is False
            and not any(info['HostConfig.' + k] for k in ('Devices', 'CapAdd', 'VolumesFrom'))
            and all(info['HostConfig.' + k] in ('', 'private', 'shareable')
                    for k in ('PidMode', 'IpcMode', 'UTSMode'))
            and info['HostConfig.NetworkMode'] not in ('', 'host', 'none')
            and not info['HostConfig.NetworkMode'].startswith('container:'), 'isolatie')
    for mount in info['Mounts']:
        require(mount['Type'] == 'volume' and mount['Driver'] == 'local'
                and any(Path(mount['Destination']).is_relative_to(root)
                        for root in ('/workspace', '/var/run/act'))
                and '..' not in Path(mount['Destination']).parts, 'volume')
    require(info['HostConfig.Memory'] == MEMORY and info['HostConfig.CpuPeriod'] == 0
            and info['HostConfig.CpuQuota'] == 0, 'resourcebeleid')
    return int(name[1])


def kernel_limits(pid, cid):
    # Lees de cgroup van het echte containerproces vanaf de VM, buiten de job.
    lines = Path(f'/proc/{pid}/cgroup').read_text().splitlines()
    paths = [line[3:] for line in lines if line.startswith('0::/')]
    require(len(paths) == 1 and '..' not in Path(paths[0]).parts
            and Path(paths[0]).name in (cid, f'docker-{cid}.scope'), 'cgroup')
    root = Path('/sys/fs/cgroup') / paths[0].lstrip('/')
    require((root / 'memory.max').read_text().strip() == str(MEMORY), 'memory.max')
    quota, period = (root / 'cpu.max').read_text().split()
    require(int(period) > 0, 'cpu.max')
    return quota == 'max', quota == str(4 * int(period))


def check_container(cid, image):
    require(re.fullmatch('[a-f0-9]{64}', cid) and IMAGE.fullmatch(image), 'invoer')
    before = inspect(cid)
    task = identity(before, cid, image)
    unlimited, four = kernel_limits(before['State.Pid'], cid)
    if before['HostConfig.NanoCpus'] == 0 and unlimited:
        # Runner 13.2 kan --cpus verliezen. Verruim nooit een bestaande grens.
        docker('update', '--cpus=4', cid)
    else:
        require(before['HostConfig.NanoCpus'] == NANO_CPUS and four, 'bestaande CPU-grens')
    after = inspect(cid)
    # Docker levert volumes in willekeurige volgorde. Vergelijk elk volledig
    # volume en blijf wijzigingen van bron, type of bestemming afwijzen.
    for snapshot in (before, after):
        snapshot['Mounts'] = sorted(snapshot['Mounts'], key=lambda m: m['Destination'])
    require(after == {**before, 'HostConfig.NanoCpus': NANO_CPUS}
            and kernel_limits(after['State.Pid'], cid)[1], 'hercontrole')
    return dict(schema='ocideck-linux-worker-v1', container=cid, hostname=after['Config.Hostname'],
                task=task, image=image, cpus=4, memory_bytes=MEMORY, isolated=True,
                issued=int(time.time()))


def sign(receipt, key):
    info = key.lstat()
    require(stat.S_ISREG(info.st_mode) and info.st_uid == os.geteuid()
            and info.st_mode & 0o077 == 0, 'sleutelrechten')
    payload = json.dumps(receipt, sort_keys=True, separators=(',', ':')).encode()
    # OpenSSL pkeyutl vereist voor Ed25519 een bestand met bekende lengte.
    with tempfile.NamedTemporaryFile() as f:
        f.write(payload)
        f.flush()
        signature = command('openssl', 'pkeyutl', '-sign', '-rawin', '-inkey', str(key), '-in', f.name)
    require(len(signature) == 64, 'handtekening')
    return json.dumps(dict(payload=base64.b64encode(payload).decode(),
                           signature=base64.b64encode(signature).decode())).encode()


def attest(cid, image, key):
    receipt = check_container(cid, image)
    docker('exec', '-i', '--user=0', cid, '/bin/sh', '-ec', INSTALL, data=sign(receipt, key))
    print(f"Linux-worker taak {receipt['task']} gecontroleerd", flush=True)


def poll(active, attempts, image, key):
    # De Docker-daemon kan bij het ontwaken nog onbereikbaar zijn.
    # Probeer opnieuw met volledige hercontrole. Overschrijf nooit een bewijs.
    for cid in attempts.keys() - set(active):
        del attempts[cid]
    for cid in active:
        count = attempts.get(cid, 0)
        if count < 4:
            attempts[cid] = count + 1
            attest(cid, image, key)
            attempts[cid] = 4


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--image', required=True)
    parser.add_argument('--key', required=True, type=Path)
    args = parser.parse_args()
    require(IMAGE.fullmatch(args.image) and args.key.is_absolute(), 'serviceconfiguratie')
    attempts = {}
    while True:
        try:
            active = docker('ps', '--no-trunc', '--quiet', '--filter',
                            'name=^/FORGEJO-ACTIONS-TASK-.*_JOB-linux-worker$').decode().splitlines()
            poll(active, attempts, args.image, args.key)
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
            # Laat geen containerinhoud, procesargumenten of sleutels in het log komen.
            reason = str(error) if type(error) is ValueError else type(error).__name__
            print('Geen workerbewijs:', reason, file=sys.stderr, flush=True)
        time.sleep(3)


if __name__ == '__main__':
    main()
