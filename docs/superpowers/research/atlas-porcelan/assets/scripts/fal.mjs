#!/usr/bin/env node
// Budget-aware fal.ai runner — copied from the creative lab (mezo-r36n9.408) for ATLAS · Porcelán (mezo-r36n9.438),
// with the owner's ceiling for this experiment: 2 USD in total (answer 2026-12-13).
//
//   FAL_KEY=… node fal.mjs plan   <batch.json>            # no paid call: prices, totals, does it fit
//   FAL_KEY=… node fal.mjs run    <batch.json> [--only a,b]
//   node fal.mjs ledger                                  # what has been committed so far
//   FAL_KEY=… node fal.mjs balance                       # the account's credit balance (read-only)
//
// Rules it enforces:
//   - the key comes from the environment only and is never written or printed;
//   - every job carries a list price with its official source; where fal's free estimate API supports the
//     endpoint, the higher of the two is booked;
//   - a job is submitted only if (committed + its price) stays within the round cap AND the total cap;
//   - submitted, completed, failed and unknown jobs all count as committed — nothing is retried automatically;
//   - every run reads the account balance before and after and stores the real deduction next to the booked
//     amount (other projects on the same account would show up in that difference too).

import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const LEDGER = path.join(ROOT, 'manifest/ledger.json');
const ASSETS = path.join(ROOT, 'manifest/assets.json');
const QUEUE = 'https://queue.fal.run';
const API = 'https://api.fal.ai/v1';
const BALANCE = 'https://rest.alpha.fal.ai/billing/user_balance';
const TOTAL_CAP = 22.45; // the whole Atlas set with its motion stills (mezo-r36n9.611, round a1): +9.00 (owner 2027-01-02: „Mehet, 9 dollár — Pislogás mindenhol, ragyogás ahol Atlas hozzád szól; főág és telefon is”); 13.45 before: proof round of the porcelain figure and the robot (mezo-r36n9.611): +1.50 (owner 2026-12-31: „Mindkettőt mutasd — Porcelánalak és robot ugyanabban a négy jelenetben, kb. 1,5 dollár”); 13.0 before: owner 2026-12-19: owner 2026-12-19: „Rajzolt, 3 dollár" (+3 for the onboarding's full-screen scenes); 10.0 before (owner 2026-12-17: „a keret összesen most már 10 dollár"), 2.0 before that
// row 12 (mezo-r36n9.421.17) ran to 9.82 (owner 2026-12-19 „Mehet így"); row 30 (mezo-r36n9.421.18) to 12.8 within the +3
const TOTAL_TARGET = 22.4433; // round a1, the whole Atlas set: 13.4433 committed + 9.00 (owner 2027-01-02: „Mehet, 9 dollár — Pislogás mindenhol, ragyogás ahol Atlas hozzád szól; főág és telefon is”); before: mezo-r36n9.611 proof round: 11.9433 committed + 1.50 (owner 2026-12-31, see TOTAL_CAP); before: 11.9433 = row 28b Rutin varázsló étel: 11.6433 committed + 0.30 (owner 2026-12-23: „Mehet, képpel”); before: row 28 Rutin varázsló: 11.19 committed + 0.50 (owner 2026-12-22: „Mehet, képekkel”); before: row 4 Szakértők 10.94 + 0.50 (owner 2026-12-21: „Mehet, így”)
const COMMITTED = new Set(['submitted', 'completed', 'failed', 'unknown']);

const usd = (n) => `$${n.toFixed(3)}`;
const now = () => new Date().toISOString();
const readJson = async (file, fallback) => {
  try { return JSON.parse(await fs.readFile(file, 'utf8')); } catch { return fallback; }
};
const writeJson = (file, data) => fs.writeFile(file, JSON.stringify(data, null, 2) + '\n');

function headers() {
  const key = process.env.FAL_KEY;
  if (!key) throw new Error('FAL_KEY is not set in the environment');
  return { authorization: `Key ${key}`, 'content-type': 'application/json', accept: 'application/json' };
}

const committed = (ledger, round) =>
  ledger.entries.filter((e) => COMMITTED.has(e.status) && (!round || e.round === round))
    .reduce((sum, e) => sum + (e.billed_usd ?? e.cost_usd), 0); // billed = measured units x unit price, once known

