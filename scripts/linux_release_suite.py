#!/usr/bin/env python3
"""Verdeel de unittests op de vastgelegde bron en neem ontbrekend werk lokaal over."""
import hashlib
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from urllib.request import urlopen


API = 'https://pawprint.vigilis.online/api/v1/repos/LibreKAT/Ocideck/actions'
PREFIX = 'ocideck-worker-v1 '
REPORT = Path('build/test-report.json')
RECEIPT = Path('build/linux-worker.json')


def groups(entries):
    # De omvang uit de Git-boom is identiek op beide hosts. Sorteer ook bij
    # gelijke grootte stabiel. Alle tests uit één bestand blijven bij elkaar.
    loads = [0] * 4
    parts = [[] for _ in loads]
    for size, name in sorted(entries, key=lambda pair: (-pair[0], pair[1])):
        if not re.fullmatch(r'test/[A-Za-z0-9._/-]+_test\.dart', name) or '..' in name.split('/'):
            raise ValueError(f'Onveilig pad voor make: {name!r}')
        index = loads.index(min(loads))
        parts[index].append(name)
        loads[index] += max(size, 1)
    if not all(parts):
        raise ValueError('Onvolledige Linux-suite')
    return parts


def selection(sha):
    def git(*args):
        return subprocess.check_output(['git', *args], text=True)
    if not re.fullmatch('[a-f0-9]{40}', sha) or git('rev-parse', 'HEAD').strip() != sha:
        raise ValueError('Afwijkende bron')
    entries = []
    for line in git('ls-tree', '-rlz', sha, '--', 'test').split('\0'):
        if line.endswith('_test.dart'):
            meta, name = line.split('\t', 1)
            entries.append((int(meta.split()[-1]), name))
    return groups(entries)


def digest(files):
    return hashlib.sha256('\n'.join(sorted(files)).encode()).hexdigest()


def optional_on_vm(name):
    # Flutter rapporteert voor volledig uitgesloten bibliotheken geen suite.
    # Vraag álle paden aan en accepteer uitsluitend de expliciete uitzonderingen
    # uit de testopdracht wanneer een pad niet in het rapport voorkomt.
    source = Path(name).read_text()
    return re.search(r"""^@(?:TestOn\(['"]browser['"]\)|Tags\(\[['"](?:golden|codec-matrix|benchmark)['"]\]\))$""",
                     source, re.MULTILINE) is not None


def run_tests(files, report=REPORT):
    report.parent.mkdir(exist_ok=True)
    report.unlink(missing_ok=True)
    print(f'Linux-suite {len(files)} bestanden, sha256 {digest(files)}, rapport {report}', flush=True)
    subprocess.run(['make', 'test-unit-suite', 'TEST_JOBS=4', 'TEST_TIMEOUT=3m',
                    'CMAKE_BUILD_PARALLEL_LEVEL=2', f'TEST_REPORT={report}',
                    f'SUITE_REPORT=--reporter=expanded --file-reporter json:{report}',
                    'TEST_SHARD_FLAGS=--fail-fast ' + ' '.join(sorted(files))], check=True)
    return report_result(files, report)


def failed_event(event):
    return (event.get('type') == 'error' or
            (event.get('type') == 'testDone' and event.get('result') in ('failure', 'error')))


def confirm_failure():
    # Alleen een expliciet gefaalde test is fataal voor de server. Bij een
    # afgebroken laatste regel blijft een eerdere fout in het rapport geldig.
    with REPORT.open('rb') as stream:
        for line in stream:
            try:
                event = json.loads(line)
            except ValueError:
                continue
            if isinstance(event, dict) and failed_event(event):
                return
    sys.exit('Geen bevestigde Flutter-testfout')


def report_result(files, report):
    hasher = hashlib.sha256()
    last = {}
    count = 0
    loaded = set()
    root = Path.cwd()
    with report.open('rb') as stream:
        for line in stream:
            hasher.update(line)
            last = json.loads(line)
            if failed_event(last):
                raise ValueError('Linux-testrapport bevat een testfout')
            if last['type'] == 'suite':
                path = Path(last['suite']['path'])
                loaded.add(str(path.relative_to(root) if path.is_absolute() else path))
            if last['type'] == 'testDone' and not last['hidden']:
                count += 1
    if not count or last['type'] != 'done' or last.get('success') is not True:
        raise ValueError('Onvolledig Linux-testrapport')
    missing = [name for name in set(files) - loaded if not optional_on_vm(name)]
    if missing or loaded - set(files):
        raise ValueError(f'Linux-testrapport wijkt af, {len(missing)} bestanden ontbreken')
    return dict(report=hasher.hexdigest(), tests=count)


def receipt(files, sha, result):
    return dict(result, source=sha, run=int(os.environ['GITHUB_RUN_ID']), files=digest(files))


def worker(files, sha):
    RECEIPT.unlink(missing_ok=True)
    result = receipt(files, sha, run_tests(files))
    RECEIPT.write_text(json.dumps(result, sort_keys=True))


