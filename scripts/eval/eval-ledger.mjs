#!/usr/bin/env node
// Totals of the measurement programme's spend ledger (mezo-r36n9.534); the lines are written by EvalLedger.java.
//
//   node scripts/eval/eval-ledger.mjs --file docs/superpowers/research/claude-compare/full-measure/ledger.jsonl [--json]
//
// Exit code 1 when a phase share, the 70 USD Claude total or the 3 USD OpenAI line is passed, 2 when unreadable.
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';

export const SHARES_USD = { SMOKE: 1.4, MEASURE: 15, REMEASURE: 8.1, TUNE: 24.6, CONFIRM: 20.9, RESERVE: 0 };
export const CLAUDE_LIMIT_USD = 70;
export const OPENAI_LIMIT_USD = 3;

// money is summed in whole 1e-10 USD: float sums would disagree with the Java BigDecimal totals
const UNIT = 1e10;
const units = (usd) => Math.round(usd * UNIT);

/** One entry per begun case; a damaged or orphan line throws, because skipping it could drop money spent. */
export function readLedger(file) {
  const cases = new Map();
  if (!fs.existsSync(file)) return [];
  fs.readFileSync(file, 'utf8').split('\n').forEach((text, i) => {
    if (!text.trim()) return;
    try {
      const line = JSON.parse(text);
      if (line.type === 'begin') {
        if (!(line.phase in SHARES_USD) || typeof line.estimateUsd !== 'number') throw new Error('bad begin');
        cases.set(line.id, { phase: line.phase, feature: line.feature, estimate: line.estimateUsd, settled: false,
          claude: null, openai: null });
      } else {
        Object.assign(cases.get(line.id), { settled: true, claude: line.claudeUsd, openai: line.openaiUsd });
      }
    } catch (e) {
      throw new Error(`damaged ledger line ${i + 1} in ${file}: ${e.message}`);
    }
  });
  return [...cases.values()];
}

export function summarizeLedger(cases) {
  const phases = Object.fromEntries(Object.keys(SHARES_USD).map((p) => [p, { claudeUsd: 0, openaiUsd: 0 }]));
  const features = {};
  const total = { claudeUsd: 0, openaiUsd: 0 };
  for (const c of cases) {
    // an unknown Claude price (crash, timeout) keeps counting at the estimate
    const claude = units(c.claude ?? c.estimate);
    const openai = units(c.openai ?? 0);
    const feature = (features[c.feature] ??= { claudeUsd: 0, openaiUsd: 0, cases: 0, unsettled: 0 });
    for (const sum of [total, phases[c.phase], feature]) {
      sum.claudeUsd += claude;
      sum.openaiUsd += openai;
    }
    feature.cases += 1;
    feature.unsettled += c.settled ? 0 : 1;
  }
  for (const sum of [total, ...Object.values(phases), ...Object.values(features)]) {
    sum.claudeUsd /= UNIT;
    sum.openaiUsd /= UNIT;
  }
  const providers = {
    claude: { usd: total.claudeUsd, limitUsd: CLAUDE_LIMIT_USD },
    openai: { usd: total.openaiUsd, limitUsd: OPENAI_LIMIT_USD },
  };
  for (const [name, p] of Object.entries(phases)) p.shareUsd = SHARES_USD[name];
  const over = [
    ...Object.keys(providers).filter((k) => providers[k].usd > providers[k].limitUsd),
    ...Object.keys(phases).filter((k) => phases[k].claudeUsd > phases[k].shareUsd),
  ];
  return { phases, providers, features, over };
}

export function render(s) {
  const usd = (v) => v.toFixed(4);
  return [
    'phase       claude   share  openai',
    ...Object.entries(s.phases).map(([k, p]) =>
      `${k.padEnd(10)} ${usd(p.claudeUsd).padStart(7)} ${String(p.shareUsd).padStart(6)}  ${usd(p.openaiUsd)}`),
    '',
    ...Object.entries(s.providers).map(([k, p]) => `${k.padEnd(10)} ${usd(p.usd).padStart(7)} of ${p.limitUsd} USD`),
    '',
    ...Object.entries(s.features).sort(([a], [b]) => a.localeCompare(b)).map(([k, f]) =>
      `${k}: claude ${usd(f.claudeUsd)}, openai ${usd(f.openaiUsd)}, cases ${f.cases}, unsettled ${f.unsettled}`),
    ...(s.over.length ? ['', `OVER THE LIMIT: ${s.over.join(', ')}`] : []),
  ].join('\n');
}

function main(argv) {
  const at = argv.indexOf('--file');
  const file = at < 0 ? null : argv[at + 1];
  if (!file) {
    console.error('usage: eval-ledger.mjs --file <ledger.jsonl> [--json]');
    return 2;
  }
  try {
    if (!fs.existsSync(file)) console.error(`no ledger yet at ${file}`);
    const summary = summarizeLedger(readLedger(file));
    console.log(argv.includes('--json') ? JSON.stringify(summary, null, 2) : render(summary));
    return summary.over.length ? 1 : 0;
  } catch (e) {
    console.error(e.message);
    return 2;
  }
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) process.exitCode = main(process.argv.slice(2));
