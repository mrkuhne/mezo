# ATLAS · Tengerszem — image manifest and cost log

Design experiment `mezo-r36n9.432`, branch `spike/atlas-tengerszem`. The look has one family of generated pictures: ten **mist plates**
(five pages, each in a light and a dark version). This file records how they were made, what they cost, where they are used, and how to make
or replace one. Sources: `assets/manifest/ledger.json`, `assets.json`, `export.json`, `assets/prompts/ts-0.batch.json`, `ts-1.batch.json`,
`assets/scripts/plates.mjs` and `fal.mjs` (read only; nothing was run to write this file).

## 1. Style definition

One sentence builds every plate, so five pictures read as one place. In `plates.mjs` it is the function `MASTER(time, palette)`:

> A quiet alpine tarn at **{time}**, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of **{palette}**. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare.

Dark plates append (`NIGHT_RULE`): *The whole image is very dark and low-key: the sky is an almost uniform deep slate, nothing in the frame is brighter than a dim glow.*

The prompts name a landscape only: no product, person, project or health data ever goes into a prompt.

### Per-weather variations (`{time}` · `{palette}`)

| Page | Light | Dark |
|---|---|---|
| Ma | early dawn, a small pale sun just above the farthest ridge and a faint path of light on the water · sage green, misty grey-green and fog white | deep night under a clear sky, a small low moon just above the farthest ridge and a faint path of moonlight on the water · near-black slate, deep pine green and dim silver |
| Étel | a warm hazy mid-morning, low rounded hills instead of peaks and a thin line of reeds on the far shore · warm sand, pale wheat, soft olive and fog white | a still warm night, low rounded hills instead of peaks and a thin line of reeds on the far shore, a last trace of amber on the horizon · near-black slate, deep umber and dim amber |
| Napló | the clear blue hour before sunrise, thin horizontal bands of mist lying on the water · pale sky blue, soft periwinkle grey and fog white | deep blue night, thin horizontal bands of luminous mist lying on the water, a few faint stars · near-black slate, deep midnight blue and dim silver blue |
| Edzés | an overcast highland morning, steep rugged granite peaks with sharp ridgelines rising out of the fog, their silhouettes darker and more defined · deep slate blue-grey, cool stone grey and fog white | a moonless overcast night, steep rugged granite peaks with sharp ridgelines rising out of thin fog, their silhouettes almost black · near-black slate, graphite and dim steel grey |
| Test | the first alpenglow, a faint rose light touching the highest snowy ridge · dusty blush pink, pale mauve grey and fog white | the last trace of dusk, a faint rose afterglow on the highest snowy ridge · near-black slate, deep plum and dim dusty rose |

Parameters shared by all ten: resolution `1k`, aspect ratio `4:3`, output `jpeg`. The seed is `4300 + page index` (ma 4300, etel 4301, naplo 4302, edzes 4303,
test 4304), the same for a page's light and dark plate so the two keep a similar composition.

## 2. Asset audit (what existed, what was added)

From `audit/06-intelligencia-assetek.md` Part 3 (the state of `main` at `ebdd02570`). The look does not delete or replace any of it.

