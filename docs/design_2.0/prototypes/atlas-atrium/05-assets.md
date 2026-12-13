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

## Why no fal.ai images in this round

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
