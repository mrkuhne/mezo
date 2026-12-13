#!/usr/bin/env node
// Round 2 (owner 2026-12-13: "glassier, more translucent, softer colours, build from the reference"):
// writes a batch for the tall full-bleed backdrops that sit behind a whole page, and the soft painted
// illustrations. Same runner (fal.mjs), same ledger and cap as the plates.
//
//   node backdrops.mjs <round> <fast|full> <id[:seed]>[,…]
//   ids: bg-ma bg-etel bg-naplo bg-edzes bg-test (light), the same with "-d" (dark),
//        il-sun il-leaf il-moon il-cairn il-reeds (illustrations)
//
// The prompts name a landscape or a still life only: no product, person, project or health data.

import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

// The reference's photograph: a misty alpine lake with pine slopes, cool and soft, the whole frame usable as a
// ground under frosted glass (low contrast, no dark mass in the middle of the frame).
const BG = (time, palette) =>
  `Tall vertical fine-art photograph of a misty alpine lake at ${time}. Soft fog fills the valley; layered ` +
  `mountain slopes covered in dark pine forest fade into the mist on both sides; a perfectly still lake in the ` +
  `lower part of the frame mirrors the slopes and the pale sky. Upper half: a soft, almost empty misty sky. ` +
  `Very low contrast, airy, dreamy, gentle gradients, everything slightly hazy as if seen through frosted glass, ` +
  `restrained palette of ${palette}. Photographic, calm, serene. No people, no animals, no buildings, no boats, ` +
  `no text, no watermark, no border, no frame, no lens flare.`;

const BG_DAY = {
  ma: ['dawn, a faint pale sun glow behind the fog', 'misty sage green, grey-green, pale teal and fog white'],
  etel: ['a soft warm morning, low sun haze', 'pale peach, blush pink, soft sage and fog white'],
  naplo: ['the calm blue hour, thin mist lying on the water', 'pale sky blue, soft periwinkle grey and fog white'],
  edzes: ['an overcast cool morning, rugged granite cliffs above the pines', 'cool slate blue-grey, stone grey and fog white'],
  test: ['first light, a faint rose glow on the misty peaks', 'dusty blush pink, pale mauve grey, soft sage and fog white'],
};
const BG_NIGHT = {
  ma: ['night under a low moon, moonlit mist', 'deep slate, dark pine green, dim silver'],
  etel: ['a warm late dusk, last amber light in the mist', 'deep slate, muted plum, dim amber'],
  naplo: ['deep blue night, luminous mist on the water, a few faint stars', 'deep slate, midnight blue, dim silver blue'],
  edzes: ['a moonless overcast night, granite cliffs above the pines', 'deep slate, graphite, dim steel grey'],
  test: ['the last dusk, a faint rose afterglow on the peaks', 'deep slate, deep plum, dim dusty rose'],
};
const NIGHT_RULE = ' The whole image is dark and low-key but soft: deep slate tones, a dim glow in the mist, ' +
  'nothing bright, no pure black areas.';

// The reference's illustration cards: soft gouache, pastel, rounded shapes, lots of air.
const IL = (subject) =>
  `Soft gouache illustration of ${subject}. Gentle pastel palette of sage green, pale sky blue, blush pink, ` +
  `warm cream and fog white; smooth rounded shapes, subtle paper grain, soft light, minimal detail, lots of ` +
  `empty calm space, centred composition. Calm, kind, modern editorial style. No people, no text, no letters, ` +
  `no watermark, no border, no frame.`;
const ILS = {
  sun: 'a pale sun rising behind layered misty mountains with a pink morning sky',
  leaf: 'three slender leafy plant sprigs in a small round cream vase',
  moon: 'a crescent moon above a still lake with soft mist and two small hills',
  cairn: 'a small balanced stack of smooth river stones on a misty lakeshore',
  reeds: 'a few tall reeds and grasses by calm water with a soft mist behind',
  path: 'a winding path of smooth stepping stones across a soft misty meadow at sunrise',
  trail: 'a gentle mountain trail rising to a small flag on a misty summit',
  pebbles: 'five smooth pebbles in different pastel colours arranged in a loose circle on pale sand',
  notebook: 'an open notebook with a pressed leaf and a pencil lying on it, seen from above',
};

const MODELS = {
  fast: { endpoint: 'blackforestlabs/flux-3.1/fast/text-to-image', price: 0.015 },
  full: { endpoint: 'blackforestlabs/flux-3.1/text-to-image', price: 0.03 },
};

const [round, modelKey, list] = process.argv.slice(2);
const model = MODELS[modelKey];
if (!round || !model || !list) {
  console.log('usage: backdrops.mjs <round> <fast|full> <id[:seed]>[,…]');
  process.exit(1);
}

const jobs = list.split(',').map((item) => {
  const [id, seedText] = item.split(':');
  let prompt; let aspect; let family; let purpose; let seed;
  if (id.startsWith('bg-')) {
    const dark = id.endsWith('-d');
    const key = id.slice(3).replace(/-d$/, '');
    const [time, palette] = (dark ? BG_NIGHT : BG_DAY)[key] ?? [];
    if (!time) throw new Error(`unknown backdrop id: ${id}`);
    prompt = BG(time, palette) + (dark ? NIGHT_RULE : '');
    aspect = '9:16'; family = 'backdrop';
    purpose = `full-bleed backdrop behind the ${key} page (${dark ? 'dark' : 'light'} appearance)`;
    seed = 5200 + Object.keys(BG_DAY).indexOf(key);
  } else if (id.startsWith('il-')) {
    const subject = ILS[id.slice(3)];
    if (!subject) throw new Error(`unknown illustration id: ${id}`);
    prompt = IL(subject); aspect = '1:1'; family = 'illustration';
    purpose = `soft painted illustration "${id.slice(3)}" for cards and empty states`;
    seed = 5300 + Object.keys(ILS).indexOf(id.slice(3));
  } else throw new Error(`unknown id: ${id}`);
  if (seedText) seed = Number(seedText);
  const name = `${round}-${id}-${modelKey}${seedText ? `-s${seed}` : ''}`;
  return {
    id: name, kind: 'image', family, concepts: ['tengerszem'], screens: [id],
    purpose, endpoint: model.endpoint, unit_price_usd: model.price, price_usd: model.price,
    price_source: 'creative-lab ledger, pricing API 2026-12-12; re-checked by the estimate API at plan time',
    estimate: true,
    input: { prompt, resolution: '1k', aspect_ratio: aspect, seed, output_format: 'jpeg' },
    out: `raw/${round}/${name}.jpg`,
  };
});

const file = path.join(ROOT, 'prompts', `${round}.batch.json`);
await fs.mkdir(path.dirname(file), { recursive: true });
await fs.writeFile(file, JSON.stringify({ round, round_cap_usd: 0.95, jobs }, null, 2) + '\n');
console.log(`${file}: ${jobs.length} jobs, list price $${(jobs.length * model.price).toFixed(3)}`);
