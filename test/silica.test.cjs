const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const {chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} = require('node:fs');
const {tmpdir} = require('node:os');
const {join} = require('node:path');
const {test} = require('node:test');

const windows = process.platform === 'win32';

function run(task, env) {
  return spawnSync('bash', ['scripts/setup-silica.sh', task], {
    cwd: join(__dirname, '..'), encoding: 'utf8',
    env: {...process.env, RUNNER_OS: windows ? 'Windows' : 'Linux', RUNNER_TEMP: tmpdir(), ...env},
  });
}

test('only a full commit SHA selects a Silica compiler', () => {
  const sha = '0123456789abcdef0123456789abcdef01234567';
  assert.equal(run('validate', {SILICA_VERSION: sha}).status, 0);
  for (const bad of ['', 'main', 'v1.0.0', sha.slice(0, 7), sha.toUpperCase(), `${sha}0`, `${sha}\nmain`]) {
    const result = run('validate', {SILICA_VERSION: bad});
    assert.equal(result.status, 1, bad);
    assert.match(result.stderr, /full lowercase commit SHA/);
  }
});

test('export publishes a working compiler and rejects a broken one', {skip: windows}, () => {
  const directory = mkdtempSync(join(tmpdir(), 'mp-build-silica-'));
  try {
    const bin = join(directory, 'silica', 'bin');
    const files = Object.fromEntries(['GITHUB_PATH', 'GITHUB_ENV', 'GITHUB_OUTPUT'].map(key => [key, join(directory, key)]));
    for (const file of Object.values(files)) writeFileSync(file, '');
    mkdirSync(bin, {recursive: true});
    const slc = join(bin, 'slc');
    const install = status => {
      writeFileSync(slc, `#!/bin/sh\nexit ${status}\n`);
      chmodSync(slc, 0o755);
    };
    install(1);
    assert.notEqual(run('export', {RUNNER_TEMP: directory, ...files}).status, 0);
    assert.equal(readFileSync(files.GITHUB_PATH, 'utf8'), '');
    install(0);
    assert.equal(run('export', {RUNNER_TEMP: directory, ...files}).status, 0);
    assert.equal(readFileSync(files.GITHUB_PATH, 'utf8'), `${bin}\n`);
    assert.equal(readFileSync(files.GITHUB_ENV, 'utf8'), `SLC=${slc}\n`);
    assert.equal(readFileSync(files.GITHUB_OUTPUT, 'utf8'), `slc=${slc}\n`);
  } finally {
    rmSync(directory, {recursive: true, force: true});
  }
});
