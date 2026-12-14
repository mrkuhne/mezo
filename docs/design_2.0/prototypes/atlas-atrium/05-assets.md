# ATLAS · Atrium — assets, generation and costs

## Decision

All artwork of this round is **native vector**, drawn in SwiftUI `Canvas` at runtime (`Kit/AtriumScene.swift`,
`Kit/AtriumShapes.swift`, `Kit/AtriumGlass.swift`). No raster image was generated or shipped.

| Asset | Kind | Light / dark | Where |
|---|---|---|---|
| The room (wall, light pool, leaf shadows) | vector painter | own palettes | every main page |
| The arched window + champagne frame | vector | both | every main page |
| Window views ×5 (pool + tree · branch + bowl · water + reeds · steps + sphere · plinth + stone + tree) | vector | day view / dusk view | one per page |
| Orbit with sun (day) / moon (dark) | vector, position from the clock | both | Ma (today only) |
| Atlas's mark (pearl + champagne orbit) | vector | both | bar, Ma |
| Place glyphs ×5, „+", spark | vector, 24-pt grid | ink | bar, empty states |
| Arch dial, arcade, ring, level, spark | vector instruments | both | heroes |

## Rounds 2 and 3 — generated art (owner chose "Generált fotó", 2026-12-13)

Round 1 was rejected („nekem 1-1ben olyasmi kéne”); the owner chose generated photos and approved reading the fal key
from his other project's settings file for this (loaded into the environment per command, never printed or stored).

| Round | What | Model | Cost |
|---|---|---|---|
| atrium-r2 | five sunlit atrium page backgrounds (`at-bg-{ma,etel,naplo,edzes,test}`, 9:16) + the player's lake picture (`at-thumb-lake`) | flux-pro v1.1 ultra | 0.36 USD |
| atrium-r3 | one sheet of four 3D weather icons (sun, sun behind cloud, cloud, moon → `at-icon-*`, the Ma form tile tells the value's band as weather) + one crystal orb (`at-orb`, Atlas's mark in the dock and the player) | flux-pro v1.1 ultra | 0.12 USD |

- **Spend for the experiment: 0.60 USD of the owner's 1.00 USD cap** (round 3/d added two glass-slab renders, 0.12 USD, one used as the nine-slice rim `at-glass-rim`) (ledger `creative-lab/manifest/ledger.json`,
  rounds `atrium-r2`, `atrium-r3`). Batches in `creative-lab/batches/atrium-r2-a.json`, `atrium-r3-a.json`.
- The round-3 objects were cut out **locally and free** with Apple's Vision subject lifting
  (`VNGenerateForegroundInstanceMaskRequest`), no paid background-removal call. Originals and cut-outs:
  `creative-lab/art/atrium-r3-*.png`.
- Prompts carry no product, person or project name and no personal or health data.
- The glass itself is **not** a picture: it is drawn in code on Apple's own glass (`glassEffect`, iOS 26), so it bends
  the real photo behind every tile at any size; pictures are used only for objects (icons, orb, photos).

## Round 1 (superseded below): why no fal.ai images then

- The owner set a budget of **1.00 USD** for new images. The fal key lives in another project's private settings
  file; reading it from there was refused by the session's permission check, and the key is not in this session's
  environment. The refusal was not worked around.
- The brief prefers SVG / native vector where it does the job; the room, the window and the instruments do, they
  stay sharp at every size, answer to light and dark, cost nothing to load and never block a frame while scrolling.
- **Spend this round: 0.00 USD.** Ledger total unchanged (3.428 USD from earlier rounds).

The pipeline is ready to run when the key is made available to this experiment (copied scripts under
`creative-lab/scripts/`, caps to set to 1.00 / 0.95 USD in `fal.mjs`): a style trial of 3–4 images of the window views
at the cheapest model (~0.04 USD), then — only if they beat the vector views side by side — the five views in light and
dusk (~0.15 USD).

## Human figures

No human figure is drawn on the five main pages in this round. The muscle load figure on Edzés and the body figures of
deeper pages are the existing unisex vector body (`BodyGeometry.gen.swift`), recoloured by the palette. The planned
male / female / neutral variants (a deterministic warp of the same vector body, the same transform applied to the
silhouette and the muscle regions, chosen from `TDProfile.sex` or an explicit preference, neutral when unknown) are
**not built** — listed as an open item in `06-handover.md`. AI art will never be used as a muscle map.
