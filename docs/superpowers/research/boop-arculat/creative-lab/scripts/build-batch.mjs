#!/usr/bin/env node
// Composes a batch file for fal.mjs from prompts/library.json.
//   node build-batch.mjs <spec.json>   →  writes prompts/<spec.name>.batch.json
// A spec lists jobs as { id, prompt: <library key>, size: phone|wide|square, model: <MODELS key>, seed,
// extra?: "<sentence appended to the family text>" }.

import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const lib = JSON.parse(await fs.readFile(path.join(ROOT, 'prompts/library.json'), 'utf8'));
const spec = JSON.parse(await fs.readFile(process.argv[2], 'utf8'));

// List prices read on 2026-12-12 from GET api.fal.ai/v1/models/pricing and each model's official page
// (https://fal.ai/models/<endpoint>/llms.txt). Sizes are kept at or under 1.0 megapixel on per-megapixel models.
const MODELS = {
  klein3: {
    endpoint: 'blackforestlabs/flux-3/klein/text-to-image', price_usd: 0.009, unit_price_usd: 0.009,
    price_source: 'model page: $0.009 per image at 1K',
    // Larger sizes: the spec's hi_price_usd / hi_price_source (measured on one test image) replace the 1K price.
    input: (p, s, seed) => ({ prompt: p, image_size: { width: s.width, height: s.height }, num_images: 1, seed, enable_prompt_expansion: false, output_format: 'jpeg' }),
  },
  flux2: {
    endpoint: 'fal-ai/flux-2', price_usd: 0.012,
    price_source: 'pricing API + model page: $0.012 per megapixel (size kept under 1.0 MP)',
    input: (p, s, seed) => ({ prompt: p, image_size: { width: s.width, height: s.height }, num_images: 1, seed, output_format: 'jpeg' }),
  },
  f31fast: {
    endpoint: 'blackforestlabs/flux-3.1/fast/text-to-image', price_usd: 0.015,
    price_source: 'model page: $0.015 per image at 1K, any aspect ratio',
    input: (p, s) => ({ prompt: p, resolution: '1k', aspect_ratio: s.aspect, output_format: 'jpeg' }),
  },
  f31: {
    endpoint: 'blackforestlabs/flux-3.1/text-to-image', price_usd: 0.03,
    price_source: 'pricing API: $0.03 per image (1K)',
    input: (p, s) => ({ prompt: p, resolution: '1k', aspect_ratio: s.aspect, output_format: 'jpeg' }),
  },
};

const jobs = spec.jobs.map((j) => {
  const f = lib.families[j.prompt];
  const m = MODELS[j.model];
  const s = lib.sizes[j.size];
  if (!f || !m || !s) throw new Error(`unknown prompt/model/size in ${j.id}`);
  const prompt = [lib.anchors[f.anchor], f.text, j.extra, lib.negative].filter(Boolean).join(' ');
  return {
    id: j.id, kind: 'image', family: f.family, concepts: f.concepts, screens: f.screens, purpose: f.purpose,
    prompt_key: j.prompt, endpoint: m.endpoint, ...(m.unit_price_usd ? { unit_price_usd: m.unit_price_usd } : {}),
    price_usd: j.price_usd ?? (s.megapixels ? spec.hi_price_usd : null) ?? m.price_usd,
    price_source: j.price_source ?? (s.megapixels ? spec.hi_price_source : null) ?? m.price_source,
    input: { ...m.input(prompt, s, j.seed), ...(j.bounding_boxes ? { bounding_boxes: j.bounding_boxes } : {}) },
    out: `raw-generations/${spec.round}/${j.id}.jpg`,
  };
});

const out = path.join(ROOT, `prompts/${spec.name}.batch.json`);
await fs.writeFile(out, JSON.stringify({ round: spec.round, round_cap_usd: spec.round_cap_usd, jobs }, null, 2) + '\n');
console.log(`${jobs.length} jobs → ${path.relative(ROOT, out)}`);
