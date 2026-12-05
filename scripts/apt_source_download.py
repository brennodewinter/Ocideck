#!/usr/bin/env python3
"""Download exact sources through APT's authenticated repository indexes.

Uses the builder's configured repositories and Signed-By settings, adding only
deb-src. Does not enable third-party repositories or bypass authentication.
"""
from contextlib import contextmanager
import json
from pathlib import Path
import re
import subprocess
import tempfile
from urllib.parse import urlsplit, urlunsplit


def public_repository_config(text):
    def redact(match):
        url = urlsplit(match.group())
        # Authentication remains in the builder; never publish URI credentials,
        # tokens or query strings as provenance inside a distributable artifact.
        return urlunsplit((url.scheme, url.netloc.rsplit('@', 1)[-1], url.path, '', ''))
    return re.sub(r'https?://\S+', redact, text)


def source_entries(apt_dir):
    apt_dir = Path(apt_dir)
    entries = []
    for path in sorted((apt_dir / 'sources.list.d').glob('*.sources')):
        for stanza in re.split(r'\n\s*\n', path.read_text()):
            if re.search(r'^Enabled:\s*no\s*$', stanza, re.M | re.I):
                continue
            if re.search(r'^Types:.*\bdeb(?:-src)?\b', stanza, re.M):
                entries.append(re.sub(r'^Types:.*$', 'Types: deb-src', stanza,
                                      flags=re.M).strip())
    legacy = [apt_dir / 'sources.list',
              *sorted((apt_dir / 'sources.list.d').glob('*.list'))]
    lines = []
    for path in legacy:
        if path.is_file():
            for line in path.read_text().splitlines():
                if re.match(r'^\s*deb(?:-src)?\s', line):
                    lines.append(re.sub(r'^\s*deb(?:-src)?\s', 'deb-src ', line))
    if not entries and not lines:
        raise ValueError('No configured APT repositories for source download')
    # Do not inherit a builder's explicit unauthenticated/trusted override.
    for entry in entries + lines:
        if re.search(r'Trusted:\s*yes|Allow-(?:Insecure|Weak|Downgrade-To-Insecure):\s*yes|'
                     r'(?:trusted|allow-insecure|allow-weak|allow-downgrade-to-insecure)=yes', entry, re.I):
            raise ValueError('Unauthenticated APT repository is not allowed')
    return '\n\n'.join(entries) + '\n', '\n'.join(lines) + '\n'


@contextmanager
def source_index(apt_dir):
    deb822, legacy = source_entries(apt_dir)
    with tempfile.TemporaryDirectory(prefix='ocideck-apt-sources-') as temporary:
        config = Path(temporary)
        config.chmod(0o755)
        parts = config / 'parts'
        parts.mkdir()
        (parts / 'sources.sources').write_text(deb822)
        (config / 'sources.list').write_text(legacy)
        options = [f'-oDir::Etc::sourcelist={config / "sources.list"}',
                   f'-oDir::Etc::sourceparts={parts}',
                   '-oAPT::Get::AllowUnauthenticated=false',
                   '-oAcquire::AllowInsecureRepositories=false',
                   '-oAcquire::AllowWeakRepositories=false',
                   '-oAcquire::AllowDowngradeToInsecureRepositories=false',
                   '-oAPT::Update::Error-Mode=any']
        subprocess.run(['apt-get', *options, 'update'], check=True)
        yield options, deb822, legacy


def source_versions(records):
    versions = sorted({(r['source'], r['source_version']) for r in records})
    if not versions or any(not re.fullmatch(r'[a-z0-9][a-z0-9+.-]*', name)
                           or not re.fullmatch(r'[A-Za-z0-9:.+~_-]+', version)
                           for name, version in versions):
        raise ValueError('Invalid source package identity')
    return [f'{name}={version}' for name, version in versions]


def preflight(records, apt_dir=Path('/etc/apt')):
    versions = source_versions(records)
    with source_index(apt_dir) as (options, _, _), tempfile.TemporaryDirectory() as work:
        # Resolve versions in the signed index without a second archive download.
        subprocess.run(['apt-get', *options, 'source', '--download-only', '--print-uris',
                        '--only-source', '--', *versions], cwd=work,
                       stdout=subprocess.DEVNULL, check=True)
    return versions


def download(records, destination, apt_dir=Path('/etc/apt')):
    destination = Path(destination).resolve()
    destination.mkdir(parents=True, exist_ok=True)
    versions = source_versions(records)
    with source_index(apt_dir) as (options, deb822, legacy):
        for version in versions:
            subprocess.run(['apt-get', *options, 'source', '--download-only',
                            '--only-source', '--', version], cwd=destination, check=True)
    (destination / 'APT-ORIGIN.json').write_text(json.dumps({
        'method': 'apt-get source --download-only, authenticated Sources indexes',
        'deb822': public_repository_config(deb822),
        'sources_list': public_repository_config(legacy),
        'packages': sorted(versions),
    }, indent=2) + '\n')
