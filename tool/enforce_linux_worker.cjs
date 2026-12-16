#!/usr/bin/env node
'use strict';

// Alleen de publieke sleutel van de aparte Linux-runner. De job krijgt geen Docker-toegang.
const fs = require('node:fs');
const os = require('node:os');
const { execFileSync } = require('node:child_process');
const { verify } = require('node:crypto');
const { setTimeout: sleep } = require('node:timers/promises');
const { kernelIdentity, cpuMax, requestJSON } = require('./enforce_release_cpu.cjs');

const KEY = `-----BEGIN PUBLIC KEY-----
MCowBQYDK2VwAyEAGbckLhU4aL60IZt6BSEcvHOCctX5uHeacVFzcbWuJM4=
-----END PUBLIC KEY-----`;
const API = 'https://pawprint.vigilis.online/api/v1/repos/LibreKAT/Ocideck/actions/runs/';
const FILE = '/run/ocideck-linux-worker.json';
const MEMORY = 8 * 1024 ** 3;
const CANDIDATE = /^refs\/heads\/(codex\/release-candidate-v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)-([a-f0-9]{40}))$/;

function requireValue(ok, phase) {
  if (!ok) throw new Error(phase);
}

function decode(value) {
  const bytes = Buffer.from(value, 'base64');
  requireValue(bytes.toString('base64') === value, 'codering');
  return bytes;
}

function readProof() {
  const fd = fs.openSync(FILE, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK);
  try {
    const stat = fs.fstatSync(fd);
    requireValue(stat.isFile() && stat.uid === 0 && stat.size <= 4096, 'bestand');
    return fs.readFileSync(fd, 'utf8');
  } finally {
    fs.closeSync(fd);
  }
}

async function waitForProof() {
  for (let i = 0; i < 60; i++) {
    try {
      return readProof();
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
      await sleep(1000);
    }
  }
  throw new Error('geen bewijs ontvangen');
}

function head() {
  return execFileSync('git', ['-c', 'safe.directory=' + process.cwd(), 'rev-parse', '--verify', 'HEAD'],
    { encoding: 'utf8', timeout: 10000, stdio: ['ignore', 'pipe', 'ignore'] }).trim();
}

function checkLimits(read) {
  const cpu = cpuMax(read('/sys/fs/cgroup/cpu.max'));
  requireValue(cpu.quota === 4 * cpu.period
    && read('/sys/fs/cgroup/memory.max').trim() === String(MEMORY), 'kernelgrenzen');
}

async function enforce({ env = process.env, read = path => fs.readFileSync(path, 'utf8'),
  proof = waitForProof, publicKey = KEY, hostname = os.hostname, checkout = head,
  request = requestJSON, now = Date.now } = {}) {
  const branch = CANDIDATE.exec(env.GITHUB_REF || '');
  const source = env.GITHUB_SHA;
  const runID = Number(env.GITHUB_RUN_ID);
  requireValue(env.GITHUB_REPOSITORY === 'LibreKAT/Ocideck' && env.GITHUB_JOB === 'linux-worker'
    && branch && branch[2] === source && checkout() === source
    && /^[1-9]\d*$/.test(env.GITHUB_RUN_ID) && Number.isSafeInteger(runID)
    && env.FORGEJO_TOKEN && !/[\r\n]/.test(env.FORGEJO_TOKEN)
    && /^pawprint\.vigilis\.online\/librekat\/ocideck-ci(?::[A-Za-z0-9._-]+)?@sha256:[a-f0-9]{64}$/.test(env.EXPECTED_IMAGE),
  'bron');

  const envelope = JSON.parse(await proof());
  const bytes = decode(envelope.payload);
  const signature = decode(envelope.signature);
  requireValue(signature.length === 64 && verify(null, bytes, publicKey, signature), 'handtekening');
  const data = JSON.parse(bytes.toString('utf8'));
  const self = kernelIdentity(read('/proc/self/mountinfo'), read('/proc/net/route'));
  const age = Math.floor(now() / 1000) - data.issued;
  requireValue(data.schema === 'ocideck-linux-worker-v1' && Number.isSafeInteger(data.issued)
    && age >= -15 && age <= 600 && data.container === self.id && data.hostname === hostname()
    && data.image === env.EXPECTED_IMAGE && data.isolated === true
    && data.cpus === 4 && data.memory_bytes === MEMORY
    && Number.isSafeInteger(data.task) && data.task > 0, 'container');
  checkLimits(read);

  const deadline = now() + 90000;
  async function get(suffix) {
    for (let attempt = 1; ; attempt++) {
      try {
        return await request({ url: API + runID + suffix, token: env.FORGEJO_TOKEN, deadline });
      } catch (error) {
        if (error.constructor.name !== 'RetryableForgejoRead' || attempt >= 3 || now() >= deadline) throw error;
      }
    }
  }
  const run = await get('');
  requireValue(run.id === runID && run.repository?.full_name === env.GITHUB_REPOSITORY
    && Number.isSafeInteger(run.repository.id) && run.repository.id > 0
    && run.commit_sha === source && run.status === 'running'
    && run.workflow_id === 'linux-worker.yml' && run.prettyref === branch[1]
    && ['push', 'workflow_dispatch'].includes(run.trigger_event), 'uitvoering');
  const payload = JSON.parse(run.event_payload);
  requireValue(payload.ref === env.GITHUB_REF && (run.trigger_event !== 'push' || payload.after === source),
    'kandidaat');
  const jobs = await get('/jobs');
  requireValue(Array.isArray(jobs) && jobs.length < 100, 'taken');
  const matches = jobs.filter(job => job?.task_id === data.task);
  const job = matches[0];
  requireValue(matches.length === 1 && job.status === 'running' && job.run_id === runID
    && job.repo_id === run.repository.id && Number.isSafeInteger(job.id) && job.id > 0
    && Number.isSafeInteger(job.attempt) && job.attempt > 0 && job.name === 'linux-worker'
    && Array.isArray(job.runs_on) && job.runs_on.length === 1
    && job.runs_on[0] === 'ocideck-linux-release', 'taak');
  checkLimits(read);
  return { source, run: runID, job: job.id, attempt: job.attempt, task: data.task,
    container: data.container, image: data.image, cpus: data.cpus, memory_bytes: MEMORY };
}

if (require.main === module) {
  enforce().then(result => console.log(JSON.stringify(result))).catch(error => {
    // Druk nooit serverinhoud of parserfouten met meegestuurde data af.
    const reason = /^[a-z ]{1,32}$/.test(error.message) ? error.message : 'controle mislukt';
    console.error('Linux-worker geweigerd (' + reason + ')');
    process.exitCode = 1;
  });
}

module.exports = { enforce };
