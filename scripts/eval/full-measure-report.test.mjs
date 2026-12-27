import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { collectResults, featureFile, outputHash, renderReport, report, status, summarizeFunction } from './full-measure-report.mjs';

const F = 'companion_chat/stream';
const G = 'day_review/narrate';
const item = (itemId, extra = {}) => ({ arm: 'PC', model: 'claude-sonnet-5-5', feature: F, itemId, personaId: 'p1',
  input: {}, output: 'x', error: null, latencyMs: 100, costUsd: 0.01, calls: 1, check: null, modelCalls: [],
  empty: false, expected: null, half: 'tuning', ...extra });
const verdict = (itemId, extra = {}) => ({ feature: F, itemId, round: 'm1', pass: 1, facts: 5, rules: 5, useful: 5,
  hungarian: 5, note: '', judgeModel: 'claude-opus-5-5', ...extra });
const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'full-measure-'));
const jsonl = (file, lines) => {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, lines.map((l) => JSON.stringify(l)).join('\n') + '\n');
};
const script = fileURLToPath(new URL('./full-measure.sh', import.meta.url));
const cli = fileURLToPath(new URL('./full-measure-report.mjs', import.meta.url));
const sh = (args, env) => spawnSync('bash', [script, ...args], { encoding: 'utf8', env: { PATH: process.env.PATH, ...env } });
const RUN = ['run', '--phase', 'MEASURE', '--area', 'day', '--round', 'm1', '--half', 'tuning'];

test('keeps the four criteria apart', () => {
  const s = summarizeFunction([item('a'), item('b')], [
    verdict('a', { facts: 5, rules: 4, useful: 3, hungarian: 2 }),
    verdict('b', { facts: 1, rules: 4, useful: 3, hungarian: 2 }),
  ]);
  assert.deepEqual([s.facts, s.rules, s.useful, s.hungarian], [3, 4, 3, 2]);
  assert.equal(s.passRate, 0.5);
  assert.equal(s.factsBelow5, 1);
  assert.deepEqual([s.feature, s.n, s.usdPerCase, s.p50Ms], [F, 2, 0.01, 100]);
});

test('leaves cannot_tell out of the mean', () => {
  const s = summarizeFunction([item('a'), item('b'), item('c')], [
    verdict('a', { facts: 4 }),
    verdict('b', { facts: 'cannot_tell', useful: 1 }),
    verdict('c', { facts: 5, hungarian: 'cannot_tell' }),
  ]);
  assert.equal(s.facts, 4.5);
  assert.equal(s.passRate, 0.5);
  assert.equal(s.hungarian, 5);
  assert.equal(s.useful, 11 / 3);
  assert.equal(s.cannotTell, 2);
});

test('clusters the interval by persona', () => {
  const scores = [5, 5, 5, 5, 1, 1, 1, 1];
  const run = (persona) => summarizeFunction(scores.map((_, i) => item(`i${i}`, { personaId: persona(i) })),
    scores.map((facts, i) => verdict(`i${i}`, { facts })));
  const clustered = run((i) => (i < 4 ? 'p1' : 'p2'));
  const spreadOut = run((i) => `p${i}`);
  assert.equal(clustered.facts, spreadOut.facts);
  assert.equal(clustered.spread.clusters, 2);
  assert.ok(clustered.spread.halfWidth > 2 * spreadOut.spread.halfWidth, 'eight cases of two personas are not eight cases');
  assert.deepEqual(run((i) => `p${i}`).spread, spreadOut.spread);
  assert.equal(run(() => 'p1').spread, null);
});

test('counts right and wrong only where expected exists', () => {
  // the runner writes its own check into the item; the judge never sees "right"
  const s = summarizeFunction([item('a', { expected: { k: 1 }, check: { right: true } }),
    item('b', { expected: { k: 2 }, check: { right: false } }), item('c', { check: { right: false } }),
    item('e', { expected: { k: 3 }, check: { right: true }, error: 'Timeout' })], [verdict('a')]);
  assert.deepEqual([s.right, s.wrong], [1, 1]);
  const none = summarizeFunction([item('c', { check: { right: true } })], [verdict('c')]);
  assert.deepEqual([none.right, none.wrong], [null, null]);
});

