#!/usr/bin/env node
// Per-function report of the full measurement (mezo-r36n9.534): the four judge criteria apart, never blended.
//
//   node scripts/eval/full-measure-report.mjs --rounds m1[,m2] --half tuning|held|all [--root <dir>]
//        [--verdicts <file>] [--judge-model claude-opus-5-5] [--json] [--out <file>]
//   node scripts/eval/full-measure-report.mjs --collect <runner output dir> --into <root>/raw/<round>/PC
//
// Items: <root>/raw/<round>/PC/<featureFile>. Verdicts: <root>/judge-<rounds joined by +>.jsonl.
// A row is "ok" only when every case ran without an error, every case was judged, and facts is at the bar. One judge
// per table: a second judge's cross-check lines in the same file are counted under the table, never averaged in.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

export const DEFAULT_ROOT = 'docs/superpowers/research/claude-compare/full-measure';
export const FACTS_BAR = 4.9;
export const DEFAULT_JUDGE_MODEL = 'claude-opus-5-5';
const HALVES = ['tuning', 'held', 'all'];
const CRITERIA = ['facts', 'rules', 'useful', 'hungarian'];
// two-sided 95 % Student t for 1..30 degrees of freedom: with a handful of personas 1.96 would be far too narrow
const T95 = [12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228, 2.201, 2.179, 2.16, 2.145, 2.131,
  2.12, 2.11, 2.101, 2.093, 2.086, 2.08, 2.074, 2.069, 2.064, 2.06, 2.056, 2.052, 2.048, 2.045, 2.042];

/** The file of one function's items: every "/" in the key becomes "__". */
export function featureFile(feature) {
  return `${feature.replaceAll('/', '__')}.jsonl`;
}

/** Identity of what a case answered: a verdict belongs to one output, and a re-run case has a new one. */
export function outputHash(item) {
  return crypto.createHash('sha1').update(String(item.output ?? '')).digest('hex').slice(0, 12);
}

const sum = (xs) => xs.reduce((a, b) => a + b, 0);
const mean = (xs) => (xs.length ? sum(xs) / xs.length : null);

function median(xs) {
  if (!xs.length) return null;
  const s = [...xs].sort((a, b) => a - b);
  const m = s.length >> 1;
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
}

/**
 * 95 % interval of the mean, cluster-robust (sandwich) standard error with the persona as cluster. No randomness, so
 * no seed. Null below two personas: one persona says nothing about the spread between people.
 */
function clusteredInterval(cases) {
  const m = mean(cases.map((c) => c.value));
  const clusters = new Map();
  for (const c of cases) clusters.set(c.persona, (clusters.get(c.persona) ?? 0) + (c.value - m));
  const g = clusters.size;
  if (g < 2) return null;
  const variance = (g / (g - 1)) * sum([...clusters.values()].map((r) => r * r)) / (cases.length ** 2);
  const halfWidth = (T95[g - 2] ?? 1.96) * Math.sqrt(variance);
  return { low: Math.max(1, m - halfWidth), high: Math.min(5, m + halfWidth), halfWidth, clusters: g };
}

/**
 * itemId -> pass -> verdict of one judge; a repeated line of the same pass replaces the earlier one. A verdict given
 * on an earlier output of a case that was run again is left out (lines from before the hash existed are kept).
 */
function byItem(verdicts, cases, judgeModel) {
  const hashes = new Map(cases.map((it) => [it.itemId, outputHash(it)]));
  const out = new Map();
  for (const v of verdicts) {
    if (v.judgeModel !== judgeModel || !hashes.has(v.itemId)) continue;
    if (v.outputHash && v.outputHash !== hashes.get(v.itemId)) continue;
    if (!out.has(v.itemId)) out.set(v.itemId, new Map());
    out.get(v.itemId).set(v.pass, v);
  }
  return out;
}

/** One case's score on a criterion: the mean of its numeric passes, null when none could tell. */
const score = (passes, criterion) => mean(passes.map((v) => v[criterion]).filter((x) => typeof x === 'number'));

/** The last line of an item wins: the runner appends on a re-run. */
const latest = (items) => [...new Map(items.map((it) => [it.itemId, it])).values()];

