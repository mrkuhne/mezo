#!/usr/bin/env node
// Blinded judge for the per-feature model comparison (mezo-r36n9.466).
// Reads backend/target/eval/model-compare/<arm>/<feature>.jsonl, sends every judged item's arm outputs to one
// judge call under random labels, and appends verdicts to <root>/judge.jsonl. Resumable; stops before the cap.
//
//   node scripts/eval/model-compare-judge.mjs --root backend/target/eval/model-compare --cap 15 [--limit 2]
//        [--model claude-opus-5-5] [--via api|subscription] [--effort medium] [--repass 0.2] [--seed 466]
//        [--out judge.jsonl] [--feature <key>] [--parallel 1|2] [--batch 1..4]
//
// Full measure (mezo-r36n9.534), one function per run. Rounds are read from <root>/raw/<round>/PC/<feature>.jsonl ("/"
// in the key is "__" in the file name) and, given several, judged side by side under blind labels; one line per case
// and round goes to <root>/judge-<rounds joined by +>.jsonl:
//
//   node scripts/eval/model-compare-judge.mjs --rounds m1[,m2] --feature <key> [--half tuning|held]
//
// A verdict carries the hash of the output it judged, so a case that was run again is judged again. A judge that costs
// money (--via api, or a gpt-* cross-check) then needs --cap <USD> and --ledger <file>: every call is booked on the
// programme's spend ledger (phase RESERVE) and the run stops at the ledger's limits.
//
// The judge is Claude by default (owner, 2026-12-18, mezo-r36n9.507), and since 2026-12-23 (mezo-r36n9.524) a Claude
// judge goes through the local `claude` CLI on the owner's subscription: no API cost, the same verdicts as the API. The
// CLI must be logged in (`env -u ANTHROPIC_API_KEY claude auth login`) and new enough to know the model (2.1.280 for
// claude-opus-5-5). --via api sends it to the Anthropic API instead (ANTHROPIC_API_KEY); gpt-* always goes to OpenAI
// (OPENAI_API_KEY).
import fs from 'node:fs';
import crypto from 'node:crypto';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { readLedger, summarizeLedger } from './eval-ledger.mjs';
import { outputHash } from './full-measure-report.mjs';

export const JUDGED_FEATURES = ['chat_deep', 'proactive_feed', 'proactive_weekly_review', 'proactive_memoir',
  'character', 'companion_profile', 'companion_hypothesis'];
export const CRITERIA = ['facts', 'rules', 'useful', 'hungarian'];
export const CANNOT_TELL = 'cannot_tell';
export const MAX_PARALLEL = 2;
export const MAX_BATCH = 4;
/** Cases share a judge call only when every output in the batch is shorter than this. */
export const BATCH_OUTPUT_CHARS = 600;
const MEASURE_ROOT = 'docs/superpowers/research/claude-compare/full-measure';
const PINNED_DAY = '2026-12-02';
const NOTHING = '(nothing: the app decided to produce no text)';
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

/** A random stream that depends only on the case, never on the order cases are judged in (parallel, resumed runs). */
export function itemRandom(seed, feature, itemId, pass) {
  return rng(crypto.createHash('sha256').update(JSON.stringify([seed, feature, itemId, pass])).digest().readUInt32LE(0));
}

const readLines = (file) => fs.readFileSync(file, 'utf8').split('\n').filter((l) => l.trim()).map((l) => JSON.parse(l));

/**
 * The rubric: `model-compare-rubrics.json` plus one file per area under `full-measure-rubrics/` (each
 * `{ "features": { "<feature/operation>": "<rules>" } }`). Per-area files let the areas be written side by side; a key
 * defined twice is a mistake, not an override.
 */
export function loadRubric(dir = new URL('.', import.meta.url)) {
  const rubric = JSON.parse(fs.readFileSync(new URL('./model-compare-rubrics.json', dir), 'utf8'));
  const areas = new URL('./full-measure-rubrics/', dir);
  if (!fs.existsSync(areas)) return rubric;
  for (const file of fs.readdirSync(areas).filter((f) => f.endsWith('.json')).sort()) {
    const extra = JSON.parse(fs.readFileSync(new URL(file, areas), 'utf8')).features ?? {};
    for (const [key, rules] of Object.entries(extra)) {
      if (rubric.features[key]) throw new Error(`rubric for ${key} is defined twice (${file})`);
      rubric.features[key] = rules;
    }
  }
  return rubric;
}