| Family | What it is | Under Tengerszem |
|---|---|---|
| `ios/Boop/Assets.xcassets` — 93 glossy `kaja-*` icon sets (SVG, light + dark pairs): Edzes 17, Ikon 42, Kaja 34 | Glossy "Kaja-minta" icons with gradients and gloss | Kept. Not redrawn one by one: the old kit answers in the new look, replacing the gloss with the outline SF Symbol in the hue's text colour on a soft pebble (guide §9). No file changed |
| `BoopDesign/Resources/Glyphs.xcassets` — 56 `g-<name>-<palette>` SVG glyphs | The "Lágy" glyph family | Kept, unchanged |
| `BoopDesign/Resources/Photos.xcassets` — 2 stock JPG (`p-hegy`, `p-konyha`) | Legacy photos | Kept, unchanged |
| `ios/Boop/Etel/EtelArt.xcassets` — 21 drawn food sets (SVG, light + dark) | Dish drawings picked by name stem | Kept: Étel is the one page allowed colour tinting (owner decision #187), and the drawings are content, not decoration |
| Muscle / body drawings — `BodyGeometry.gen.swift`, `NKBodyMap`, `VKMuscleMark` (vector, code-drawn) | One unisex body, front and back | Kept (functional anatomy) |
| Fonts `Outfit.ttf`, `Manrope.ttf` | Registered by `Lagy`, used in one place | Unchanged; the look uses system faces only |
| `ios/BoopKit/Sources/BoopDesign/Resources/Tengerszem.xcassets` | **New** — the five plate image sets | Added by this experiment |

**Why none was replaced:** the experiment is isolated behind the look switch (`TSLook`); with the look off nothing changes, so replacing a shared asset would change the
shipped app. The new look needs one new kind of picture (the plate) and nothing else.

**Why no human or anatomy pictures were generated:** the concept has no human figure — the picture is a landscape, and data is drawn as ridges, stones and tarns. The
existing muscle map is a unisex vector, drawn in code, and it stays as the only anatomy. The male / female variant rule (a pair of pictures where a body is shown) therefore has nothing
to apply to: no generated picture shows a person or a body, so there is no pair to make. The profile sex field (`"M"` / `"F"`) is not read by any picture in this look.

## 3. The ten plates

Raw files are in `assets/raw/<round>/`. Exported files are in `ios/BoopKit/Sources/BoopDesign/Resources/Tengerszem.xcassets/<asset>.imageset/` as `light.jpg` and
`dark.jpg` (the dark one carries the `luminosity: dark` appearance in `Contents.json`). All ten were generated with the endpoint
**`blackforestlabs/flux-3.1/fast/text-to-image`** (fal.ai, FLUX 3.1 fast), resolution `1k`, aspect ratio `4:3`, `output_format` `jpeg`. Every raw file is 1184 × 880 px; the export keeps the
pixel size and re-encodes the JPEG at quality 78. All ten have `status: candidate` in `assets.json` (none is marked approved), and the licence line is the same for all.

| Asset id | Mode | Used where | Raw file (bytes) | Seed | Round / request id | Exported file (bytes, quality) | Cost USD | Fallback |
|---|---|---|---|---|---|---|---|---|
| `ts-plate-ma` | light | Behind Ma's header and glance (`TSPlate(.ma)`) | `raw/ts-0/ts-0-ma-fast.jpg` (237 793) | 4300 | ts-0 · `01a26fd3-fc95-78e2-a847-b8c791d06b7d` | `ts-plate-ma.imageset/light.jpg` (50 186, q78) | 0.015 | `TSPlateArt(.ma)` drawn plate |
| `ts-plate-ma` | dark | same | `raw/ts-0/ts-0-ma-d-fast.jpg` (234 117) | 4300 | ts-0 · `01a26fd3-fcbf-70e0-a8be-7bd317f69c52` | `ts-plate-ma.imageset/dark.jpg` (45 053, q78) | 0.015 | same |
| `ts-plate-etel` | light | Behind Étel's header | `raw/ts-1/ts-1-etel-fast.jpg` (258 293) | 4301 | ts-1 · `01a26fd4-e04f-7780-a689-2a2b968cc81b` | `ts-plate-etel.imageset/light.jpg` (55 639, q78) | 0.015 | `TSPlateArt(.etel)` |
| `ts-plate-etel` | dark | same | `raw/ts-1/ts-1-etel-d-fast.jpg` (281 450) | 4301 | ts-1 · `01a26fd4-e05d-7801-abad-8e0644e8ec38` | `ts-plate-etel.imageset/dark.jpg` (59 053, q78) | 0.015 | same |
| `ts-plate-naplo` | light | Behind Napló's header | `raw/ts-1/ts-1-naplo-fast.jpg` (249 350) | 4302 | ts-1 · `01a26fd4-e05c-78e0-952e-1afd1b931298` | `ts-plate-naplo.imageset/light.jpg` (49 168, q78) | 0.015 | `TSPlateArt(.naplo)` |
| `ts-plate-naplo` | dark | same | `raw/ts-1/ts-1-naplo-d-fast.jpg` (197 213) | 4302 | ts-1 · `01a26fd4-f617-7343-acd3-967563ccf73e` | `ts-plate-naplo.imageset/dark.jpg` (34 081, q78) | 0.015 | same |
| `ts-plate-edzes` | light | Behind Edzés's header | `raw/ts-0/ts-0-edzes-fast.jpg` (335 946) | 4303 | ts-0 · `01a26fd3-fc9b-79f3-86d4-a0a84690fc49` | `ts-plate-edzes.imageset/light.jpg` (92 251, q78) | 0.015 | `TSPlateArt(.edzes)` |
| `ts-plate-edzes` | dark | same | `raw/ts-1/ts-1-edzes-d-fast.jpg` (268 947) | 4303 | ts-1 · `01a26fd4-f71a-7f02-ba29-726dbc77e609` | `ts-plate-edzes.imageset/dark.jpg` (63 258, q78) | 0.015 | same |
| `ts-plate-test` | light | Behind Test's header | `raw/ts-1/ts-1-test-fast.jpg` (220 844) | 4304 | ts-1 · `01a26fd4-e048-7b33-8bf6-e23d2ebc157a` | `ts-plate-test.imageset/light.jpg` (40 974, q78) | 0.015 | `TSPlateArt(.test)` |
| `ts-plate-test` | dark | same | `raw/ts-1/ts-1-test-d-fast.jpg` (273 042) | 4304 | ts-1 · `01a26fd4-f785-70c1-904c-0d343d24d84a` | `ts-plate-test.imageset/dark.jpg` (59 799, q78) | 0.015 | same |

Version: every plate is its first generation. Round `ts-0` made three plates (Ma light and dark, Edzés light) to judge the style; round `ts-1` made the other seven. No plate was
regenerated or replaced, so there is no version above 1. The exported files total 549 462 bytes (export.json `total_bytes`); the ten raw files total about 2.6 MB and are kept only in `assets/raw/`.

**Use.** `TSPage` places a `TSPlate(weather)` at the top of each main page (400 pt tall, drifting at 0.55 of the scroll, fading into the ground). `TSPlate` loads `ts-plate-<weather>` with
`UIImage(named:in:.module)`; the catalog picks the light or dark picture from the appearance. If the picture is missing, `TSPlateArt` draws the same weather in a `Canvas` (sky, sun or moon by
the hour, four ridges with mist, lake, reflections, ripples) — see `02-designrendszer.md` §5.2. The whole plate is hidden from VoiceOver; it carries no information.

## 4. The prompt of each plate

Each prompt is the `MASTER` sentence with the page's variation (§1); the full text as stored in `assets.json` is below, for the record. Dark plates end with the night rule.

| Asset id | Full prompt |
|---|---|
| `ts-0-ma-fast` | A quiet alpine tarn at early dawn, a small pale sun just above the farthest ridge and a faint path of light on the water, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of sage green, misty grey-green and fog white. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. |
| `ts-0-ma-d-fast` | A quiet alpine tarn at deep night under a clear sky, a small low moon just above the farthest ridge and a faint path of moonlight on the water, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of near-black slate, deep pine green and dim silver. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. The whole image is very dark and low-key: the sky is an almost uniform deep slate, nothing in the frame is brighter than a dim glow. |
| `ts-1-etel-fast` | A quiet alpine tarn at a warm hazy mid-morning, low rounded hills instead of peaks and a thin line of reeds on the far shore, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of warm sand, pale wheat, soft olive and fog white. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. |
| `ts-1-etel-d-fast` | A quiet alpine tarn at a still warm night, low rounded hills instead of peaks and a thin line of reeds on the far shore, a last trace of amber on the horizon, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of near-black slate, deep umber and dim amber. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. The whole image is very dark and low-key: the sky is an almost uniform deep slate, nothing in the frame is brighter than a dim glow. |
| `ts-1-naplo-fast` | A quiet alpine tarn at the clear blue hour before sunrise, thin horizontal bands of mist lying on the water, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of pale sky blue, soft periwinkle grey and fog white. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. |
| `ts-1-naplo-d-fast` | A quiet alpine tarn at deep blue night, thin horizontal bands of luminous mist lying on the water, a few faint stars, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of near-black slate, deep midnight blue and dim silver blue. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. The whole image is very dark and low-key: the sky is an almost uniform deep slate, nothing in the frame is brighter than a dim glow. |
| `ts-0-edzes-fast` | A quiet alpine tarn at an overcast highland morning, steep rugged granite peaks with sharp ridgelines rising out of the fog, their silhouettes darker and more defined, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of deep slate blue-grey, cool stone grey and fog white. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. |
| `ts-1-edzes-d-fast` | A quiet alpine tarn at a moonless overcast night, steep rugged granite peaks with sharp ridgelines rising out of thin fog, their silhouettes almost black, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of near-black slate, graphite and dim steel grey. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. The whole image is very dark and low-key: the sky is an almost uniform deep slate, nothing in the frame is brighter than a dim glow. |
| `ts-1-test-fast` | A quiet alpine tarn at the first alpenglow, a faint rose light touching the highest snowy ridge, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of dusty blush pink, pale mauve grey and fog white. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. |
| `ts-1-test-d-fast` | A quiet alpine tarn at the last trace of dusk, a faint rose afterglow on the highest snowy ridge, seen from the shore at eye level. A perfectly still mountain lake lies in the lower third of the frame; behind it layered mountain ridges recede into dense soft fog, each ridge paler than the one in front, strong atmospheric perspective. A vast, empty, even sky fills the whole upper half as calm negative space. Fine-art landscape photograph with the softness of a matte aquatint print: fine film grain, very low contrast, no hard edges, restrained muted palette of near-black slate, deep plum and dim dusty rose. Minimal, serene, uncluttered. No people, no animals, no buildings, no boats, no foreground trees or branches, no text, no watermark, no border, no frame, no lens flare. The whole image is very dark and low-key: the sky is an almost uniform deep slate, nothing in the frame is brighter than a dim glow. |

## 5. Cost log

Owner's cap for this experiment: **1.00 USD** (decision 2026-12-13). The runner also holds a working target of 0.95 USD in total and 0.95 USD per round (`TOTAL_TARGET`, `round_cap_usd`),
and refuses to submit a job that would pass either. Price per image: 0.015 USD (list price of the `fast` endpoint, `price_source` "creative-lab ledger, pricing API 2026-12-12"); each entry
records `billable_units` 1 and `billed_usd` 0.015.

| Round | Date (UTC) | Jobs | Booked USD | Deducted from the account balance (before → after difference) | Note |
|---|---|---|---|---|---|
| `ts-0` | 2026-12-13 14:34–14:35 | 3 (`ma`, `edzes`, `ma-d`) | 0.045 | 0.045 | Style test |
| `ts-1` | 2026-12-13 14:35–14:36 | 7 (`etel`, `naplo`, `test` light; `etel-d`, `naplo-d`, `edzes-d`, `test-d` dark) | 0.105 | 0.105 | The rest of the set |
| ts2-a | 2026-12-13 | 2 | 0.060 | (in ledger) | round 2 trial: tall backdrops Ma light/dark, `full` |
| ts2-b | 2026-12-13 | 2 | 0.030 | (in ledger) | round 2 trial: illustrations sun, leaf, `fast` |
| ts2-c | 2026-12-13 | 8 | 0.240 | (in ledger) | round 2: the other eight tall backdrops, `full` |
| ts2-d | 2026-12-13 | 3 | 0.045 | (in ledger) | round 2: illustrations moon, cairn, reeds, `fast` |
| ts3-a | 2026-12-13 | 4 | 0.060 | (in ledger) | round 3: illustrations path, trail, pebbles, notebook, `fast` |
| **Total** | | **29** | **0.555** | | 55.5 % of the cap; 0.445 USD left under it. Round 2 batches: `scripts/backdrops.mjs` (tall 9:16 backdrops `ts-bg-*`, 1:1 illustrations `ts-il-*`) |

The booked amount and the measured balance deduction are identical in both rounds (`ledger.balance_checks`: `deducted_usd` equals `booked_usd`). The runner measures the balance before and after every
run, and the account is shared with other work, so on a day when other work runs at the same time the deduction can be higher than the booked amount; here it was not, so no other spending
was mixed into these numbers. All ten jobs have status `completed`; none failed and none was retried. (Absolute balances are in `ledger.json`; they are not repeated here.)

Licence note stored on every entry in `assets.json`: *fal.ai endpoint marked "commercial" in the model registry on the generation date.* It records the registry's marking on 2026-12-13; it is not a legal
review, and the registry should be checked again before a public release.

## 6. How to regenerate or add a plate

All commands run from `docs/superpowers/research/atlas-tengerszem/assets/scripts/`. **Running a job costs money** (0.015 USD for `fast`, 0.03 USD for `full` per `plates.mjs`). The API key is read from the environment variable
`FAL_KEY` only; it is never written to a file or printed, and it must not be put on a command line or in this repository.

1. **Write a batch** (no cost): `node plates.mjs <round> <fast|full> <id[:seed]>[,<id[:seed]>…]`. Ids are `ma etel naplo edzes test` for light and the same with `-d` for dark; an optional `:seed` overrides the default seed.
   Example: `node plates.mjs ts-2 fast ma:4310,ma-d:4310`. It writes `assets/prompts/<round>.batch.json`. Use a new round name each time; the output files are named `<round>-<id>-<model>[-s<seed>]`.
2. **Plan** (no paid call): `FAL_KEY=… node fal.mjs plan ../prompts/<round>.batch.json` — prints the prices, the committed total and `FITS` or `DOES NOT FIT` against the caps.
3. **Run** (paid): `FAL_KEY=… node fal.mjs run ../prompts/<round>.batch.json [--only id,id]`. It reads the balance before and after, appends to `manifest/ledger.json` and `manifest/assets.json`, and downloads to `assets/raw/<round>/`. Nothing is retried automatically.
4. **Check without spending:** `node fal.mjs ledger` (what has been committed so far); `FAL_KEY=… node fal.mjs balance` (read-only).
5. **Export into the app.** The export step (re-encode the raw 1184 × 880 JPEG at quality 78 and write it to `light.jpg` or `dark.jpg` in the plate's image set, then record it in `manifest/export.json`) is not in the scripts folder: there is no export
   script there, so it was done by a tool outside the folder, and this file cannot describe it beyond the result in `export.json`. A new plate is added by writing a file of the same name and pixel size into the existing `ts-plate-<weather>.imageset`, or
   by adding a new image set with the same `Contents.json` shape (a universal image, plus one with `appearances: luminosity: dark`).
6. **A new weather (a sixth page):** add the case to `TSWeather` (and its tint in `TSTokens.swift`), add its two entries to `DAY` and `NIGHT` in `plates.mjs`, generate, export, and add the drawn fallback colours in `TSPlateArt`.

Keep the style definition (§1) unchanged when adding a plate, or the family stops reading as one place. Stay inside the cap: the ledger already commits 0.15 of 1.00 USD.
