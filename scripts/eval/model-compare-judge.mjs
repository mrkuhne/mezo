#!/usr/bin/env node
// Blinded judge for the per-feature model comparison (mezo-r36n9.466).
// Reads backend/target/eval/model-compare/<arm>/<feature>.jsonl, sends every judged item's arm outputs to one
// judge call under random labels, and appends verdicts to <root>/judge.jsonl. Resumable; stops before the cap.
//
//   node scripts/eval/model-compare-judge.mjs --root backend/target/eval/model-compare --cap 15 [--limit 2]
//        [--model claude-opus-5-5] [--via api|subscription] [--effort medium] [--repass 0.2] [--seed 466]
//        [--out judge.jsonl]
//
// The judge is Claude by default (owner, 2026-12-18, mezo-r36n9.507), and since 2026-12-23 (mezo-r36n9.524) a Claude
// judge goes through the local `claude` CLI on the owner's subscription: no API cost, the same verdicts as the API. The
// CLI must be logged in (`env -u ANTHROPIC_API_KEY claude auth login`) and new enough to know the model (2.1.280 for
// claude-opus-5-5). --via api sends it to the Anthropic API instead (ANTHROPIC_API_KEY); gpt-* always goes to OpenAI
// (OPENAI_API_KEY).
import fs from 'node:fs';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

export const JUDGED_FEATURES = ['chat_deep', 'proactive_feed', 'proactive_weekly_review', 'proactive_memoir',
  'character', 'companion_profile', 'companion_hypothesis'];
export const CRITERIA = ['facts', 'rules', 'useful', 'hungarian'];
export const DEFAULT_JUDGE_MODEL = 'claude-opus-5-5';
// USD per 1M tokens: developers.openai.com/api/docs/pricing (2026-12-14) and platform.claude.com pricing (2026-12-18).
export const JUDGE_PRICES = { 'gpt-6.3-astra': { input: 8, cached: 0.4, output: 40 },
  'gpt-6.2-sol': { input: 2, cached: 0.1, output: 10 },
  'claude-opus-5-5': { input: 4, cached: 0.2, cacheWrite: 5, output: 20 },
  'claude-sonnet-5-5': { input: 2, cached: 0.1, cacheWrite: 2.5, output: 10 } };

/** Where a judge runs when --via is not given: Claude on the owner's subscription, everything else on its API. */
export function defaultVia(model) {
  return model.startsWith('claude-') ? 'subscription' : 'api';
}

/** Which way a judge call goes: the model name picks the API, `--via subscription` the local CLI (Claude only). */
export function judgeRoute(model, via = 'api') {
  const claude = model.startsWith('claude-');
  if (via === 'subscription') {
    if (!claude) throw new Error(`--via subscription needs a Claude model, got ${model}`);
    return 'subscription';
  }
  if (via !== 'api') throw new Error(`unknown --via ${via} (api or subscription)`);
  return claude ? 'anthropic' : 'openai';
}

