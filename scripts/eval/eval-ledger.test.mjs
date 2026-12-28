import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { summarizeLedger, readLedger } from './eval-ledger.mjs';

// the same two files EvalLedgerTest reads, so the Java guard and this report cannot disagree
const fixtures = new URL('../../backend/src/test/resources/eval/full-measure/', import.meta.url);
const fixture = fileURLToPath(new URL('ledger-fixture.jsonl', fixtures));
const expected = JSON.parse(fs.readFileSync(new URL('ledger-fixture-totals.json', fixtures), 'utf8'));
const script = fileURLToPath(new URL('./eval-ledger.mjs', import.meta.url));

const cli = (...args) => spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' });
const ledgerWith = (phase, claudeUsd, openaiUsd = 0) => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'ledger-')), 'ledger.jsonl');
  fs.writeFileSync(file, [
    { type: 'begin', id: 'a', phase, feature: 'f', itemId: 'i', estimateUsd: 0.05 },
    { type: 'settle', id: 'a', claudeUsd, openaiUsd },
  ].map((l) => JSON.stringify(l)).join('\n') + '\n');
  return file;
};

test('totals equal the Java fixture', () => {
  const s = summarizeLedger(readLedger(fixture));
  assert.equal(s.providers.claude.usd, expected.claudeUsd);
  assert.equal(s.providers.openai.usd, expected.openaiUsd);
  for (const [phase, want] of Object.entries(expected.phases)) {
    assert.equal(s.phases[phase].claudeUsd, want.claudeUsd, phase);
    assert.equal(s.phases[phase].openaiUsd, want.openaiUsd, phase);
  }
  assert.deepEqual(s.features, expected.features);
  assert.deepEqual(s.over, []);
});

test('prints json and exits 0 inside the limits', () => {
  const r = cli('--file', fixture, '--json');
  assert.equal(r.status, 0, r.stderr);
  assert.equal(JSON.parse(r.stdout).providers.claude.limitUsd, 70);
});

test('prints phases, providers and features', () => {
  const r = cli('--file', fixture);
  for (const word of ['MEASURE', 'claude', 'openai', 'proactive_memoir/generate']) assert.ok(r.stdout.includes(word), word);
});

test('exit code 1 when a phase share is passed, 0 when exactly spent', () => {
  assert.equal(cli('--file', ledgerWith('SMOKE', 1.41)).status, 1);
  assert.equal(cli('--file', ledgerWith('SMOKE', 1.4)).status, 0);
});

test('exit code 1 when the Claude total is passed', () => {
  const s = summarizeLedger(readLedger(ledgerWith('TUNE', 70.01)));
  assert.ok(s.over.includes('claude'));
  assert.equal(cli('--file', ledgerWith('TUNE', 70.01)).status, 1);
});

test('exit code 1 when the OpenAI line is passed', () => {
  const r = cli('--file', ledgerWith('MEASURE', 0.01, 3.000001));
  assert.equal(r.status, 1);
  assert.match(r.stdout, /OVER.*openai/i);
});

test('a ledger not yet written counts nothing', () => {
  assert.equal(cli('--file', path.join(os.tmpdir(), 'no-such-ledger.jsonl')).status, 0);
});

test('refuses a damaged line instead of dropping spend', () => {
  const file = ledgerWith('SMOKE', 0.01);
  fs.appendFileSync(file, '{"type":"settle","id"');
  assert.notEqual(cli('--file', file).status, 0);
});
