#!/usr/bin/env node
// Boop → Notion one-way mirror: computes what the owner's Notion "Boop" space should contain and diffs it
// against what was last pushed. The Notion writes themselves happen through the Notion MCP tools in a Claude
// session (no API token lives in this repo) — see .claude/skills/boop-notion/SKILL.md.
//
// Sources (the machine of record):
//   bd issues under epic mezo-r36n9           → Jegyek   (+ Hungarian overlay docs/boop-handbook/_jegyek.json)
//   docs/boop-handbook/_dontesek.json         → Döntések
//   docs/boop-handbook/_kiadasok.json         → Kiadások
//   docs/boop-handbook/NN-*/**.md             → Kézikönyv
//   docs/boop-handbook/_funkciok.json         → Szerverfunkciók (every backend feature per domain + its iPhone-app status)
// State: docs/boop-handbook/_notion-state.json (Notion ids + per-record content hash; committed).
//
// Usage:
//   node scripts/boop-notion-sync.mjs plan [--only jegyek,kiadasok] [--json]
//        prints the pending operations; writes the full plan to docs/boop-handbook/.last-plan.json
//   node scripts/boop-notion-sync.mjs record <key>=<notion-page-id> [...]
//        after creating/updating a page in Notion, store its id + the planned hash (keys as printed by plan)
//   node scripts/boop-notion-sync.mjs check
//        exit 1 when anything is pending (for the end-of-slice checklist)
//   node scripts/boop-notion-sync.mjs lock [--wait <minutes>]
//        take the machine-wide sync lock; exit 3 = another sync holds it, exit 4 = state file behind origin/main
//   node scripts/boop-notion-sync.mjs unlock [--force]
//        release it; refuses until the new page ids are pushed to origin/main
// `payload` refuses (exit 3) unless this worktree holds the lock.
//
// Run `plan` again after `record`: relations to rows created in the same pass resolve on the second pass.

import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync, readdirSync, existsSync, statSync, utimesSync, rmSync, realpathSync } from 'node:fs';
import { join, dirname, relative, resolve as resolvePath } from 'node:path';
import { fileURLToPath } from 'node:url';

// "mezo-r36n9.7" sorts before "mezo-r36n9.51": compare the numeric tail numerically, the rest as text.
const idOrder = (id) => {
  const m = /^(.*?)(\d+)$/.exec(id);
  return m ? `${m[1]}${String(m[2]).padStart(8, '0')}` : id;
};

const ROOT = realpathSync(join(dirname(fileURLToPath(import.meta.url)), '..'));
const HB = join(ROOT, 'docs/boop-handbook');
const STATE_FILE = join(HB, '_notion-state.json');
const PLAN_FILE = join(HB, '.last-plan.json');
const EPIC = 'mezo-r36n9';

const readJson = (p) => JSON.parse(readFileSync(p, 'utf8'));
const state = readJson(STATE_FILE);
const ids = state.notion; // data source ids + page ids of the space
state.records ??= {};

// ---------- helpers ----------
const sha = (o) => createHash('sha1').update(JSON.stringify(o)).digest('hex').slice(0, 12);
const ms = (arr) => JSON.stringify(arr ?? []);
const pageOf = (key) => state.records[key]?.page_id ?? null;
const escapeTags = (s) => s.replace(/<(?=[A-Za-z/!])/g, '\\<');

