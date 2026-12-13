#!/usr/bin/env node
// Writes a batch file for the Tengerszem mist plates (mezo-r36n9.432).
//
//   node plates.mjs <round> <model: fast|full> <id[:seed]>[,<id[:seed]>…]
//   e.g. node plates.mjs ts-0 fast ma,edzes,ma-d
//
// Ids: ma etel naplo edzes test (light) and the same with "-d" (dark). The prompts name a landscape only:
// no product, person, project or health data ever goes into a prompt.

import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

// One style sentence for the whole family: this is what makes five plates read as one place.
const MASTER = (time, palette) =>
  `A quiet alpine tarn at ${time}, seen from the shore at eye level. A perfectly still mountain lake lies in the ` +
  `lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than ` +
  `the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm ` +
  `negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, ` +
  `very low contrast, no hard edges, restrained muted palette of ${palette}. Minimal, serene, uncluttered. ` +
  `No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, ` +
  `no border, no frame, no lens flare.`;

const DAY = {
  ma: ['early dawn, a small pale sun just above the farthest ridge and a faint path of light on the water',
    'sage green, misty grey-green and fog white'],
  etel: ['a warm hazy mid-morning, low rounded hills instead of peaks and a thin line of reeds on the far shore',
    'warm sand, pale wheat, soft olive and fog white'],
  naplo: ['the clear blue hour before sunrise, thin horizontal bands of mist lying on the water',
    'pale sky blue, soft periwinkle grey and fog white'],
  edzes: ['an overcast highland morning, steep rugged granite peaks with sharp ridgelines rising out of the fog, ' +
    'their silhouettes darker and more defined', 'deep slate blue-grey, cool stone grey and fog white'],
  test: ['the first alpenglow, a faint rose light touching the highest snowy ridge',
    'dusty blush pink, pale mauve grey and fog white'],
};

const NIGHT = {
  ma: ['deep night under a clear sky, a small low moon just above the farthest ridge and a faint path of ' +
    'moonlight on the water', 'near-black slate, deep pine green and dim silver'],
  etel: ['a still warm night, low rounded hills instead of peaks and a thin line of reeds on the far shore, ' +
    'a last trace of amber on the horizon', 'near-black slate, deep umber and dim amber'],
  naplo: ['deep blue night, thin horizontal bands of luminous mist lying on the water, a few faint stars',
    'near-black slate, deep midnight blue and dim silver blue'],
  edzes: ['a moonless overcast night, steep rugged granite peaks with sharp ridgelines rising out of thin fog, ' +
    'their silhouettes almost black', 'near-black slate, graphite and dim steel grey'],
  test: ['the last trace of dusk, a faint rose afterglow on the highest snowy ridge',
    'near-black slate, deep plum and dim dusty rose'],
};

const NIGHT_RULE = ' The whole image is very dark and low-key: the sky is an almost uniform deep slate, ' +
  'nothing in the frame is brighter than a dim glow.';

const MODELS = {
  fast: { endpoint: 'blackforestlabs/flux-3.1/fast/text-to-image', price: 0.015 },
  full: { endpoint: 'blackforestlabs/flux-3.1/text-to-image', price: 0.03 },
};

const [round, modelKey, list] = process.argv.slice(2);
const model = MODELS[modelKey];
if (!round || !model || !list) {
  console.log('usage: plates.mjs <round> <fast|full> <id[:seed]>[,…]');
  process.exit(1);
}

const jobs = list.split(',').map((item) => {
  const [id, seedText] = item.split(':');
  const dark = id.endsWith('-d');
  const key = dark ? id.slice(0, -2) : id;
  const [time, palette] = (dark ? NIGHT : DAY)[key] ?? [];
  if (!time) throw new Error(`unknown plate id: ${id}`);
  const seed = seedText ? Number(seedText) : 4300 + Object.keys(DAY).indexOf(key);
  const name = `${round}-${id}-${modelKey}${seedText ? `-s${seed}` : ''}`;
  return {
    id: name, kind: 'image', family: 'mist-plate', concepts: ['tengerszem'], screens: [key],
    purpose: `mist plate behind the ${key} page header (${dark ? 'dark' : 'light'} appearance)`,
    endpoint: model.endpoint, unit_price_usd: model.price, price_usd: model.price,
    price_source: 'creative-lab ledger, pricing API 2026-12-12; re-checked by the estimate API at plan time',
    estimate: true,
    input: {
      prompt: MASTER(time, palette) + (dark ? NIGHT_RULE : ''),
      resolution: '1k', aspect_ratio: '4:3', seed, output_format: 'jpeg',
    },
    out: `raw/${round}/${name}.jpg`,
  };
});

const file = path.join(ROOT, 'prompts', `${round}.batch.json`);
await fs.mkdir(path.dirname(file), { recursive: true });
await fs.writeFile(file, JSON.stringify({ round, round_cap_usd: 0.95, jobs }, null, 2) + '\n');
console.log(`${file}: ${jobs.length} jobs, list price $${(jobs.length * model.price).toFixed(3)}`);
