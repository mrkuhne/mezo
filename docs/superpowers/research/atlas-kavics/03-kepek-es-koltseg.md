# ATLAS · Kavics — artwork, asset manifest and generation cost

> Part of the Kavics experiment (`design/atlas-kavics`, issue `mezo-r36n9.435`).
> Machine-readable: [`assets/manifest.json`](assets/manifest.json) (every prompt, model, seed, size, use, fallback)
> and [`assets/ledger.json`](assets/ledger.json) (every request, price, running total, kept or discarded).

## 1. Art direction

One object per page head, nothing else decorative. A matte, unglazed, warm-ivory ceramic object (or a smooth river
stone) with a single muted sage sprig, soft daylight from the top left, a short soft contact shadow. The family
reads as one photo session: same material, same light, same palette (ivory `#F4EFE8`, sand `#C9BDAF`, sage
`#6B7F6E` in the leaves only). It brings the reference's "one natural object" warmth into a dense app without
competing with data: the object never carries information, so it is hidden from VoiceOver and every screen is
complete without it.

Everything that carries meaning is **native vector**: the five tab glyphs (`KVGlyph`, drawn on a 24-unit box),
the Atlas pebble mark, rings, tracks, pills, sparklines, mini bars, the muscle body map (the existing verified
`VKMuscleMark`, tinted clay). Vector beats a picture there: it scales with Dynamic Type, follows light / dark and
the hue, and costs nothing.

| Asset | Object | Where |
|---|---|---|
| `kv-hero-ma` | two stacked pebbles, sprig | Ma hero (Atlas's daily message), design gallery |
| `kv-hero-etel` | shallow ceramic bowl with a sprig | Étel hero (day score) |
| `kv-hero-naplo` | linen-bound notebook, pebble, sprig | Napló hero (the four check-ins) |
| `kv-hero-edzes` | ceramic kettlebell, sprig | Edzés hero (today's workout) |
| `kv-hero-test` | heart-shaped stone, sprig | Test hero (health watch) |
| `kv-hero-alvas` | ceramic crescent moon on a pebble | Test → Alvás scene card |
| `kv-ures` | one pebble with a green sprout | empty states |

Contact sheets: [`assets/kontakt-vilagos.jpg`](assets/kontakt-vilagos.jpg) (on ivory) ·
[`assets/kontakt-sotet.jpg`](assets/kontakt-sotet.jpg) (on dark moss). In dark mode the app lowers the
picture's brightness by 0.14 and saturation by 10 % so the ceramic sits back on the charcoal ground.

## 2. Pipeline

1. Price and request format checked on fal's own model page before any spend (`fal-ai/flux/dev`, 0.025 USD per
   megapixel, 1000 × 1000 = exactly 1 MP per request; 28 steps, guidance 3.5, a fixed seed per picture).
2. Sample round first (Ma and Edzés), family checked by eye, then the rest with the same shared style sentence.
3. Local, free cut-out with Apple Vision (`VNGenerateForegroundInstanceMaskRequest`) —
   [`assets/kivagas.swift`](assets/kivagas.swift); cropped to the object with ~6 % padding; checked on ivory and on
   dark moss for fringes.
4. Exported as RGBA PNG at 640–720 px on the long side (≤ 350 KB each) into
   `ios/Boop/Kavics/KavicsArt.xcassets`; the kept originals as JPG in `assets/eredeti/`.

The API key was loaded into the environment inside the calling command only; it was never printed or written.
Prompts carry no person, product, brand or health data, and no human figure.

## 3. Cost

| | |
|---|---|
| Owner's limit | **1.00 USD** („legfeljebb 1 usd”) |
| Hard cap used by the generator | 0.85 USD, at most 30 requests |
| Requests sent | 17 (7 kept, 10 discarded) |
| **Spent** | **0.425 USD** |

## 4. Honest quality notes

- **Good:** Ma (pebbles) and Test (heart stone) — exactly the brief.
- **Weaker:** Edzés — the kettlebell came out slightly glossy and a small stone sits beside it (three more tries
  kept a stone or more gloss); Napló — a second pebble on the floor and a wide, flat composition (720 × 370);
  Étel — a small stone inside the bowl; Alvás — the moon rests on a pebble. They stay within the family and read
  well at hero size, but a second, paid round with a stricter "single object" prompt (or an image-to-image pass)
  would clean them up — about 0.10–0.20 USD more.
- Cut-out edges are slightly soft and a touch lighter on the dark ground (visible only when zoomed in).
- **Human figures:** none are depicted, so the male / female variant rule (brief §20–21) has nothing to apply to.
  The one body drawing in the experiment is the existing neutral muscle map, which carries no sex; choosing a
  depiction from profile data or an explicit preference stays the existing rule for any future figure.

## 5. Fallback

`KVHeroArt(name:)` draws the vector `KVPebbleStack` (three pebbles and a sprig in the page's hue) when a picture is
missing, so no screen depends on the catalog.