// Read-only. The key used here may not read fal's billing API, but this endpoint answers with the credit balance.
async function balance() {
  try {
    const res = await fetch(BALANCE, { headers: headers() });
    const n = Number((await res.text()).trim());
    return res.ok && Number.isFinite(n) ? n : null;
  } catch { return null; }
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// One writer at a time for the two JSON files.
let chain = Promise.resolve();
const serial = (fn) => (chain = chain.then(fn, fn));

async function estimates(jobs) {
  // Free, advisory. Endpoints without request-based pricing answer "not_supported"; then the list price stands.
  const out = new Map();
  const asked = jobs.filter((j) => j.estimate);
  for (let i = 0; i < asked.length; i += 20) {
    const slice = asked.slice(i, i + 20);
    const res = await fetch(`${API}/models/pricing/estimate`, {
      method: 'POST', headers: headers(),
      // Local reference files are only named in a batch; the estimate needs any URL in their place.
      body: JSON.stringify({ items: slice.map((j) => ({ endpoint_id: j.endpoint, input: { ...j.input, ...Object.fromEntries(Object.entries(j.files ?? {}).map(([k, v]) => [k, Array.isArray(v) ? v.map(() => 'https://example.com/reference.jpg') : 'https://example.com/reference.jpg'])) } })) }),
    });
    if (!res.ok) throw new Error(`estimate API answered ${res.status}`);
    const body = await res.json();
    (body.items ?? []).forEach((item, k) => {
      if (item.status === 'complete' && item.cost_subtotal != null) out.set(slice[k].id, Number(item.cost_subtotal));
    });
  }
  return out;
}

async function priced(batch) {
  const est = await estimates(batch.jobs);
  return batch.jobs.map((j) => {
    const e = est.get(j.id);
    return { ...j, cost_usd: Math.max(j.price_usd, e ?? 0), estimate_usd: e ?? null };
  });
}

async function plan(batchFile) {
  const batch = await readJson(batchFile);
  const ledger = await readJson(LEDGER, { entries: [] });
  const jobs = await priced(batch);
  const done = new Set(ledger.entries.map((e) => e.id));
  let sum = 0;
  for (const j of jobs) {
    const skip = done.has(j.id) ? '  (already in ledger)' : '';
    if (!skip) sum += j.cost_usd;
    console.log(`${j.id.padEnd(34)} ${usd(j.cost_usd)}  ${j.endpoint}${j.estimate_usd != null ? '  [estimate API]' : ''}${skip}`);
  }
  const roundSpent = committed(ledger, batch.round);
  const total = committed(ledger);
  console.log(`\nbatch (new jobs): ${usd(sum)}`);
  console.log(`round ${batch.round}: committed ${usd(roundSpent)} + batch = ${usd(roundSpent + sum)} of cap ${usd(batch.round_cap_usd)}`);
  console.log(`all rounds: committed ${usd(total)} + batch = ${usd(total + sum)} of target ${usd(TOTAL_TARGET)} / ceiling ${usd(TOTAL_CAP)}`);
  console.log(roundSpent + sum <= batch.round_cap_usd + 1e-9 && total + sum <= TOTAL_TARGET + 1e-9 ? 'FITS' : 'DOES NOT FIT');
}

async function poll(statusUrl, timeoutMs) {
  const started = Date.now();
  for (;;) {
    const res = await fetch(statusUrl, { headers: headers() });
    if (res.ok) {
      const body = await res.json();
      if (body.status === 'COMPLETED') return body;
      if (body.status && !['IN_QUEUE', 'IN_PROGRESS'].includes(body.status)) return body;
    }
    if (Date.now() - started > timeoutMs) return { status: 'TIMEOUT' };
    await new Promise((r) => setTimeout(r, 2000));
  }
}

async function runJob(job, batch) {
  const entry = {
    id: job.id, round: batch.round, endpoint: job.endpoint, kind: job.kind, cost_usd: job.cost_usd,
    price_source: job.price_source, estimate_usd: job.estimate_usd, status: 'submitted', submitted_at: now(),
  };
  // Budget gate + ledger write happen atomically, before the paid call.
  const allowed = await serial(async () => {
    const ledger = await readJson(LEDGER, { entries: [] });
    if (ledger.entries.some((e) => e.id === job.id)) return 'duplicate';
    if (committed(ledger, batch.round) + job.cost_usd > batch.round_cap_usd + 1e-9) return 'round cap';
    if (committed(ledger) + job.cost_usd > TOTAL_TARGET + 1e-9) return 'total cap';
    ledger.entries.push(entry);
    await writeJson(LEDGER, ledger);
    return 'ok';
  });
  if (allowed !== 'ok') { console.log(`SKIP ${job.id}: ${allowed}`); return; }

  const update = (patch) => serial(async () => {
    const ledger = await readJson(LEDGER, { entries: [] });
    Object.assign(ledger.entries.find((e) => e.id === job.id), patch);
    await writeJson(LEDGER, ledger);
  });

  // Reference images (our own generated artwork only) travel inline as data URIs; nothing else is uploaded.
  const inlined = {};
  for (const [field, rel] of Object.entries(job.files ?? {})) {
    const uri = async (r) => `data:image/${r.endsWith('.png') ? 'png' : r.endsWith('.webp') ? 'webp' : 'jpeg'};base64,${(await fs.readFile(path.join(ROOT, r))).toString('base64')}`;
    inlined[field] = Array.isArray(rel) ? await Promise.all(rel.map(uri)) : await uri(rel);
  }

  let submit;
  try {
    const res = await fetch(`${QUEUE}/${job.endpoint}`, { method: 'POST', headers: headers(), body: JSON.stringify({ ...job.input, ...inlined }) });
    const text = await res.text();
    if (!res.ok) {
      // Refused before it ran (validation, auth, balance): nothing was generated.
      await update({ status: res.status >= 500 ? 'unknown' : 'rejected', http: res.status, note: text.slice(0, 300), cost_usd: res.status >= 500 ? job.cost_usd : 0 });
      console.log(`${res.status >= 500 ? 'UNKNOWN' : 'REJECTED'} ${job.id}: HTTP ${res.status} ${text.slice(0, 200)}`);
      return;
    }
    submit = JSON.parse(text);
  } catch (err) {
    await update({ status: 'unknown', note: `submit error: ${String(err.message).slice(0, 200)}` });
    console.log(`UNKNOWN ${job.id}: ${err.message}`);
    return;
  }
  await update({ request_id: submit.request_id });

  const status = await poll(submit.status_url, job.kind === 'video' ? 15 * 60_000 : 6 * 60_000);
  if (status.status !== 'COMPLETED') {
    await update({ status: 'unknown', note: `status ${status.status}` });
    console.log(`UNKNOWN ${job.id}: ${status.status} (request ${submit.request_id}) — inspect before any retry`);
    return;
  }
  const res = await fetch(submit.response_url, { headers: headers() });
  const text = await res.text();
  if (!res.ok) {
    await update({ status: 'failed', http: res.status, note: text.slice(0, 300), completed_at: now() });
    console.log(`FAILED ${job.id}: HTTP ${res.status} ${text.slice(0, 200)}`);
    return;
  }
  const result = JSON.parse(text);
  const billable = res.headers.get('x-fal-billable-units');
  const media = job.kind === 'video' ? result.video : (result.images ?? [])[0];
  if (!media?.url) {
    await update({ status: 'failed', note: `no media in result: ${text.slice(0, 200)}`, completed_at: now() });
    console.log(`FAILED ${job.id}: no media in result`);
    return;
  }
  const file = path.join(ROOT, job.out);
  await fs.mkdir(path.dirname(file), { recursive: true });
  const bytes = Buffer.from(await (await fetch(media.url)).arrayBuffer());
  await fs.writeFile(file, bytes);
  const billed = job.unit_price_usd && billable ? Number((Number(billable) * job.unit_price_usd).toFixed(4)) : undefined;
  await update({ status: 'completed', completed_at: now(), billable_units: billable, ...(billed != null ? { billed_usd: billed } : {}) });

  await serial(async () => {
    const assets = await readJson(ASSETS, []);
    assets.push({
      id: job.id, round: batch.round, family: job.family, concepts: job.concepts, screens: job.screens,
      purpose: job.purpose, kind: job.kind, endpoint: job.endpoint, prompt: job.input.prompt, input: job.input,
      seed: result.seed ?? job.input.seed ?? null, request_id: submit.request_id, generated_at: now(),
      cost_usd: billed ?? job.cost_usd, billable_units: billable, width: media.width ?? null, height: media.height ?? null,
      file: job.out, bytes: bytes.length, references: Object.values(job.files ?? {}).flat(), reference_fields: job.files ?? {}, status: 'candidate',
      licence: 'fal.ai endpoint marked "commercial" in the model registry on the generation date',
    });
    await writeJson(ASSETS, assets);
  });
  console.log(`OK ${job.id}  ${usd(job.cost_usd)}  ${media.width ?? '?'}×${media.height ?? '?'}  ${(bytes.length / 1024).toFixed(0)} kB`);
}

async function run(batchFile, only) {
  const batch = await readJson(batchFile);
  let jobs = await priced(batch);
  if (only) jobs = jobs.filter((j) => only.includes(j.id));
  const queue = [...jobs];
  const before = await balance();
  const bookedBefore = committed(await readJson(LEDGER, { entries: [] }));
  const workers = Array.from({ length: Math.min(4, queue.length) }, async () => {
    for (let job = queue.shift(); job; job = queue.shift()) await runJob(job, batch);
  });
  await Promise.all(workers);
  await chain;
  await sleep(20_000); // the balance settles a few seconds after the last request
  const after = await balance();
  const ledger = await readJson(LEDGER, { entries: [] });
  const booked = committed(ledger) - bookedBefore;
  const check = {
    at: now(), batch: path.basename(batchFile), round: batch.round, jobs: jobs.map((j) => j.id),
    balance_before: before, balance_after: after,
    deducted_usd: before != null && after != null ? Number((before - after).toFixed(4)) : null,
    booked_usd: Number(booked.toFixed(4)),
  };
  (ledger.balance_checks ??= []).push(check);
  await writeJson(LEDGER, ledger);
  console.log(`\nbalance ${before} -> ${after} · deducted ${check.deducted_usd} · booked ${usd(booked)}`);
  await report();
}

// Fetches the result of jobs that were submitted (and paid) but whose answer never arrived, for example after a network
// error while waiting. No new job is sent and nothing is paid again: it only reads the request the ledger names.
async function collect(file) {
  const batch = await readJson(file);
  const ledger = await readJson(LEDGER, { entries: [] });
  for (const e of ledger.entries.filter((x) => x.status === 'submitted' && x.request_id)) {
    const job = batch.jobs.find((j) => j.id === e.id);
    if (!job) continue;
    const base = `${QUEUE}/${e.endpoint.split('/').slice(0, 2).join('/')}/requests/${e.request_id}`;
    const status = await (await fetch(`${base}/status`, { headers: headers() })).json();
    if (status.status !== 'COMPLETED') { console.log(`WAIT ${e.id}: ${status.status}`); continue; }
    const result = await (await fetch(base, { headers: headers() })).json();
    const media = (result.images ?? [])[0];
    if (!media?.url) { console.log(`NO MEDIA ${e.id}`); continue; }
    const out = path.join(ROOT, job.out);
    await fs.writeFile(out, Buffer.from(await (await fetch(media.url)).arrayBuffer()));
    Object.assign(e, { status: 'completed', completed_at: now(), note: 'result collected after a network error' });
    await writeJson(LEDGER, ledger);
    console.log(`OK ${e.id}  collected  ${media.width}×${media.height}`);
  }
}

async function report() {
  const ledger = await readJson(LEDGER, { entries: [] });
  const by = {};
  for (const e of ledger.entries) by[e.status] = (by[e.status] ?? 0) + 1;
  console.log(`\nledger: ${JSON.stringify(by)} · committed ${usd(committed(ledger))} of ceiling ${usd(TOTAL_CAP)}`);
  for (const round of [...new Set(ledger.entries.map((e) => e.round))]) console.log(`  ${round}: ${usd(committed(ledger, round))}`);
}

const [cmd, file, flag, value] = process.argv.slice(2);
if (cmd === 'plan') await plan(file);
else if (cmd === 'run') await run(file, flag === '--only' ? value.split(',') : null);
else if (cmd === 'collect') await collect(file);
else if (cmd === 'ledger') await report();
else if (cmd === 'balance') console.log(`balance: ${await balance()}`);
else console.log('usage: fal.mjs plan|run <batch.json> [--only id,id] | collect <batch.json> | ledger | balance');
