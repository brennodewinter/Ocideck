#!/usr/bin/env python3
"""Start independent release builds in waves. Never create a tag or publish from this CLI."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import sys
from types import SimpleNamespace
from uuid import uuid4

import release_channel
import release_channel_controller as control
import release_journal
import release_windows_recovery

EARLY = ('windows', 'linux-tar')
OTHER = ('linux-flatpak', 'linux-debian13', 'web')
CACHED = ('linux-deb', 'linux-rpm', 'linux-appimage')
WAVES = {'early': EARLY, 'other': OTHER, 'cached': CACHED}
# APT reconciliation holds the tag-wide writer lease. Finish other uploads first.
PUBLICATION = ('windows', 'web', 'macos', 'linux-tar', 'linux-debian13',
               'linux-rpm', 'linux-appimage', 'linux-flatpak', 'linux-deb')


def selected(base, channel):
    args = SimpleNamespace(state_dir=base.state_dir, tag=base.tag, sha=base.sha,
                           controller_sha=base.controller_sha, channel=channel,
                           operation_id=uuid4().hex, reuse_linux_bundle=channel in CACHED)
    control.identity(args)
    return args


def existing(args):
    path = control.operation_path(args)
    if path.is_symlink() or not path.is_file():
        raise ValueError(f'{args.channel}: expected a regular operation file')
    saved = json.loads(path.read_bytes(), object_pairs_hook=release_channel.no_duplicates)
    args.operation_id = saved['operation_id']
    wanted = control.read_operation(args)
    if wanted.get('bundle_cache_only', False) != args.reuse_linux_bundle:
        raise ValueError(f'{args.channel}: expected exact cache policy')
    return wanted


def observe(args, api):
    wanted = existing(args)
    if control.claim_status(args, wanted) != 'owned':
        raise ValueError(f'{args.channel}: check original build claim before proceeding')
    matches = control.runs(api, wanted)
    if not matches:
        raise ValueError(f'{args.channel}: unknown dispatch outcome, never redispatch')
    # Continuations belong to the monitor. Return the original run on every restart.
    original = matches[0]
    if (len(matches) != 1 and args.channel != 'windows') or control.payload(original)['inputs'].get('attempt_id'):
        raise ValueError(f'{args.channel}: ambiguous initial run')
    return original['id']


def launch(args):
    api = control.Forgejo()
    path = control.operation_path(args)
    if not path.exists() and not path.is_symlink():
        # start owns the atomic per-channel reservation, identity checks and single POST.
        control.start(args, api)
    return observe(args, api)


def wave(base, phase):
    group = WAVES[phase]
    if phase == 'other':
        for name in EARLY:
            observe(selected(base, name), control.Forgejo())
    if phase == 'cached':
        # The controller checks again for each child immediately before reservation.
        control.require_linux_bundle(selected(base, 'linux-deb'), control.Forgejo())
    with ThreadPoolExecutor(max_workers=len(group)) as workers:
        requests = {name: workers.submit(launch, selected(base, name)) for name in group}
        return {name: task.result() for name, task in requests.items()}


def windows_step(base):
    """One bounded observation, at most one recovery action. Invoke periodically."""
    args = selected(base, 'windows')
    api = control.Forgejo()
    entries = control.snapshot(api, existing(args))['runs']
    if not entries:
        raise ValueError('Windows dispatch unknown, check original operation')
    control.validate_attempts(args, entries)
    last = entries[-1]
    result = {'run_id': last['id'], 'state': 'waiting'}
    if last['status'] not in control.TERMINAL:
        return result
    if last['status'] == 'success' and last['outcome'] == 'completed':
        return dict(result, state='complete')
    if last['outcome'] != 'pending':
        raise ValueError('Windows operation requires inspection before recovery')
    if control.attempt_path(args, last['id']).exists():
        raise ValueError('Windows continuation not yet visible, never repeat POST')
    if release_windows_recovery.ready_to_collect(args, api, last['id']):
        control.save_observation(args, {'runs': entries})
        control.continue_attempt(args, api, {'runs': entries})
        result['state'] = 'collecting'
    return result


def publish_assets(runs, publish_one):
    """Use after signature checks. Each writer revalidates its own signed evidence."""
    if set(runs) != set(release_channel.CHANNELS) or set(runs) != set(PUBLICATION):
        raise ValueError('a full release requires all nine channels')
    for channel in PUBLICATION:
        publish_one(channel, runs[channel])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=[*WAVES, 'windows-step'])
    parser.add_argument('--state-dir', type=Path, required=True)
    for name in ('tag', 'sha', 'controller-sha'):
        parser.add_argument('--' + name, required=True)
    args = parser.parse_args()
    try:
        # Never construct a filesystem path from an unchecked tag.
        selected(args, 'windows')
        with release_journal.locked(args.state_dir / args.tag / ('schedule-' + args.action)):
            result = windows_step(args) if args.action == 'windows-step' else wave(args, args.action)
        print(json.dumps(result, sort_keys=True))
    except (ValueError, KeyError, TypeError, OSError) as exc:
        sys.exit(str(exc))


if __name__ == '__main__':
    main()
