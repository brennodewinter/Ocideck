"""Read-only prerequisites and measured progress for a selected release channel."""
from datetime import datetime
from pathlib import Path
import re
import shutil
from urllib.parse import quote


def runners_with_label(api, label, statuses):
    runners = api.get('/actions/runners?visible=true&limit=100&page=1')
    if not isinstance(runners, list) or len(runners) >= 100:
        raise ValueError('runner inventory incomplete')
    return [runner for runner in runners if isinstance(runner, dict)
            and runner.get('status') in statuses
            and isinstance(runner.get('labels'), list)
            and all(isinstance(value, str) for value in runner['labels'])
            and any(value.split(':', 1)[0] == label for value in runner['labels'])]


def verification_runner(api, channel, *, continuation=False):
    """Keep package probes off the slot shared with the Linux source gate."""
    try:
        if channel == 'linux-appimage':
            # Keep the probe and evidence on one dedicated Docker runner. A busy
            # runner can queue the probe while the package is being built.
            label = 'ocideck-appimage'
            runners = runners_with_label(api, label, {'idle', 'active'})
            if len(runners) == 1 and len(runners[0]['labels']) == 1:
                advertised = runners[0]['labels'][0]
                if advertised == label or advertised.startswith(label + ':docker://'):
                    return label
        elif channel == 'macos' or (channel == 'windows' and continuation):
            # Leave the slot available for suite-0 at the initial Windows dispatch.
            if runners_with_label(api, 'linux-serial', {'idle'}):
                return 'linux-serial'
    except (ValueError, OSError, TypeError, AttributeError):
        pass
    return 'docker'


def inspect(api, wanted, phase='build'):
    """Check metadata only; credentials themselves never leave their owning service."""
    label = 'ocideck-macos-release-local' if wanted['channel'] == 'macos' else 'docker'
    if phase not in ('build', 'assets', 'website'):
        raise ValueError('unknown capability phase')
    needed = {'GH_DISPATCH_TOKEN'} if phase == 'build' and wanted['channel'] == 'windows' else set()
    if phase == 'website':
        needed = {'WEBSITE_REPO_KEY_V1', 'WEBSITE_REPO_KNOWN_HOSTS_V1'}
        label = 'ocideck-publication'
    blockers = []
    try:
        repository = api.get('')
        if not isinstance(repository, dict) or repository.get('permissions', {}).get('push') is not True:
            blockers.append('repository write permission not proven')
        if phase != 'assets':
            if not runners_with_label(api, label, {'idle', 'active'}):
                blockers.append('no online runner with label ' + label)
        if needed:
            secrets = api.get('/actions/secrets?page=1&limit=100')
            if not isinstance(secrets, list) or len(secrets) >= 100:
                raise ValueError('secret inventory incomplete')
            names = {secret.get('name') for secret in secrets if isinstance(secret, dict)}
            blockers.extend('missing repository secret ' + name for name in sorted(needed - names))
        frozen = api.get('/git/refs/heads/' + quote(wanted['frozen_ref'], safe=''))
        if not isinstance(frozen, dict) or frozen.get('object', {}).get('sha') != wanted['source']:
            blockers.append('frozen source ref differs')
    except (ValueError, OSError, TypeError, KeyError) as error:
        blockers.append('capability metadata unavailable: ' + str(error))
    return {'phase': phase, 'runner_label': label, 'ready': not blockers,
            'blockers': blockers, 'required_secret_names': sorted(needed),
            'runtime_checks': 'image pull, signing and external service credentials remain worker checks'}


def require_space(path, size):
    """Reserve room for one complete copy plus filesystem metadata before writing."""
    path = Path(path).absolute()
    for parent in (path, *path.parents):
        if parent.is_symlink():
            raise ValueError('storage path contains symlink')
    existing = path
    while not existing.exists():
        existing = existing.parent
    required = size + 16 * 1024 * 1024
    if shutil.disk_usage(existing).free < required:
        raise ValueError('insufficient staging space: need ' + str(required) + ' bytes')


def elapsed(start, end):
    try:
        left, right = (datetime.fromisoformat(value.replace('Z', '+00:00')) for value in (start, end))
        seconds = (right - left).total_seconds()
        return seconds if left.tzinfo and right.tzinfo and seconds >= 0 else None
    except (ValueError, TypeError, AttributeError):
        return None


def timing(run):
    return {'queue_seconds': elapsed(run.get('created'), run.get('started')),
            'execution_seconds': elapsed(run.get('started'), run.get('stopped')),
            'last_progress_at': run.get('updated'),
            'comparison': 'same source/controller/channel and cache regime only; incidents and manual waits are separate'}


ERROR = re.compile(r'::error::|##\[error\]|❌|\[E\]|Unhandled exception|Traceback \(most recent call last\):|^.*FAILED(?:\s|$)')


def first_failure(content):
    """Scan the whole bounded log, retaining its supplied timestamp without inventing one."""
    for number, line in enumerate(content.splitlines(), 1):
        if ERROR.search(line):
            return {'line': number, 'message': line[:1000]}
    return None


def history_timing(events):
    """Report recorded phase wall time; never infer CPU time or manual wait."""
    pending, phases = {}, []
    for event in events:
        phase = event['phase']
        if event['state'] == 'started':
            pending[phase] = event['at']
        elif phase in pending:
            start = pending.pop(phase)
            phases.append({'phase': phase, 'state': event['state'], 'started': start,
                           'stopped': event['at'], 'wall_seconds': elapsed(start, event['at'])})
    phases.extend({'phase': phase, 'state': 'unfinished', 'started': start,
                   'stopped': None, 'wall_seconds': None} for phase, start in pending.items())
    return {'original_start': events[0]['at'] if events else None, 'phases': phases,
            'active_machine_seconds': None, 'manual_wait_seconds': None,
            'note': 'Phase wall time includes waiting; overlapping phases must not be added. '
                    'Missing incident, repair or manual-wait evidence remains unknown.'}
