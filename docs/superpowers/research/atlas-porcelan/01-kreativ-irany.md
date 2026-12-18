# ATLAS · Porcelán — creative direction (the single source for every page and agent)

Experiment issue `mezo-r36n9.438`, branch `spike/atlas-porcelan`, baseline `origin/main ebdd02570`.
Owner answers 2026-12-13: fal.ai budget **max 2 USD**; **3D objects yes, no permanent mascot figure**; a human
form only where the body is the subject (Test, Edzés), male + female pair.

## 1. The reference, read

A soft-3D healthcare UI kit: mint → peach pastel ground, milky rounded tiles, one saturated teal for every action,
clay-like 3D objects (heart, pills, a figure on a plinth), a hero object inside a progress ring.

What makes it work (and what we take):

1. **Two temperatures** — cool mint against warm peach: clinical freshness plus human warmth.
2. **Tactility** — thick milky tiles, soft double shadows, clay objects: everything looks touchable. Depth is
   physical (raised / pressed in), not blur.
3. **One action colour** — the teal pill, the selected chip, the round button: actions are found at a glance.
4. **Object + ring hero** — the measurement wraps around the thing it measures.
5. **The plinth** — the most important thing literally stands on a pedestal.
6. Round geometry, airy density, small quiet labels and big numbers.

What we leave: the mascot (owner), the "everything is an identical white card" dashboard, the stock icon set, the
centre-FAB tab bar (ATLAS needs five tabs + AI + "+").

## 2. The Porcelán idea

**"Your body's data as cared-for objects on a calm porcelain table."** Cool mint where you are rested and done,
warm peach where there is load, energy or a need, and one deep teal that always means *do this*.

### The grammar (binding rules)

1. **Raised = tappable · pressed-in = read-only · flat = text.** A raised tile (`PCTile`) always opens or does
   something. A well (`PCWell`, pressed into the ground) holds a reading you can only look at. Never a raised tile
   that does nothing; never a tappable well.
2. **One hero per page, on the plinth.** Top of every main page: the page's 3D object (or its gauge), one verdict
   sentence, at most one primary action. Everything else is quieter.
3. **Teal is action and selection, nothing else.** Data never uses the action teal as a fill. Data hues are their
   own softer pairs (below).
4. **Temperature means something.** Warm (peach → coral) = load, effort, energy in, "needs you". Cool (mint →
   aqua) = recovery, rest, done, in range. Each page's ground leans: Ma balanced (and follows the day: more mint
   when recovered, more peach when loaded), Étel warm, Napló pale and even, Edzés warmest, Test coolest.
5. **Shelves over cards.** A list is open rows with hairlines on one tray, never a stack of little cards, never a
   card in a card. A swipeable row of tiles floats free with its page dots under it (owner rule, forever).
6. **Atlas speaks in its own surface** — the *Atlas-megjegyzés* (`PCAtlasNote`): a pearl ribbon with the Atlas
   mark, used wherever intelligence shows up outside the chat (Ma verdict, a discovery on a chart, a "miért?").
7. Never emoji. The visible name is **ATLAS** (the companion is "Atlas"); never "Boop" or "Mezo" in a new string.

### Three depths per page (Glance → Explore → Deep dive)

- **Glance** (first screen, no scroll): header + plinth hero + verdict + the one action.
- **Explore** (scroll): 3–5 groups, each one idea: a tile row, a shelf, a chart with its Atlas note.
- **Deep dive**: pushed pages and sheets (existing implementations unless redesigned).

> **Round 7 (2026-12-17) overrides the colours and artwork below:** one shared ground, five matched area hues, one
> coloured scene card per page with the character. See [`06-karakter-es-szinek.md`](06-karakter-es-szinek.md).

## 3. Tokens (kit: `ios/BoopKit/Sources/BoopDesign/Porcelan/`)

Colours — light · dark ("éji porcelán": deep teal ink, never black):

| Token | Light | Dark | Use |
|---|---|---|---|
| `ground` | #F3F7F6 | #0F1D1E | page base |
| `washCool` | #CFEDE6 | #12403D | mint wash (top-left blob) |
| `washWarm` | #FBD9C6 | #3A2620 | peach wash (bottom-right blob) |
| `tile` | #FFFFFF | #1A2C2D | raised tile |
| `well` | #E9F0EE | #0B1617 | pressed-in well |
| `ink` | #10302E | #EAF4F2 | text, primary |
| `ink2` | #48625F | #A9BFBC | text, secondary |
| `ink3` | #667D7A | #7F9794 | labels (AA on tile) |
| `action` | #0B857F | #2CC5B6 | buttons, selection (white ink on it in light, #06201E in dark) |
| `actionGlow` | #19B3A6 | #5FE0D2 | top of the action gradient |
| `warm` / `warmDeep` | #F7B79A / #B4472A | #FF9A7A / #FFB59C | warm signal / its text |
| `cool` / `coolDeep` | #7FD3C5 / #0B6F63 | #8FE0D0 / #A6ECDF | cool signal / its text |
| `coral` | #EE7D5B | #FF8A68 | attention |
| data: `recovery` | #2FB89A | #4FD6B8 | regeneráció |
| data: `load` | #F08A5D | #FF9E73 | terhelés |
| data: `sleep` | #7C8FE0 | #9AA9F2 | alvás |
| data: `protein` / `carbs` / `fat` | #E86E8A / #F2B441 / #6BA8F0 | lighter pairs | macros |
| `better` / `worse` | #1F9D6B / #D9534A | #45C990 / #FF7B70 | trends |