const STATUS_FROM_LABEL = {
  'allapot:kesobb': 'Később', 'allapot:tervezes': 'Tervezés', 'allapot:indulhat': 'Indulhat',
  'allapot:epul': 'Épül', 'allapot:ellenorzes': 'Ellenőrzés', 'allapot:elesitesre-var': 'Élesítésre vár',
  'allapot:var-rad': 'Vár rád', 'allapot:elesben': 'Élesben', 'allapot:lezarva': 'Lezárva', 'allapot:elvetve': 'Elvetve',
};
const PRIORITY = { 0: 'Kritikus', 1: 'Magas', 2: 'Közepes', 3: 'Alacsony', 4: 'Alacsony' };
const SLICE_CODE = { // Kézikönyv "Szakasz" code → Jegyek "Szakasz" option
  S1: 'S1 Alap', S2: 'S2 Adatok', 'S2.5': 'S2.5 Napkelte', S3: 'S3 Reggel', B0: 'B0 Javítás', B1: 'B1 Adatalap',
  B2: 'B2 Gerinc', B3: 'B3 Napi ritmus', B4: 'B4 Étel', B5: 'B5 Edzés + Watch', B6: 'B6 A Terv',
  B7: 'B7 Napi kapacitás', B8: 'B8 Az egy AI', Test: 'Test',
  // The shell programme (2026-11-16): the ring, the area-page kit and the living wall. A handbook page whose
  // `szakasz` is not in this map is silently published with no slice tag and no ticket relation, which is how
  // the first three of these went up bare.
  'Kezdőlap': 'Kezdőlap',
  // The life areas (Élet, epic mezo-r36n9.33): Pénz and its siblings publish under this slice.
  'Életpanel': 'Életpanel',
};
const STATE_COLOR = { 'Élesben': 'green_bg', 'Részben kész': 'yellow_bg', 'Ellenőrzés': 'purple_bg', 'Tervezve': 'blue_bg', 'Kihagyva': 'gray_bg' };
const STATE_ICON = { 'Élesben': '✅', 'Részben kész': '🟡', 'Ellenőrzés': '🔍', 'Tervezve': '🗺️', 'Kihagyva': '🚫' };
const SECTION_ICON = {
  'Mit csinál': '🎯', 'Hogyan működik': '⚙️', 'Miért így': '💡', 'Beállítások': '🎛️', 'Adattáblák': '🗄️',
  'Mi jön még': '🔭', 'Mi marad ki': '🚫', 'Ha elromlik': '🧯',
};

// ---------- Jegyek ----------
function ticketStatus(issue, overlay) {
  if (overlay.allapot) return overlay.allapot;
  for (const l of issue.labels ?? []) if (STATUS_FROM_LABEL[l]) return STATUS_FROM_LABEL[l];
  switch (issue.status) {
    case 'in_progress': return 'Épül';
    case 'blocked': return 'Vár rád';
    case 'deferred': return 'Később';
    case 'closed': return ['Kutatás', 'Apróságok', 'Karbantartás'].includes(overlay.tipus) ? 'Lezárva' : 'Élesben';
    default: return 'Később';
  }
}

// The epic's ticket list is several MB of JSON; execFileSync's 1 MB default threw ENOBUFS (mezo-r36n9.256).
const BD_BUFFER = 256 * 1024 * 1024;