/** Deterministic PRNG (mulberry32) so label order and the re-pass sample are reproducible. */
export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function shuffle(list, random) {
  const out = [...list];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

export function readItems(root) {
  const items = [];
  if (!fs.existsSync(root)) return items;
  for (const arm of fs.readdirSync(root)) {
    const dir = path.join(root, arm);
    if (!fs.statSync(dir).isDirectory()) continue;
    for (const file of fs.readdirSync(dir).filter((f) => f.endsWith('.jsonl'))) {
      for (const line of fs.readFileSync(path.join(dir, file), 'utf8').split('\n')) {
        if (line.trim()) items.push(JSON.parse(line));
      }
    }
  }
  return items;
}

/** feature -> itemId -> arm -> item (last line wins, so a re-run of one arm replaces its earlier lines). */
export function groupItems(items) {
  const groups = {};
  for (const it of items) {
    ((groups[it.feature] ??= {})[it.itemId] ??= {})[it.arm] = it;
  }
  return groups;
}

export function spentUsd(items) {
  return items.reduce((sum, it) => sum + (Number(it.costUsd) || 0), 0);
}

const LOOKUP_CHARS = 8000;

/**
 * The snapshot and the union of the answers' tool lookups, each distinct result once and in a label-free order. An item
 * recorded before the lookups existed is refused: without them true, looked-up facts are marked as invented
 * (mezo-r36n9.493).
 */
export function chatGrounding(items) {
  const lookups = new Map();
  for (const it of items) {
    if (!Array.isArray(it.lookups)) throw new Error(`chat item ${it.itemId} (${it.arm}) has no recorded lookups: re-run chat_deep`);
    for (const l of it.lookups) {
      // a failed lookup is not data, and a card one answer proposed is that answer's own invention
      if (l.failed || !l.text || l.name.startsWith('propose_')) continue;
      const call = `${l.name}(${l.args ?? ''})`;
      lookups.set(call, (lookups.get(call) ?? new Set()).add(l.text));
    }
  }
  const cut = (t) => (t.length <= LOOKUP_CHARS ? t : `${t.slice(0, LOOKUP_CHARS)} …[cut]`);
  return [
    '## The app\'s own snapshot of this user (goal, targets and smoothed trends are computed by the app and correct)',
    items[0]?.context || '(none)',
    '## Data the app looked up for the answers (all of it is real user data; an answer may use any part)',
    ...[...lookups].sort(([a], [b]) => a.localeCompare(b)).flatMap(([call, texts]) => [...texts].sort().map((text) => `### ${call}\n${cut(text)}`)),
  ];
}

/**
 * Builds one blinded judge prompt. Only answered arms are shown (an errored arm scores 0 in the report); model ids
 * and arm ids never appear in the prompt.
 */
export function blindItem(byArm, { feature, rubric, personaSummary, random }) {
  const answered = Object.keys(byArm).filter((arm) => !byArm[arm].error && byArm[arm].output?.trim());
  const arms = shuffle(answered.sort(), random);
  const labels = arms.map((_, i) => String.fromCharCode(65 + i));
  const labelToArm = Object.fromEntries(labels.map((l, i) => [l, arms[i]]));
  const criteria = shuffle(CRITERIA, random);
  const anyItem = byArm[answered[0]] ?? Object.values(byArm)[0];
  const system = [
    'You are a strict, fair evaluator of a Hungarian-language personal health and fitness coach app called Boop.',
    'You see one task, the user data it was based on, and several anonymous answers (labelled A, B, ...).',
    'Score EACH answer independently on each criterion from 1 (bad) to 5 (excellent). Answers may be equally good.',
    'Do not reward length. Do not guess which system wrote an answer. Return JSON only.',
    'The answers are shown as the app stores them (parsed text, not the raw JSON the prompt asked for): do not penalise',
    'the format conversion. The model input may be cut ("[cut]"): a claim that could come from the cut part is not',
    'invented unless it contradicts what you can see.',
    '',
    'Criteria (in this order):',
    ...criteria.map((c) => `- ${c}: ${rubric.criteria[c]}`),
    '',
    `Feature rules: ${rubric.features[feature]}`,
    '',
    // mezo-r36n9.507: GPT-6.2 Sol applied the cap unprompted; Claude named the same errors and still gave a 4.
    'Apply the facts cap literally. Check every number, date, count and claim of an answer against the data. If your',
    'note names even one statement that is wrong, invented or contradicted by the data, that answer\'s facts score is 1:',
    'a wrong side remark counts, and so does a period that leaves out data the task asked for. A statement that is only',
    'vague, hedged or unhelpful is not wrong. Write each note in Hungarian.',
  ].join('\n');
  // Ground truth = what the model actually received (its first call), when captured; the generators add derived
  // numbers (scores, targets, averages) that the raw persona does not contain. A chat answer works from the snapshot
  // plus its tool lookups, so it is judged on the persona data, the snapshot and every arm's lookups together.
  const persona = ['## User data (synthetic test persona)', personaSummary || '(none: judge from the task input only)'];
  let grounding = persona;
  if (feature === 'chat_deep') {
    grounding = [...persona, ...chatGrounding(answered.map((arm) => byArm[arm]))];
  } else if (anyItem.modelInput) {
    grounding = ['## What the app sent to the model (system prompt, then user message; may be cut)', anyItem.modelInput];
  }
  const user = [
    ...grounding,
    '',
    '## Task',
    anyItem.input || '',
    '',
    ...labels.flatMap((l) => [`## Answer ${l}`, byArm[labelToArm[l]].output, '']),
  ].join('\n');
  return { system, user, labels, labelToArm, criteria };
}

export function verdictSchema(labels) {
  const score = { type: 'integer', minimum: 1, maximum: 5 };
  return {
    name: 'verdict', strict: true,
    schema: {
      type: 'object', additionalProperties: false, required: ['scores'],
      properties: {
        scores: {
          type: 'array',
          items: {
            type: 'object', additionalProperties: false,
            required: ['label', ...CRITERIA, 'note'],
            properties: { label: { type: 'string', enum: labels }, ...Object.fromEntries(CRITERIA.map((c) => [c, score])),
              note: { type: 'string' } },
          },
        },
      },
    },
  };
}

/** Validates the judge JSON: every label exactly once, every criterion an integer 1-5. Throws otherwise. */
export function parseVerdict(text, labels) {
  const parsed = typeof text === 'string' ? JSON.parse(text) : text;
  const byLabel = {};
  for (const s of parsed.scores ?? []) {
    if (!labels.includes(s.label)) throw new Error(`unknown label ${s.label}`);
    if (byLabel[s.label]) throw new Error(`duplicate label ${s.label}`);
    for (const c of CRITERIA) {
      if (!Number.isInteger(s[c]) || s[c] < 1 || s[c] > 5) throw new Error(`bad ${c} for ${s.label}`);
    }
    byLabel[s.label] = s;
  }
  const missing = labels.filter((l) => !byLabel[l]);
  if (missing.length) throw new Error(`missing label(s) ${missing.join(',')}`);
  return byLabel;
}

/**
 * The verdict schema for Claude's JSON outputs: no numeric bounds there (a 400), so a score is an enum of 1 to 5, and
 * the OpenAI wrapper (name, strict) is dropped.
 */
export function claudeVerdictSchema(labels) {
  const schema = structuredClone(verdictSchema(labels).schema);
  const props = schema.properties.scores.items.properties;
  for (const c of CRITERIA) props[c] = { type: 'integer', enum: [1, 2, 3, 4, 5] };
  return schema;
}

/** Anthropic usage: input_tokens is the uncached part; cache reads and writes are counted beside it. */
export function claudeCostOf(usage, price) {
  return ((usage?.input_tokens ?? 0) * price.input + (usage?.cache_read_input_tokens ?? 0) * price.cached
    + (usage?.cache_creation_input_tokens ?? 0) * (price.cacheWrite ?? price.input)
    + (usage?.output_tokens ?? 0) * price.output) / 1e6;
}

export function costOf(usage, price) {
  const prompt = usage?.prompt_tokens ?? 0;
  const cached = usage?.prompt_tokens_details?.cached_tokens ?? 0;
  const out = usage?.completion_tokens ?? 0;
  return ((prompt - cached) * price.input + cached * price.cached + out * price.output) / 1e6;
}

export function shouldStop(spent, nextEstimate, cap) {
  return spent + nextEstimate > cap;
}

async function postJson(url, headers, body) {
  for (let attempt = 1; ; attempt++) {
    const res = await fetch(url, { method: 'POST', headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify(body) });
    if (res.ok) return res.json();
    const text = await res.text();
    if (attempt >= 3 || (res.status < 500 && res.status !== 429)) throw new Error(`judge HTTP ${res.status}: ${text.slice(0, 300)}`);
    await new Promise((r) => setTimeout(r, 2000 * attempt));
  }
}

async function callOpenAi({ model, system, user, labels, effort }) {
  const apiKey = process.env.OPENAI_API_KEY;
  if (!apiKey) throw new Error('OPENAI_API_KEY is not set');
  const response = await postJson('https://api.openai.com/v1/chat/completions', { Authorization: `Bearer ${apiKey}` }, {
    model, reasoning_effort: effort,
    messages: [{ role: 'system', content: system }, { role: 'user', content: user }],
    response_format: { type: 'json_schema', json_schema: verdictSchema(labels) },
  });
  return { text: response.choices[0].message.content, costUsd: costOf(response.usage, JUDGE_PRICES[model]) };
}

async function callAnthropic({ model, system, user, labels, effort }) {
  const apiKey = process.env.ANTHROPIC_API_KEY;
  if (!apiKey) throw new Error('ANTHROPIC_API_KEY is not set');
  // Thinking is adaptive by default on these models and counts into max_tokens; no temperature (a 400 there).
  const response = await postJson('https://api.anthropic.com/v1/messages',
    { 'x-api-key': apiKey, 'anthropic-version': '2023-06-01' }, {
      model, max_tokens: 16000, system, messages: [{ role: 'user', content: user }],
      output_config: { effort, format: { type: 'json_schema', schema: claudeVerdictSchema(labels) } },
    });
  if (response.stop_reason !== 'end_turn') throw new Error(`judge stopped with ${response.stop_reason}`);
  const text = response.content.find((b) => b.type === 'text')?.text;
  if (!text) throw new Error('judge answer has no text block');
  return { text, costUsd: claudeCostOf(response.usage, JUDGE_PRICES[model]) };
}

/** The `claude -p` arguments of one subscription judge call: no tools, no project or user settings, no saved session. */
export function subscriptionArgs({ model, system, labels, effort }) {
  return ['-p', '--model', model, '--effort', effort, '--system-prompt', system,
    '--json-schema', JSON.stringify(claudeVerdictSchema(labels)), '--output-format', 'json', '--tools', '',
    '--setting-sources', '', '--strict-mcp-config', '--no-session-persistence'];
}

/** Reads the CLI's JSON result: the structured verdict, or the reason it failed (an expired login, a limit). */
export function parseSubscriptionResult(stdout) {
  let result;
  try {
    result = JSON.parse(stdout);
  } catch {
    throw new Error(`claude CLI did not answer with JSON: ${stdout.slice(0, 200)}`);
  }
  if (result.is_error) throw new Error(`claude CLI: ${result.result}`);
  return result.structured_output ?? result.result;
}

function callSubscription(request) {
  // Without the API key in its environment the CLI uses the logged-in subscription, not API credit.
  const { ANTHROPIC_API_KEY, ANTHROPIC_AUTH_TOKEN, ...env } = process.env;
  return new Promise((resolve, reject) => {
    const child = spawn('claude', subscriptionArgs(request), { env, stdio: ['pipe', 'pipe', 'pipe'] });
    let stdout = '';
    let stderr = '';
    child.stdout.on('data', (d) => { stdout += d; });
    child.stderr.on('data', (d) => { stderr += d; });
    child.on('error', (e) => reject(new Error(`cannot start the claude CLI: ${e.message}`)));
    child.on('close', () => {
      try {
        resolve({ text: parseSubscriptionResult(stdout || stderr), costUsd: 0 });
      } catch (e) {
        reject(e);
      }
    });
    child.stdin.end(request.user);
  });
}

const CALLERS = { openai: callOpenAi, anthropic: callAnthropic, subscription: callSubscription };

/**
 * One verdict, asked again when it does not hold up: the schema cannot demand one score per answer, and a judge
 * sometimes returns fewer (seen on the subscription route, mezo-r36n9.524). Every attempt's cost is counted.
 */
export async function judgeWithRetry(call, labels, attempts = 3) {
  let costUsd = 0;
  for (let attempt = 1; ; attempt++) {
    const response = await call();
    costUsd += response.costUsd;
    try {
      return { byLabel: parseVerdict(response.text, labels), costUsd };
    } catch (e) {
      if (attempt >= attempts) throw new Error(`${e.message} (${attempts} attempts)`);
      console.error(`judge verdict rejected (${e.message}); asking again`);
    }
  }
}

function args(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    if (argv[i].startsWith('--')) out[argv[i].slice(2)] = argv[i + 1]?.startsWith('--') || argv[i + 1] === undefined ? 'true' : argv[++i];
  }
  return out;
}

