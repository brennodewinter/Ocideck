#!/usr/bin/env python3
"""Verify the public LibreKAT APT repository and publish signed release bytes."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

import release_channel

ROOT = Path(__file__).resolve().parents[1]
HOST = 'https://pawprint.vigilis.online'
REPO = '/LibreKAT/Ocideck'
APT = HOST + '/api/packages/LibreKAT/debian/'
INDEX = 'main/binary-amd64/Packages'
FINGERPRINT = 'D73A575A0612E6BF62F8D781F511E50F5E3E9997'
CHANNEL = 'linux-deb'
MAX_DEB = 512 * 1024 * 1024


def download(url, target, limit):
    """Public GET, with no release credentials, redirects or user curl config."""
    seconds = release_channel.asset_transfer_seconds(limit) if limit > 16 * 1024**2 else 60
    result = subprocess.run(['curl', '--disable', '--silent', '--show-error', '--proto', '=https',
                             '--connect-timeout', '15', '--max-time', str(seconds),
                             '--max-filesize', str(limit), '--output', str(target),
                             '--write-out', '%{http_code}', url], capture_output=True, timeout=seconds + 5)
    if result.returncode or result.stdout != b'200' or not 0 < target.stat().st_size <= limit:
        raise ValueError('Public APT or release readback unavailable: ' + url)


def authenticated_release(directory):
    key = directory / 'repository.key'
    ring = directory / 'registry.gpg'
    signed = directory / 'InRelease'
    download(APT + 'repository.key', key, 65536)
    download(APT + 'dists/stable/InRelease', signed, 1024**2)
    result = subprocess.run(['gpg', '--no-options', '--homedir', directory, '--batch',
                             '--dearmor', '--output', ring, key], capture_output=True, timeout=15)
    if result.returncode:
        raise ValueError('Unreadable Debian registry key')
    result = subprocess.run(['gpgv', '--homedir', directory, '--keyring', ring,
                             '--status-fd', '2', '--output', '-', signed],
                            capture_output=True, timeout=15)
    # GnuPG 2.4 may emit raw non-UTF-8 octets in NOTATION_DATA. Compare
    # only VALIDSIG records and the primary fingerprint as ASCII bytes.
    signatures = [line.split() for line in result.stderr.splitlines()
                  if line.startswith(b'[GNUPG:] VALIDSIG ')]
    if result.returncode or len(signatures) != 1 or signatures[0][-1] != FINGERPRINT.encode('ascii'):
        raise ValueError('Invalid APT signature or unexpected registry fingerprint')
    return result.stdout.decode()


def fields(stanza):
    """Read Debian control fields. Reject ambiguous identities and continuations."""
    values = {}
    current = None
    for line in stanza.splitlines():
        if line.startswith((' ', '\t')) and current:
            values[current] += '\n' + line.strip()
            continue
        key, sep, value = line.partition(':')
        current = key.lower()
        if not sep or not re.fullmatch('[a-z0-9-]+', current) or current in values:
            raise ValueError('Malformed or duplicate APT field')
        values[current] = value.strip()
    return values


def index_entry(release, packages, version, digest, size):
    info = fields(release.strip())
    if (info.get('suite') != 'stable' or info.get('codename') != 'stable'
            or 'main' not in info.get('components', '').split()
            or 'amd64' not in info.get('architectures', '').split()):
        raise ValueError('Unexpected APT suite, component or architecture')
    entries = [line.split() for line in info.get('sha256', '').splitlines() if line.split()[-1:] == [INDEX]]
    if entries != [[hashlib.sha256(packages).hexdigest(), str(len(packages)), INDEX]]:
        raise ValueError('Packages differs from signed APT index')
    matches = []
    for stanza in packages.decode().strip().split('\n\n'):
        entry = fields(stanza)
        if not all(entry.get(key) for key in ('package', 'version', 'architecture', 'filename', 'sha256', 'size')):
            raise ValueError('Incomplete APT index entry')
        if entry['package'] == 'ocideck' and entry['version'] == version:
            matches.append(entry)
    if not matches:
        return None
    filename = f'pool/stable/main/ocideck_{version}_amd64.deb'
    expected = {'architecture': 'amd64', 'filename': filename, 'size': str(size), 'sha256': digest}
    if len(matches) != 1 or any(matches[0].get(k) != v for k, v in expected.items()):
        raise ValueError('Conflicting or ambiguous OciDeck APT package')
    return filename


def registry_contains(version, digest, size):
    with tempfile.TemporaryDirectory(prefix='ocideck-apt-') as name:
        work = Path(name).resolve()
        release = authenticated_release(work)
        download(APT + 'dists/stable/' + INDEX, work / 'Packages', 16 * 1024**2)
        filename = index_entry(release, (work / 'Packages').read_bytes(), version, digest, size)
        if filename is None:
            return False
        package = work / 'public.deb'
        download(APT + filename, package, size)
        if package.stat().st_size != size or release_channel.file_hash(package) != digest:
            raise ValueError('Public APT package bytes differ from signed release')
        return True


def verified_package(directory, tag, source, manifest_digest):
    version = release_channel.identity(tag, source, CHANNEL)
    if not re.fullmatch('[0-9a-f]{64}', manifest_digest):
        raise ValueError('Invalid APT manifest digest')
    for path in ('/tags/', '/releases/tags/'):
        metadata = directory / 'metadata'
        download(HOST + '/api/v1/repos' + REPO + path + tag, metadata, 2 * 1024**2)
        result = json.loads(metadata.read_bytes(), object_pairs_hook=release_channel.no_duplicates)
        if path == '/tags/':
            if result.get('commit', {}).get('sha') != source:
                raise ValueError('APT release source differs')
        elif result.get('tag_name') != tag or result.get('draft') is not False or result.get('prerelease') is not False:
            raise ValueError('APT requires a stable public release')
    prefix = HOST + REPO + '/releases/download/' + tag + '/'
    manifest = directory / 'channel-manifest-linux-deb.json'
    sums = directory / 'SHA256SUMS.linux-deb'
    for path in (manifest, sums):
        signature = Path(str(path) + '.minisig')
        download(prefix + path.name, path, 1024**2)
        download(prefix + signature.name, signature, 65536)
        if subprocess.run(['minisign', '-Vm', path, '-x', signature, '-p', ROOT / 'minisign.pub'],
                          capture_output=True, timeout=30).returncode:
            raise ValueError('APT release proof signature invalid')
    if release_channel.file_hash(manifest) != manifest_digest:
        raise ValueError('Public APT manifest differs from sealed candidate')
    proof = json.loads(manifest.read_bytes(), object_pairs_hook=release_channel.no_duplicates)
    if (not release_channel.valid_manifest_fields(proof) or type(proof['schema']) is not int
            or proof['schema'] != 1 or proof['channel'] != CHANNEL or proof['source'] != source
            or proof['tag'] != tag or proof['version'] != version or not re.fullmatch('[1-9][0-9]*', proof['run_id'])):
        raise ValueError('APT manifest identity differs')
    release_channel.identity(tag, proof['controller_sha'], CHANNEL)
    if sums.read_bytes() != ''.join(f'{h}  {n}\n' for n, h in sorted(proof['files'].items())).encode():
        raise ValueError('Signed APT checksums differ from manifest')
    package = directory / f'ocideck-linux-amd64-{version}.deb'
    digest = proof['files'][package.name]
    download(prefix + package.name, package, MAX_DEB)
    if release_channel.file_hash(package) != digest:
        raise ValueError('Public release package differs from signed manifest')
    return package, version, digest


def publish(token, directory, tag, source, manifest_digest):
    package, version, digest = verified_package(directory, tag, source, manifest_digest)
    size = package.stat().st_size
    if registry_contains(version, digest, size):
        return
    if not token:
        raise ValueError('Missing package-only token')
    # One PUT at most. Even a 201 or an uncertain response needs public proof.
    env = {'PATH': os.environ['PATH'], 'PACKAGE_TOKEN': token, 'EXPECTED_DEB_VERSION': version,
           'EXPECTED_DEB_SHA256': digest, 'OCI_CURL_PUT_MAX_TIME': str(release_channel.asset_transfer_seconds(size))}
    try:
        result = subprocess.run(['bash', ROOT / 'scripts/publish_debian_package.sh', package],
                                env=env, timeout=1300, capture_output=True)
        status = f'exit {result.returncode}'
    except subprocess.TimeoutExpired:
        status = 'timeout'
    for attempt in range(5):
        if attempt:
            time.sleep(5)
        if registry_contains(version, digest, size):
            return
    raise ValueError(f'No signed APT readback after upload ({status}). Inspect before resuming')


if __name__ == '__main__':
    try:
        # Keep the package credential out of download, signature and indexing tools.
        package_token = os.environ.pop('PACKAGE_TOKEN', None)
        if (os.environ['GITHUB_REF'] != 'refs/heads/main'
                or os.environ['GITHUB_SHA'] != os.environ['PUBLISHER_SHA']):
            raise ValueError('APT controller does not match the reviewed main commit')
        with tempfile.TemporaryDirectory(prefix='ocideck-deb-') as temporary:
            publish(package_token, Path(temporary), os.environ['RELEASE_TAG'],
                    os.environ['SOURCE_SHA'], os.environ['MANIFEST_SHA256'])
        print('Verified signed stable/main APT index and public ocideck/amd64 bytes.')
    except (ValueError, KeyError, TypeError, OSError, subprocess.TimeoutExpired) as error:
        print(str(error) if isinstance(error, ValueError) else 'APT publication or readback failed', file=sys.stderr)
        sys.exit(1)