/** `verdicts` must belong to the same round as `items`. */
export function summarizeFunction(items, verdicts, feature = items[0]?.feature ?? null,
  { judgeModel = DEFAULT_JUDGE_MODEL } = {}) {
  const cases = latest(items);
  const judged = byItem(verdicts.filter((v) => v.feature === feature), cases, judgeModel);
  const scored = { facts: [], rules: [], useful: [], hungarian: [] };
  let judgedCases = 0;
  let cannotTell = 0;
  let right = 0;
  let wrong = 0;
  let labelled = 0;
  for (const it of cases) {
    // an errored case has no answer to score; it is counted under errors instead
    if (it.error) continue;
    // the runner's own check against the case's expected answer, whether or not the judge has seen the case
    if (it.expected != null && typeof it.check?.right === 'boolean') {
      labelled += 1;
      if (it.check.right) right += 1;
      else wrong += 1;
    }
    if (!judged.has(it.itemId)) continue;
    judgedCases += 1;
    const passes = [...judged.get(it.itemId).values()];
    for (const c of CRITERIA) {
      const value = score(passes, c);
      if (value !== null) scored[c].push({ persona: it.personaId, value });
    }
    if (passes.some((v) => CRITERIA.some((c) => v[c] === 'cannot_tell'))) cannotTell += 1;
  }
  const facts = scored.facts.map((c) => c.value);
  return {
    feature,
    n: cases.length,
    judged: judgedCases,
    empty: cases.filter((it) => it.empty).length,
    cannotTell,
    errors: cases.filter((it) => it.error).length,
    ...Object.fromEntries(CRITERIA.map((c) => [c, mean(scored[c].map((x) => x.value))])),
    passRate: facts.length ? facts.filter((v) => v === 5).length / facts.length : null,
    factsBelow5: facts.length ? facts.filter((v) => v < 5).length : null,
    right: labelled ? right : null,
    wrong: labelled ? wrong : null,
    usdPerCase: mean(cases.map((it) => Number(it.costUsd) || 0)),
    p50Ms: median(cases.filter((it) => !it.error && typeof it.latencyMs === 'number').map((it) => it.latencyMs)),
    spread: facts.length ? clusteredInterval(scored.facts) : null,
  };
}

/** Mean `facts` change over the item ids scored in both rounds. */
function pairedDiff(feature, before, after, judgeModel) {
  const facts = (round) => {
    const cases = latest(round.items.filter((it) => it.feature === feature));
    const judged = byItem(round.verdicts.filter((v) => v.feature === feature), cases, judgeModel);
    return new Map(cases
      .filter((it) => !it.error && judged.has(it.itemId))
      .map((it) => [it.itemId, score([...judged.get(it.itemId).values()], 'facts')])
      .filter(([, value]) => value !== null));
  };
  const old = facts(before);
  const diffs = [...facts(after)].filter(([id]) => old.has(id)).map(([id, value]) => value - old.get(id));
  return { against: before.round, n: diffs.length, factsDiff: mean(diffs) };
}

function readJsonl(file) {
  return fs.readFileSync(file, 'utf8').split('\n').flatMap((text, i) => {
    if (!text.trim()) return [];
    try {
      return [JSON.parse(text)];
    } catch (e) {
      throw new Error(`damaged line ${i + 1} in ${file}: ${e.message}`);
    }
  });
}

/** The whole report as data: per round, one summary per function, worst `facts` first. */
export function report({ root = DEFAULT_ROOT, rounds, half, verdicts: verdictsFile = null,
  judgeModel = DEFAULT_JUDGE_MODEL }) {
  // the held half decides and the tuning half is read by hand: blending them has to be asked for
  if (!HALVES.includes(half)) throw new Error(`--half is required: ${HALVES.join(', ')}`);
  const file = verdictsFile ?? path.join(root, `judge-${rounds.join('+')}.jsonl`);
  if (verdictsFile && !fs.existsSync(file)) throw new Error(`no verdicts at ${file}`);
  const verdicts = fs.existsSync(file) ? readJsonl(file) : [];
  const loaded = rounds.map((round) => {
    const dir = path.join(root, 'raw', round, 'PC');
    if (!fs.existsSync(dir)) throw new Error(`no results for round ${round} at ${dir}`);
    const items = fs.readdirSync(dir).filter((f) => f.endsWith('.jsonl')).sort()
      .flatMap((f) => readJsonl(path.join(dir, f)))
      .filter((it) => half === 'all' || it.half === half);
    return { round, items, verdicts: verdicts.filter((v) => v.round === round) };
  });
  // a function seen in any round gets a row in every round, so a missing one shows as not measured
  const features = [...new Set(loaded.flatMap((r) => r.items.map((it) => it.feature)))].sort();
  const worstFirst = (a, b) => (a.facts ?? Infinity) - (b.facts ?? Infinity) || a.feature.localeCompare(b.feature);
  const otherJudges = {};
  for (const v of verdicts) {
    if (v.judgeModel !== judgeModel && rounds.includes(v.round)) otherJudges[v.judgeModel] = (otherJudges[v.judgeModel] ?? 0) + 1;
  }
  return {
    half,
    judgeModel,
    otherJudges,
    verdictsFile: fs.existsSync(file) ? file : null,
    rounds: loaded.map((r, i) => ({
      round: r.round,
      functions: features.map((feature) => ({
        ...summarizeFunction(r.items.filter((it) => it.feature === feature), r.verdicts, feature, { judgeModel }),
        ...(i > 0 ? { paired: pairedDiff(feature, loaded[0], r, judgeModel) } : {}),
      })).sort(worstFirst),
    })),
  };
}

