import { test } from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { blindItem, parseVerdict, shouldStop, costOf, rng, CRITERIA, claudeVerdictSchema, claudeCostOf, judgeRoute,
  subscriptionArgs, parseSubscriptionResult, JUDGE_PRICES, DEFAULT_JUDGE_MODEL, judgeWithRetry, defaultVia,
  runJudge, itemRandom, judgedLine } from './model-compare-judge.mjs';

const rubric = JSON.parse(fs.readFileSync(new URL('./model-compare-rubrics.json', import.meta.url), 'utf8'));
const item = (arm, model, output, error = null) => ({ arm, model, feature: 'chat_deep', itemId: 'q1', personaId: 'p1',
  input: 'Hogy aludtam a héten?', output, error, context: 'Célkalória: 3100 kcal',
  lookups: [{ name: 'get_sleep', args: 'days=7', text: 'átlag 6,1 óra' }] });
const byArm = {
  L56: item('L56', 'gpt-5.6-luna', 'Átlag 6,1 óra.'),
  T61: item('T61', 'gpt-6.1-terra', 'Hat óra körül.'),
  L6: item('L6', 'gpt-6-luna', '', 'TimeoutException'),
};

test('blindPromptContainsNoModelIds', () => {
  const b = blindItem(byArm, { feature: 'chat_deep', rubric, personaSummary: 'persona', random: rng(1) });
  const text = b.system + b.user;
  for (const leak of ['gpt-', 'luna', 'terra', 'L56', 'T61', 'L6']) assert.ok(!text.includes(leak), leak);
  assert.deepEqual(b.labels, ['A', 'B']);
  assert.deepEqual(Object.values(b.labelToArm).sort(), ['L56', 'T61']);
});

test('labelsAreShuffledPerItem', () => {
  const random = rng(7);
  const orders = new Set();
  for (let i = 0; i < 20; i++) {
    orders.add(blindItem(byArm, { feature: 'chat_deep', rubric, random }).labelToArm.A);
  }
  assert.equal(orders.size, 2);
});

test('criteriaOrderIsShuffled', () => {
  const random = rng(3);
  const firsts = new Set();
  for (let i = 0; i < 30; i++) firsts.add(blindItem(byArm, { feature: 'chat_deep', rubric, random }).criteria[0]);
  assert.ok(firsts.size > 1);
});

test('parseVerdictRejectsMissingLabel', () => {
  const ok = { label: 'A', ...Object.fromEntries(CRITERIA.map((c) => [c, 4])), note: '' };
  assert.throws(() => parseVerdict({ scores: [ok] }, ['A', 'B']), /missing label/);
  assert.throws(() => parseVerdict({ scores: [{ ...ok, facts: 6 }] }, ['A']), /bad facts/);
  assert.equal(parseVerdict(JSON.stringify({ scores: [ok] }), ['A']).A.facts, 4);
});

test('stopsBeforeCap', () => {
  assert.equal(shouldStop(14.97, 0.05, 15), true);
  assert.equal(shouldStop(14.9, 0.05, 15), false);
});

test('costOfPricesCachedTokensSeparately', () => {
  const usage = { prompt_tokens: 1_000_000, prompt_tokens_details: { cached_tokens: 500_000 }, completion_tokens: 100_000 };
  assert.equal(costOf(usage, { input: 8, cached: 0.4, output: 40 }), 4 + 0.2 + 4);
});

test('personaContextDatesEveryDayIndex', async () => {
  const { personaContext, dateOf } = await import('./model-compare-judge.mjs');
  assert.equal(dateOf('2026-12-14', 27), '2026-12-13');
  assert.equal(dateOf('2026-12-14', 0), '2026-11-16');
  const ctx = personaContext({ id: 'x', sleep: Array.from({ length: 28 }, (_, i) => [7, i]),
    meals: [{ day: 27, name: 'Zab' }] }, '2026-12-14');
  assert.ok(ctx.includes('"2026-12-13":[7,27]'));
  assert.ok(ctx.includes('"date":"2026-12-13"'));
});

