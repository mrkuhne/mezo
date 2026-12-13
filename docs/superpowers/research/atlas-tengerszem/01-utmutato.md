# ATLAS · Tengerszem — creative direction and build guide

Design experiment `mezo-r36n9.432`, branch `spike/atlas-tengerszem`, cut from `main` `ebdd02570`. One of several
parallel, isolated look experiments. This file is the single creative direction every page builder follows; the
function inventories it relies on are in `audit/` next to it.

## 1. The reference, and what we take from it

The reference is a meditation UI kit: a misty mountain lake photographed at dawn, with frosted glass panes
floating over it, a five-colour palette (sage, sky, deep slate, fog white, blush), a sturdy sans paired with one
italic serif flourish, thin line icons, rounded everything.

What makes it work, and what we keep:

| In the reference | Why it works | In Tengerszem |
|---|---|---|
| The fog photograph carries all the colour | The interface can stay nearly monochrome and still feel rich | A **mist plate** tops every main page; below it the page is calm ground |
| One calm accent (sage), one warm counter-accent (blush) | Clear meaning: act vs. look here | Sage = the only action colour; blush = attention, never alarm red |
| Glass panes with a light rim | Depth without shadows | **Glass only for what floats**: header, bottom bar, hero pane, sheets |
| Sans + one italic serif | Character with very little | Italic serif page names; **serif = Atlas's interpretation, sans = evidence** |
| Low contrast everywhere | Calm — but weak for health data | We raise it: facts are slate ink on solid ground, AA or better |

What we do **not** copy: glass around every component (the brief warns against excessive glassmorphism, and
health numbers need contrast), stock illustration cards, and the kit's own name, layout and pictures.

## 2. The idea

**Tengerszem** is the Hungarian word for a mountain tarn — literally "eye of the sea". Atlas is the still lake in
which your day's landscape is reflected: it does not shout numbers, it shows you the shape of things.

Four signatures make the app recognisable with the logo covered:

1. **The horizon.** Every main page opens on the plate: ridges fading into fog over a lake, the sun where the
   hour puts it, a different weather per page. Scroll and the plate drifts up into fog while a compact glass
   header condenses out of it.
2. **Data as landscape.** A series is a ridge line with fog under it (`TSRidge`); the usual range is a band of
   mist; daily values are thin stones (`TSBars`). Where a page has a week of data, that series also shapes the
   plate's nearest ridge — the week you lived is the skyline.
3. **The tarn gauge.** A score is a lake seen from above (`TSDepthGauge`): fine depth contours as the scale and
   a pool that grows toward the shore with the value. It replaces the ring gauge everywhere.
4. **Pebbles and the waterline.** Discrete things (days, icon buttons, the active tab, icon grounds) are lake
   pebbles (`TSPebble`); sections on the open ground are separated by a waterline (`TSWaterline`), not boxed.

## 3. Rules every page obeys

- **One job per page**, answered in the first screen (the glance layer), in this order: Atlas's one sentence
  (serif) → the one gauge or number → the one action. Everything else is below the lake.
- **Three depths.** *Glance* sits in a mist pane over the plate. *Explore* sits on the open ground under serif
  section heads. *Deep dive* is one tap away: an expandable block or the existing sub-page.
- **Cards are a tool.** Use the solid shore card (`TSCard`) only to hold a group of facts that belong together
  or a thing that opens. Never a card inside a card. Never a carousel inside a card. Prefer open sections with
  a `TSSectionHead` and a waterline.
- **Colour.** Sage for actions and "done"; the page's weather tint for its charts; blush for "look at this";
  macro and score hues keep their data meaning but are drawn in the Tengerszem palette (protein = blush,
  carbs = sand, fat = sky).
- **Type.** `TSType` only. Page names italic serif; Atlas's sentences serif; facts sans with monospaced digits;
  labels tracked caps (`.tsEyebrow()`). No fixed font sizes except the hero number and bar labels; every text
  must survive the largest Dynamic Type (stack horizontally-arranged facts vertically at accessibility sizes).
