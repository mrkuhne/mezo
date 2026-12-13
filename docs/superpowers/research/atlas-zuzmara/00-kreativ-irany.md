# Atlas · Zúzmara — creative direction (the canon every page follows)

Experiment `mezo-r36n9.439`, branch `spike/atlas-zuzmara`, baseline `origin/main` `ebdd02570` (2026-12-13).
Reference: `kepek/referencia.png` (an icy blue-grey bento board). Owner liked all four of its traits (verbatim
labels): *Csempemozaik*, *Fehér és mélykék*, *Téli tájak ablakként*, *Finom műszerek*. Image budget 1.00 USD.

## 1. Reading the reference (what makes it work)

| Aspect | In the reference | What Atlas takes from it |
|---|---|---|
| Composition | a dense **bento mosaic**: tiles of 1×1, 2×1, 1×2 and 2×2 cells interlock on one grid; no column of identical cards | every main page is a **tile board on a 2-column grid** with a deliberate size rhythm; one large tile leads, small tiles follow |
| Hierarchy | value contrast, not colour: a few **deep slate-blue tiles** pull the eye out of many milk-white ones | **one slate ("Pala") tile per screen-height** = "look here first"; everything else milk ("Tej") |
| Colour | near-monochrome: ice white, frost grey, slate blue, a breath of steel; no saturated hue | one hue family (glacier blue) + neutrals; semantic colour only as tiny dots (good / watch) |
| Type | huge **thin numerals** (133, 1500), tiny labels, sentence-case titles | light-weight big numbers, small caps labels, short sentences; Atlas's interpretation in a quiet italic |
| Instruments | round **number coins** (4 · 7 · 14), a clock dial with ticks, hairline line charts, pill toggles | the coin is the signature unit (score, count, step); the tick dial for 0–100 gauges; hairline charts |
| Imagery | **winter landscapes as windows** inside tiles (mountain, pines) | each main page has **one window tile** with its own winter scene; never photos on numbers |
| Material | soft frosted surfaces, faint inner light, very small shadows | frost = surface, not decoration: tiles are flat-ish with a 1 px inner highlight; real blur only on floating chrome (header, bar, sheets) |
| Mood | calm, cold-clear, precise, quiet luxury | *"a clear winter morning — you see far"*: Atlas = clarity |

Not taken: the reference's random density (some tiles are noise), unreadable micro text, pure-white-on-white contrast.

## 2. Concept — "Zúzmara" (hoarfrost)

Hoarfrost makes the invisible structure of things visible. Atlas does the same with a life: **the board shows the
structure of your day as a frost-clear mosaic**; one dark tile says what matters now; a window tile shows the season
of the page; fine instruments carry the numbers. Daily-use rule: the board is calm (milk + thin type), the eye goes to
the one slate tile, then the hero numbers, then details.

## 3. Tokens (kit `ios/BoopKit/Sources/BoopDesign/Zuzmara/`, prefix `ZM`)

Colours are built for light and dark separately (dark is "polar night", not an inversion):

| Token | Light | Dark | Use |
|---|---|---|---|
| `ground` | `#E8EEF3` → `#DCE4EB` vertical | `#0B121A` → `#111B26` | page ground (gentle gradient) |
| `milk` (Tej tile) | `#F7FAFC` @ 92 % + 1 px white top highlight | `#17222E` + 1 px `#FFFFFF14` | default tile |
| `slate` (Pala tile) | `#2E4A63` → `#3D5F7D` | `#C9DCEB` → `#E6F0F7` (ice-lit) | the one focus tile |
| `ink` / `ink2` / `ink3` | `#132231` / `#4A5C6C` / `#7D8C99` | `#EEF4F8` / `#A9B8C5` / `#6F8090` | text |
| `onSlate` / `onSlate2` | `#F3F8FB` / `#B9CCDB` | `#12263A` / `#3E5870` | text on slate |
| `glacier` (accent) | `#4F86B3` | `#8DBBE0` | active tab, selected day, primary button, chart line |
| `frost` | `#C8D6E2` | `#2A3A4A` | tracks, hairlines, rest dots |
| `good` / `watch` | `#4E9A87` / `#C9825F` | `#7CC4B0` / `#E3A57F` | semantic dots and the gauge's band only |

Type (system, Dynamic Type relative): `numeral` = SF Pro Display `.light`, 44–64 pt (relative to `.largeTitle`),
monospaced digits; `title` = `.title2` semibold; `label` = `.caption2` semibold, tracking 1.4, uppercase;
`body` = `.subheadline`; `voice` = `.callout` New York italic — **only for Atlas's own interpretation** (one place per
tile at most). Wordmark "ATLAS" = `.caption` bold, tracking 4.

Spacing 4-pt scale: `xs 4 · s 8 · m 12 · l 16 · xl 24 · xxl 32`; board gap 10; page margin 16.
Radius: tile 22, small tile 18, coin = circle, pill = capsule, sheet 32. Elevation: tiles `y 1 r 2 @6 %`,
floating chrome `y 8 r 24 @14 %`. Touch targets ≥ 44 pt everywhere.

## 4. Components (the only vocabulary pages may use)

- `ZMBoard` — 2-column bento layout helper (`ZMRow` of `.full`, `.half`, `.wide/.narrow` 3:2 splits); folds to one
  column at accessibility Dynamic Type sizes.
- `ZMTile(style: .milk | .slate | .window(image), …)` — the surface; tappable variant with press scale 0.97 + haptic;
  `zoomID` for shared-element push.
- `ZMCoin(value, label, progress?, style)` — round number coin (the signature); `ZMDial` — tick dial 0–100 with band
  arc and a needle-free value in the centre; `ZMSpark` — hairline line chart with end dot; `ZMBars` — thin week bars;
  `ZMTicks` — tick progress row; `ZMPillToggle`; `ZMChip`.