def confirm(files, sha):
    # De upload ligt tussen de twee lezingen van hetzelfde rapport.
    result = receipt(files, sha, report_result(files, REPORT))
    if json.loads(RECEIPT.read_bytes()) != result:
        raise ValueError('Workerbewijs of testrapport is gewijzigd')
    print(PREFIX + json.dumps(result, sort_keys=True))


def get(path, logs=False):
    with urlopen(API + path, timeout=10) as response:
        raw = response.read(4_000_001)
    if len(raw) > 4_000_000:
        raise ValueError('API-antwoord te groot')
    if logs:
        return [json.loads(line)['content'].strip() for line in raw.splitlines()]
    return json.loads(raw)


def verified(run, job, steps, sha, files, read):
    for name in ('Runner controleren', 'Linux-tests', 'Testrapport bewaren', 'Resultaat bevestigen'):
        step, = [s for s in steps if s['name'] == name and s['status'] == 'success']
    lines = read(f"/jobs/{job['id']}/logs?attempt={job['attempt']}&step={step['number']}&format=ndjson", logs=True)
    proof, = [json.loads(line[len(PREFIX):]) for line in lines if line.startswith(PREFIX)]
    return (proof['source'] == sha and proof['run'] == run['id'] and proof['files'] == digest(files)
            and type(proof['tests']) is int and proof['tests'] > 0
            and re.fullmatch('[a-f0-9]{64}', proof['report']))


def status(sha, ref, files, read=get):
    """Alleen een volledig bevestigd resultaat mag taken van de server afhalen."""
    if not re.fullmatch(r'refs/heads/codex/release-candidate-v\d+\.\d+\.\d+-' + re.escape(sha), ref):
        return 'local'
    try:
        runs = read(f'/runs?workflow_id=linux-worker.yml&head_sha={sha}&limit=5')['workflow_runs']
        matches = [r for r in runs if r['workflow_id'] == 'linux-worker.yml'
                   and r['commit_sha'] == sha and r['repository']['full_name'] == 'LibreKAT/Ocideck'
                   and r['trigger_event'] == 'push' and r['prettyref'] == ref.removeprefix('refs/heads/')
                   and not r['is_ref_deleted'] and json.loads(r['event_payload'])['ref'] == ref
                   and json.loads(r['event_payload'])['after'] == sha]
        run, = matches
        job, = read(f"/runs/{run['id']}/jobs")
        if (job['run_id'] != run['id'] or job['repo_id'] != run['repository']['id']
                or job['name'] != 'linux-worker' or job['runs_on'] != ['ocideck-linux-release']
                or not job['task_id'] or not job['attempt']):
            return 'local'
        detail = read(f"/jobs/{job['id']}")
        if any(detail[key] != job[key] for key in ('id', 'run_id', 'task_id', 'attempt', 'status')):
            return 'local'
        steps = detail.get('steps') or []
        if (any(s['name'] == 'Testfout bevestigd' and s['status'] == 'success' for s in steps)
                and any(s['name'] == 'Linux-tests' and s['status'] == 'failure' for s in steps)):
            return 'failed'
        if job['status'] == run['status'] == 'running':
            return 'busy'
        if (job['status'] == run['status'] == 'success'
                and verified(run, job, steps, sha, files, read)):
            print(f"Linux-worker bevestigd op {sha}, uitvoering {run['index_in_repo']}", flush=True)
            return 'done'
    except (OSError, HTTPException, ValueError, TypeError, KeyError, AttributeError) as error:
        print(f'Geen bevestigd workerresultaat ({type(error).__name__})', flush=True)
    return 'local'


def server(index, parts, state, execute=run_tests, pause=time.sleep):
    def check():
        result = state()
        if result == 'failed':
            raise SystemExit('De Linux-tests op de MacBook zijn mislukt')
        return result

    first = check()
    own, reserve = parts[index], parts[index + 2]
    print(f'Linux-worker bij start: {first}', flush=True)
    if first == 'local':
        execute(own + reserve)
        check()
        return
    execute(own)
    if first == 'done':
        return
    # Alleen wachten als de worker nog actief is. Een verdwenen runner kan
    # nog minutenlang als actief gelden. De lokale uitslag blijft bewaard.
    for attempt in range(21):
        latest = check()
        if latest == 'done':
            return
        if latest != 'busy' or attempt == 20:
            break
        pause(30)
    print('Pawprint neemt het ontbrekende deel over', flush=True)
    execute(reserve, Path('build/test-report-recovery.json'))
    check()


def main():
    part, = sys.argv[1:]
    sha = os.environ['GITHUB_SHA']
    parts = selection(sha)
    files = parts[2] + parts[3]
    if part == 'worker':
        worker(files, sha)
    elif part == 'confirm':
        confirm(files, sha)
    elif part == 'failed':
        confirm_failure()
    elif part in ('suite-0', 'suite-1'):
        server(int(part[-1]), parts, lambda: status(sha, os.environ['GITHUB_REF'], files))
    else:
        sys.exit('Onbekend onderdeel')


if __name__ == '__main__':
    main()
