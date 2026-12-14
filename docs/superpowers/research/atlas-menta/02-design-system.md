# Atlas — Menta: the design system

Concept, reference reading and page compositions: [`01-brief.md`](01-brief.md). This file is the system itself.
Code: `ios/Boop/Menta/Kit/` (in the app target, prefix `MT`). Live catalogue: launch with `-preview shell -mentaKit YES`
(the Ma tab shows every component composed). Everything below exists in code; nothing is aspirational.

## 1. Philosophy in one paragraph

**The thing is the hero; the interface steps back.** Colour lives only in the objects (56 generated cut-outs) and in
the meaning of a number; the UI is ink, milk and one bottle green. Every block answers one question and ends in one
obvious action. Numbers speak in the „price-tag" voice — the value, what it was compared with, and the difference —
because a value alone does not say whether it is good. Light and dark are the same stall at two times of day, not an
inversion: morning milk on mint and peach, then smoked milk on pine with an ember warm end.

## 2. Colour (`MT`, dynamic light / dark)

| Role | Light | Dark | Use |
|---|---|---|---|
| Ground mint → mid → warm | `#D9F0E3` → `#F2F8F3` → per page | `#0A1511` → `#0E1B16` → ember | `MTGround(tone:)`; the warm end is the page's (`MTTone`: Ma peach, Étel apricot, Napló lilac-cream, Edzés sage, Test sky) |
| Milk / strong / edge | white 64 % / 88 % / 92 % | white 6.5 % / 11 % / 13 % | slabs, tiles, edges (`mtMilk`) |
| Ink 1 / 2 / 3 | `#10241C` / `#3F534A` / `#5D7067` | `#EEF6F1` / `#B6C8BF` / `#8EA298` | text levels; ink 3 still AA on milk |
| Leaf (the one green) | `#1F7A55`, text `#186B49` | `#23855C`, text `#66DBA7` | primary pill, done, good, selected day |
| Peach | `#F29A6B`, text `#A8491F` | `#F5A679`, text `#F8B893` | load, warmth, over-target |
| Sun / Berry / Sky / Plum | caution / error / sleep & water / evening & reflection | brighter in dark | **meaning only, never decoration** (`MTInk`) |

Every tint has a `*Text` token for AA text on its soft ground, so a chip is readable in both schemes.

## 3. Type

Outfit (display, numbers; bundled, variable) + Manrope (text; bundled, variable), both scaling with Dynamic Type
through `relativeTo:`. Semantic sizes: `hero` 34 · `title` 26 · `head` 20 · `sub` 17 · `price` 44 / `priceSmall` 28 ·
`num` 20 · `body` 15 · `bodyStrong` · `label` 13 · `caption` 12 · `over` 11 (tracked capitals). Numbers are monospaced
digits and roll (`.numericText()`). The two-tone headline: lead in leaf text, verdict in ink (`MTHero`).

## 4. Space, shape, depth

Spacing `s1…s10` = 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 · 64; page margin 20; bottom room for the bar 132.
Radii: chip 12 · tile 20 · card 28 · hero 36, all continuous. Depth has exactly three levels: the ground; a milk slab
(lit 1 pt edge + one soft drop, `mtMilk`); the floating frost of the bar and the compact header (`mtFrost`, the only
blur). Objects sit above all three with their own contact shadow. No nested slabs.

## 5. Motion (`MTMotion`) — first-class, interruptible, cheap

| Token | Value | Used for |
|---|---|---|
| `micro`, `press` | 140 ms ease-out | press dip (0.97), chips, toggles |
| `component` | spring 0.30 s / 0.84 | state swaps, folds, the selected-day capsule, skeleton → content |
| `nav` | spring 0.40 s / 0.86 | bar fold / unfold, week change, tab change, scroll-to-top |
| `pop` | spring 0.28 s / 0.56 | the coin's „megvan" flip only (the one bouncy thing) |
| `draw` | 0.7 s | rings, bars and sparks drawing once on first appearance |
| `calm` | 0.18 s fade | everything under Reduce Motion |
| `stagger` | 45 ms | blocks entering (`mtAppear(index)`), once per page life |

Springs everywhere so a gesture can catch and reverse any movement. Shared elements: the selected-day capsule
(`matchedGeometryEffect`), the bar's tabs ↔ active-tab coin and Atlas coin ↔ „Kérdezd Atlastól" field (five ids in one
namespace), card → page zooms (system zoom transition, swipe-back intact). Nothing loops; nothing moves while reading.
Haptics only through `MTHaptic` (tick, select, thud, done, warn).

## 6. Navigation system

- **Header (owner rule 2026-12-13):** one short row — ATLAS wordmark · the page's own control · „vissza mára" (only
  when another day is picked) · calendar · settings — and the week strip right under it. No page title, no date line,
  also after scrolling (the row floats as a frosted capsule; the wordmark scrolls back to the top). VoiceOver hears
  „Atlas, <oldal>" on the wordmark.
- **Shared day:** `MentaDay` — one selected day for all five pages; the strip (tap a day, swipe a week), the calendar
  sheet (month grid, page marks as dots) and „vissza mára" write it; pages that cannot show a future day ignore it.
- **Bottom bar:** five equal tabs (Ma · Étel · Napló · Edzés · Test) in one pill, the Atlas coin, the green „+". On
  scroll down it folds in one spring: the tabs collapse into the active tab's coin on the left, the Atlas coin grows
  into the „Kérdezd Atlastól" field with the mic, „+" stays. Scrolling up, reaching the top or tapping the coin opens it.
  Hidden on pushed pages (they have their own back).
- **Depth:** main page (Glance + Explore) → pushed page (`MTDetailPage`, zoom from its card) → sheet (`MTSheetFrame`).

