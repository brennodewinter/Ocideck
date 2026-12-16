"""Reconcile the APT side of linux-deb publication against the sealed release."""
from hashlib import sha1
import json
import re
import time
from uuid import uuid4

import release_channel
from release_debian_apt import ROOT, registry_contains

WORKFLOW = 'publish-apt.yml'
PUBLISHER_FILES = ('.forgejo/workflows/' + WORKFLOW, 'tool/release_debian_apt.py',
                   'tool/release_channel.py', 'scripts/publish_debian_package.sh', 'minisign.pub')


class DispatchNotStarted(ValueError):
    """The server explicitly rejected or skipped this operation before execution."""


def reviewed_main(data):
    controller = data('/branches/main').get('commit', {}).get('id', '')
    if not re.fullmatch('[a-f0-9]{40}', controller):
        raise ValueError('APT publisher commit missing')
    for filename in PUBLISHER_FILES:
        content = (ROOT / filename).read_bytes()
        expected = sha1(b'blob ' + str(len(content)).encode() + b'\0' + content).hexdigest()
        if data('/contents/' + filename + '?ref=' + controller).get('sha') != expected:
            raise ValueError('APT publisher on main differs from reviewed file: ' + filename)
    return controller


def operation_run(data, operation):
    matches = []
    for page in range(1, 21):
        response = data(f'/actions/runs?workflow_id={WORKFLOW}&limit=100&page={page}')
        summaries = response.get('workflow_runs')
        if not isinstance(summaries, list) or len(summaries) > 100:
            raise ValueError('Invalid APT run listing')
        for summary in summaries:
            run_id = summary.get('id')
            if type(run_id) is not int or run_id < 1:
                raise ValueError('Invalid APT run ID')
            payload = summary.get('event_payload')
            if isinstance(payload, str):
                payload = json.loads(payload, object_pairs_hook=release_channel.no_duplicates)
            if isinstance(payload, dict) and isinstance(payload.get('inputs'), dict):
                if payload['inputs'].get('operation_id') != operation['operation_id']:
                    continue
            run = data('/actions/runs/' + str(run_id))
            event = run.get('event_payload')
            if isinstance(event, str):
                event = json.loads(event, object_pairs_hook=release_channel.no_duplicates)
            if not isinstance(event, dict) or not isinstance(event.get('inputs'), dict):
                raise ValueError('Missing APT operation payload')
            inputs = event['inputs']
            if inputs.get('operation_id') != operation['operation_id']:
                continue
            if (inputs != operation or run.get('id') != run_id
                    or run.get('workflow_id') not in (WORKFLOW, '.forgejo/workflows/' + WORKFLOW)
                    or run.get('trigger_event') != 'workflow_dispatch' or run.get('prettyref') != 'main'):
                raise ValueError('APT publication operation identity differs')
            matches.append(run)
        if len(summaries) < 100:
            break
    else:
        raise ValueError('APT run history exceeds inspection bound')
    if len(matches) > 1:
        raise ValueError('Ambiguous APT publication, inspect before resuming')
    return matches[0] if matches else None


def wait_for_publication(data, operation):
    started = time.monotonic()
    while True:
        run = operation_run(data, operation)
        if run:
            if run.get('commit_sha') != operation['publisher_sha']:
                jobs = data('/actions/runs/' + str(run['id']) + '/jobs')
                if (isinstance(jobs, list) and len(jobs) == 1 and jobs[0].get('name') == 'publish-apt'
                        and jobs[0].get('status') == 'skipped' and jobs[0].get('task_id') == 0):
                    raise DispatchNotStarted('APT skipped after main moved. Resume to review main again')
                raise ValueError('APT run source differs from the reviewed main commit')
            if run['status'] == 'success':
                jobs = data('/actions/runs/' + str(run['id']) + '/jobs')
                if (isinstance(jobs, list) and len(jobs) == 1 and jobs[0].get('name') == 'publish-apt'
                        and jobs[0].get('status') == 'success'):
                    return
            if run['status'] not in ('running', 'waiting', 'pending', 'queued', 'requested', 'blocked'):
                raise ValueError(f"APT job in run {run['id']} failed or skipped. Inspect and rerun that job")
        elapsed = time.monotonic() - started
        if elapsed >= 1800 or (not run and elapsed >= 120):
            raise ValueError('APT dispatch pending or unknown. Resume the same publication without redispatch')
        time.sleep(10)


def ensure(args, verified, stage, data, request):
    version = verified['version']
    filename = f'ocideck-linux-amd64-{version}.deb'
    digest = verified['files'][filename]
    size = (stage / 'dist' / filename).stat().st_size
    if registry_contains(version, digest, size):
        return
    if args.verify_only:
        raise ValueError('Signed APT repository does not contain this release')
    manifest = stage / 'evidence' / 'channel-manifest-linux-deb.json'
    wanted = {'tag': args.tag, 'source_sha': args.sha, 'manifest_sha256': release_channel.file_hash(manifest)}
    intent = stage / 'apt-dispatch.json'
    resume = intent.exists() or intent.is_symlink()
    if resume:
        if intent.is_symlink() or not intent.is_file() or intent.stat().st_size > 8192:
            raise ValueError('Unsafe APT dispatch intent')
        saved = json.loads(intent.read_bytes(), object_pairs_hook=release_channel.no_duplicates)
        if (set(saved) != set(wanted) | {'operation_id', 'publisher_sha'}
                or any(saved[key] != value for key, value in wanted.items())
                or not re.fullmatch('[0-9a-f]{32}', saved['operation_id'])
                or not re.fullmatch('[0-9a-f]{40}', saved['publisher_sha'])):
            raise ValueError('APT dispatch intent differs from the signed candidate')
    else:
        saved = dict(wanted, operation_id=uuid4().hex, publisher_sha=reviewed_main(data))
        release_channel.immutable_write(intent, release_channel.encoded(saved))
    try:
        if not resume:
            try:
                request('/actions/workflows/' + WORKFLOW + '/dispatches', payload={'ref': 'main', 'inputs': saved})
            except DispatchNotStarted:
                raise
            except ValueError:
                # The POST may have landed. Reconcile this operation, never POST twice.
                pass
        wait_for_publication(data, saved)
    except DispatchNotStarted as error:
        # Keep the original operation as evidence. Only a new explicit publish
        # can check main again and issue a new operation after a definite refusal.
        archived = stage / ('apt-not-started-' + saved['operation_id'] + '.json')
        release_channel.immutable_write(archived, release_channel.encoded(saved))
        intent.unlink()
        raise ValueError(str(error)) from error
    if not registry_contains(version, digest, size):
        raise ValueError('Signed APT package missing after reported workflow success')
