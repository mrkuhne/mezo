# Harmat — asset manifest (mezo-r36n9.433)

Budget: the owner's „Legfeljebb 1 USD". Runner `scripts/fal.mjs` (copied from the creative-lab runner, ceiling lowered
to 1.00 USD, target 0.95): it books every job before the paid call and refuses anything over the cap. Ledger
`manifest/ledger.json`, per-asset record `manifest/assets.json`. Cut-out: `scripts/cutout.swift` (Vision foreground
mask, local, free). Prompts carry no product, person or project name and no personal or health data.

## Style definition (the family)

Stylised designer art-toy figurine, smooth simplified head with **no facial features**, matte ceramic-like material,
sportswear in fresh mint, skin and shoes in warm peach, soft studio light from the upper left, one floor shadow, plain
off-white backdrop (cut away). Mood only — **never a muscle-load map**: load is drawn from data by the body map.

## Assets

| id | where | file in the app | model · params | aspect · size | colour | version | cost (booked / billed) | fallback |
|---|---|---|---|---|---|---|---|---|
| harmat-edzes-m | Edzés, today panel (male profile) | `harmat-edzes-m` | flux-3.1 fast, 1k, seed 4317 | 2:3 → 281×690 px PNG | light + dark (transparent) | v2 (`edzes-m2`) | 0.015 / 0.015 | arch + session sign |
| harmat-edzes-f | Edzés, today panel (female profile) | `harmat-edzes-f` | same | 2:3 → 255×690 | same | v2 (`edzes-f2`) | 0.015 / 0.015 | arch + session sign |
| harmat-test-m | Test figure (male profile) | `harmat-test-m` | same | 2:3 → 237×690 | same | v2 (`test-m2`) | 0.015 / 0.015 | arch + standing symbol |
| harmat-test-f | Test figure (female profile) | `harmat-test-f` | flux-3.1 fast, seed 5121 | 2:3 → 200×690 | same | v3 (`test-f3`; v2 had child-like proportions, kept in `raw/` only) | 0.015 / 0.015 | arch + standing symbol |

Rejected: `harmat-edzes-m`, `harmat-edzes-f` (round 1) — refused by the provider's content filter before running,
0 USD charged (the runner books them anyway, conservatively). `test-f2` generated, not used.

**Totals:** booked 0.105 USD, account deduction measured 0.075 USD (6 images). Remaining budget ≥ 0.895 USD.

## Choosing the figure

`HarmatArt.image(_:sex:)` (app, `Harmat/HarmatSupport.swift`): the stored profile sex only (`"M"` / `"F"` from the
body-data store) picks the cut; anything else — unknown, not set, not loaded — gets the neutral fallback (the arch
with a symbol). Never inferred from a name or a photo.

## Not generated (decided)

Étel, Napló and Ma use no illustration: Étel's food is the user's own photos and the existing drawn food; Napló's four
moments are SF Symbols on the day's arc; Ma's mark is the drawn dew. Vector beats a picture there.