/**
 * Functions whose recorded output is what the app built from the answer (renamed foods, default servings, dropped
 * exercises). The judge scores the model, so it gets the model's own answer instead; the verdict keeps the hash of the
 * recorded output, which the report looks for.
 */
const JUDGE_MODEL_ANSWER = new Set(['recipe_cooked/extract', 'recipe_workshop/turn', 'train_meso_plan/generate']);

const recordedHash = (it) => outputHash('recorded' in it ? { ...it, output: it.recorded } : it);

export function judgedLine(line, feature) {
  if (!JUDGE_MODEL_ANSWER.has(feature)) return line;
  const answer = (line.modelCalls ?? []).filter((c) => `${c.feature}/${c.operation}` === feature && c.response).at(-1);
  return answer ? { ...line, output: answer.response, recorded: line.output } : line;
}

/** itemId -> round -> item of one function in the full-measure layout; in a round the last line of a case wins. */
export function readRounds(root, rounds, feature) {
  const byId = {};
  for (const round of rounds) {
    const file = path.join(root, 'raw', round, 'PC', `${feature.replaceAll('/', '__')}.jsonl`);
    if (!fs.existsSync(file)) throw new Error(`no results for round ${round}: ${file}`);
    for (const line of readLines(file)) (byId[line.itemId] ??= {})[round] = { ...judgedLine(line, feature), arm: round };
  }
  return byId;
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
  for (const it of items) {
    if (!Array.isArray(it.lookups)) throw new Error(`chat item ${it.itemId} (${it.arm}) has no recorded lookups: re-run chat_deep`);
  }
  return [
    '## The app\'s own snapshot of this user (goal, targets and smoothed trends are computed by the app and correct)',
    items[0]?.context || '(none)',
    ...lookupSection(items),
  ];
}

function lookupSection(items) {
  const lookups = new Map();
  for (const it of items) {
    for (const l of it.lookups ?? []) {
      // a failed lookup is not data, and a card one answer proposed is that answer's own invention
      if (l.failed || !l.text || l.name.startsWith('propose_')) continue;
      const call = `${l.name}(${l.args ?? ''})`;
      lookups.set(call, (lookups.get(call) ?? new Set()).add(l.text));
    }
  }
  const cut = (t) => (t.length <= LOOKUP_CHARS ? t : `${t.slice(0, LOOKUP_CHARS)} …[cut]`);
  return [
    '## Data the app looked up for the answers (all of it is real user data; an answer may use any part)',
    ...[...lookups].sort(([a], [b]) => a.localeCompare(b)).flatMap(([call, texts]) => [...texts].sort().map((text) => `### ${call}\n${cut(text)}`)),
  ];
}

/**
 * Every captured call's input of a new-style case. One candidate keeps the call order; several candidates show each
 * distinct input once, in a label-free order, so the grounding does not tell which answer it belongs to.
 */
function callGrounding(items) {
  // the second look reads the first draft: showing it would score the answer next to its own earlier version
  const inputs = items.flatMap((it) => it.modelCalls ?? []).filter((c) => !c.operation?.endsWith('second_look')).map((c) => [
    `${c.feature}/${c.operation}`,
    `SYSTEM:\n${c.system ?? ''}`,
    ...(c.history?.length ? [`HISTORY:\n${typeof c.history === 'string' ? c.history : JSON.stringify(c.history)}`] : []),
    `USER:\n${c.user ?? ''}`,
  ].join('\n'));
  const shown = items.length > 1 ? [...new Set(inputs)].sort() : inputs;
  return ['## What the app sent to the model (every call of this function)',
    ...shown.map((text, i) => `### Call ${i + 1}: ${text}`),
    ...(items.some((it) => it.lookups?.length) ? lookupSection(items) : [])];
}