function buildTickets() {
  const raw = execFileSync('bd', ['list', '--parent', EPIC, '--all', '--json', '--limit', '0'], { cwd: ROOT, encoding: 'utf8', maxBuffer: BD_BUFFER });
  const issues = JSON.parse(raw);
  const epic = JSON.parse(execFileSync('bd', ['show', EPIC, '--json'], { cwd: ROOT, encoding: 'utf8', maxBuffer: BD_BUFFER }));
  issues.push(Array.isArray(epic) ? epic[0] : epic);
  const overlay = readJson(join(HB, '_jegyek.json'));
  // Deeper tickets (a slice under a programme ticket, e.g. mezo-r36n9.288.2) are not direct children of the epic:
  // they reach the board only when they have an overlay row — so a programme's untranslated sub-issues never
  // turn into "missing overlay" warnings (mezo-r36n9.288.2).
  const listed = new Set(issues.map((i) => i.id));
  for (const id of Object.keys(overlay)) {
    if (listed.has(id) || !id.startsWith(`${EPIC}.`)) continue;
    try {
      const shown = JSON.parse(execFileSync('bd', ['show', id, '--json'], { cwd: ROOT, encoding: 'utf8', maxBuffer: BD_BUFFER }));
      const issue = Array.isArray(shown) ? shown[0] : shown;
      if (issue?.id) issues.push(issue);
    } catch {
      // an overlay row for an issue bd no longer knows stays off the board, as before
    }
  }
  const missing = [];
  const out = [];
  // szakasz option → the slice's ticket, for a non-slice ticket's "which slice is this" relation. A slice with
  // several tickets resolves to the LOWEST id (the slice's own first ticket), so a ticket added to the slice
  // later never re-parents the ones already there; the handbook's own relation (below) links to all of them.
  const sliceKey = {};
  for (const i of issues) {
    const o = overlay[i.id];
    if (!o) { missing.push(i.id); continue; }
    if (o.tipus !== 'Szakasz' || o.epic) continue;
    const key = `jegyek:${i.id}`;
    const seen = sliceKey[o.szakasz];
    if (!seen || idOrder(i.id) < idOrder(seen.slice('jegyek:'.length))) sliceKey[o.szakasz] = key;
  }
  for (const i of issues) {
    const o = overlay[i.id];
    if (!o) continue;
    const allapot = ticketStatus(i, o);
    const parentKey = o.epic ? null
      : o.szulo ? `jegyek:${o.szulo}`
      : (o.tipus !== 'Szakasz' && sliceKey[o.szakasz]) ? sliceKey[o.szakasz]
      : `jegyek:${EPIC}`;
    const props = {
      'Jegy': o.cim,
      'Állapot': allapot,
      'Típus': o.tipus,
      'Prioritás': PRIORITY[i.priority] ?? 'Közepes',
      'Szakasz': o.szakasz,
      'Terület': ms(o.terulet),
      'Mit kapsz': o.mit_kapsz,
      'Munkamenet': o.munkamenet ?? '',
      'Gépi azonosító': i.id,
      'date:Kezdés:start': (i.created_at ?? '').slice(0, 10) || null,
      'date:Élesítés:start': allapot === 'Élesben' ? (i.closed_at ?? '').slice(0, 10) || null : null,
    };
    const rel = parentKey ? { 'Szülő': [parentKey] } : {};
    const content = [
      `<callout icon="🎁" color="orange_bg">\n**Mit kapsz:** ${escapeTags(o.mit_kapsz)}\n</callout>`,
      o.leiras ? `\n${escapeTags(o.leiras)}` : '',
    ].join('\n');
    out.push({ key: `jegyek:${i.id}`, db: 'jegyek', props, rel, content, icon: ticketIcon(o.tipus) });
  }
  return { rows: out, missing };
}
const ticketIcon = (t) => ({ Szakasz: '🧱', Funkció: '✨', Hiba: '🐞', Kutatás: '🔬', Apróságok: '🧹', Karbantartás: '🔧' }[t] ?? '🎫');

// ---------- Döntések / Kiadások ----------
function buildDecisions() {
  const d = readJson(join(HB, '_dontesek.json'));
  return Object.entries(d).filter(([k]) => !k.startsWith('_')).map(([k, v]) => ({
    key: `dontesek:${k}`, db: 'dontesek', icon: '⚖️',
    props: {
      'Döntés': v.cim, 'date:Dátum:start': v.datum, 'Amit választottál': v.valasztas, 'Miért': v.miert,
      'Mit váltott le': v.levaltotta, 'Következmény': v.kovetkezmeny, 'Terület': ms(v.terulet), 'Súly': v.suly, 'Forrás': k,
    },
    rel: {},
    content: [
      `<callout icon="✅" color="green_bg">\n**Amit választottál:** ${escapeTags(v.valasztas)}\n</callout>`,
      `## 💡 Miért\n${escapeTags(v.miert)}`,
      `## ♻️ Mit váltott le\n${escapeTags(v.levaltotta)}`,
      `## ➡️ Következmény\n${escapeTags(v.kovetkezmeny)}`,
    ].join('\n\n'),
  }));
}

