#!/usr/bin/env python3
"""Bewaak een Linux-hulpcontrole zonder te wachten op de Forgejo-afhankelijkheid."""
import json
import os
from pathlib import Path
import sys
import time
from urllib.error import URLError
from urllib.request import urlopen


API = 'https://pawprint.vigilis.online/api/v1/repos/LibreKAT/Ocideck/actions'
END_STEP = 'Einde op de runner'


def get(path):
    with urlopen(API + path, timeout=15) as response:
        return json.load(response)


def decision(run_id, sha, read=get):
    run = read(f'/runs/{run_id}')
    if (run['id'] != run_id or run['commit_sha'] != sha
            or run['workflow_id'] != 'linux-extra.yml'):
        raise ValueError('Verkeerde uitvoering of bron')
    jobs = read(f'/runs/{run_id}/jobs')
    primary, = (job for job in jobs if job['name'] == 'controle')
    if primary['run_id'] != run_id or primary['runs_on'] != ['ocideck-linux-extra']:
        raise ValueError('Onbekende taak of runner')
    status = primary['status']
    if status in ('running', 'waiting', 'blocked'):
        return 'wait'
    if status == 'success':
        return 'done'
    if status != 'failure':
        raise ValueError(f'Geen automatische herstart bij {status}')
    job = read(f"/jobs/{primary['id']}")
    if any(job[k] != primary[k] for k in ('id', 'run_id', 'task_id', 'attempt', 'status')):
        raise ValueError('De poging is gewijzigd')
    # Een lokale fout bereikt de always-stap. Bij verlies van contact sluit
    # Forgejo de actieve stap en de eindstap op hetzelfde tijdstip af.
    steps = job.get('steps')
    if not steps or not job['task_id'] or not job['attempt']:
        raise ValueError('Geen bewijs van een onderbroken poging')
    if any(step['name'] == END_STEP and step['status'] == 'success' for step in steps):
        raise ValueError('De runner heeft zijn laatste stap bereikt')
    final = steps[-1]
    stopped = final.get('stopped')
    if (final['name'] != 'Complete job' or final['status'] != 'failure'
            or not stopped or final['started'] != stopped
            or not any(step['status'] == 'failure' and step['started']
                       and step['stopped'] == stopped for step in steps[:-1])):
        raise ValueError('Geen gelijktijdige afbreking door Forgejo')
    return 'retry'


def main():
    run_id = int(os.environ['GITHUB_RUN_ID'])
    sha = os.environ['GITHUB_SHA']
    minutes = 180
    end = time.monotonic() + minutes * 60
    while time.monotonic() < end:
        try:
            state = decision(run_id, sha)
        except (URLError, TimeoutError, json.JSONDecodeError):
            print('Pawprint tijdelijk onbereikbaar. Opnieuw proberen.', flush=True)
            state = 'wait'
        if state != 'wait':
            print(f'Controle {run_id} op {sha} geeft {state}', flush=True)
            with Path(os.environ['GITHUB_OUTPUT']).open('a') as stream:
                print(f'action={state}', file=stream)
            return
        time.sleep(15)
    sys.exit(f'Geen betrouwbare eindstand binnen {minutes} minuten')


if __name__ == '__main__':
    main()