test('groundsOnTheModelInputWhenCaptured', () => {
  const withInput = { L56: { ...item('L56', 'gpt-5.6-luna', 'Szöveg.'), modelInput: 'SYSTEM:\nszabály\n\nUSER:\nheti pontszám 71' } };
  const b = blindItem(withInput, { feature: 'proactive_weekly_review', rubric, personaSummary: 'NYERS PERSONA', random: rng(2) });
  assert.ok(b.user.includes('heti pontszám 71'));
  assert.ok(!b.user.includes('NYERS PERSONA'));
});

test('chatIsGroundedOnSnapshotAndEveryLookupOnce', () => {
  const own = { ...byArm.T61, lookups: [...byArm.T61.lookups, { name: 'get_goal', args: '', text: 'céldátum 2027-03-10' }] };
  const b = blindItem({ L56: byArm.L56, T61: own }, { feature: 'chat_deep', rubric, personaSummary: 'NYERS PERSONA', random: rng(1) });
  for (const seen of ['Célkalória: 3100 kcal', 'céldátum 2027-03-10', 'NYERS PERSONA']) assert.ok(b.user.includes(seen), seen);
  assert.equal(b.user.split('átlag 6,1 óra').length - 1, 1, 'the same lookup of two answers is shown once');
});

test('refusesAChatItemWithoutItsLookups', () => {
  const old = { L56: { ...byArm.L56, lookups: undefined } };
  assert.throws(() => blindItem(old, { feature: 'chat_deep', rubric, personaSummary: 'p', random: rng(1) }), /no recorded lookups/);
  assert.doesNotThrow(() => blindItem({ L56: { ...byArm.L56, lookups: [] } }, { feature: 'chat_deep', rubric, random: rng(1) }));
});

test('aFailedOrDifferentLookupNeverHidesAGoodOne', () => {
  const call = (text, failed = false) => [{ name: 'get_fuel_log', args: 'days=7', text, failed }];
  const b = blindItem({
    L56: { ...byArm.L56, lookups: [...call('1500 kcal'), { name: 'propose_meal', args: '', text: 'KITALÁLT KÁRTYA' }] },
    T61: { ...byArm.T61, lookups: call('Nem érkezett meg időben az adat.', true) },
    T62: { ...byArm.T61, arm: 'T62', lookups: call('1600 kcal') },
  }, { feature: 'chat_deep', rubric, random: rng(1) });
  for (const seen of ['1500 kcal', '1600 kcal']) assert.ok(b.user.includes(seen), seen);
  assert.ok(!b.user.includes('Nem érkezett meg'), 'a failed lookup is not data');
  assert.ok(!b.user.includes('KITALÁLT KÁRTYA'), 'a card one answer proposed is not user data');
});

test('theModelNamePicksTheProviderAndTheDefaultIsClaude', () => {
  assert.equal(judgeRoute(DEFAULT_JUDGE_MODEL), 'anthropic');
  assert.equal(judgeRoute('claude-sonnet-5-5', 'api'), 'anthropic');
  assert.equal(judgeRoute('gpt-6.2-sol'), 'openai');
  assert.equal(judgeRoute('claude-opus-5-5', 'subscription'), 'subscription');
  assert.throws(() => judgeRoute('gpt-6.2-sol', 'subscription'), /Claude model/);
  assert.throws(() => judgeRoute('claude-opus-5-5', 'batch'), /unknown --via/);
});

test('claudeSchemaHasNoNumericBounds', () => {
  const schema = claudeVerdictSchema(['A', 'B']);
  const item = schema.properties.scores.items;
  assert.equal(JSON.stringify(schema).includes('minimum'), false);
  assert.deepEqual(item.properties.facts, { type: 'integer', enum: [1, 2, 3, 4, 5] });
  assert.deepEqual(item.properties.label.enum, ['A', 'B']);
  assert.equal(item.additionalProperties, false);
  assert.deepEqual(item.required, ['label', ...CRITERIA, 'note']);
});

test('claudeCostCountsCacheReadsAndWritesBesideTheInput', () => {
  const usage = { input_tokens: 1_000_000, cache_read_input_tokens: 1_000_000, cache_creation_input_tokens: 1_000_000,
    output_tokens: 1_000_000 };
  assert.equal(claudeCostOf(usage, JUDGE_PRICES['claude-opus-5-5']), 4 + 0.2 + 5 + 20);
});

