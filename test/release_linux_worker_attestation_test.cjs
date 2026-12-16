'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { generateKeyPairSync, sign } = require('node:crypto');
const { enforce } = require('../tool/enforce_linux_worker.cjs');

const { publicKey, privateKey } = generateKeyPairSync('ed25519');
const cid = 'a'.repeat(64);
const image = 'pawprint.vigilis.online/librekat/ocideck-ci:flutter-3@sha256:' + 'b'.repeat(64);
const source = 'd'.repeat(40);
const branch = 'codex/release-candidate-v0.7.33-' + source;
const ref = 'refs/heads/' + branch;

function fixture() {
  const calls = [];
  const files = {
    '/proc/self/mountinfo': ['hostname', 'hosts'].map(name =>
      `1 2 8:1 /var/lib/docker/containers/${cid}/${name} /etc/${name} rw - ext4 /dev/a rw`).join('\n'),
    '/proc/net/route': 'Iface Destination Gateway Flags RefCnt Use Metric Mask\neth0 00000000 010012AC 0003 0 0 0 00000000\n',
    '/sys/fs/cgroup/cpu.max': '400000 100000\n', '/sys/fs/cgroup/memory.max': '8589934592\n',
  };
  const receipt = { schema: 'ocideck-linux-worker-v1', task: 123, container: cid,
    hostname: 'builder', issued: 1000, cpus: 4, memory_bytes: 8589934592, image, isolated: true };
  const run = { repository: { full_name: 'LibreKAT/Ocideck', id: 2 }, id: 40, commit_sha: source,
    prettyref: branch, status: 'running', workflow_id: 'linux-worker.yml', trigger_event: 'push',
    event_payload: JSON.stringify({ ref, after: source }) };
  const job = { id: 88, run_id: 40, repo_id: 2, attempt: 1, task_id: 123, name: 'linux-worker',
    status: 'running', runs_on: ['ocideck-linux-release'] };
  const jobs = [job];
  const options = {
    publicKey, now: () => 1000000, read: path => files[path], hostname: () => 'builder',
    checkout: () => source,
    env: { GITHUB_REPOSITORY: 'LibreKAT/Ocideck', GITHUB_JOB: 'linux-worker', GITHUB_REF: ref,
      GITHUB_SHA: source, GITHUB_RUN_ID: '40', EXPECTED_IMAGE: image, FORGEJO_TOKEN: 'test-only' },
    request: async ({ url, token }) => {
      assert.equal(token, 'test-only');
      calls.push(url);
      return url.endsWith('/jobs') ? jobs : run;
    },
    proof: () => {
      const data = Buffer.from(JSON.stringify(receipt));
      return JSON.stringify({ payload: data.toString('base64'),
        signature: sign(null, data, privateKey).toString('base64') });
    },
  };
  return { calls, files, options, receipt, run, job, jobs };
}

test('bindt een ondertekend bewijs aan de actuele taak zonder Docker-aanroep', async () => {
  for (const event of ['push', 'workflow_dispatch']) {
    const f = fixture();
    f.run.trigger_event = event;
    if (event === 'workflow_dispatch') f.run.event_payload = JSON.stringify({ ref });
    const check = await enforce(f.options);
    assert.deepEqual(check, { source, run: 40, job: 88, task: 123, attempt: 1,
      container: cid, image, cpus: 4, memory_bytes: 8589934592 });
    const api = 'https://pawprint.vigilis.online/api/v1/repos/LibreKAT/Ocideck/actions/runs/40';
    assert.deepEqual(f.calls, [api, api + '/jobs']);
  }
});

test('weigert onjuist bewijs en afwijkende kernelgrenzen vóór een API-verzoek', async () => {
  for (const change of [
    f => { delete f.options.publicKey; },
    f => { f.options.read = () => ''; },
    f => { f.options.proof = () => '{}'; },
    f => { f.options.checkout = () => 'f'.repeat(40); },
    f => { f.options.env.GITHUB_REF = 'refs/heads/main'; },
    f => { f.receipt.container = 'f'.repeat(64); },
    f => { f.receipt.hostname = 'other'; },
    f => { f.receipt.isolated = false; },
    f => { f.receipt.image += 'x'; },
    f => { f.receipt.cpus = 2; },
    f => { f.receipt.memory_bytes = 1; },
    f => { f.receipt.issued = 0; },
    f => { f.receipt.issued = 1060; },
    f => { f.files['/sys/fs/cgroup/cpu.max'] = 'max 100000'; },
    f => { f.files['/sys/fs/cgroup/cpu.max'] = '200000 100000'; },
    f => { f.files['/sys/fs/cgroup/memory.max'] = 'max'; },
  ]) {
    const f = fixture();
    change(f);
    await assert.rejects(enforce(f.options));
    assert.deepEqual(f.calls, []);
  }
});

test('weigert pogingen bij onjuiste herkomst of een dubbelzinnige taak', async () => {
  for (const change of [
    f => { f.run.trigger_event = 'pull_request'; },
    f => { f.run.workflow_id = 'linux-extra.yml'; },
    f => { f.run.repository.full_name = 'other/repository'; },
    f => { f.run.commit_sha = 'f'.repeat(40); },
    f => { f.run.status = 'success'; },
    f => { f.run.event_payload = JSON.stringify({ ref, after: 'f'.repeat(40) }); },
    f => { f.job.task_id++; },
    f => { f.job.name = 'other'; },
    f => { f.job.status = 'success'; },
    f => { f.job.runs_on = ['docker']; },
    f => { f.job.attempt = 0; },
    f => { f.jobs.push(f.job); },
  ]) {
    const f = fixture();
    change(f);
    await assert.rejects(enforce(f.options));
  }
});
