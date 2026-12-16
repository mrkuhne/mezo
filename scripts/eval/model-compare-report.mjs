#!/usr/bin/env node
// Aggregates the per-feature model comparison (mezo-r36n9.466) into summary.json (+ README.md with --publish).
//
//   node scripts/eval/model-compare-report.mjs --root backend/target/eval/model-compare \
//        [--volumes docs/superpowers/research/ai-modell-osszevetes/volumes.json] [--publish docs/superpowers/research/ai-modell-osszevetes]
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { readItems, groupItems, JUDGED_FEATURES, CRITERIA } from './model-compare-judge.mjs';

export const FEATURE_ORDER = ['chat_deep', 'chat_actions', 'proactive_feed', 'proactive_weekly_review',
  'proactive_memoir', 'character', 'companion_fact_merge', 'companion_profile', 'companion_hypothesis', 'meal_draft'];
/** Production arm after the 2026-12-14 model change. */
export const CURRENT_ARM = { chat_deep: 'T61', chat_actions: 'L6', proactive_feed: 'T61', proactive_weekly_review: 'T61',
  proactive_memoir: 'T61', character: 'L6', companion_fact_merge: 'L6', companion_profile: 'T61',
  companion_hypothesis: 'S62', meal_draft: 'L6' };
export const RECOMMEND_WITHIN_POINTS = 5;

const mean = (xs) => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null);
export function median(xs) {
  if (!xs.length) return null;
  const s = [...xs].sort((a, b) => a - b);
  const m = Math.floor(s.length / 2);
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
}
export function percentile(xs, p) {
  if (!xs.length) return null;
  const s = [...xs].sort((a, b) => a - b);
  return s[Math.ceil(p * s.length) - 1];
}

/** One judged verdict (1-5 per criterion) -> 0..100. */
export function judgeScore(verdict) {
  return ((mean(CRITERIA.map((c) => verdict[c])) - 1) / 4) * 100;
}

/** Deterministic pass/fail for card, fact-merge items; tolerant of the check field names the IT writes. */
export function deterministicPass(item) {
  if (item.error) return false;
  const c = item.check ?? {};
  if (typeof c.match === 'boolean') return c.match;
  if ('expected' in c && 'got' in c) return String(c.expected) === String(c.got);
  if ('merge' in c && 'merged' in c) return Boolean(c.merge) === Boolean(c.merged);
  return false;
}

/** Absolute % kcal error of a meal item, or null. */
export function kcalErrorPct(item) {
  const c = item.check ?? {};
  if (c.errPct && c.errPct.kcal != null) return Math.abs(Number(c.errPct.kcal));
  const key = Object.keys(c).find((k) => /kcal/i.test(k) && /err|pct|percent/i.test(k));
  return key == null || c[key] == null ? null : Math.abs(Number(c[key]));
}

/** Quality per item for one arm, 0..100; errors and unusable outputs are 0. */
export function itemQualities(feature, itemsOfArm, verdictsByItem, arm) {
  if (feature === 'meal_draft') {
    const errs = itemsOfArm.map((it) => (it.error ? null : kcalErrorPct(it)));
    const usable = errs.filter((e) => e != null);
    const failed = errs.length - usable.length;
    return { score: usable.length ? Math.max(0, 100 - median(usable)) * (usable.length / errs.length) : 0,
      detail: { medianKcalErrPct: median(usable), failed } };
  }
  if (!JUDGED_FEATURES.includes(feature)) {
    const passes = itemsOfArm.map(deterministicPass);
    return { score: (passes.filter(Boolean).length / Math.max(1, passes.length)) * 100, detail: { passed: passes.filter(Boolean).length, of: passes.length } };
  }
  const per = itemsOfArm.map((it) => {
    if (it.error || !it.output?.trim()) return 0;
    const vs = (verdictsByItem[it.itemId] ?? []).map((v) => v.scores[arm]).filter(Boolean);
    return vs.length ? mean(vs.map(judgeScore)) : null;
  }).filter((x) => x != null);
  return { score: per.length ? mean(per) : null, detail: { judged: per.length } };
}

/** The cheapest arm whose quality is within RECOMMEND_WITHIN_POINTS of the best and has no more errors. */
export function recommend(rows) {
  const scored = rows.filter((r) => r.quality != null && r.meanCostUsd != null);
  if (!scored.length) return null;
  const best = scored.reduce((a, b) => (b.quality > a.quality ? b : a));
  const ok = scored.filter((r) => r.quality >= best.quality - RECOMMEND_WITHIN_POINTS && r.errors <= best.errors);
  return ok.reduce((a, b) => (b.meanCostUsd < a.meanCostUsd ? b : a)).arm;
}

/** Share of re-judged items whose top arm is the same in both passes. */
export function positionConsistency(verdicts) {
  const byItem = {};
  for (const v of verdicts) (byItem[`${v.feature}|${v.itemId}`] ??= {})[v.pass] = v;
  const pairs = Object.values(byItem).filter((p) => p[1] && p[2]);
  if (!pairs.length) return null;
  const top = (v) => Object.entries(v.scores).map(([arm, s]) => [arm, judgeScore(s)]).sort((a, b) => b[1] - a[1])[0][0];
  return pairs.filter((p) => top(p[1]) === top(p[2])).length / pairs.length;
}