test('subscriptionCallCarriesNoToolsAndNoSettings', () => {
  const argv = subscriptionArgs({ model: 'claude-opus-5-5', system: 'S', labels: ['A'], effort: 'medium' });
  assert.equal(argv[argv.indexOf('--tools') + 1], '');
  assert.equal(argv[argv.indexOf('--setting-sources') + 1], '');
  assert.ok(argv.includes('--strict-mcp-config') && argv.includes('--no-session-persistence'));
  assert.equal(JSON.parse(argv[argv.indexOf('--json-schema') + 1]).properties.scores.type, 'array');
});

test('subscriptionResultIsTheVerdictOrTheReasonItFailed', () => {
  assert.deepEqual(parseSubscriptionResult(JSON.stringify({ is_error: false, structured_output: { scores: [] } })), { scores: [] });
  assert.equal(parseSubscriptionResult(JSON.stringify({ is_error: false, result: '{"scores":[]}' })), '{"scores":[]}');
  assert.throws(() => parseSubscriptionResult(JSON.stringify({ is_error: true, result: 'OAuth session expired' })), /OAuth session expired/);
  assert.throws(() => parseSubscriptionResult('not json'), /did not answer with JSON/);
});

test('theJudgeIsToldToApplyTheFactsCapLiterally', () => {
  const rubric = JSON.parse(fs.readFileSync(new URL('./model-compare-rubrics.json', import.meta.url), 'utf8'));
  const byArm = { L6: { arm: 'L6', feature: 'proactive_feed', itemId: 'x', input: 'task', output: 'answer', modelInput: 'in' } };
  const { system } = blindItem(byArm, { feature: 'proactive_feed', rubric, personaSummary: 'p', random: rng(1) });
  assert.match(system, /facts score is 1/);
  assert.match(system, /Write each note in Hungarian/);
});

test('anIncompleteVerdictIsAskedAgainAndEveryAttemptIsPaidFor', async () => {
  const score = (label) => ({ label, facts: 5, rules: 5, useful: 5, hungarian: 5, note: 'n' });
  const answers = [{ text: JSON.stringify({ scores: [score('A')] }), costUsd: 0.5 },
    { text: JSON.stringify({ scores: [score('A'), score('B')] }), costUsd: 0.25 }];
  let calls = 0;
  const verdict = await judgeWithRetry(async () => answers[calls++], ['A', 'B']);
  assert.equal(calls, 2);
  assert.equal(verdict.costUsd, 0.75);
  assert.deepEqual(Object.keys(verdict.byLabel), ['A', 'B']);
});

test('aVerdictThatStaysIncompleteFailsWithItsReasonAfterThreeAttempts', async () => {
  let calls = 0;
  await assert.rejects(judgeWithRetry(async () => { calls++; return { text: '{"scores":[]}', costUsd: 0.1 }; }, ['A']),
    /missing label\(s\) A \(3 attempts\)/);
  assert.equal(calls, 3);
});

test('aClaudeJudgeRunsOnTheSubscriptionUnlessToldOtherwise', () => {
  assert.equal(judgeRoute(DEFAULT_JUDGE_MODEL, defaultVia(DEFAULT_JUDGE_MODEL)), 'subscription');
  assert.equal(judgeRoute('gpt-6.2-sol', defaultVia('gpt-6.2-sol')), 'openai');
});

// Full-measure judging (mezo-r36n9.534): new layout, new-style items, a fake judge in place of the CLI.
const KEY = 'companion_hypothesis/critique';
const call = (user, over = {}) => ({ feature: 'companion_hypothesis', operation: 'critique', model: 'claude-sonnet-5-5',
  system: 'Te kritikus vagy.', history: '', user, response: '{}', status: 'success', callKind: 'CHAT', latencyMs: 10, ...over });
const caseLine = (itemId, output, over = {}) => ({ arm: 'PC', model: 'claude-sonnet-5-5', feature: KEY, itemId, personaId: 'p1',
  input: null, output, error: null, empty: false, expected: null, half: 'tuning', modelCalls: [call(`adat ${itemId}`)], ...over });

function measureRoot(rounds) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'judge-'));
  for (const [round, lines] of Object.entries(rounds)) {
    const dir = path.join(root, 'raw', round, 'PC');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'companion_hypothesis__critique.jsonl'), lines.map((l) => JSON.stringify(l)).join('\n'));
  }
  return root;
}

