#!/usr/bin/env node
// Writes the half (tuning or held) into every case of the full measurement that has none (mezo-r36n9.534).
//
//   node scripts/eval/pin-halves.mjs [--check] [--dir backend/src/test/resources/eval/full-measure/cases]
//
// The split is the one EvalCase.split computes (same seed, same order), so pinning changes no half. Once written, a
// half never moves: adding or removing a case later only assigns the new ones, to whichever half is behind. Without
// this, one inserted case would flip every later case of its function between the half that is tuned on and the half
// that decides. `--check` writes nothing and exits 1 when a case has no half.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

export const SEED = 534;
const DEFAULT_DIR = 'backend/src/test/resources/eval/full-measure/cases';

/** java.lang.String.hashCode, so the order matches EvalCase.split. */
export function javaHash(text) {
  let h = 0;
  for (let i = 0; i < text.length; i++) h = (Math.imul(31, h) + text.charCodeAt(i)) | 0;
  return h;
}

const compare = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

/** Returns how many cases got a half; `cases` is changed in place. */
export function pinHalves(cases, seed = SEED) {
  const byFeature = new Map();
  for (const c of cases) {
    if (c.half != null && c.half !== 'tuning' && c.half !== 'held') throw new Error(`case ${c.id}: unknown half ${c.half}`);
    if (!byFeature.has(c.feature)) byFeature.set(c.feature, []);
    byFeature.get(c.feature).push(c);
  }
  let pinned = 0;
  for (const ofFeature of byFeature.values()) {
    const open = ofFeature.filter((c) => c.half == null).sort((a, b) => compare(a.persona ?? '', b.persona ?? '')
      || compare(javaHash(`${seed}|${a.id}`), javaHash(`${seed}|${b.id}`)) || compare(a.id, b.id));
    let tuningNext = ofFeature.filter((c) => c.half === 'tuning').length <= ofFeature.filter((c) => c.half === 'held').length;
    for (const c of open) {
      c.half = tuningNext ? 'tuning' : 'held';
      tuningNext = !tuningNext;
      pinned += 1;
    }
  }
  return pinned;
}

function main(argv) {
  const check = argv.includes('--check');
  const at = argv.indexOf('--dir');
  const dir = at < 0 ? DEFAULT_DIR : argv[at + 1];
  let open = 0;
  for (const name of fs.readdirSync(dir).filter((f) => f.endsWith('.json')).sort()) {
    const file = path.join(dir, name);
    const text = fs.readFileSync(file, 'utf8');
    const cases = JSON.parse(text);
    const pinned = pinHalves(cases);
    open += pinned;
    if (!pinned) continue;
    if (check) {
      console.error(`${file}: ${pinned} case(s) without a half`);
    } else {
      // keep the file's own shape: one case per line stays one case per line
      const [, lead, brace] = /^\[\s*\n( *)(\{"?)/.exec(text) ?? [null, ' ', '{'];
      fs.writeFileSync(file, brace === '{"'
        ? `[\n${cases.map((c) => `${lead}${JSON.stringify(c)}`).join(',\n')}\n]\n`
        : `${JSON.stringify(cases, null, lead.length || 1)}\n`);
      console.log(`${file}: pinned ${pinned} of ${cases.length}`);
    }
  }
  return check && open ? 1 : 0;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) process.exitCode = main(process.argv.slice(2));