- **Icons.** SF Symbols, outline, light/regular weight (the reference's thin line set). No filled symbols except
  a check mark. No emoji. The name on screen is **Atlas**, never Boop or Mezo.
- **Touch.** 44 × 44 pt at least; one primary button per screen region; destructive or state-changing actions
  never hide behind an unlabeled icon.
- **States.** Loading = `TSSkeleton` (fog drifting over bones) only when nothing is cached; empty = `TSEmpty`;
  problem = `TSProblem` with Újra; stale/offline = a quiet line under the header. The same family on every page.
- **Motion.** `TSMotion` only (micro 140 ms · component spring 300 ms · nav spring 400 ms · fog 450 ms · draw
  800 ms). Numbers use `.contentTransition(.numericText())`; gauges settle with a damped spring; ridges draw in
  once; a saved or completed thing gets the water ripple (`.tsRipple`). Every animation has a Reduce Motion
  answer (cross-fade or none). Nothing decorative runs while scrolling.
- **Parity is the entry ticket.** Every data field, unit, computed value, control, route, conditional block and
  state of the existing page stays reachable. Hosts keep their state, loaders and presentations; a face only
  draws. No business logic is copied into a face.

## 4. How it is built: host and face

Each main page keeps its existing **host** view (state, `.task` loaders, sheets, covers, navigation
destinations). When `TSLook.on`, the host draws a **Tengerszem face** instead of its old body. The face is an
`extension` of the host (or a pure view fed the host's model) in `ios/Boop/Tengerszem/`, built from the kit in
`ios/BoopKit/Sources/BoopDesign/Tengerszem/`.

| Page | Host (unchanged logic) | Face |
|---|---|---|
| Ma | `Ma/MaPage.swift` `MaPage` | `Tengerszem/TSMaFace.swift` |
| Étel | `Kaja/KajaPage.swift` `KajaRoot` / `KajaPage` | `Tengerszem/TSEtelFace.swift` |
| Napló | `Naplo/NaploPage.swift` `NaploPage` | `Tengerszem/TSNaploFace.swift` |
| Edzés | `Edzes/…` `EdzesRoom.vilagosFace` → `EdzesFulView(model:actions:)` | `Tengerszem/TSEdzesFace.swift` |
| Test | `Test/TestPage.swift` `TestTab` / `TestPage` | `Tengerszem/TSTestFace.swift` |

The shell is `Tengerszem/TSShell.swift` (five tabs, the same `ShellPage` stack and routing as `VilagosShell`).
The selected day is shared: `TSDay.shared` (`Tengerszem/TSDay.swift`); the header (`TSMainHeader`) writes it and
each host follows it with its own existing day-change function.

A face is always a `TSPage` (the scaffold owns the plate, the scroll, the compact header and the bar folding):

```swift
TSPage(weather: .ma, title: "Ma", compactDate: TSDay.shared.compact, onCompactDate: { calendarOpen = true },
       profile: weekSeries, hour: TSDay.shared.plateHour, refresh: nil) {
    TSMainHeader(tab: .ma, marks: marks, markHint: "…", onCalendar: { calendarOpen = true })
} content: {
    VStack(alignment: .leading, spacing: TS.gapL) { glance; explore…; deep… }
        .padding(.horizontal, TS.margin)
        .padding(.top, TS.gap)
}
```

## 5. The kit (cheat sheet)

Tokens — `TS.ground / shore / well / hairline / track`, `TS.ink / ink2 / ink3`, `TS.sage / sageText / sageSoft /
onSage`, `TS.sky / skyText`, `TS.blush / blushText`, `TS.sand / sandText`, `TS.slate`, `TS.margin 20 / gap 16 /
gapL 28 / rChip 12 / rInner 16 / rCard 26 / rSheet 34 / touch 44`; `TSWeather` (`.tint`, `.tintText`);
`TSMotion`; `TSType`.

Shapes — `TSPebble(seed:)`, `TSContour(inset:seed:)`, `TSAtlasMark(size:color:)`, `TSWaterline()`,
`TSLevel(_ value, tint:, mark:, height:)`.

Surfaces and controls — `.tsMist(in:strong:)`, `.tsShore(radius:)`, `TSCard { }`, `TSMistPane { }`,
`TSButton(_:kind:icon:busy:wide:action:)` (`.primary .secondary .ghost .blush`), `TSIconButton(_:label:onPlate:action:)`,
`TSChip(_:on:icon:action:)`, `TSSectionHead(_:note:actionTitle:action:)`, `TSStat(_:value:unit:note:tint:)`,
`TSAtlasNote(_:large:whyTitle:onWhy:)`, `TSRow(icon:tint:title:sub:action:) { trailing }`, `TSBadge(_:tint:filled:)`,
`TSPressStyle()`, `.tsRise(index, shown:)`.

Data — `TSRidge(values, tint:, band:, range:, highlight:, labels:, behind:, height:) { i in "…" }`,
`TSBars(values, tint:, highlight:, band:, range:, height:)`,
`TSDepthGauge(value:, tint:, rings:, seed:, size:) { label }`, `TSSplit([.init(id:value:color:)])`.

Frame — `TSPage`, `TSHeader`, `TSWeekStrip`, `TSWeekDay`, `TSDayMark (.none .dot .check .level(0…1))`,
`TSWordmark`, `TSBar`, `TSTab`, `TSChrome`.

States — `TSSkeleton("…") { TSBone(…) }`, `.tsFog()`, `TSEmpty(_:line:actionTitle:action:)`,
`TSProblem(_:line:retryTitle:retry:)`, `.tsRipple(trigger:)`.

## 6. Information architecture

Five equal main pages. What moves, and why (the full before/after map is `03-funkcioterkep.md`):

| Page | Its question | Glance (over the lake) | Explore (open ground) | Deep dive |
|---|---|---|---|---|
| **Ma** | What should I know today, what deserves attention? | Atlas's headline; the three tarns — Regeneráció large, Terhelés and Alvás beside it (each opens its score page) | Atlas's message + "Atlas a tegnapodról"; **A mai napod** as three rows (Étel · Mozgás · Egészség) that open their tabs; Szokások; Rutin; the weekly card | Szakértők; Idővonal |
| **Étel** | How am I eating, and how does it fit my life? | The day's score tarn + Atlas's sentence; net energy; **Étkezés rögzítése** | Today's meals (hours with meals first; the full hour grid one tap away); Makrók (g/%); Célok; Minőség + Vércukorhatás; the glucose curve | All 23 quality factors (expandable); doors: Receptek · Ételek · Kamra, Heti menü, Bevásárlólista |
| **Napló** | How am I, and what happened to me? | The day's check-ins and close as one strip of moments + the one thing still open (Pótlom / Írok egy sort) | Bejegyzések; "Atlas a napról" (past days); the averages as ridges | Kézi rögzítés; Automatikus; A heted |
| **Edzés** | What do I train, how do I perform, how do I progress? | Today's session (name, length, state) + **Indítás** / Eredmény | A heted (Kardió · Izom tarns, Sport); Izmok terhelése (8 groups) | Mezociklus → block; Egyedi edzés / sport; Terem-beállítások |
| **Test** | What do my body's data and long trends say? | Egészségfigyelő's verdict (headline, sentence, what is off) | Alvás (14 nights as stones against the usual band); Súly (trend, pace, goal); Testadatok és célok | The nine trend series (Testösszetétel · Szív és légzés · Erőnlét és hőmérséklet) as ridges; Rögzítés |

Structural moves:
- **Food becomes the second main page** (was a room pushed from a Ma card). Ma keeps a one-row food summary
  that opens the Étel tab; Ma no longer repeats food detail.
- **One header and one day** on all five pages (before: three different week strips, Ma had none, and each page
  kept its own day).
- **Ma's "A mai napod" carousel becomes three rows**: all three areas visible at once, one tap each.
- **Long tails fold**: Étel's 23 quality factors and full hour grid, Test's nine trend cards and Napló's manual /
  automatic rows open on demand instead of always scrolling past.

## 7. Atlas Intelligence — room reserved, nothing invented

The Intelligence program (`origin/feat/atlas-intelligence`, backend only, not on main) is not wired here. The
look reserves its places without adding logic:

- **Voice.** Every interpretive sentence already goes through `TSAtlasNote` — the slot for `insight` /
  `recommendation` blocks, with the "Miért?" disclosure the contracts require.
- **Adaptive dashboard.** Ma's explore sections are an ordered list; a server-ordered module list can replace
  the fixed order later (core modules stay).
- **Living interface.** The plate already takes `hour` and a data `profile`; `visualMood` / `motionIntensity`
  map to plate weather and `TSMotion` without new components.
- **Generative UI.** The 19 block types map onto kit parts (metric → `TSStat`, time_series → `TSRidge`,
  distribution → `TSBars` / `TSSplit`, comparison → `TSLevel`, action_preview / confirmation → `TSCard` +
  `TSButton`). A renderer is not built in this experiment; no mock AI content ships in the real app.

## 8. Imagery

The plate is **drawn** (`TSPlate`, seeded per weather, light and dark) — crisp at every size, free, and it can
follow the page's data. A bundled image named `ts-plate-<weather>` replaces the drawing where generated artwork
is better. There are no human figures in this concept, so no male/female pairs are needed; the existing unisex
muscle-map vector stays the only anatomy, as functional (not decorative) drawing. Budget for generated images:
at most 1 USD (owner, 2026-12-13); the ledger is `assets/ledger.json` in this folder.