/** Scores every label of every case it is shown; `drop` hides a case from the reply, `values` overrides a criterion. */
function reply(request, { drop = [], values = {} } = {}) {
  const score = (label) => ({ label, ...Object.fromEntries(CRITERIA.map((c) => [c, values[c] ?? 5])), note: 'rendben' });
  const scores = request.caseIds
    ? request.caseIds.filter((id) => !drop.includes(id)).flatMap((id) => request.labels.map((l) => ({ case: id, ...score(l) })))
    : request.labels.map(score);
  return { text: JSON.stringify({ scores }), costUsd: 0 };
}

const verdictsOf = (root, rounds = 'm1') => fs.readFileSync(path.join(root, `judge-${rounds}.jsonl`), 'utf8')
  .split('\n').filter(Boolean).map((l) => JSON.parse(l));
const quiet = () => {};

test('judges any function present in the rubrics', async () => {
  const root = measureRoot({ m1: [caseLine('c1', 'Gyenge.'), caseLine('c2', 'Erős.', { half: 'held' })] });
  const requests = [];
  const result = await runJudge({ root, rounds: 'm1', half: 'tuning', feature: KEY },
    { call: async (r) => { requests.push(r); return reply(r); }, log: quiet });
  assert.equal(result.exitCode, 0);
  assert.equal(requests.length, 1);
  assert.ok(requests[0].system.includes(rubric.features[KEY]));
  assert.deepEqual(verdictsOf(root), [{ feature: KEY, itemId: 'c1', round: 'm1', pass: 1, facts: 5, rules: 5, useful: 5,
    hungarian: 5, note: 'rendben', judgeModel: 'claude-opus-5-5', judgeCostUsd: 0,
    outputHash: crypto.createHash('sha1').update('Gyenge.').digest('hex').slice(0, 12) }]);
});

test('refuses a function without a rubric', async () => {
  const root = measureRoot({ m1: [] });
  await assert.rejects(runJudge({ root, rounds: 'm1', feature: 'nincs/ilyen' },
    { call: async () => assert.fail('no call'), log: quiet }), /no rubric for nincs\/ilyen/);
});

test('excludes cannot_tell from the mean and counts it', async () => {
  const root = measureRoot({ m1: [caseLine('c1', 'x'.repeat(700)), caseLine('c2', 'y'.repeat(700))] });
  let n = 0;
  const result = await runJudge({ root, rounds: 'm1', feature: KEY, parallel: '1' }, { log: quiet,
    call: async (r) => reply(r, { values: { facts: n++ === 0 ? 3 : 'cannot_tell' } }) });
  assert.deepEqual(verdictsOf(root).map((v) => v.facts), [3, 'cannot_tell']);
  assert.deepEqual(result.stats.m1.facts, { mean: 3, n: 1, cannotTell: 1 });
  assert.deepEqual(result.stats.m1.useful, { mean: 5, n: 2, cannotTell: 0 });
  const schema = claudeVerdictSchema(['A'], { cannotTell: true }).properties.scores.items.properties.facts;
  assert.ok(JSON.stringify(schema).includes('cannot_tell'));
});