function judgeSystem({ criteria, rubric, feature, cannotTell, empty, batch }) {
  return [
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
    ...(cannotTell ? ['', `Give "${CANNOT_TELL}" instead of a score only when what you are shown cannot settle that criterion.`,
      'Never use it to avoid a low score: a statement the data contradicts is still a 1.'] : []),
    ...(empty ? ['', `An answer shown as "${NOTHING}" is a decision, not a text. Judge one question: was there something to say?`,
      'Score facts, rules and useful 5 when saying nothing was right for this data and these feature rules, 1 when the',
      `data clearly held something the feature had to say. There is no language to rate: hungarian is "${CANNOT_TELL}".`] : []),
    ...(batch ? ['', `This call holds ${batch} separate cases. Judge each case only on its own data and answers; return one`,
      'score per case and label, with the case number in "case".'] : []),
  ].join('\n');
}

/**
 * Builds one blinded judge prompt. Only answered candidates are shown (an errored one scores 0 in the report); model ids,
 * arm ids and round ids never appear in the prompt.
 */
export function blindItem(byArm, { feature, rubric, personaSummary, random, cannotTell }) {
  const answered = Object.keys(byArm)
    .filter((arm) => !byArm[arm].error && (byArm[arm].empty || byArm[arm].output?.trim()));
  const arms = shuffle(answered.sort(), random);
  const labels = arms.map((_, i) => String.fromCharCode(65 + i));
  const labelToArm = Object.fromEntries(labels.map((l, i) => [l, arms[i]]));
  const criteria = shuffle(CRITERIA, random);
  const anyItem = byArm[answered[0]] ?? Object.values(byArm)[0];
  const captured = Array.isArray(anyItem.modelCalls);
  const empty = answered.some((arm) => byArm[arm].empty);
  const unsure = cannotTell ?? (captured || empty);
  const meta = { criteria, rubric, feature, cannotTell: unsure, empty };
  // Ground truth = what the model actually received, when captured; the generators add derived numbers (scores,
  // targets, averages) that the raw persona does not contain. A new-style case carries every call. An older chat answer
  // works from the snapshot plus its tool lookups, so it is judged on persona data, snapshot and every arm's lookups.
  const persona = ['## User data (synthetic test persona)', personaSummary || '(none: judge from the task input only)'];
  let grounding = persona;
  if (captured && answered.some((arm) => byArm[arm].modelCalls?.length)) {
    grounding = callGrounding([...answered].sort().map((arm) => byArm[arm]));
  } else if (!captured && feature === 'chat_deep') {
    grounding = [...persona, ...chatGrounding(answered.map((arm) => byArm[arm]))];
  } else if (anyItem.modelInput) {
    grounding = ['## What the app sent to the model (system prompt, then user message; may be cut)', anyItem.modelInput];
  }
  const user = [
    ...grounding,
    '',
    ...(captured && !anyItem.input ? [] : ['## Task', anyItem.input || '', '']),
    ...labels.flatMap((l) => [`## Answer ${l}`, byArm[labelToArm[l]].empty ? NOTHING : byArm[labelToArm[l]].output, '']),
  ].join('\n');
  const emptyLabels = labels.filter((l) => byArm[labelToArm[l]].empty);
  return { system: judgeSystem(meta), user, labels, labelToArm, criteria, cannotTell: unsure, emptyLabels, meta };
}

/** One request for up to four cases of the same function; a single case stays the plain one-case prompt. */
export function judgeRequest(blinds) {
  if (blinds.length === 1) return blinds[0];
  const caseIds = blinds.map((_, i) => String(i + 1));
  const labels = [...new Set(blinds.flatMap((b) => b.labels))].sort();
  const cannotTell = blinds.some((b) => b.cannotTell);
  return {
    system: judgeSystem({ ...blinds[0].meta, cannotTell, empty: blinds.some((b) => b.meta.empty), batch: blinds.length }),
    user: blinds.map((b, i) => `# Case ${caseIds[i]} (answers: ${b.labels.join(', ')})\n\n${b.user}`).join('\n\n'),
    labels, caseIds, criteria: blinds[0].criteria, cannotTell,
  };
}

export function verdictSchema(labels, { cannotTell = false, caseIds } = {}) {
  const number = { type: 'integer', minimum: 1, maximum: 5 };
  const score = cannotTell ? { anyOf: [number, { type: 'string', enum: [CANNOT_TELL] }] } : number;
  const caseField = caseIds ? { case: { type: 'string', enum: caseIds } } : {};
  return {
    name: 'verdict', strict: true,
    schema: {
      type: 'object', additionalProperties: false, required: ['scores'],
      properties: {
        scores: {
          type: 'array',
          items: {
            type: 'object', additionalProperties: false,
            required: [...Object.keys(caseField), 'label', ...CRITERIA, 'note'],
            properties: { ...caseField, label: { type: 'string', enum: labels },
              ...Object.fromEntries(CRITERIA.map((c) => [c, score])), note: { type: 'string' } },
          },
        },
      },
    },
  };
}

