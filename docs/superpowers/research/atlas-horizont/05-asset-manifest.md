# ATLAS · Horizont — asset audit, manifest and cost log

Budget (owner, 2026-12-13): **at most 1.00 USD** of new image generation. Hard cap in `creative-lab/scripts/fal.mjs`
(`TOTAL_CAP = 1.0`, target 0.95). Ledger: `creative-lab/manifest/ledger.json`. Prompts never carry a product,
person or project name, nor any personal or health data.

## 1. Audit — where the pages need art

| Slot | Page | Needed | Today (no image) |
|---|---|---|---|
| World painting | Ma, Étel, Napló, Edzés, Test heroes | 5 | `HZDrawnSky` — each world's skyline drawn in code (`media/drawn-skies.png`) |
| Vignette | insight cards, empty states | 6 | the card works without one; the empty state shows the drawn glyph |
| Figure | Test hero | 3 (male, female, neutral) | the hero shows the nebula and the ring only |
| Existing 3D objects (moon cloud, clipboard, target) | scenes kept from main | reused | — |

## 2. Manifest (planned; status updates when generated)

Style suffix for every job: cinematic sci-fi matte painting, lavender/violet sky with amber/coral horizon, soft
volumetric light, no people, no text, no logos.

| Asset id | Use | Model | Size | Seed | Est. cost | Fallback | Status |
|---|---|---|---|---|---|---|---|
| `hz-world-ma` | Ma hero — Kristályváros | FLUX 3.1 | 1024×1152 | 7 | 0.030 | drawn spires | batch hz-0 (sample) |
| `hz-world-etel` | Étel hero — Kertkupola | FLUX 3.1 fast | 1024×1152 | 7 | 0.015 | drawn dome | batch hz-0 (sample) |
| `hz-vig-kupola` | Étel insight / empty | FLUX 3.1 fast | 768×768 | 7 | 0.015 | glyph | batch hz-0 (sample) |
| `hz-world-naplo` | Napló hero — Csillagvizsgáló | FLUX 3.1 | 1024×1152 | 7 | 0.030 | drawn observatory | batch hz-1 |
| `hz-world-edzes` | Edzés hero — Gerinc | FLUX 3.1 | 1024×1152 | 7 | 0.030 | drawn ridge | batch hz-1 |
| `hz-world-test` | Test hero — Köd | FLUX 3.1 | 1024×1152 | 7 | 0.030 | drawn nebula | batch hz-1 |
| `hz-vig-hold`, `-csucs`, `-varos`, `-erdo`, `-bolygo` | insight cards, empty states | FLUX 3.1 fast | 768×768 | 7 | 5 × 0.015 | glyph | batch hz-1 |
| `hz-figure-m`, `-f`, `-n` | Test hero figure by profile sex (neutral when unknown) | FLUX 3.1 fast | 768×1152 | 7 | 3 × 0.015 | no figure | batch hz-1 |

Totals: sample round hz-0 **0.06 USD**, second round hz-1 **0.21 USD** → **0.27 USD** planned of 1.00.
The rest stays as a reserve for one corrective round after the owner sees the sample.

## 3. Cost log

| Date | Round | Spent | Running total | Note |
|---|---|---|---|---|
| 2026-12-13 | — | 0.00 | 0.00 | The first price check was stopped by the machine's safety check (the key lives in another project's settings); nothing was spent. It waits for the owner's permission. |
