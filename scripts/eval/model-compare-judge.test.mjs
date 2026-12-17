import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { blindItem, parseVerdict, shouldStop, costOf, rng, CRITERIA } from './model-compare-judge.mjs';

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