/** Validates the judge JSON: every label exactly once, every criterion 1-5 or "cannot_tell". Throws otherwise. */
export function parseVerdict(text, labels) {
  const parsed = typeof text === 'string' ? JSON.parse(text) : text;
  const byLabel = {};
  for (const s of parsed.scores ?? []) {
    if (!labels.includes(s.label)) throw new Error(`unknown label ${s.label}`);
    if (byLabel[s.label]) throw new Error(`duplicate label ${s.label}`);
    for (const c of CRITERIA) {
      if (s[c] !== CANNOT_TELL && (!Number.isInteger(s[c]) || s[c] < 1 || s[c] > 5)) throw new Error(`bad ${c} for ${s.label}`);
    }
    byLabel[s.label] = s;
  }
  const missing = labels.filter((l) => !byLabel[l]);
  if (missing.length) throw new Error(`missing label(s) ${missing.join(',')}`);
  return byLabel;
}

/** The scores of one case out of a reply to `judgeRequest(blinds)`; an empty answer has no language to rate. */
function parseCase(parsed, blinds, index) {
  const blind = blinds[index];
  const scores = blinds.length === 1 ? parsed.scores
    : (parsed.scores ?? []).filter((s) => s.case === String(index + 1)).map(({ case: _, ...s }) => s);
  const byLabel = parseVerdict({ scores }, blind.labels);
  for (const l of blind.emptyLabels) byLabel[l].hungarian = CANNOT_TELL;
  return byLabel;
}

/**
 * The verdict schema for Claude's JSON outputs: no numeric bounds there (a 400), so a score is an enum of 1 to 5, and
 * the OpenAI wrapper (name, strict) is dropped.
 */