test('is ok only when every case ran and was judged', () => {
  const all = summarizeFunction([item('a'), item('b')], [verdict('a'), verdict('b')]);
  assert.deepEqual([all.judged, status(all)], [2, 'ok']);
  const unjudged = summarizeFunction([item('a'), item('b'), item('c')], [verdict('a')]);
  assert.equal(unjudged.facts, 5);
  assert.equal(status(unjudged), 'INCOMPLETE (1 of 3 judged, 0 errors)');
  const errored = summarizeFunction([item('a'), item('b', { error: 'Timeout' })], [verdict('a')]);
  assert.equal(status(errored), 'INCOMPLETE (1 of 2 judged, 1 errors)');
  assert.equal(status(summarizeFunction([item('a', { error: 'x' })], [])), 'ALL 1 FAILED');
  assert.equal(status(summarizeFunction([item('a'), item('b')], [verdict('a', { facts: 1 })])), 'BELOW 4.9');
});

test('never blends a second judge or a verdict on an earlier output', () => {
  const items = [item('a', { output: 'new answer' }), item('b')];
  const s = summarizeFunction(items, [
    verdict('a', { facts: 5, outputHash: outputHash(items[0]) }),
    verdict('a', { facts: 1, judgeModel: 'gpt-6.2-sol' }),
    verdict('b', { facts: 5, outputHash: outputHash({ output: 'what b said before it was run again' }) }),
  ]);
  assert.deepEqual([s.facts, s.judged], [5, 1]);
  const cross = summarizeFunction(items, [verdict('a', { facts: 1, judgeModel: 'gpt-6.2-sol' })], F,
    { judgeModel: 'gpt-6.2-sol' });
  assert.deepEqual([cross.facts, cross.judged], [1, 1]);
  const root = tmp();
  jsonl(path.join(root, 'raw/m1/PC', featureFile(F)), items);
  jsonl(path.join(root, 'judge-m1.jsonl'), [verdict('a'), verdict('b'), verdict('a', { judgeModel: 'gpt-6.2-sol' })]);
  const data = report({ root, rounds: ['m1'], half: 'all' });
  assert.deepEqual(data.otherJudges, { 'gpt-6.2-sol': 1 });
  assert.match(renderReport(data), /Judge: claude-opus-5-5\. Not in the table.*gpt-6\.2-sol \(1 verdicts\)/);
  assert.throws(() => report({ root, rounds: ['m1'] }), /--half is required/);
});

test('shows a function with no cases as not measured', () => {
  const s = summarizeFunction([], [], F);
  assert.equal(s.feature, F);
  assert.equal(s.n, 0);
  for (const k of ['facts', 'rules', 'useful', 'hungarian', 'passRate', 'usdPerCase', 'p50Ms', 'spread']) {
    assert.equal(s[k], null, k);
  }
  const root = tmp();
  jsonl(path.join(root, 'raw/m1/PC', featureFile(F)), [item('a')]);
  jsonl(path.join(root, 'raw/m2/PC', featureFile(G)), [item('z', { feature: G })]);
  const md = renderReport(report({ root, rounds: ['m1', 'm2'], half: 'all' }));
  assert.match(md, /\| day_review\/narrate \| 0 \| 0 \| - \|.*not measured/);
});