Shape: tile radius 28, well 20, small 14, chips and buttons are capsules. Spacing on a 4-pt grid (4 · 8 · 12 · 16 ·
20 · 24 · 32); page margin 20; group gap 28; tile padding 18.

Elevation: flat · raised (ambient y8 blur24 + contact y1 blur2, teal-grey not black) · floating (bar, sheets) ·
pressed-in (inner top shade + bottom light).

Type: **Outfit** (bundled) for the wordmark, display and every number; SF Pro for running text; labels 12 semibold
with +0.6 tracking. Hero number 56–64, page title 28, group title 20, body 15–17. Dynamic Type everywhere
(`relativeTo:`), layouts reflow at accessibility sizes.

Motion tokens (`PCMotion`): `micro` 0.14 s snappy (press, toggle) · `component` 0.26 s smooth spring (expand, value
change) · `navigate` 0.36 s spring (tab change, bar morph, zoom) · `settle` spring(response 0.5, damping 0.82) for
gestures that keep their velocity. Reduce Motion: cross-fades only, no travel, no scale.

## 4. The frame

- **Header (`PCHeader`)**, same on all five pages — **one short row** (owner, 2026-12-13: „A header legyen nagyon
  rövid egy sor kb app név naptár ikon és beállítások és egyből jöjjön alatta a tartalom vagy nap választó"):
  `ATLAS` wordmark · (on a past day a small „Ma" chip) · a slot for one page control · calendar · settings. **No page
  title, no date or subtitle line — not even on scroll.** The row is pinned; once content runs under it a porcelain
  shelf (the page's ground, fading at its lower edge) appears behind it. Right under it: the shared **week strip
  (`PCWeekStrip`)** with page-specific marks, or the content. (The first draft had a large page name and a date line,
  and a condensed bar with the page name on scroll; both were removed by this decision.)
- **One selected day for the whole app** (`PCChromeState.day`, nil = today, shared across tabs); the „Ma" chip
  appears whenever a past day is shown and returns every page to today.
- **Bottom navigation (`PCNavBar`)**: one floating porcelain bar with the five tabs; left of nothing, right of it
  the **Atlas AI entry** (pearl orb) and the **"+"** (teal). On scroll down: the five tabs fold into the active
  tab's icon (left), the Atlas entry stretches into the **"Kérdezd Atlastól"** field with the microphone, "+" stays.
  Scroll up, or a tap on the folded icon, opens it again. The morph is one interruptible spring driven by a single
  progress value.
- Pushed pages hide the bar and keep swipe-back; cards zoom into their pages (the existing zoom scope).

## 5. Page roles and compositions

| Page | Role | Hero (Glance) | Explore |
|---|---|---|---|
| **Ma** | What do I need to know today? | three readings as porcelain dials around the day object + Atlas verdict | today's plan shelf, food/sport/health tiles, habits, timeline |
| **Étel** | How do I eat, and how does it fit my life? | the plate: energy ring + three macro arcs | meals shelf, capture actions, quality, week, recipes/pantry doors |
| **Napló** | How am I, what happened? | today's mood/energy reading + check-in action | day entries shelf, days list, marks, weekly review door |
| **Edzés** | What do I train, how do I progress? | today's session on the plinth + Start | week plan strip, muscles (figure), block, records, sport |
| **Test** | What do my body's data say? | the figure (male/female) + weight trend | vitals wells, sleep, measurements, goals doors |

Representative redesigned details: Ma → score detail; Étel → water quick-log (data entry); Napló → day detail;
Edzés → week plan; Test → weight trend. Everything else opens the existing implementation.

## 6. Assets

Soft-3D objects, one family: matte ceramic with a glazed highlight, mint/teal + peach palette, soft top-left key
light, three-quarter view, transparent background, no text. Generated with fal.ai within 2 USD; manifest and
ledger in `docs/superpowers/research/atlas-porcelan/assets/`. Icons are SF Symbols in one weight (rounded,
semibold) inside round wells — native, not generated. Charts, rings and the figure's functional muscle map stay
native vector (an AI picture is never a data source).