export function claudeVerdictSchema(labels, options = {}) {
  const schema = structuredClone(verdictSchema(labels, options).schema);
  const props = schema.properties.scores.items.properties;
  const number = { type: 'integer', enum: [1, 2, 3, 4, 5] };
  for (const c of CRITERIA) {
    props[c] = options.cannotTell ? { anyOf: [number, { type: 'string', enum: [CANNOT_TELL] }] } : number;
  }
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

async function callOpenAi({ model, system, user, labels, effort, cannotTell, caseIds }) {
  const apiKey = process.env.OPENAI_API_KEY;
  if (!apiKey) throw new Error('OPENAI_API_KEY is not set');
  const response = await postJson('https://api.openai.com/v1/chat/completions', { Authorization: `Bearer ${apiKey}` }, {
    model, reasoning_effort: effort,
    messages: [{ role: 'system', content: system }, { role: 'user', content: user }],
    response_format: { type: 'json_schema', json_schema: verdictSchema(labels, { cannotTell, caseIds }) },
  });
  return { text: response.choices[0].message.content, costUsd: costOf(response.usage, JUDGE_PRICES[model]) };
}

async function callAnthropic({ model, system, user, labels, effort, cannotTell, caseIds }) {
  const apiKey = process.env.ANTHROPIC_API_KEY;
  if (!apiKey) throw new Error('ANTHROPIC_API_KEY is not set');
  // Thinking is adaptive by default on these models and counts into max_tokens; no temperature (a 400 there).
  const response = await postJson('https://api.anthropic.com/v1/messages',
    { 'x-api-key': apiKey, 'anthropic-version': '2023-06-01' }, {
      model, max_tokens: 16000, system, messages: [{ role: 'user', content: user }],
      output_config: { effort, format: { type: 'json_schema', schema: claudeVerdictSchema(labels, { cannotTell, caseIds }) } },
    });
  if (response.stop_reason !== 'end_turn') throw new Error(`judge stopped with ${response.stop_reason}`);
  const text = response.content.find((b) => b.type === 'text')?.text;
  if (!text) throw new Error('judge answer has no text block');
  return { text, costUsd: claudeCostOf(response.usage, JUDGE_PRICES[model]) };
}

/** The `claude -p` arguments of one subscription judge call: no tools, no project or user settings, no saved session. */
export function subscriptionArgs({ model, system, labels, effort, cannotTell, caseIds }) {
  return ['-p', '--model', model, '--effort', effort, '--system-prompt', system,
    '--json-schema', JSON.stringify(claudeVerdictSchema(labels, { cannotTell, caseIds })), '--output-format', 'json', '--tools', '',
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

/**
 * Judges a batch: every case that parses is handed to `onVerdict` at once, only the others are asked again (a limit
 * during a retry then loses nothing already judged). A call's cost is split over the verdicts it produced.
 */
export async function judgeBatch(call, blinds, onVerdict, attempts = 3) {
  let pending = blinds;
  let unbooked = 0;
  for (let attempt = 1; pending.length; attempt++) {
    const response = await call(judgeRequest(pending));
    unbooked += response.costUsd;
    const good = [];
    const failed = [];
    let reason;
    pending.forEach((blind, i) => {
      try {
        const parsed = typeof response.text === 'string' ? JSON.parse(response.text) : response.text;
        good.push([blind, parseCase(parsed, pending, i)]);
      } catch (e) {
        reason = e.message;
        failed.push(blind);
      }
    });
    for (const [blind, byLabel] of good) onVerdict(blind, byLabel, unbooked / good.length);
    if (good.length) unbooked = 0;
    pending = failed;
    if (pending.length) {
      if (attempt >= attempts) throw new Error(`${reason} (${attempts} attempts)`);
      console.error(`judge verdict rejected (${reason}); asking again for ${pending.length} case(s)`);
    }
  }
}

/** Per candidate and criterion: the mean of the scores, and how many verdicts could not tell (left out of the mean). */
export function criterionStats(verdicts) {
  const stats = {};
  for (const v of verdicts) {
    for (const [arm, score] of v.round ? [[v.round, v]] : Object.entries(v.scores)) {
      for (const c of CRITERIA) {
        const cell = (((stats[arm] ??= {})[c]) ??= { mean: null, n: 0, cannotTell: 0 });
        if (score[c] === CANNOT_TELL) cell.cannotTell++;
        else cell.mean = ((cell.mean ?? 0) * cell.n + score[c]) / ++cell.n;
      }
    }
  }
  return stats;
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

function intOption(value, fallback, max, flag) {
  const n = value === undefined ? fallback : Number(value);
  if (!Number.isInteger(n) || n < 1 || n > max) throw new Error(`${flag} must be 1..${max}, got ${value}`);
  return n;
}

/**
 * One judge run. `call` replaces the real judge (tests). Returns {calls, spent, exitCode, stats}; throws on a failed
 * call, after the calls already in flight have written their verdicts.
 */
export async function runJudge(a, { call, log = console.log } = {}) {
  const rounds = a.rounds ? a.rounds.split(',').filter(Boolean) : null;
  if (rounds && !a.feature) throw new Error('--rounds needs --feature: one function per run');
  if (a.half && !['tuning', 'held'].includes(a.half)) throw new Error(`--half is tuning or held, got ${a.half}`);
  // Without --feature and --rounds the old comparison runs as before: its features, one call at a time, no "cannot tell".
  const widened = Boolean(rounds || a.feature);
  const root = path.resolve(a.root ?? (rounds ? MEASURE_ROOT : 'backend/target/eval/model-compare'));
  let cap = Number(a.cap ?? 15);
  const model = a.model ?? DEFAULT_JUDGE_MODEL;
  const route = judgeRoute(model, a.via ?? defaultVia(model));
  if (route !== 'subscription' && !JUDGE_PRICES[model]) throw new Error(`no price for judge model ${model}`);
  // A paid judge of the full measurement spends the programme's money: its own cap, and every call on the ledger.
  const ledger = rounds && route !== 'subscription' ? a.ledger : null;
  let ledgerRoom = Infinity;
  if (rounds && route !== 'subscription') {
    if (a.cap === undefined || !ledger) throw new Error('a paid judge with --rounds needs --cap <USD> and --ledger <file>');
    const booked = summarizeLedger(readLedger(ledger));
    if (booked.over.length) throw new Error(`the spend ledger is over a limit: ${booked.over.join(', ')}`);
    const line = booked.providers[route === 'openai' ? 'openai' : 'claude'];
    const reserve = booked.phases.RESERVE;
    ledgerRoom = Math.min(line.limitUsd - line.usd, route === 'openai' ? Infinity : reserve.shareUsd - reserve.claudeUsd);
  }
  // Claude checks the arithmetic on `medium`; the OpenAI judges ran on `low` (kept, so old runs repeat as they were).
  const effort = a.effort ?? (route === 'openai' ? 'low' : 'medium');
  const parallel = intOption(a.parallel, rounds ? MAX_PARALLEL : 1, MAX_PARALLEL, '--parallel');
  const batch = intOption(a.batch, rounds ? MAX_BATCH : 1, MAX_BATCH, '--batch');
  const repass = Number(a.repass ?? (rounds ? 0 : 0.2));
  const seed = Number(a.seed ?? 466);
  const limit = a.limit ? Number(a.limit) : Infinity;
  const rubric = loadRubric();
  if (a.feature && !rubric.features[a.feature]) {
    throw new Error(`no rubric for ${a.feature} in model-compare-rubrics.json or full-measure-rubrics/`);
  }
  const features = a.feature ? [a.feature] : JUDGED_FEATURES;
  const runDateFile = path.join(root, 'run-date');
  const runDate = a['run-date'] ?? (fs.existsSync(runDateFile) ? fs.readFileSync(runDateFile, 'utf8').trim()
    : rounds ? PINNED_DAY : new Date().toLocaleDateString('sv-SE', { timeZone: 'Europe/Budapest' }));
  const personas = personaSummaries(runDate);
  const out = path.join(root, a.out ?? (rounds ? `judge-${rounds.join('+')}.jsonl` : 'judge.jsonl'));
  const previous = fs.existsSync(out) ? readLines(out) : [];
  // Full-measure lines are per case and round, and carry the judge model: a second judge's cross-check is its own.
  const items = rounds ? [] : readItems(root);
  const groups = rounds ? { [a.feature]: readRounds(root, rounds, a.feature) } : groupItems(items);
  // ... and the hash of the judged output: a case that was run again has a new output and is judged again. A line
  // from before the hash existed ("*") counts for whatever the case holds now.
  const keyOf = (feature, itemId, pass, round, hash = recordedHash(groups[feature][itemId][round])) => (rounds
    ? `${feature}|${itemId}|${pass}|${model}|${round}|${hash}` : `${feature}|${itemId}|${pass}`);
  const done = new Set(previous.map((v) => (rounds
    ? `${v.feature}|${v.itemId}|${v.pass}|${v.judgeModel}|${v.round}|${v.outputHash ?? '*'}`
    : keyOf(v.feature, v.itemId, v.pass))));
  const isDone = (feature, itemId, pass, round) => done.has(keyOf(feature, itemId, pass, round))
    || (rounds && done.has(keyOf(feature, itemId, pass, round, '*')));
  // Generation spend of a full-measure run is on the spend ledger; this cap is then the judge's own.
  let spent = spentUsd(items) + previous.reduce((s, l) => s + (l.judgeCostUsd || 0), 0);
  cap = Math.min(cap, spent + ledgerRoom);
  let exitCode = 0;

  const jobs = [];
  for (const feature of features) {
    let ids = Object.keys(groups[feature] ?? {}).sort();
    if (a.half) ids = ids.filter((id) => Object.values(groups[feature][id]).some((it) => it.half === a.half));
    if (rounds) {
      const paired = ids.filter((id) => rounds.every((r) => groups[feature][id][r]));
      if (paired.length < ids.length) log(`judge: ${ids.length - paired.length} case(s) left out, not in every round`);
      ids = paired;
    }
    let open = [];
    for (const itemId of ids.slice(0, limit)) {
      const byArm = groups[feature][itemId];
      const passes = itemRandom(seed, feature, itemId, 0)() < repass ? [1, 2] : [1];
      for (const pass of passes) {
        let blind;
        try {
          blind = blindItem(byArm, { feature, rubric, personaSummary: personas[Object.values(byArm)[0].personaId],
            random: itemRandom(seed, feature, itemId, pass), cannotTell: widened });
        } catch (e) {
          if (rounds ? rounds.every((r) => isDone(feature, itemId, pass, r)) : isDone(feature, itemId, pass)) continue;
          console.error(`SKIPPED ${feature}|${itemId}|${pass}: ${e.message}`); // one old item must not block the others
          exitCode = 4;
          continue;
        }
        const arms = Object.values(blind.labelToArm);
        const judged = rounds ? arms.every((arm) => isDone(feature, itemId, pass, arm))
          : isDone(feature, itemId, pass);
        if (judged || arms.length === 0) continue;
        blind.entry = { feature, itemId, pass };
        if (batch === 1 || !arms.every((arm) => (byArm[arm].output?.length ?? 0) < BATCH_OUTPUT_CHARS)) {
          jobs.push([blind]);
          continue;
        }
        // the two passes of one case never share a call: the second look must not see the first
        if (open.some((b) => b.entry.itemId === itemId)) open = [];
        if (!open.length) jobs.push(open);
        open.push(blind);
        if (open.length === batch) open = [];
      }
    }
  }

  const caller = call ?? CALLERS[route];
  const written = [];
  let estimate = 0.05;
  let calls = 0;
  let inFlight = 0;
  let next = 0;
  let failure;
  let stopped = false;
  const write = (blind, byLabel, judgeCostUsd) => {
    const { feature, itemId, pass } = blind.entry;
    const scores = Object.fromEntries(Object.entries(byLabel).map(([l, s]) => [blind.labelToArm[l], s]));
    const lines = rounds
      ? rounds.filter((round) => scores[round]).map((round) => ({ feature, itemId, round, pass,
        ...Object.fromEntries(CRITERIA.map((c) => [c, scores[round][c]])), note: scores[round].note,
        judgeModel: model, judgeCostUsd: judgeCostUsd / blind.labels.length,
        outputHash: recordedHash(groups[feature][itemId][round]) }))
      : [{ feature, itemId, pass, order: blind.labels.map((l) => blind.labelToArm[l]), scores, judgeModel: model,
        judgeVia: route, judgeEffort: effort, judgeCostUsd }];
    // one append per case, so an interrupted run never leaves half of a paired verdict
    fs.appendFileSync(out, lines.map((l) => `${JSON.stringify(l)}\n`).join(''));
    written.push(...lines);
  };
  const ask = async (request) => {
    const response = await caller({ model, effort, ...request });
    calls++;
    spent += response.costUsd;
    if (ledger && response.costUsd > 0) {
      // the same two lines EvalLedger.java writes; one append, so a reader never sees a begin without its settle
      const entry = { id: crypto.randomUUID(), at: new Date().toISOString() };
      fs.appendFileSync(ledger, `${JSON.stringify({ type: 'begin', ...entry, phase: 'RESERVE', feature: `judge/${model}`,
        itemId: a.feature, estimateUsd: response.costUsd })}\n${JSON.stringify({ type: 'settle', ...entry,
        claudeUsd: route === 'anthropic' ? response.costUsd : 0, openaiUsd: route === 'openai' ? response.costUsd : 0 })}\n`);
    }
    estimate = Math.max(estimate, response.costUsd * 1.5);
    return response;
  };
  const worker = async () => {
    while (!failure && !stopped && next < jobs.length) {
      if (shouldStop(spent + inFlight * estimate, estimate, cap)) {
        console.error(`STOP: spent ${spent.toFixed(3)} USD + next ~${estimate.toFixed(3)} would pass the ${cap} USD cap`);
        stopped = true;
        exitCode = 3;
        return;
      }
      const job = jobs[next++];
      inFlight++;
      try {
        await judgeBatch(ask, job, write);
      } catch (e) {
        failure ??= e;
      } finally {
        inFlight--;
      }
    }
  };
  await Promise.all(Array.from({ length: parallel }, worker));
  if (failure) throw failure;
  const stats = criterionStats(written);
  log(`judge: ${calls} calls, total spend now ${spent.toFixed(3)} USD`);
  if (widened) {
    for (const [arm, byCriterion] of Object.entries(stats)) {
      log(`  ${arm}: ${Object.entries(byCriterion)
        .map(([c, x]) => `${c} ${x.mean?.toFixed(2) ?? '-'} (n=${x.n}, ${CANNOT_TELL}=${x.cannotTell})`).join(', ')}`);
    }
  }
  return { calls, spent, exitCode, stats };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  runJudge(args(process.argv.slice(2))).then((r) => { process.exitCode = r.exitCode; })
    .catch((e) => { console.error(e.message); process.exit(1); });
}