- `ZMLabel` (uppercase micro label), `ZMNumeral` (animated thin numeral, `contentTransition(.numericText)`),
  `ZMVoice` (Atlas's italic sentence with the small Atlas mark).
- `ZMButton(.primary | .quiet | .onSlate)` capsule buttons; `ZMRowLink` (title · value · chevron) for lists that are
  genuinely lists.
- States: `ZMSkeletonTile` (frost shimmer, Reduce Motion = still), `ZMEmptyTile` (line drawing + one sentence + one
  action), `ZMErrorTile` (what happened + retry); offline = a small frost pill "nincs net" in the header.
- `ZMWindow` — window tile with a toned winter scene (asset, fallback: drawn vector ridge + gradient).

## 5. Chrome

**Shared header `ZMHeader`** (all five main pages, identical metrics): line 1 `ATLAS` wordmark · page name; right:
calendar coin (+ account coin on Ma, + page-specific control such as Edzés's gym settings — same coin style).
Line 2: the **shared week strip `ZMWeekStrip`** (Mon–Sun of the selected day, swipe = week, per-page marks given by
the page: Ma = brief score ring, Étel = food score ring, Napló = entry tick, Edzés = gym/sport dot, Test = weigh-in
tick). Line 3: date sentence ("Vasárnap, december 13." + "Vissza ma" pill on a past day). Scrolling compresses the
header into a 52 pt frosted bar "ATLAS · Ma · dec. 13." (spring, interruptible).
**Selected day is shared** (`ZMDay`, an `@Observable` injected by the shell): picking a day on one page moves every
page to it; each page maps it to its own existing day state and keeps its own rules (e.g. Ma/Napló/Test block future
days, Étel and Edzés allow the week ahead).

**Bottom navigation `ZMNavBar`** — one floating row: `[ Ma · Étel · Napló · Edzés · Test ]` milk pill (icon + tiny
label, active = glacier coin behind the icon, matched-geometry slide) · `Atlas` coin (slate, Atlas mark) · `+` coin.
Scroll down → the tab pill **folds left into the active tab's coin** (other icons fade + scale into it), the Atlas
coin **grows into a long "Kérdezd Atlastól" field** with a mic glyph, `+` stays. Scroll up, or tap the folded coin,
restores. Spring `response 0.38, damping 0.82`, interruptible, Reduce Motion = cross-fade. Pushed pages hide the bar
(edge swipe back kept).

## 6. Motion tokens (`ZMMotion`)

| Token | Value | Use |
|---|---|---|
| `tap` | `.snappy(duration: 0.14)` | press feedback, toggles |
| `component` | `.spring(response: 0.28, dampingFraction: 0.86)` | expand/collapse, tile state changes |
| `navigation` | `.spring(response: 0.38, dampingFraction: 0.82)` | bar morph, header compress, page swaps |
| `reveal` | `.easeOut(duration: 0.32)` + 40 ms stagger, max 6 items | first appearance of a board |
| `numeric` | `.smooth(duration: 0.45)` + `.numericText` | numbers changing |
| `chart` | `.easeInOut(duration: 0.6)` trim from 0 | sparks/dials drawing in |

Reduce Motion: every spring → `.easeInOut(0.2)` opacity, no stagger, no trim, shimmer still. Haptics: `.selection` on
tab/day change, `.success` on a save/tick, `.impact(.light)` on tile press.

## 7. Information architecture (glance → explore → deep) — see `03-funkcioterkep.md` for the full map

- **Ma** — *Mit kell ma tudnom?* Glance: slate tile with Atlas's message (forma headline + brief) + three coins
  (Terhelés · Regeneráció · Alvás). Explore: day tiles (Étel summary → Étel tab, Mozgás → Edzés, Egészség → Test),
  weekly card, Szokások, Rutin, Szakértők. Deep: timeline, score pages, yesterday review.
- **Étel** (new main tab; was the pushed Kaja room) — *Hogyan táplálkozom?* Glance: food score dial + kcal coin +
  macro ticks. Explore: quality/glucose pair, goals, net energy, day curve. Deep: factors, timeline grid, menu/list,
  search, meal pages (existing pages reused).
- **Napló** — *Hogyan vagyok?* Glance: the four check-ins as four coins with the open one in slate. Explore: averages,
  marks (víz/koffein/alkohol), journal. Deep: automatic numbers, A heted, check-in detail.
- **Edzés** — *Mit edzek, hogyan fejlődöm?* Glance: today's session slate tile with Start/Continue. Explore: mezociklus
  week bars, free workout/sport, the week's load coins. Deep: muscles board, Mezociklus page, player.
- **Test** — *Mit mond a testem?* Glance: health-watch dial (n/m normal) + off chips. Explore: sleep, weight, body
  data tiles. Deep: metric trend tiles per group.

## 8. Rules for implementers

1. Pages are fed **only** by the existing stores / models / actions (see `audit/0N-*.md` for each page's API);
   no new business logic, no invented numbers, nil stays "nincs adat".
2. Use only `ZM*` components and tokens; no `VK*` look pieces on a Zúzmara main page (deep pages keep theirs).
3. Every existing control of the page stays reachable with ≤ the same number of taps (audit interaction tables).
4. Hungarian copy, never emoji, never "Mezo" / "Boop" in a visible string on Zúzmara surfaces (say **Atlas**).
5. VoiceOver label on every control; Dynamic Type up to accessibility sizes (board folds to one column);
   44 pt targets; Reduce Motion respected.
6. Look switch: `ZMLook.isOn` (launch `-look zuzmara`, or the toggle in the account sheet). Off = the app as on main.
