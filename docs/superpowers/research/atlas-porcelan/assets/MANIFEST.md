# ATLAS · Porcelán — asset manifest

Generated with the budget-aware runner `scripts/fal.mjs` (ceiling 2 USD, owner 2026-12-13; key read at run time from the
owner's AdForge environment, never written). Background removed locally with macOS Vision (`scripts/lift.swift`, free),
trimmed, longest side 720 px (objects) / 900 px (figures), shipped as 3x PNG in `ios/Boop/Assets.xcassets/Porcelan/`.
Prompts carry no personal data, no product or person name. Artwork is illustration only — never a measured muscle map
or a medical source; the figure is picked only from the profile's sex field (F / M / anything else → neutral).

**Spent:** 0.144 USD of 2.000 (16 images generated, 9 chosen; fal balance deduction matched the booked amount).

| Asset (catalog name) | Used on | Source generation | Model · params | Aspect · size | Colour | Version | Cost | Fallback |
|---|---|---|---|---|---|---|---|---|
| `pc-obj-etel` | Étel page hero; Ma Étel door | `pc-obj-etel-v2` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 720×464 transparent PNG, 456 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `fork.knife` in a glyph seat |
| `pc-obj-water` | Étel water / Napló Víz row | `pc-obj-water` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 640×614 transparent PNG, 500 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `drop.fill` in a glyph seat |
| `pc-obj-naplo` | Napló page hero | `pc-obj-naplo` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 720×479 transparent PNG, 342 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `book.closed.fill` in a glyph seat |
| `pc-obj-sleep` | Edzés rest-day hero, sleep tiles | `pc-obj-sleep` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 632×628 transparent PNG, 336 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `moon.zzz.fill` in a glyph seat |
| `pc-obj-test` | Súly (weight trend) detail hero | `pc-obj-test` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 720×454 transparent PNG, 341 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `scalemass.fill` in a glyph seat |
| `pc-obj-edzes` | Edzés page hero | `pc-obj-edzes` (round s0, seed 4380) | flux-3/klein · 1024×1024, no prompt expansion | 554×704 transparent PNG, 463 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `dumbbell.fill` in a glyph seat |
| `pc-body-female` | Test hero, Edzés muscles — profile sex F | `pc-body-female-v2` (round s1, seed 4381) | flux-3/klein · 768×1152, no prompt expansion | 295×900 transparent PNG, 269 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `figure.stand` in a glyph seat |
| `pc-body-male` | Test hero, Edzés muscles — profile sex M | `pc-body-male-v2` (round s1, seed 4381) | flux-3/klein · 768×1152, no prompt expansion | 299×900 transparent PNG, 289 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `figure.stand` in a glyph seat |
| `pc-body-neutral` | Test hero, Edzés muscles — sex unknown/other | `pc-body-neutral-v3d` (round s3, seed 4393) | flux-3/klein · 768×1152, no prompt expansion | 285×900 transparent PNG, 241 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `figure.stand` in a glyph seat |

## Rejected candidates (kept in `raw/`, not shipped)

- `pc-obj-etel` (s0): photoreal food broke the all-porcelain material → `-v2` sculpts the food in glaze too.
- `pc-body-female`/`pc-body-male` (s0): child-like head-to-body ratio → `-v2` asks for adult proportions, no ears.
- `pc-body-neutral` (s1) and `-v2a`: still read as female; `-v2b` (jointed mannequin) read as a child on the Test page; `-v3c` two-tone like clothing → `-v3d` (tall slender adult, head 1/8 of the height) chosen.

## The shared style prompt (appended to every subject)

```
Soft 3D render, a single object only, made of smooth matte glazed porcelain with a faint satin sheen and soft subsurface glow, rounded friendly simplified forms, calm pastel palette of milky white, mint green, soft teal and warm peach, gentle soft key light from the top left, a soft diffuse contact shadow directly under the object, three-quarter view from slightly above, centered with generous empty margin, isolated on a plain flat uniform very light grey-white background, no other objects, no text, no letters, no numbers, no logo, no pattern, minimalist premium health app illustration, clean silhouette edges, high detail.
```

Each subject line is in `prompts/s0|s1|s2.batch.json`; every generation with its request id, seed, size and cost is in
`manifest/assets.json`, the money in `manifest/ledger.json`.
