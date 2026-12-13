# Csillagkép — generated artwork (manifest, costs, decisions)

Concept-own pipeline (`mezo-r36n9.436`), never shared with another experiment: `scripts/fal.mjs` (copied from the
creative-lab runner, cap lowered to **1.00 USD** after the owner's „legfeljebb 1 dollár", target 0.95), its own
`manifest/ledger.json` (every paid call, booked and measured) and `manifest/assets.json` (machine record: prompt, input,
seed, request id, size, licence). Raw outputs in `raw/`, the app's compressed copies in
`ios/Boop/Csillag/CsillagArt.xcassets`. The key is read from the environment only; no prompt carries a person, a
product name or any health value.

**Spend: 0.108 USD of 1.00** (5 images; the account's balance moved by exactly the booked amount, 14.842 → 14.734).

| id | where | what / why | model · params | aspect · colour mode | app size | ver. | cost | check | fallback |
|---|---|---|---|---|---|---|---|---|---|
| `ck-sky-night` | all five main pages, dark | night-sky plate under the native gradient (depth the gradient alone lacks) | flux-3 klein · seed 4401 | 768×1360 · dark only | 295 kB jpeg | 1 | 0.009 | no text / logo / horizon: OK | the native `CKSky` gradient + drawn stars (the plate is an overlay at low opacity) |
| `ck-sky-chart` | all five main pages, light | the printed star chart: the light look is a chart on paper, not an inverted night | flux-3 klein · seed 4402 | 768×1360 · light only | 136 kB jpeg | 1 | 0.009 | no text / figures: OK; a thin warm left edge is cropped by the fill | the native light gradient |
| `ck-figure-lift-m` | Edzés, today's gym session | the training as a constellation figure (male) | flux-3.1 · seed 4404 | 1360×768 → crop 1100×768 · dark plate; light = inverted to ink on paper | 49 kB jpeg | 1 | 0.030 | anatomy: one head, neck, two arms gripping the bar on the upper back, two legs, two feet, knees bent, back straight: **pass** | no figure (neutral) |
| `ck-figure-lift-f` | — | female variant, first try | flux-3.1 · seed 4403 | 1360×768 | — | 1 | 0.030 | anatomy: **fail** — no head silhouette | rejected, kept in `raw/` as evidence |
| `ck-figure-lift-f2` | Edzés, today's gym session | the training as a constellation figure (female) | flux-3.1 · seed 4413 | 1360×768 → crop 1100×768 · as above | 51 kB jpeg | 2 | 0.030 | anatomy: head with ponytail, neck, two arms, two legs, two feet, bar on the upper back: **pass** | no figure (neutral) |

**Which figure is shown:** the profile's sex from Testadatok (`F` → female, `M` → male); no answer → the neutral
fallback (no figure, the native orbit only). The figure is decoration behind the session's own instrument — never a
measurement — and it is hidden from VoiceOver.

**Native instead of generated (on purpose):** the body map (Edzés → Izmok) is drawn from the app's own anatomical
geometry (`NKBodyGeometry`, MuscleMap, MIT) — exact muscles, scalable, both looks — so no generated body; every icon,
orbit, chart, the globe and the tab glyphs are native vector for the same reasons (crisp at any size, Dynamic Type,
both looks, zero bytes).