test('keeps blind labels when resumed after a limit', async () => {
  const lines = (v) => Array.from({ length: 6 }, (_, i) => caseLine(`c${i}`, `${v}-c${i} ${'x'.repeat(700)}`));
  const options = (root) => ({ root, rounds: 'm1,m2', feature: KEY, parallel: '1' });
  // which round's text stood under label A, per case
  const recording = (labels, limit = Infinity) => {
    let n = 0;
    return { log: quiet, call: async (r) => {
      if (n++ === limit) throw new Error('claude CLI: usage limit');
      const [, round, id] = r.user.match(/## Answer A\n([ab])-(c\d)/);
      labels[id] = round;
      return reply(r);
    } };
  };
  const whole = measureRoot({ m1: lines('a'), m2: lines('b') });
  const expected = {};
  await runJudge(options(whole), recording(expected));
  const resumed = measureRoot({ m1: lines('a'), m2: lines('b') });
  const seen = {};
  await assert.rejects(runJudge(options(resumed), recording(seen, 2)), /usage limit/);
  assert.equal(verdictsOf(resumed, 'm1+m2').length, 4);
  const after = await runJudge(options(resumed), recording(seen));
  assert.equal(after.calls, 4);
  assert.equal(verdictsOf(resumed, 'm1+m2').length, 12);
  assert.deepEqual(seen, expected);
  assert.equal(new Set(Object.values(expected)).size, 2, 'labels differ between items');
  assert.equal(itemRandom(466, KEY, 'c1', 1)(), itemRandom(466, KEY, 'c1', 1)());
  assert.notEqual(itemRandom(466, KEY, 'c1', 1)(), itemRandom(466, KEY, 'c1', 2)());
});

test('never runs more than two calls at once', async () => {
  const root = measureRoot({ m1: Array.from({ length: 7 }, (_, i) => caseLine(`c${i}`, 'x'.repeat(700))) });
  let inFlight = 0;
  let peak = 0;
  const result = await runJudge({ root, rounds: 'm1', feature: KEY, parallel: '2' }, { log: quiet, call: async (r) => {
    peak = Math.max(peak, ++inFlight);
    await new Promise((done) => setTimeout(done, 5));
    inFlight--;
    return reply(r);
  } });
  assert.equal(result.calls, 7);
  assert.equal(peak, 2);
  await assert.rejects(runJudge({ root, rounds: 'm1', feature: KEY, parallel: '3' }, { log: quiet }), /--parallel/);
});

test('parses four cases from one reply and retries only the missing one', async () => {
  const root = measureRoot({ m1: [...Array.from({ length: 4 }, (_, i) => caseLine(`c${i}`, `rövid ${i}`)),
    caseLine('c4', 'z'.repeat(600))] });
  const requests = [];
  const result = await runJudge({ root, rounds: 'm1', feature: KEY, batch: '4', parallel: '1' }, { log: quiet,
    call: async (r) => { requests.push(r); return reply(r, { drop: requests.length === 1 ? ['3'] : [] }); } });
  assert.equal(result.calls, 3);
  assert.deepEqual(requests[0].caseIds, ['1', '2', '3', '4']);
  assert.equal(requests[1].caseIds, undefined);
  assert.ok(requests[1].user.includes('rövid 2') && !requests[1].user.includes('rövid 1'));
  assert.ok(requests[2].user.includes('zzz'), 'a 600 character output is judged alone');
  assert.deepEqual(verdictsOf(root).map((v) => v.itemId).sort(), ['c0', 'c1', 'c2', 'c3', 'c4']);
  assert.equal(verdictsOf(root)[0].case, undefined);
});

test('grounds on every captured call', () => {
  const calls = [call('első kérdés', { history: 'korábbi üzenet', response: 'TITOK-VÁLASZ' }),
    call('második kérdés', { operation: 'revise', system: 'Javítsd.' })];
  const byArm = { m1: { arm: 'm1', feature: KEY, itemId: 'c1', output: 'ok', modelCalls: calls },
    m2: { arm: 'm2', feature: KEY, itemId: 'c1', output: 'jó', modelCalls: [calls[0]] } };
  const b = blindItem(byArm, { feature: KEY, rubric, personaSummary: 'NYERS PERSONA', random: rng(1) });
  for (const seen of ['első kérdés', 'második kérdés', 'korábbi üzenet', 'Javítsd.', 'Te kritikus vagy.']) {
    assert.ok(b.user.includes(seen), seen);
  }
  assert.equal(b.user.split('első kérdés').length - 1, 1, 'the same call of two rounds is shown once');
  for (const leak of ['TITOK-VÁLASZ', 'claude-', 'm1', 'm2', 'NYERS PERSONA']) assert.ok(!(b.system + b.user).includes(leak), leak);
});

test('does not show the second look, which carries the first draft', () => {
  const calls = [call('első kérdés'), call('SZÖVEG első vázlat', { operation: 'verdicts+second_look' })];
  const b = blindItem({ m1: { arm: 'm1', feature: KEY, itemId: 'c1', output: 'ok', modelCalls: calls } },
    { feature: KEY, rubric, personaSummary: '', random: rng(1) });
  assert.ok(b.user.includes('első kérdés') && !b.user.includes('első vázlat'));
});

test('judges an empty output as a decision', async () => {
  const root = measureRoot({ m1: [caseLine('c1', '', { empty: true })] });
  let request;
  await runJudge({ root, rounds: 'm1', feature: KEY }, { log: quiet, call: async (r) => { request = r; return reply(r); } });
  assert.match(request.system, /was there something to say\?/i);
  assert.match(request.user, /## Answer A\n\(nothing/);
  assert.equal(verdictsOf(root)[0].facts, 5);
  assert.equal(verdictsOf(root)[0].hungarian, 'cannot_tell');
});

test('judges a case again when it was run again', async () => {
  const root = measureRoot({ m1: [caseLine('c0', 'first answer'), caseLine('c1', 'one')] });
  await runJudge({ root, rounds: 'm1', feature: KEY, batch: '1' }, { log: quiet, call: async (r) => reply(r) });
  assert.equal(verdictsOf(root).length, 2);
  assert.ok(verdictsOf(root).every((v) => /^[0-9a-f]{12}$/.test(v.outputHash)));
  const file = path.join(root, 'raw/m1/PC', `${KEY.replaceAll('/', '__')}.jsonl`);
  fs.appendFileSync(file, `\n${JSON.stringify(caseLine('c0', 'second answer'))}\n`);
  const again = await runJudge({ root, rounds: 'm1', feature: KEY, batch: '1' }, { log: quiet, call: async (r) => reply(r) });
  assert.equal(again.calls, 1);
  assert.equal(verdictsOf(root).length, 3);
});

test('a paid judge of a round needs a cap and books every call on the ledger', async () => {
  const root = measureRoot({ m1: [caseLine('c0', 'one'), caseLine('c1', 'two')] });
  const paid = { root, rounds: 'm1', feature: KEY, model: 'gpt-6.3-astra', batch: '1' };
  const call = async (r) => ({ ...(await reply(r)), costUsd: 0.25 });
  await assert.rejects(runJudge(paid, { log: quiet, call }), /needs --cap <USD> and --ledger/);
  const ledger = path.join(root, 'ledger.jsonl');
  const result = await runJudge({ ...paid, cap: '5', ledger }, { log: quiet, call });
  assert.equal(result.calls, 2);
  const lines = fs.readFileSync(ledger, 'utf8').trim().split('\n').map((l) => JSON.parse(l));
  assert.deepEqual(lines.map((l) => l.type), ['begin', 'settle', 'begin', 'settle']);
  assert.deepEqual([lines[0].phase, lines[0].feature, lines[1].openaiUsd, lines[1].claudeUsd],
    ['RESERVE', 'judge/gpt-6.3-astra', 0.25, 0]);
  // 2.98 USD of the 3 USD OpenAI line is gone: less room than one call is expected to cost, so nothing is asked
  fs.appendFileSync(ledger, `${JSON.stringify({ type: 'begin', id: 'x', phase: 'RESERVE', feature: 'f', itemId: 'i', estimateUsd: 0 })}\n`
    + `${JSON.stringify({ type: 'settle', id: 'x', claudeUsd: 0, openaiUsd: 2.48 })}\n`);
  const more = measureRoot({ m1: [caseLine('c5', 'five')] });
  const stopped = await runJudge({ ...paid, root: more, cap: '5', ledger }, { log: quiet, call });
  assert.deepEqual([stopped.calls, stopped.exitCode], [0, 3]);
});

test('functions whose output the app rebuilds are judged on the model\'s own answer', () => {
  const calls = [{ feature: 'recipe_workshop', operation: 'turn', response: '{"reply":"nyers"}' },
    { feature: 'other', operation: 'x', response: 'more' }];
  const line = { itemId: 'c', output: 'app draft', modelCalls: calls };
  assert.equal(judgedLine(line, 'recipe_workshop/turn').output, '{"reply":"nyers"}');
  assert.equal(judgedLine(line, 'recipe_workshop/turn').recorded, 'app draft');
  assert.equal(judgedLine(line, 'recipe_breakdown/prose'), line);
  assert.equal(judgedLine({ ...line, modelCalls: [] }, 'recipe_workshop/turn').output, 'app draft');
});
