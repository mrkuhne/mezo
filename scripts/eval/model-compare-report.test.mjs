import { test } from 'node:test';
import assert from 'node:assert/strict';
import { summarize, recommend, judgeScore, itemQualities, positionConsistency } from './model-compare-report.mjs';

const v = (n) => ({ facts: n, rules: n, useful: n, hungarian: n, note: '' });

test('errorItemsScoreZeroAndAreCounted', () => {
  const items = [
    { arm: 'L6', model: 'gpt-6-luna', feature: 'chat_deep', itemId: 'q1', output: 'jó', costUsd: 0.001, latencyMs: 900 },
    { arm: 'L6', model: 'gpt-6-luna', feature: 'chat_deep', itemId: 'q2', output: '', error: 'Timeout', costUsd: 0, latencyMs: 45000 },
  ];
  const verdicts = [{ feature: 'chat_deep', itemId: 'q1', pass: 1, scores: { L6: v(5) } }];
  const row = summarize(items, verdicts).features[0].rows[0];
  assert.equal(row.errors, 1);
  assert.equal(row.quality, 50); // (100 + 0) / 2
});

test('recommendsCheapestWithinFivePoints', () => {
  const rows = [
    { arm: 'T56', quality: 90, errors: 0, meanCostUsd: 0.05 },
    { arm: 'L6', quality: 86, errors: 0, meanCostUsd: 0.002 },
    { arm: 'L56', quality: 70, errors: 0, meanCostUsd: 0.001 },
    { arm: 'T61', quality: 88, errors: 2, meanCostUsd: 0.0015 },
  ];
  assert.equal(recommend(rows), 'L6');
});

test('deterministicScoresMapTo0to100', () => {
  const cards = [{ check: { match: true } }, { check: { match: false } }, { error: 'x', check: { match: true } }];
  assert.equal(Math.round(itemQualities('chat_actions', cards, {}, 'L6').score), 33);
  const meals = [{ check: { kcalErrPct: 10 } }, { check: { kcalErrPct: -30 } }, { check: { kcalErrPct: 20 } }];
  assert.equal(itemQualities('meal_draft', meals, {}, 'L6').score, 80);
  assert.equal(judgeScore(v(1)), 0);
  assert.equal(judgeScore(v(5)), 100);
});

test('positionConsistencyComparesTopArmAcrossPasses', () => {
  const verdicts = [
    { feature: 'f', itemId: 'a', pass: 1, scores: { X: v(5), Y: v(3) } },
    { feature: 'f', itemId: 'a', pass: 2, scores: { X: v(4), Y: v(2) } },
    { feature: 'f', itemId: 'b', pass: 1, scores: { X: v(5), Y: v(3) } },
    { feature: 'f', itemId: 'b', pass: 2, scores: { X: v(2), Y: v(4) } },
  ];
  assert.equal(positionConsistency(verdicts), 0.5);
});

test('doesNotRecommendAnArmWithoutTheCurrentBaseline', () => {
  const soloAction = [{ arm: 'CH55', feature: 'chat_actions', itemId: 'q1', output: 'card',
    check: { match: true }, costUsd: 0.001, latencyMs: 1000 }];
  assert.equal(summarize(soloAction, []).features[0].recommended, null);
  const absentCurrent = [
    { arm: 'CH55', feature: 'companion_hypothesis', itemId: 'q1', output: 'Haiku', costUsd: 0.001, latencyMs: 1000 },
    { arm: 'L6', feature: 'companion_hypothesis', itemId: 'q1', output: 'Luna', costUsd: 0.001, latencyMs: 1000 },
  ];
  assert.equal(summarize(absentCurrent, []).features[0].recommended, null);
});
