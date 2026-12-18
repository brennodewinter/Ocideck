"""Poll a bound Windows operation off-runner. Retry one proven hosted-runner loss."""
import json
import re
import time
from urllib.parse import quote

import release_channel as channel
import release_channel_controller as controller
from release_journal import locked
import release_windows_candidate as windows


DISCONNECT = ('The hosted runner lost communication with the server. '
              'Anything in your workflow that terminates the runner process, starves it for CPU/Memory, '
              'or blocks its network access can cause this error.')


def disconnected_job(api, suite):
    """Require the interrupted step and GitHub's own failure annotation."""
    if type(suite.get('run_attempt')) is not int or suite['run_attempt'] != 1:
        raise ValueError('Windows suite already retried or attempt unknown')
    interrupted = windows.interrupted_jobs(api, suite)
    if len(interrupted) != 1:
        raise ValueError('ambiguous interrupted Windows suite jobs')
    job = interrupted[0]
    check = f'/check-runs/{job["id"]}'
    if (job.get('run_id') != suite['id'] or job.get('head_sha') != suite['head_sha']
            or job.get('run_attempt') != suite['run_attempt']
            or not re.fullmatch(r'Test \(windows-2022(?:, shard [1-3])?\)', job.get('name', ''))
            or job.get('check_run_url') != f'https://api.github.com/repos/{windows.REPO}{check}'):
        raise ValueError('interrupted Windows job identity differs')
    annotations = api.data(check + '/annotations?per_page=100')
    if (not isinstance(annotations, list) or len(annotations) != 1
            or not isinstance(annotations[0], dict) or annotations[0].get('path') != '.github'
            or annotations[0].get('annotation_level') != 'failure'
            or annotations[0].get('message') != DISCONNECT):
        raise ValueError(f'no unambiguous hosted runner disconnect for Windows job {job["id"]}')
    return job


def retry_disconnect(args, forge, wanted, api, suite):
    job = disconnected_job(api, suite)
    base = controller.operation_path(args)
    intent = base.parent / f'windows-rerun-{suite["id"]}.json'
    receipt = dict(wanted, run_id=suite['id'], attempt=suite['run_attempt'], job_id=job['id'],
                   name=job['name'], reason=DISCONNECT)
    with locked(base.with_suffix('.continuation')):
        if intent.exists() or intent.is_symlink():
            # The first snapshot may be stale just after the POST. On restart
            # observe that same run, even if the request lost its response.
            if (not intent.is_symlink() and intent.is_file() and intent.read_bytes() == channel.encoded(receipt)
                    and 0 <= time.time() - intent.stat().st_mtime < 120):
                return
            raise ValueError('Windows retry outcome unknown. Check the original job before proceeding.')
        branch = controller.claim_name(wanted)
        remote = forge.get('/branches/' + quote(branch, safe=''))
        if (controller.claim_status(args, wanted) != 'owned' or remote.get('name') != branch
                or remote.get('commit', {}).get('id') != wanted['controller']):
            raise ValueError('Windows retry requires the original controller claim')
        # A concurrent manual recovery may have advanced the run already.
        current = api.data('/actions/runs/' + str(suite['id']))
        if not isinstance(current, dict) or any(current.get(key) != suite[key] for key in (
                'id', 'head_sha', 'head_branch', 'event', 'path', 'display_title',
                'run_attempt', 'status', 'conclusion')):
            raise ValueError('Windows run changed before retry')
        channel.immutable_write(intent, channel.encoded(receipt))
        api.data(f'/actions/jobs/{job["id"]}/rerun', {})


def ready_to_collect(args, forge, run_id):
    """Called only by active release orchestration. Read-only status stays read-only."""
    wanted = controller.read_operation(args)
    if args.channel != 'windows' or controller.claim_status(args, wanted) != 'owned':
        raise ValueError('expected an active Windows operation')
    proof = json.loads(controller.windows_state(forge, wanted, run_id), object_pairs_hook=channel.no_duplicates)
    ids = proof.get('selected_runs')
    if (proof.get('schema') != 1 or proof.get('closed') is not False or proof.get('outcome') != 'pending'
            or not isinstance(ids, dict) or set(ids) != set(windows.WORKFLOWS)
            or any(type(value) is not int or value <= 0 for value in ids.values())
            or len(set(ids.values())) != len(ids)):
        raise ValueError('expected both bound Windows run IDs in a pending worker receipt')
    api = windows.GitHub()
    runs = windows.selected_runs(api, wanted['source'], wanted['frozen_ref'], proof)
    if not all(windows.owned_run(run, wanted['operation_id']) for run in runs.values()):
        raise ValueError('Windows run belongs to another operation')
    for run in runs.values():
        if run.get('status') != 'completed' and (
                run.get('status') not in ('queued', 'waiting', 'requested', 'pending', 'in_progress')
                or run.get('conclusion') is not None):
            raise ValueError('unknown Windows run state')
    suite, build = runs['windows-test-check.yml'], runs['release.yml']
    if build.get('status') == 'completed' and build.get('conclusion') != 'success':
        raise ValueError('failed Windows build requires artifact reconciliation')
    if suite.get('status') == 'completed' and suite.get('conclusion') != 'success':
        retry_disconnect(args, forge, wanted, api, suite)
        return False
    if any(run.get('status') != 'completed' for run in runs.values()):
        return False
    for run in runs.values():
        windows.successful(api, run)
    return True