export function summarize(items, verdicts, volumes = {}) {
  const groups = groupItems(items);
  const verdictsByFeature = {};
  for (const v of verdicts) ((verdictsByFeature[v.feature] ??= {})[v.itemId] ??= []).push(v);
  const features = [];
  for (const feature of FEATURE_ORDER) {
    const byItem = groups[feature];
    if (!byItem) continue;
    const arms = [...new Set(Object.values(byItem).flatMap((m) => Object.keys(m)))].sort();
    const rows = arms.map((arm) => {
      const its = Object.values(byItem).map((m) => m[arm]).filter(Boolean);
      const costs = its.map((it) => Number(it.costUsd)).filter((x) => Number.isFinite(x));
      const q = itemQualities(feature, its, verdictsByFeature[feature] ?? {}, arm);
      const meanCostUsd = mean(costs);
      const usable = its.filter((it) => !it.error && it.output?.trim());
      const contextChecks = its.filter((it) => Number.isFinite(it.check?.hits) && Number.isFinite(it.check?.total));
      return { arm, model: its[0]?.model, items: its.length, errors: its.filter((it) => it.error).length,
        quality: q.score == null ? null : Math.round(q.score * 10) / 10, detail: q.detail, meanCostUsd,
        p50LatencyMs: median(its.map((it) => it.latencyMs).filter(Number.isFinite)),
        p95LatencyMs: percentile(its.map((it) => it.latencyMs).filter(Number.isFinite), 0.95),
        cachedTokens: its.reduce((s, it) => s + (Number(it.cachedTokens) || 0), 0),
        cacheHitItems: its.filter((it) => Number(it.cachedTokens) > 0).length,
        usable: usable.length,
        costPerUsableUsd: usable.length ? costs.reduce((a, b) => a + b, 0) / usable.length : null,
        contextHitRate: contextChecks.length
          ? contextChecks.reduce((s, it) => s + it.check.hits, 0) /
            Math.max(1, contextChecks.reduce((s, it) => s + it.check.total, 0)) : null,
        monthlyUsd: meanCostUsd != null && volumes[feature] != null ? meanCostUsd * volumes[feature] : null,
        spentUsd: costs.reduce((a, b) => a + b, 0) };
    });
    // A recommendation needs a measured incumbent and at least one alternative.
    // A partial archive (for example action cards after a temp-directory cleanup)
    // must not suggest replacing production with its sole surviving arm.
    const comparable = rows.length > 1 && rows.some((row) => row.arm === CURRENT_ARM[feature]);
    features.push({ feature, current: CURRENT_ARM[feature], recommended: comparable ? recommend(rows) : null,
      volumePerMonth: volumes[feature] ?? null, rows });
  }
  const generationUsd = items.reduce((s, it) => s + (Number(it.costUsd) || 0), 0);
  const judgeUsd = verdicts.reduce((s, v) => s + (v.judgeCostUsd || 0), 0);
  return { generatedAt: new Date().toISOString(), features, positionConsistency: positionConsistency(verdicts),
    spend: { generationUsd, judgeUsd, totalUsd: generationUsd + judgeUsd } };
}

function readJsonl(file) {
  return fs.existsSync(file) ? fs.readFileSync(file, 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l)) : [];
}

function args(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) if (argv[i].startsWith('--')) out[argv[i].slice(2)] = argv[++i];
  return out;
}

function main() {
  const a = args(process.argv.slice(2));
  const root = path.resolve(a.root ?? 'backend/target/eval/model-compare');
  const volumes = a.volumes && fs.existsSync(a.volumes) ? JSON.parse(fs.readFileSync(a.volumes, 'utf8')).perMonth : {};
  const summary = summarize(readItems(root), readJsonl(path.join(root, 'judge.jsonl')), volumes);
  fs.writeFileSync(path.join(root, 'summary.json'), `${JSON.stringify(summary, null, 2)}\n`);
  if (a.publish) {
    fs.mkdirSync(a.publish, { recursive: true });
    fs.writeFileSync(path.join(a.publish, 'summary.json'), `${JSON.stringify(summary, null, 2)}\n`);
  }
  for (const f of summary.features) {
    console.log(`${f.feature} (now ${f.current}, pick ${f.recommended})`);
    for (const r of f.rows) {
      console.log(`  ${r.arm.padEnd(6)} q=${String(r.quality).padStart(5)} err=${r.errors}/${r.items} ` +
        `cost=${r.meanCostUsd == null ? '-' : (r.meanCostUsd * 100).toFixed(3) + 'c'} p50=${r.p50LatencyMs}ms`);
    }
  }
  console.log(`spend: ${JSON.stringify(summary.spend)} consistency=${summary.positionConsistency}`);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) main();