/** Day index i of the persona data = runDate - (28 - i) days (ModelComparePersonas.dayOf); 27 = yesterday. */
export function dateOf(runDate, index) {
  const d = new Date(`${runDate}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() - (28 - index));
  return d.toISOString().slice(0, 10);
}

/** The persona's seeded data with every day index turned into its calendar date, so the judge can check claims. */
export function personaContext(p, runDate) {
  const dated = {};
  for (const [key, value] of Object.entries(p)) {
    if (Array.isArray(value) && value.length === 28 && value.every((v) => typeof v !== 'object' || v === null || !('day' in v))) {
      dated[key] = Object.fromEntries(value.map((v, i) => [dateOf(runDate, i), v]).filter(([, v]) => v != null));
    } else if (Array.isArray(value)) {
      dated[key] = value.map((v) => (v && typeof v === 'object' && 'day' in v ? { date: dateOf(runDate, v.day), ...v } : v));
    } else {
      dated[key] = value;
    }
  }
  return `Run date (today): ${runDate}. sleep = [hours, quality 1-10]; checkins e = energy, s = stress (1-10).\n${JSON.stringify(dated)}`;
}

function personaSummaries(runDate) {
  const file = path.resolve('backend/src/test/resources/eval/model-compare/personas.json');
  if (!fs.existsSync(file)) return {};
  const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
  const list = Array.isArray(raw) ? raw : raw.personas ?? [];
  return Object.fromEntries(list.map((p) => [p.id, personaContext(p, runDate)]));
}

async function main() {
  const a = args(process.argv.slice(2));
  const root = path.resolve(a.root ?? 'backend/target/eval/model-compare');
  const cap = Number(a.cap ?? 15);
  const model = a.model ?? DEFAULT_JUDGE_MODEL;
  const route = judgeRoute(model, a.via ?? defaultVia(model));
  if (route !== 'subscription' && !JUDGE_PRICES[model]) throw new Error(`no price for judge model ${model}`);
  // Claude checks the arithmetic on `medium`; the OpenAI judges ran on `low` (kept, so old runs repeat as they were).
  const effort = a.effort ?? (route === 'openai' ? 'low' : 'medium');
  const repass = Number(a.repass ?? 0.2);
  const limit = a.limit ? Number(a.limit) : Infinity;
  const rubric = JSON.parse(fs.readFileSync(new URL('./model-compare-rubrics.json', import.meta.url), 'utf8'));
  const runDateFile = path.join(root, 'run-date');
  const runDate = a['run-date'] ?? (fs.existsSync(runDateFile) ? fs.readFileSync(runDateFile, 'utf8').trim()
    : new Date().toLocaleDateString('sv-SE', { timeZone: 'Europe/Budapest' }));
  const personas = personaSummaries(runDate);
  const out = path.join(root, a.out ?? 'judge.jsonl');
  const done = new Set(fs.existsSync(out) ? fs.readFileSync(out, 'utf8').split('\n').filter(Boolean)
    .map((l) => JSON.parse(l)).map((v) => `${v.feature}|${v.itemId}|${v.pass}`) : []);
  const items = readItems(root);
  let spent = spentUsd(items) + (fs.existsSync(out) ? fs.readFileSync(out, 'utf8').split('\n').filter(Boolean)
    .reduce((s, l) => s + (JSON.parse(l).judgeCostUsd || 0), 0) : 0);
  const groups = groupItems(items);
  const random = rng(Number(a.seed ?? 466));
  let estimate = 0.05;
  let calls = 0;
  for (const feature of JUDGED_FEATURES) {
    const ids = Object.keys(groups[feature] ?? {}).sort().slice(0, limit);
    for (const itemId of ids) {
      const byArm = groups[feature][itemId];
      const passes = random() < repass ? [1, 2] : [1];
      for (const pass of passes) {
        const key = `${feature}|${itemId}|${pass}`;
        const personaSummary = personas[Object.values(byArm)[0].personaId];
        let blind;
        try {
          blind = blindItem(byArm, { feature, rubric, personaSummary, random });
        } catch (e) {
          if (done.has(key)) continue;
          console.error(`SKIPPED ${key}: ${e.message}`); // one old item must not block the other features
          process.exitCode = 4;
          continue;
        }
        if (done.has(key) || blind.labels.length === 0) continue;
        if (shouldStop(spent, estimate, cap)) {
          console.error(`STOP: spent ${spent.toFixed(3)} USD + next ~${estimate.toFixed(3)} would pass the ${cap} USD cap`);
          process.exitCode = 3;
          return;
        }
        const { byLabel, costUsd: judgeCostUsd } = await judgeWithRetry(
          () => CALLERS[route]({ model, effort, ...blind }), blind.labels);
        spent += judgeCostUsd;
        estimate = Math.max(estimate, judgeCostUsd * 1.5);
        const scores = Object.fromEntries(Object.entries(byLabel).map(([l, s]) => [blind.labelToArm[l], s]));
        fs.appendFileSync(out, `${JSON.stringify({ feature, itemId, pass, order: blind.labels.map((l) => blind.labelToArm[l]),
          scores, judgeModel: model, judgeVia: route, judgeEffort: effort, judgeCostUsd })}\n`);
        calls++;
      }
    }
  }
  console.log(`judge: ${calls} calls, total spend now ${spent.toFixed(3)} USD`);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  main().catch((e) => { console.error(e.message); process.exit(1); });
}