export function status(f) {
  if (!f.n) return 'not measured';
  if (!f.judged) return f.errors === f.n ? `ALL ${f.n} FAILED` : 'not judged';
  if (f.facts !== null && f.facts < FACTS_BAR - 1e-9) return `BELOW ${FACTS_BAR}`;
  // a mean over the cases that happened to finish is not the function's score
  if (f.errors > 0 || f.judged < f.n) return `INCOMPLETE (${f.judged} of ${f.n} judged, ${f.errors} errors)`;
  return f.facts === null ? 'no facts score' : 'ok';
}

const fixed = (v, digits = 2) => (v === null ? '-' : v.toFixed(digits));

export function renderReport(data) {
  const blocks = data.rounds.map((round, i) => {
    const head = ['function', 'n', 'judged', 'facts (95 % interval)', 'pass rate', 'facts below 5', 'rules', 'useful', 'hungarian',
      'right / wrong', 'empty', 'cannot tell', 'errors', 'USD per case', 'median latency ms', 'status',
      ...(i > 0 ? [`facts diff vs ${data.rounds[0].round} (pairs)`] : [])];
    const rows = round.functions.map((f) => [
      f.feature, f.n, f.judged,
      f.spread ? `${fixed(f.facts)} (${fixed(f.spread.low)}-${fixed(f.spread.high)})` : fixed(f.facts),
      f.passRate === null ? '-' : `${Math.round(f.passRate * 100)} %`,
      f.factsBelow5 ?? '-', fixed(f.rules), fixed(f.useful), fixed(f.hungarian),
      f.right === null ? '-' : `${f.right} / ${f.wrong}`,
      f.empty, f.cannotTell, f.errors, fixed(f.usdPerCase, 4), f.p50Ms === null ? '-' : Math.round(f.p50Ms),
      status(f),
      ...(i > 0 ? [f.paired.n ? `${f.paired.factsDiff > 0 ? '+' : ''}${fixed(f.paired.factsDiff)} (${f.paired.n})` : '-'] : []),
    ]);
    return [`## Round ${round.round} (${data.half === 'all' ? 'both halves blended' : `${data.half} half`})`, '',
      ...[head, head.map(() => '---'), ...rows].map((r) => `| ${r.join(' | ')} |`)].join('\n');
  });
  const others = Object.entries(data.otherJudges ?? {}).map(([model, n]) => `${model} (${n} verdicts)`);
  const foot = [`Judge: ${data.judgeModel}.`, ...(others.length
    ? [`Not in the table, from other judges in the same file: ${others.join(', ')}; see them with --judge-model.`] : [])];
  return `${blocks.join('\n\n')}\n\n${foot.join(' ')}\n`;
}

/**
 * Copies the runner's result files into the raw folder. Lines are only ever added: after a `mvn clean` the runner's
 * folder holds fewer cases than the raw one, and overwriting would drop paid-for results.
 */
export function collectResults(source, dest) {
  if (!fs.existsSync(source)) return 0;
  let added = 0;
  for (const rel of fs.readdirSync(source, { recursive: true })) {
    if (!rel.endsWith('.jsonl')) continue;
    const feature = rel.slice(0, -'.jsonl'.length).split(path.sep).join('/').replace(/^PC\//, '');
    const target = path.join(dest, featureFile(feature));
    const have = new Set(fs.existsSync(target) ? fs.readFileSync(target, 'utf8').split('\n') : []);
    const fresh = fs.readFileSync(path.join(source, rel), 'utf8').split('\n').filter((l) => l.trim() && !have.has(l));
    if (!fresh.length) continue;
    fs.mkdirSync(dest, { recursive: true });
    fs.appendFileSync(target, `${fresh.join('\n')}\n`);
    added += fresh.length;
  }
  return added;
}

function main(argv) {
  const a = {};
  for (let i = 0; i < argv.length; i++) {
    const name = argv[i].replace(/^--/, '');
    if (name === 'json') a.json = true;
    else if (['rounds', 'root', 'verdicts', 'half', 'out', 'collect', 'into', 'judge-model'].includes(name) && argv[i + 1]) a[name] = argv[++i];
    else throw new Error(`unknown argument ${argv[i]}`);
  }
  if (a.collect && a.into) {
    console.log(`collected ${collectResults(a.collect, a.into)} new result lines into ${a.into}`);
    return;
  }
  if (!a.rounds) throw new Error('usage: full-measure-report.mjs --rounds m1[,m2] --half tuning|held|all [--root <dir>]');
  const data = report({ root: a.root, rounds: a.rounds.split(','), half: a.half, verdicts: a.verdicts ?? null,
    judgeModel: a['judge-model'] });
  if (!data.verdictsFile) console.error('no verdicts file found: every function shows as not judged');
  const text = a.json ? `${JSON.stringify(data, null, 2)}\n` : renderReport(data);
  if (a.out) fs.writeFileSync(a.out, text);
  else process.stdout.write(text);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  try {
    main(process.argv.slice(2));
  } catch (e) {
    console.error(e.message);
    process.exitCode = 2;
  }
}