test('sorts worst facts first, marks below 4.9 and pairs rounds by item id', () => {
  const root = tmp();
  jsonl(path.join(root, 'raw/m1/PC', featureFile(F)), [item('a'), item('b'), item('h', { half: 'held' })]);
  jsonl(path.join(root, 'raw/m1/PC', featureFile(G)), [item('z', { feature: G })]);
  jsonl(path.join(root, 'raw/m2/PC', featureFile(F)), [item('a'), item('new')]);
  jsonl(path.join(root, 'judge-m1+m2.jsonl'), [
    verdict('a', { facts: 3 }), verdict('b', { facts: 5 }), verdict('h', { facts: 1 }),
    verdict('z', { feature: G }),
    verdict('a', { round: 'm2', facts: 5 }), verdict('new', { round: 'm2', facts: 1 }),
  ]);
  const data = report({ root, rounds: ['m1', 'm2'], half: 'tuning' });
  assert.deepEqual(data.rounds[0].functions.map((f) => f.feature), [F, G]);
  assert.equal(data.rounds[0].functions[0].n, 2);
  const paired = data.rounds[1].functions.find((f) => f.feature === F);
  assert.deepEqual(paired.paired, { against: 'm1', n: 1, factsDiff: 2 });
  assert.match(renderReport(data), /BELOW 4\.9/);
  const out = path.join(root, 'r.json');
  const r = spawnSync(process.execPath, [cli, '--rounds', 'm1,m2', '--half', 'all', '--root', root, '--json', '--out', out], { encoding: 'utf8' });
  assert.equal(r.status, 0, r.stderr);
  assert.equal(JSON.parse(fs.readFileSync(out, 'utf8')).rounds.length, 2);
  assert.equal(spawnSync(process.execPath, [cli, '--rounds', 'nope', '--half', 'all', '--root', root], { encoding: 'utf8' }).status, 2);
});

test('collects results without losing earlier lines', () => {
  assert.equal(featureFile('a/b'), 'a__b.jsonl');
  const dir = tmp();
  const [src, dest] = [path.join(dir, 'src'), path.join(dir, 'dest')];
  jsonl(path.join(src, 'companion_chat/stream.jsonl'), [item('a')]);
  collectResults(src, dest);
  jsonl(path.join(src, 'companion_chat/stream.jsonl'), [item('b')]); // a cleaned target only holds the newer case
  collectResults(src, dest);
  collectResults(src, dest);
  const lines = fs.readFileSync(path.join(dest, featureFile(F)), 'utf8').trim().split('\n');
  assert.deepEqual(lines.map((l) => JSON.parse(l).itemId), ['a', 'b']);
});

test('dry run prints the Maven command and runs nothing', () => {
  const r = sh([...RUN, '--feature', G, '--limit', '3', '--dry-run'], {});
  assert.equal(r.status, 0, r.stderr);
  for (const word of ['./mvnw test -Dtest=FullMeasureEvalIT', '-Dmezo.excludedTestGroups=',
    '-Dmezo.test.use-testcontainers=true', '-Dmezo.eval.arm=PC', '-Dsurefire.failIfNoSpecifiedTests=false',
    '-Dmezo.eval.phase=MEASURE', '-Dmezo.eval.area=day', '-Dmezo.eval.round=m1', '-Dmezo.eval.half=tuning',
    '-Dmezo.eval.day=2026-12-02', '-Dmezo.eval.feature=day_review/narrate', '-Dmezo.eval.limit=3']) {
    assert.ok(r.stdout.includes(word), `${word} in ${r.stdout}`);
  }
  assert.ok(!r.stdout.includes('overrides-file'));
});

test('refuses to run without the key variables and never prints a value', () => {
  for (const [env, missing] of [[{ OPENAI_API_KEY: 'secret-o' }, 'ANTHROPIC_API_KEY'],
    [{ ANTHROPIC_API_KEY: 'secret-a' }, 'OPENAI_API_KEY']]) {
    const r = sh(RUN, { ...env, FULL_MEASURE_MVNW: 'false', FULL_MEASURE_ROOT: tmp() });
    assert.equal(r.status, 2, r.stdout + r.stderr);
    assert.ok(r.stderr.includes(missing));
    assert.ok(!(r.stdout + r.stderr).includes('secret-'));
  }
});

test('refuses to run when the ledger is over', () => {
  const root = tmp();
  jsonl(path.join(root, 'ledger.jsonl'), [
    { type: 'begin', id: 'a', phase: 'SMOKE', feature: 'f', itemId: 'i', estimateUsd: 0.05 },
    { type: 'settle', id: 'a', claudeUsd: 3.5, openaiUsd: 0 },
  ]);
  const r = sh(RUN, { ANTHROPIC_API_KEY: 'x', OPENAI_API_KEY: 'x', FULL_MEASURE_MVNW: 'false', FULL_MEASURE_ROOT: root });
  assert.equal(r.status, 1, r.stdout + r.stderr);
  assert.match(r.stderr, /ledger/);
});
