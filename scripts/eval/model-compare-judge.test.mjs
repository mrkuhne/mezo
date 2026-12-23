import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { blindItem, parseVerdict, shouldStop, costOf, rng, CRITERIA, claudeVerdictSchema, claudeCostOf, judgeRoute,
  subscriptionArgs, parseSubscriptionResult, JUDGE_PRICES, DEFAULT_JUDGE_MODEL, judgeWithRetry, defaultVia } from './model-compare-judge.mjs';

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
