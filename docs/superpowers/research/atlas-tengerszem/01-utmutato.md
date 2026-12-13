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

The plate is a **picture**: ten generated plates (five pages × light and dark), one place in five weathers —
Ma a sage dawn with the sun on the water, Étel a warm sand morning over low hills, Napló the clear blue hour,
Edzés steep slate granite in overcast, Test the first alpenglow; the dark set is the same lake at night. They
live in the kit's own catalog (`BoopDesign/Resources/Tengerszem.xcassets`, `ts-plate-<weather>`, each with a
light and a dark picture) and are shown by `TSPlate`. The drawn plate (`TSPlateArt`) stays as the fallback when a
picture is missing. With photographs the data-shaped skyline of the first draft is dropped: data as landscape
lives in the charts. There are no human figures in this concept, so no male/female pairs are needed; the
existing unisex muscle-map vector stays the only anatomy, as functional (not decorative) drawing. Budget for
generated images: at most 1 USD (owner, 2026-12-13); runner, prompts, manifest and ledger are in `assets/`.

## 9. The old kit under Tengerszem (app-wide coherence)

About a hundred sub-pages and many embedded components are built from the shipped kit (`BoopDesign/Vilagos`,
`VK…`). They are not redrawn one by one: when `TSLook.on`, the old kit itself answers in the new look, so every
screen behind the five pages follows. `TSLook.current` is fixed for a launch (set in `BoopApp.init`), so a token
may choose its value once. With the look off (and in unit tests) nothing changes.

**One hue = one domain = one page weather.** sage = recovery and every action (Ma); sand/ochre = food (Étel);
sky/dusk blue = sleep and mind (Napló); slate = load and training (Edzés); blush = body (Test) and attention.

| Old token / part | Under Tengerszem |
|---|---|
| `VK.ground`, `ink`, `ink2`, `ink3`, `fg`, `track`, `hairline` | `TS.ground`, `ink`, `ink2`, `ink3`, `ink`, `track`, `hairline` |
| `VK.terheles` / `terheles2` (orange) | slate stone `TS.stone` / `stoneLight`, text `stoneText` |
| `VK.regen` / `regen2` (green) | `TS.moss` / `mossLight`, text `TS.sageText` |
| `VK.alvas` / `alvas2` (violet) | `TS.dusk` / `duskLight`, text `duskText` |
| `VKHue.kaja` (lime) | `TS.ochre` / `ochreLight`, text `ochreText` |
| `VK.protein`, `carbs`, `fat` | `TS.rose`, `TS.ochre`, `TS.dusk` |
| `VK.better`, `VK.worse` | `TS.sageText`, `TS.blushText` (never alarm red) |
| `VK.cardRadius` 24 | `TS.rCard` 26 |
| `VKGlass` / `VKPillow` (raised glossy pillow) | the solid shore card: `TS.shore` fill, hairline, one soft shadow — no gloss, no glint |
| `VKHeroPanel(tone:)` (mesh-lit panel) | a fog wash in the tone's hue fading into the ground; no rounded panel edge |
| `VKDialRing` (knurled tick dial) | the tarn gauge `TSDepthGauge`; the healthy band is a ring of mist, "over" an outer ring |
| `VKButton` primary | sage fill, `TS.onSage` text; secondary = `TS.well` fill, ink text |
| `VKGlossIcon` (glossy 3D icon / picture) | the outline SF Symbol in the hue's text colour on a soft pebble; no gloss |
| `VKFloatingPlus` | the bar's sage plus |

## 10. Face recipe (for every main page)

1. **Host switch.** In the host's `body`, wrap only the drawing: `Group { if TSLook.on { tsFace } else { <old
   body content> } }` and leave every existing modifier (`.task`, `.sheet`, `.fullScreenCover`,
   `.navigationDestination`, `.onChange`) after the group, unchanged, so both looks share state, loaders and
   presentations. Where host members are `private`, drop `private` only on what the face reads (never rename).
2. **The face** is `extension <Host> { var tsFace: some View }` in `ios/Boop/Tengerszem/TS<Page>Face.swift`,
   always a `TSPage` with `TSMainHeader` (§4). No state of its own except pure presentation state (an open
   fold, a chart scrub).
3. **The day.** The header writes `TSDay.shared`. The host follows it: `.onChange(of: TSDay.shared.day, initial:
   true) { _, day in <the host's own existing day-change function> }` inside the `TSLook.on` branch only, and the
   host's own calendar sheet, when it picks a day, also calls `TSDay.shared.select(…)`. Week-strip marks come
   from data the host already has; no new fetches for marks.
4. **Rebuild the glance and the page's own sections** from the kit; **embed** an existing complex component
   unchanged (it follows the look through §9) when rebuilding it would copy logic — list every embedded one in
   the report. Never nest an embedded card in a `TSCard`.
5. **Parity.** Walk the page's audit file row by row: every field, control, route, conditional block and state
   has a place in the face. Loading → `TSSkeleton`, empty → `TSEmpty`, problem → `TSProblem`, stale/offline → a
   quiet line under the header. Past-day behaviour as the host has it.
6. **Words.** Hungarian, the companion is **Atlas** in every new string (old components that still say Boop are
   listed in the report, not edited). No emoji.
7. **Access.** VoiceOver label + hint on every control, 44 pt targets, text scales (use `ViewThatFits` or
   `dynamicTypeSize.isAccessibilitySize` to stack rows), `accessibilityReduceMotion` honoured.
8. **Motion.** `.tsRise(index, shown:)` stagger for the first appearance of sections, `TSMotion` tokens only,
   `.contentTransition(.numericText())` on numbers, folds open with `TSMotion.component`.
9. **DEBUG review flags** the old body honours (`-maScroll`, `-naploScroll`, `-holdLoading`, …) keep working
   where cheap (ids on sections).