function buildReleases() {
  const d = readJson(join(HB, '_kiadasok.json'));
  return Object.entries(d).filter(([k]) => !k.startsWith('_')).map(([k, v]) => ({
    key: `kiadasok:${k}`, db: 'kiadasok', icon: '🚀',
    props: {
      'Kiadás': v.cim, 'date:Dátum:start': v.datum, 'Verzió': v.verzio ?? '', 'Mi változott': v.mi_valtozott,
      'Típus': v.tipus, 'Hova': ms(v.hova), 'Szakasz': v.szakasz, 'Forrás': k,
    },
    rel: { 'Jegyek': (v.jegyek ?? []).map((j) => `jegyek:${j}`) },
    content: `<callout icon="🚀" color="blue_bg">\n${escapeTags(v.mi_valtozott)}\n</callout>`,
  }));
}

// ---------- Szerverfunkciók ----------
// The rebuild tracker (mezo-r36n9.126): every server capability, grouped by domain, with where it stands in the
// iPhone app. One row per feature in _funkciok.json; the order of the file is the order on the page.
const FEATURE_AREAS = ['Alapok', 'Edzés', 'Étel', 'Alvás és egészség', 'Napló és napi ritmus', 'Célok és Rutin', 'Boop és AI', 'Pénz', 'Levél'];
const APP_STATES = ['Kész', 'Részben kész', 'Épül', 'Tervben', 'Nincs még', 'Nem kell'];
const APP_ICON = { 'Kész': '✅', 'Részben kész': '🟡', 'Épül': '🔨', 'Tervben': '🗺️', 'Nincs még': '⬜', 'Nem kell': '🚫' };
const APP_COLOR = { 'Kész': 'green_bg', 'Részben kész': 'yellow_bg', 'Épül': 'orange_bg', 'Tervben': 'blue_bg', 'Nincs még': 'gray_bg', 'Nem kell': 'gray_bg' };

function buildFeatures() {
  const file = join(HB, '_funkciok.json');
  if (!existsSync(file) || !ids.data_sources.funkciok) return [];
  const d = readJson(file);
  return Object.entries(d).filter(([k]) => !k.startsWith('_')).map(([k, v], idx) => {
    if (!FEATURE_AREAS.includes(v.terulet)) throw new Error(`_funkciok.json ${k}: unknown terulet "${v.terulet}"`);
    if (!APP_STATES.includes(v.app)) throw new Error(`_funkciok.json ${k}: unknown app state "${v.app}"`);
    return {
      key: `funkciok:${k}`, db: 'funkciok', icon: APP_ICON[v.app],
      props: {
        'Funkció': v.cim, 'Terület': v.terulet, 'Az appban': v.app, 'Mit tud a szerver': v.mit_tud,
        'Az appban most': v.app_megjegyzes ?? '', 'Sorrend': (FEATURE_AREAS.indexOf(v.terulet) + 1) * 1000 + idx,
        'Gépi azonosító': k,
      },
      rel: {
        'Jegyek': (v.jegyek ?? []).map((j) => `jegyek:${j}`),
        'Kézikönyv': (v.kezikonyv ?? []).map((h) => `kezikonyv:${h}`),
      },
      content: [
        `<callout icon="${APP_ICON[v.app]}" color="${APP_COLOR[v.app]}">\n**Az appban: ${v.app}.** ${escapeTags(v.app_megjegyzes ?? '')}\n</callout>`,
        `## 🖥️ Mit tud a szerver\n${escapeTags(v.mit_tud)}`,
      ].join('\n\n'),
    };
  });
}