## 7. Components (`ios/Boop/Menta/Kit/`)

Surfaces: `MTGround`, `mtMilk`, `mtTint`, `mtFrost`, `MTObject`, `MTObjectSlab`, `MTTile`. Controls: `MTPill`
(primary / soft / quiet; one primary per screenful), `MTCoin`, `MTRoundButton`, `MTChip`, `MTSectionHead`, `MTStepper`,
`MTSegment`, `MTRow`, `MTRule`, `MTAtlasMark`, `MTWordmark`. Data: `MTPriceTag`, `MTDelta`, `MTRing`, `MTBar`,
`MTSpark`, `MTColumns`, `MTLedger`, `MTAtlasNote`. Composition: `MTHero`, `MTProductCard`, `MTRail`, `MTMetricTile`,
`MTFold`. Frame: `MTPage`, `MTDetailPage`, `MTSheetFrame` + `mtSheet()`, `MTHeader`, `MTHeaderRow`, `MTWeekStrip`,
`MTCompactHeader`, `MTCalendarSheet`, `MTNavBar`, `MTBarFloor`. States: `MTBone`, `MTSkeletonSlab`, `MTEmpty`,
`MTProblem` (error / offline / notice).

Rules: a rail is never inside a slab; an AI sentence is always an `MTAtlasNote` (eyebrow = kind, „Miért?" door,
`sample` chip „például" for design previews only); nil is a dash, never 0; every control ≥ 44 pt with a Hungarian label.

## 8. Illustration system — the objects

56 hyperreal cut-out objects (`ios/Boop/Menta/MentaArt.xcassets`, `mt-<name>`, 512 px PNG with alpha, scale 2x):
one style prompt for all (soft studio daylight from the upper left, pale grey-blue backdrop removed, palette sage /
mint / peach / cream / natural wood, no text, no logo, no people). Three figurines for the body (`figure-m`,
`figure-f`, matte sage clay without facial features; `figure-n`, a wooden mannequin) chosen **only** from the profile's
recorded sex (`MTArt.figure(sex:)`), never from a name or photo; they are never a muscle map or a medical picture.
A meal photo the person took always replaces an object.

Pipeline (`docs/superpowers/research/atlas-menta/lab/`): `fal.mjs` (budget-capped runner: plan → run → ledger),
`lift.swift` (on-device subject lifting with Apple Vision → cropped alpha PNG), prompts in `prompts/*.batch.json`,
per-asset manifest (prompt, seed, model, size, cost) in `manifest/assets.json`, spend in `manifest/ledger.json`.

| Batch | Images | Model / size | Cost |
|---|---|---|---|
| kor-0 (sample family, judged before the rest) | 8 | FLUX klein text-to-image, 1024² | $0.072 |
| kor-1 (45 objects + 3 figurines at 768×1152) | 48 | same | $0.432 |
| **Total** (owner's cap: $1.00) | **56** | | **$0.504** |

Fallback: every place an object stands also reads without it (text keeps clear of it; VoiceOver hides it).

## 9. Data visualisation

Ring (one share of a whole, drawn once), bar with an optional target band (`MTBar`, `MentaMaBand`), spark (a trend
with gaps kept as gaps), columns (a week; the selected column is leaf), ledger (adding up to one bold total). Colour by
meaning only; the value is always also in text; charts are hidden from VoiceOver behind a spoken sentence.

## 9a. Show, don't write (owner, 2026-12-14)

> „tüntessük el a szövegeket, amiket fölöslegesen írunk, ahol lehet vizuálisan gauge, progress, szín mondjuk el az
> érték irányát, mércéjét. meg ha valami egyértelmű nem kell kiírni, lehet gombokat használni pl mentés helyett pipa"

On the five main pages (and the save buttons of their sheets):

| Instead of | Menta shows | Kit |
|---|---|---|
| a word that judges a value („jó formában”, „Normál”, „Sávban”, „Magas”) | the value on its scale with the usual / target zone marked; the fill's colour says below (sky) · inside (leaf) · over (peach) | `MTGauge`, the Ma score band |
| „még 580”, „Még 2,1 kg a célig”, „4 hátra” | progress toward the goal | `MTGauge`, segments, `MTRing` |
| a state word („kimaradt”, „tervben”, „Kész”) | a small mark in the state's tone | `MTStateMark` |
| „terem 100 % · sport 0 %” under every bar | one split bar per row, the legend once per card | `MTSplitBar` |
| a delta in words („−0,3/hét”, „új alap: 2183 kcal”) | an arrow and a bare number; the new value in the price tag | `MTChip(symbol:)`, `MTPriceTag` |
| „Mentés”, „Írok egy sort”, „Másik nap”, „Beszéljük meg”, „Igen / Nem” | check, pencil, calendar, chat bubble, check / cross | `MTIconPill`, `MTRoundButton`, `MTCoin` |
| subtitles that explain a block („koppints egy napra…”), a date line the strip already shows | nothing | — |

What stays written: section and tile names, numbers and units, what the person must read or answer (a question, a
meal, an exercise, a time), the hero's two-tone sentence, and the empty / error / offline words. Every removed word
moves into the replacing view's VoiceOver label, so nothing is lost for the screen reader. A gauge only uses a band the
model already has; the kit never invents a target.

## 10. Light and dark

Both come from the same tokens (`MT.dyn(light, dark)`), checked on every page. Dark is not inverted: the milk becomes
smoke (6–13 % white), the leaf brightens for text (`#66DBA7`), the ground's warm end turns to ember, object shadows
deepen. The whole app follows `-boop.appearance light|dark` / the system setting through the existing `vkScheme()`.