// ---------- Kézikönyv ----------
function parseFrontmatter(text) {
  const m = text.match(/^---\n([\s\S]*?)\n---\n?([\s\S]*)$/);
  if (!m) return { fm: {}, body: text };
  const fm = {};
  for (const line of m[1].split('\n')) {
    const mm = line.match(/^([A-Za-z_]+):\s*(.*?)\s*(#.*)?$/);
    if (!mm) continue;
    let v = mm[2];
    if (v.startsWith('[') && v.endsWith(']')) v = v.slice(1, -1).split(',').map((s) => s.trim()).filter(Boolean);
    else v = v.replace(/^["']|["']$/g, '');
    fm[mm[1]] = v;
  }
  return { fm, body: m[2] };
}

// The repo files are hard-wrapped at ~110 columns; Notion turns every newline inside a paragraph or list item
// into a visible line break. Re-join continuation lines (outside code fences and tables).
function unwrap(md) {
  const out = [];
  let fence = false;
  const isBlockStart = (l) => /^\s*([-*+] |\d+[.)] |#|\||>|```|<)/.test(l) || l.trim() === '';
  for (const line of md.split('\n')) {
    if (/^\s*```/.test(line)) { fence = !fence; out.push(line); continue; }
    const prev = out[out.length - 1];
    if (!fence && prev !== undefined && prev.trim() !== '' && !/^\s*(\||#|```)/.test(prev) && !isBlockStart(line)) {
      out[out.length - 1] = `${prev.replace(/\s+$/, '')} ${line.trim()}`;
    } else out.push(line);
  }
  return out.join('\n');
}

function decorateBody(body) {
  return escapeTags(unwrap(body.trim())).replace(/^## (.+)$/gm, (_, h) => `## ${SECTION_ICON[h.trim()] ? SECTION_ICON[h.trim()] + ' ' : ''}${h.trim()}`);
}

function buildHandbook(ticketRows) {
  // A slice can be several work items (the shell programme is three: the ring, the kit, the wall), so a
  // handbook page links to EVERY ticket of its slice. Keying one ticket per slice silently dropped the others.
  const sliceTickets = {};
  for (const t of ticketRows) {
    if (t.props['Típus'] !== 'Szakasz') continue;
    (sliceTickets[t.props['Szakasz']] ??= []).push(t.key);
  }
  const rows = [];
  const dirs = readdirSync(HB).filter((d) => /^\d\d-/.test(d) && statSync(join(HB, d)).isDirectory()).sort();
  for (const dir of dirs) {
    const files = readdirSync(join(HB, dir)).filter((f) => f.endsWith('.md')).sort();
    files.forEach((f, idx) => {
      const rel = `${dir}/${f.replace(/\.md$/, '')}`;
      const { fm, body } = parseFrontmatter(readFileSync(join(HB, dir, f), 'utf8'));
      const szakasz = Array.isArray(fm.szakasz) ? fm.szakasz : fm.szakasz ? [fm.szakasz] : [];
      const hol = Array.isArray(fm.hol) ? fm.hol : fm.hol ? [fm.hol] : [];
      const allapot = fm.allapot ?? 'Tervezve';
      const props = {
        'Oldal': fm.cim ?? rel, 'Szint': fm.szint ?? 'Funkció', 'Terület': fm.terulet ?? null, 'Állapot': allapot,
        'Hol él': ms(hol), 'Szakasz': ms(szakasz.filter((s) => SLICE_CODE[s])), 'Röviden': fm.osszefoglalo ?? '',
        'Sorrend': Number(dir.slice(0, 2)) * 100 + idx, 'Forrás': `boop-handbook/${rel}`,
      };
      const relProps = {
        'Szülő': fm.szulo ? [`kezikonyv:${dir}/${fm.szulo}`] : [],
        'Jegyek': szakasz.flatMap((s) => sliceTickets[SLICE_CODE[s]] ?? []),
      };
      const head = `<callout icon="${STATE_ICON[allapot] ?? '📘'}" color="${STATE_COLOR[allapot] ?? 'gray_bg'}">\n**${allapot}.** ${escapeTags(fm.osszefoglalo ?? '')}\n</callout>`;
      rows.push({ key: `kezikonyv:${rel}`, db: 'kezikonyv', icon: fm.szint === 'Fő szekció' ? '📘' : fm.szint === 'Kis funkció' ? '🔹' : '📄', props, rel: relProps, content: `${head}\n\n${decorateBody(body)}` });
    });
  }
  return rows;
}

// ---------- plan ----------
function resolve(row) {
  const props = { ...row.props };
  let unresolved = 0;
  for (const [name, keys] of Object.entries(row.rel)) {
    const resolved = keys.map(pageOf).filter(Boolean);
    unresolved += keys.length - resolved.length;
    props[name] = resolved.map((id) => `https://www.notion.so/${id.replace(/-/g, '')}`);
  }
  return { props, unresolved };
}

function plan(only) {
  const { rows: tickets, missing } = buildTickets();
  let rows = [...tickets, ...buildDecisions(), ...buildReleases(), ...buildHandbook(tickets), ...buildFeatures()];
  if (only) rows = rows.filter((r) => only.includes(r.db));
  const ops = [];
  for (const row of rows) {
    const { props, unresolved } = resolve(row);
    const hash = sha({ props, content: row.content, icon: row.icon });
    const rec = state.records[row.key];
    if (rec && rec.hash === hash) continue;
    ops.push({
      op: rec?.page_id ? 'update' : 'create', key: row.key, db: row.db, data_source_id: ids.data_sources[row.db],
      page_id: rec?.page_id ?? null, icon: row.icon, properties: props, content: row.content, hash, unresolved_relations: unresolved,
    });
  }
  const known = new Set(rows.map((r) => r.key));
  const orphans = only ? [] : Object.keys(state.records).filter((k) => !known.has(k));
  return { ops, missing_overlay: missing, orphans };
}

// ---------- one sync at a time (mezo-g641l) ----------
// Two worktrees syncing side by side both saw the same rows as "not in Notion yet" and created them twice. So a sync
// holds a machine-wide lock (in the git dir all worktrees share), starts from the published state, and publishes its
// new page ids before letting go. The lock file's mtime is the heartbeat.
const STATE_REL = 'docs/boop-handbook/_notion-state.json';
const LOCK_STALE_MIN = 45;
const git = (cwd, ...a) => execFileSync('git', a, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
const lockFile = () => join(resolvePath(ROOT, git(ROOT, 'rev-parse', '--git-common-dir')), 'boop-notion-sync.lock');

function readLock() {
  const f = lockFile();
  if (!existsSync(f)) return null;
  const ageMin = (Date.now() - statSync(f).mtimeMs) / 60_000;
  return { owner: readFileSync(f, 'utf8').trim(), ageMin };
}

const heartbeat = () => utimesSync(lockFile(), new Date(), new Date());
const publishedState = () => {
  git(ROOT, 'fetch', '-q', 'origin', 'main');
  return git(ROOT, 'show', `origin/main:${STATE_REL}`);
};

// keys whose Notion page id exists in `root`'s state file but not in origin/main's
function unpublished(root) {
  const file = join(root, STATE_REL);
  if (!existsSync(file)) return [];
  const remote = JSON.parse(publishedState()).records ?? {};
  return Object.entries(readJson(file).records ?? {}).filter(([k, r]) => remote[k]?.page_id !== r.page_id).map(([k]) => k);
}

const refuse = (msg, code = 3) => { console.error(msg); process.exit(code); };

function tryLock() {
  const held = readLock();
  if (held && held.owner !== ROOT) {
    if (held.ageMin < LOCK_STALE_MIN) return { code: 3, msg: `a sync is already running in ${held.owner} (${Math.round(held.ageMin)} min ago)` };
    const left = unpublished(held.owner);
    if (left.length) return { code: 3, msg: `stale lock, but ${held.owner} has ${left.length} unpushed page ids: push its ${STATE_REL} first (or check Notion and \`unlock --force\`)` };
    rmSync(lockFile(), { force: true });
  }
  git(ROOT, 'fetch', '-q', 'origin', 'main');
  if (git(ROOT, 'log', '--oneline', 'HEAD..origin/main', '--', STATE_REL)) {
    return { code: 4, msg: `${STATE_REL} is behind origin/main: bring this worktree up to origin/main, then lock again` };
  }
  if (held?.owner === ROOT) { heartbeat(); return { code: 0 }; }
  try {
    writeFileSync(lockFile(), ROOT, { flag: 'wx' });
  } catch (e) {
    if (e.code === 'EEXIST') return { code: 3, msg: 'another sync took the lock just now' };
    throw e;
  }
  return { code: 0 };
}

function lock(args) {
  const i = args.indexOf('--wait');
  const deadline = Date.now() + (i >= 0 ? Number(args[i + 1]) : 0) * 60_000;
  let r = tryLock();
  while (r.code === 3 && Date.now() < deadline) {
    Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 20_000);
    r = tryLock();
  }
  if (r.code) refuse(r.msg, r.code);
  console.log('locked');
}

function unlock(args) {
  const held = readLock();
  if (!held) return console.log('not locked');
  if (!args.includes('--force')) {
    if (held.owner !== ROOT) refuse(`the lock belongs to ${held.owner}`);
    const left = unpublished(ROOT);
    if (left.length) refuse(`commit and push ${STATE_REL} first — unpushed page ids: ${left.join(', ')}`);
  }
  rmSync(lockFile(), { force: true });
  console.log('unlocked');
}

function requireLock() {
  const held = readLock();
  if (held?.owner !== ROOT) refuse(`take the sync lock first: \`lock --wait 10\`${held ? ` (held by ${held.owner})` : ''}`);
  heartbeat();
}

// ---------- CLI ----------
const [cmd, ...args] = process.argv.slice(2);
// The owner froze the space (2026-12-18, „Fagyasszuk be”): it stays as it was, nothing writes to it.
// Remove `frozen` from _notion-state.json to bring the mirror back.
if (state.frozen && ['plan', 'check', 'payload', 'lock', 'record'].includes(cmd)) {
  const msg = `The Notion "Boop" space is frozen since ${state.frozen.since} (${state.frozen.note}): no sync, nothing to do.`;
  if (cmd === 'check') { console.log(msg); process.exit(0); }
  console.error(msg);
  process.exit(3);
}
if (cmd === 'plan' || cmd === 'check') {
  const onlyArg = args.find((a) => a.startsWith('--only'));
  const only = onlyArg ? (onlyArg.split('=')[1] ?? args[args.indexOf(onlyArg) + 1]).split(',') : null;
  const p = plan(only);
  writeFileSync(PLAN_FILE, JSON.stringify(p, null, 2));
  const count = (op) => p.ops.filter((o) => o.op === op).length;
  if (args.includes('--json')) console.log(JSON.stringify(p, null, 2));
  else {
    console.log(`Boop → Notion: ${count('create')} create, ${count('update')} update, ${p.ops.filter((o) => o.unresolved_relations).length} with relations pending`);
    for (const o of p.ops) console.log(`  ${o.op.padEnd(6)} ${o.key}${o.unresolved_relations ? `  (+${o.unresolved_relations} rel next pass)` : ''}`);
    if (p.missing_overlay.length) console.log(`! bd issues without a Hungarian row in _jegyek.json: ${p.missing_overlay.join(', ')}`);
    if (p.orphans.length) console.log(`! in Notion but no longer in the sources (archive by hand in Notion, then drop from _notion-state.json): ${p.orphans.join(', ')}`);
    console.log(`Full plan: ${relative(ROOT, PLAN_FILE)}`);
  }
  if (cmd === 'check' && (p.ops.length || p.missing_overlay.length)) process.exit(1);
} else if (cmd === 'payload') {
  // Tool-ready arguments for the last plan, so applying is mechanical:
  //   payload create <db> [n]  → {parent:{data_source_id}, pages:[...], keys:[...]} for notion-create-pages
  //   payload update <key>     → {page_id, properties, content} for notion-update-page
  requireLock();
  if (!existsSync(PLAN_FILE)) { console.error('Run `plan` first.'); process.exit(2); }
  const last = readJson(PLAN_FILE);
  const [kind, target, n] = args;
  if (kind === 'create') {
    // skip rows already recorded since the plan was written, so repeated calls hand out the next batch
    const ops = last.ops.filter((o) => o.op === 'create' && o.db === target && !state.records[o.key]?.page_id).slice(0, Number(n ?? 20));
    console.log(JSON.stringify({
      parent: { type: 'data_source_id', data_source_id: ids.data_sources[target] },
      pages: ops.map((o) => ({ icon: o.icon, properties: o.properties, content: o.content })),
      keys: ops.map((o) => o.key),
    }));
  } else if (kind === 'update') {
    const o = last.ops.find((x) => x.key === target);
    if (!o) { console.error(`not in last plan: ${target}`); process.exit(1); }
    console.log(JSON.stringify({ page_id: o.page_id, icon: o.icon, properties: o.properties, content: o.content }));
  } else if (kind === 'relations') {
    // second-pass rows whose only change is relations to rows created in the same pass:
    // send just these properties with update_properties (content and other properties are already in Notion)
    const REL = ['Szülő', 'Jegyek', 'Kézikönyv'];
    const ops = last.ops.filter((o) => o.op === 'update' && (!target || o.db === target) && state.records[o.key]?.hash === 'pending-relations');
    console.log(JSON.stringify(ops.map((o) => ({
      key: o.key, page_id: o.page_id,
      properties: Object.fromEntries(REL.filter((r) => r in o.properties).map((r) => [r, o.properties[r]])),
    }))));
  } else if (kind === 'updates') {
    // next n full updates not yet recorded since the plan: update_properties(properties, icon) + replace_content(content)
    const prefix = args[3] ? `${target}:${args[3]}` : ''; // optional folder filter, e.g. 06-etel, so parallel workers don't overlap
    const ops = last.ops.filter((o) => o.op === 'update' && o.db === target && o.key.startsWith(prefix) && state.records[o.key]?.hash !== o.hash).slice(0, Number(n ?? 5));
    console.log(JSON.stringify(ops.map((o) => ({ key: o.key, page_id: o.page_id, icon: o.icon, properties: o.properties, content: o.content }))));
  } else { console.error('payload create <db> [n] | payload update <key> | payload updates <db> [n] | payload relations [db]'); process.exit(2); }
} else if (cmd === 'lock') {
  lock(args);
} else if (cmd === 'unlock') {
  unlock(args);
} else if (cmd === 'record') {
  if (readLock()?.owner === ROOT) heartbeat();
  if (!existsSync(PLAN_FILE)) { console.error('Run `plan` first.'); process.exit(2); }
  const last = readJson(PLAN_FILE);
  const byKey = Object.fromEntries(last.ops.map((o) => [o.key, o]));
  for (const a of args) {
    const i = a.lastIndexOf('=');
    const key = a.slice(0, i);
    const hex = a.slice(i + 1).replace(/[?#].*$/, '').replace(/-/g, '').match(/[0-9a-f]{32}$/i)?.[0];
    if (!hex) { console.error(`not a Notion page id: ${a}`); process.exitCode = 1; continue; }
    const pid = `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
    if (!byKey[key]) { console.error(`not in last plan: ${key}`); process.exitCode = 1; continue; }
    // A row recorded while some relations were still unresolved keeps a stale hash on purpose,
    // so the next plan re-emits it as an update with the relations filled in.
    state.records[key] = { page_id: pid, hash: byKey[key].unresolved_relations ? 'pending-relations' : byKey[key].hash };
  }
  writeFileSync(STATE_FILE, JSON.stringify(state, null, 2) + '\n');
  console.log(`recorded ${args.length}`);
} else {
  console.log('usage: boop-notion-sync.mjs plan [--only db,db] [--json] | lock [--wait min] | record <key>=<page-id> ... | check | unlock [--force]');
  process.exit(2);
}
