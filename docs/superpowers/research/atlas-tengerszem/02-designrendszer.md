# ATLAS · Tengerszem — the design system as built

Design experiment `mezo-r36n9.432`, branch `spike/atlas-tengerszem`. This file documents what the code contains, not what
the guide (`01-utmutato.md`) intends. Sources: `ios/BoopKit/Sources/BoopDesign/Tengerszem/*.swift` (the kit: `TSTokens`,
`TSShapes`, `TSSurfaces`, `TSPlate`, `TSCharts`, `TSPage`, `TSBar`, `TSFold`, `TSStates`) and `ios/Boop/Tengerszem/TSShell.swift`,
`TSDay.swift` (the app layer). Values are exact as of the commit this file was written against; where the code and the guide
disagree it is stated in each section and collected in §11.

All examples in this file are invented ("e.g.").

## 1. Colour

Every colour is a `Color.vk(dark, light:)` dynamic pair built by `TS.dyn(light:dark:)`; there is no second asset catalog for
colour. `TSLook.current` is fixed for a launch, so a token resolves once per appearance.

### 1.1 Tokens

| Token | Light | Dark | Role | Must not be used for |
|---|---|---|---|---|
| `TS.ground` | `#EDF2F0` | `#0F171B` | Page ground (fog white / deep lake) | Card fill (use `shore`) |
| `TS.shore` | `#F9FBFA` | `#18232A` | Raised solid surface: cards, callouts, reduce-transparency fallback of mist | The page ground; a card inside a card |
| `TS.well` | `#E2E9E6` | `#1F2C33` | Sunk surface: inactive chips, icon-button ground off the plate | A card or a pane |
| `TS.hairline` | `#22313A` @ 10 % | `#E9F0EE` @ 10 % | Card outline, waterline | Text |
| `TS.track` | `#22313A` @ 8 % | `#E9F0EE` @ 10 % | Empty part of a level, bone of a skeleton, missing bar | A visible border |
| `TS.ink` | `#1E2C34` | `#ECF2F0` | Facts, page names, numbers | Decoration |
| `TS.ink2` | `#47585F` | `#B7C5C6` | Secondary text, notes under facts | Disabled look |
| `TS.ink3` | `#62727A` | `#8A9DA1` | Labels, units, chevrons, eyebrows | Body text on `ground` in light (see 1.4) |
| `TS.sage` | `#4F7D70` | `#7FB5A5` | The action fill: primary button, selected chip / pebble, today ring, plus button | Text on the ground (use `sageText`) |
| `TS.sageText` | `#3A6558` | `#93C7B8` | Sage text and line icons on the ground | A large fill |
| `TS.sageSoft` | `#4F7D70` @ 14 % | `#7FB5A5` @ 18 % | Wash behind the active tab pebble, selected or calm-positive things | Text |
| `TS.onSage` | `#FFFFFF` | `#0D1B18` | Text and icons on a sage fill | Anything else |
| `TS.sky` / `skyText` | `#8FB6DC` / `#3A6791` | `#9CC2E8` / `#A9CCEE` | Napló weather tint (fill) and its text partner | `sky` as text |
| `TS.blush` / `blushText` | `#E3A3AE` / `#A24A5A` | `#EDB5BE` / `#F0BDC6` | Attention without alarm; Test weather tint | Alarm red; `blush` as text |
| `TS.sand` / `sandText` | `#D3BF98` / `#7A6636` | `#DCCBA8` / `#E3D3B2` | Étel weather tint | `sand` as text |
| `TS.slate` | `#2F3E46` | `#C9D6D8` | Edzés weather tint (a dark ink-like fill in light, a pale one in dark) | Text (the weather's text partner is `ink`) |
| `TS.stone` / `stoneLight` / `stoneText` | `#566E7C` / `#8FA3AE` / `#3E5562` | `#AFC2C9` / `#CBD9DD` / `#C3D2D7` | Data hue: load and training | `stone` as text |
| `TS.moss` / `mossLight` | `#5E9082` / `#8DB5A8` | `#7FB5A5` / `#A9D3C6` | Data hue: recovery (text partner: `sageText`) | Text |
| `TS.dusk` / `duskLight` / `duskText` | `#6C93BF` / `#A3C2E0` / `#34608A` | `#9CC2E8` / `#BED8F2` / `#A9CCEE` | Data hue: sleep and mind | `dusk` as text |
| `TS.ochre` / `ochreLight` / `ochreText` | `#BF9A55` / `#D9BE8A` / `#7A5C1E` | `#DCC08A` / `#EAD7AE` / `#E6CF9E` | Data hue: food | `ochre` as text |
| `TS.rose` | `#CE7F8D` | `#EDB5BE` | Protein; the fill behind "look at this" | Text |
| `TS.notice` | alias of `blushText` | alias | "A thing to look at" | A real failure with no icon |

Derived, not tokens: weather tint `TSWeather.tint` = `sage / sand / sky / slate / blush` for `ma / etel / naplo / edzes / test`;
its text partner `tintText` = `sageText / sandText / skyText / ink / blushText`. `TSWeather.plateAsset` = `ts-plate-<case>`.

### 1.2 One hue = one domain

| Domain | Page weather | Fill | Text |
|---|---|---|---|
| Recovery, and every action | Ma | `sage` (action) / `moss` (recovery data) | `sageText` |
| Food | Étel | `sand` / `ochre` | `sandText` / `ochreText` |
| Sleep and mind | Napló | `sky` / `dusk` | `skyText` / `duskText` |
| Load and training | Edzés | `slate` / `stone` | `ink` / `stoneText` |
| Body, and attention | Test | `blush` / `rose` | `blushText` |

Macros keep their meaning in the Tengerszem palette (guide §3): protein = blush (`rose`), carbs = sand (`ochre`), fat = sky
(`dusk` in the old-kit mapping, guide §9). Sage is the only action colour on every page. No alarm red exists in the kit:
`TSProblem` uses `blushText` with a cloud icon, `VK.worse` maps to `blushText` under the look.

### 1.3 Surfaces' colour behaviour

- The mist veil over the glass material is `white @ 0.18` (`0.30` strong) in light and `black @ 0.16` in dark.
- The mist rim is a top-to-bottom gradient: light `white 0.85 → 0.25`, dark `white 0.22 → 0.05`, 1 pt.
- The shore card has a hairline (0.5 pt light, 1 pt dark) and in light one soft shadow (`#1F3138` @ 7 %, radius 16, y 8); no shadow in dark.

### 1.4 Contrast (WCAG 2.x, computed from the hex values above)

Ratios are text colour on page `ground` and on `shore`. Threshold 4.5 : 1 for text (3 : 1 for large text and graphics).

| Pair | Light on ground | Light on shore | Dark on ground | Dark on shore |
|---|---|---|---|---|
| `ink` | 12.67 | 13.79 | 15.99 | 14.11 |
| `ink2` | 6.56 | 7.14 | 10.20 | 9.00 |
| `ink3` | **4.41** | 4.80 | 6.40 | 5.65 |
| `sageText` | 5.83 | 6.35 | 9.58 | 8.46 |
| `blushText` | 5.07 | 5.52 | 11.05 | 9.75 |
| `skyText` | 5.26 | 5.73 | 10.84 | 9.57 |
| `sandText` | 4.91 | 5.34 | 12.28 | 10.84 |
| `stoneText` | 6.92 | 7.54 | 11.67 | 10.30 |
| `duskText` | 5.83 | 6.34 | 10.84 | 9.57 |
| `ochreText` | 5.50 | 5.98 | 11.90 | 10.50 |

Other pairs: `onSage` on `sage` 4.67 (light) and 7.63 (dark); `sage` fill against `ground` 4.12 light / 7.82 dark (graphics, needs 3).

**Under 4.5 : 1:** only `ink3` on `ground` in light (4.41). It is used for `TSType.small` notes, units, eyebrows and week-strip letters,
so the guide's "facts are AA or better" is missed by 0.09 on the page ground in light mode (on a `shore` card it passes at 4.80).
`ink3` also appears at 60 % opacity for future days in the week strip (not a text-contrast case by design: disabled).

**Data fills against `ground` in light** (graphics need 3 : 1; the comment on `TSTokens.swift:68` claims "≥ 3 : 1"):
`stone` 4.74, `sage` 4.12, `moss` 3.21 pass; `dusk` 2.83, `rose` 2.63, `ochre` 2.33, and the weather tints `sky` 1.88, `blush` 1.83, `sand` 1.59
(plate-and-wash colours, not data strokes) do not. In dark all of them pass (7.8 and up). A ridge or bar drawn in `dusk`, `rose` or `ochre`
in light mode is under 3 : 1 against the page; the ridge relies on its fill and a 2.2 pt line, and bars carry values in text elsewhere.

Not computed: `blushText` on the `blush @ 0.28` wash of `TSButton(.blush)`, and text over the generated plates (the plate fade
and the mist veil exist to carry it; it must be checked on device).

## 2. Type

System faces only (full Dynamic Type, Hungarian accents): New York (`.serif`) and SF. The rule: **serif = Atlas's voice and the page
names; sans = evidence** (facts, numbers, controls).

| `TSType` | Font | Used for |
|---|---|---|
| `wordmark` | `.caption` semibold, tracked (3.2–4.2) | "ATLAS" |
| `pageTitle` | `.largeTitle` serif, italic | The page name in the expanded header |
| `pageTitleSmall` | `.title3` serif, italic | The page name in the compact header |
| `voiceL` | `.title2` serif | Atlas's headline sentence (`TSAtlasNote(large:)`) |
| `voice` | `.body` serif | Atlas's running sentences |
| `section` | `.title3` serif | `TSSectionHead`, `TSFold`, `TSEmpty` title |
| `hero` | fixed 56 pt light, monospaced digit | The one big number of a page (defined; no kit view uses it yet) |
| `number` | `.title`, monospaced digit | `TSStat` value |
| `numberS` | `.title3` medium, monospaced digit | Small numbers inside rows |
| `eyebrow` | `.caption2` semibold, tracked 1.4, uppercase (`.tsEyebrow()`) | Labels above values |
| `body` / `bodyStrong` | `.body` / semibold | Row titles (`bodyStrong`), `TSProblem` title |
| `label` / `labelStrong` | `.subheadline` / semibold | Chips, links, `TSEmpty` line, date line |
| `small` | `.footnote` | Notes, units, secondary row lines |
| `button` | `.body` semibold | `TSButton` |

Fixed sizes in the kit (all outside `TSType`): the tab bar icons 19 pt and labels 10 pt, the plus 22 pt (`TSBar.swift`), the week-strip
check 8 pt and the compact-header chevron 9 pt (`TSPage.swift`). The bar caps Dynamic Type at `xLarge`, the week strip, compact header
and icon buttons at `xxLarge`, the wordmark at `xLarge`.

## 3. Spacing, radii, touch, elevation

| Token | Value | Use |
|---|---|---|
| `TS.margin` | 20 | Page side margin |
| `TS.gap` | 16 | Gap between sibling blocks |
| `TS.gapL` | 28 | Gap between sections |
| `TS.rChip` | 12 | Small chips |
| `TS.rInner` | 16 | Inner surfaces, `TSButton` radius |
| `TS.rCard` | 26 | `TSCard`, `TSMistPane` |
| `TS.rSheet` | 34 | Sheets |
| `TS.touch` | 44 | Minimum touch target |

Kit minimum heights: `TSButton` 50, `TSRow` 52, `TSChip` and the `TSProblem` retry capsule 36 visible inside a 44 hit area, "Vissza mára" 32 visible
inside 44, week-strip cell 64.

### Elevation: three materials, one rule

| Material | Modifier / view | Allowed on | Not allowed on |
|---|---|---|---|
| Ground | `TS.ground` | Everything that is a section: serif head + waterline, no box | — |
| Shore card | `.tsShore(radius:)`, `TSCard`, `TSProblem` | A group of facts that belong together, or a thing that opens | Inside another card; around a carousel |
| Mist glass | `.tsMist(in:strong:)`, `TSMistPane`, `TSIconButton(onPlate: true)` | What floats: the compact header, the bottom bar, the glance pane over the plate, "Vissza mára", sheets | A fact block lower on the page; text-heavy lists |

`strong: true` uses `.regularMaterial`; otherwise `.ultraThinMaterial`. With Reduce Transparency on, mist falls back to a solid `TS.shore` fill
with the same rim. The tab bar, the Atlas field and the plus carry an extra `black @ 10 %` shadow (radius 14, y 6); the plus a sage glow.

## 4. Motion

| `TSMotion` | Curve | Duration | Used for |
|---|---|---|---|
| `micro` | `easeOut` | 0.14 s | Press feedback, chip toggle, picked point in a ridge |
| `component` | spring, response 0.30, damping 0.86 | ~0.3 s | Fold open/close, day select, week swipe settle, bars growing, level fill, active-tab pebble |
| `nav` | spring, response 0.40, damping 0.88 | ~0.4 s | Tab change, the bar folding to its settled state, bar leaving on a pushed page |
| `fog` | `easeInOut` | 0.45 s | `TSRise` entrance, plate and skeleton cross-dissolves |
| `draw` | `easeOut` | 0.80 s | A ridge line drawing itself in |
| `stagger` | number | 0.045 s | Delay per sibling in `TSRise` |

Animation that does not use a token (see §11): `TSDepthGauge.settle` (spring 0.7 / 0.82, or 0.15 / 0.95 with `quick: true`),
`TSRipple` (`easeOut` 0.9 s, 0.12 s per ring), the fog shimmer (2.6 s linear loop at 30 fps).

### Reduce Motion answers

| Part | With Reduce Motion |
|---|---|
| `TSPressStyle` | No scale-down; opacity change stays |
| `TSRise` | No offset, no stagger delay; the fade stays |
| `TSFold` | No animation; the body appears with a plain fade |
| `TSRidge` | Drawn at once (`drawn = true`, no draw animation) |
| `TSBars` | No grow animation |
| `TSDepthGauge` | The pool jumps to its value |
| `.tsFog()` | No shimmer; the bones are static |
| `.tsRipple` | No rings (the success haptic still fires) |
| `TSWeekStrip` | No drag follow-offset |
| `TSPage` plate | Drifts 1 : 1 with the scroll instead of 0.55 : 1 |
| `TSShell` tab change | Cross-fade only, no 16 pt side drift |
| `TSBar` | Not changed: the fold follows the finger and is not an autonomous animation; its settle uses `nav` |

## 5. Icons and imagery

### 5.1 Icons
SF Symbols, outline, `.light` / `.regular` weight; the tab icons are `sun.horizon`, `fork.knife`, `book.pages`, `dumbbell`, `figure.stand`
(`TSTab.symbol`; the selected one goes `.medium`). Filled symbols only for a check mark. No emoji. The icon inside `TSRow` sits on a 38 pt
`TSPebble` washed in the tint at 14 %. The Atlas mark (`TSAtlasMark`) is a drawn glyph: a half sun-disc on a horizon with two shortening
reflection strokes; line width `max(1.25, 7.5 % of size)`, hidden from VoiceOver. Under the look, the old kit's glossy `kaja-*` / `g-*` icons
are replaced by the outline SF Symbol in the hue's text colour on a soft pebble (guide §9).

### 5.2 The mist plate
A plate is a 4 : 3 photograph-like picture of one lake in five weathers, each in a light and a dark version:

| Asset (`ts-plate-…`) | Weather | Light | Dark |
|---|---|---|---|
| `ma` | sage dawn, sun on the water | early dawn | deep night, low moon |
| `etel` | warm sand morning, low hills, reeds | hazy mid-morning | warm night, amber trace |
| `naplo` | clear blue hour, bands of mist | blue hour | deep blue night, faint stars |
| `edzes` | steep slate granite, overcast | overcast highland morning | moonless overcast night |
| `test` | first alpenglow, rose on the snow ridge | first alpenglow | last dusk afterglow |

They live in the kit's own catalog `ios/BoopKit/Sources/BoopDesign/Resources/Tengerszem.xcassets` (`<asset>.imageset/light.jpg`,
`dark.jpg`; the dark one carries the `luminosity: dark` appearance). `TSPlate` loads them with `UIImage(named:in:.module)`.
Details, prompts and cost are in `04-kepek.md`.

Behaviour: the picture fills the plate (`scaledToFill`) and a `TS.ground` gradient (top 20 % / 35 % dark at the top, clear at 22 % and 62 %,
80 % at 88 %, solid at 100 %) fades the lake into the page and keeps the header readable. The whole plate is hidden from VoiceOver.
`TSPage` gives it a height of 400 pt (`plateHeight`), drifts it at 0.55 of the scroll speed, fades it to 15 % opacity over 300 pt of scroll
and stretches it when pulled down.

**Fallback:** if `UIImage(named:)` finds no picture, `TSPlateArt` draws the plate in a `Canvas`: sky gradient, a sun (or moon in dark) placed
by `hour` on an arc from left to right, four ridge layers with mist bands (the nearest follows `profile` when a page passes one), a lake with
mirrored ridges, the sun's path and five ripples; one seeded drawing and palette per weather, light and dark. The `profile` input is therefore
only visible in the fallback; with pictures present it is ignored.

## 6. Data visualisation

Hand-drawn (no Charts framework). The rule: a series is a ridge, a usual range is mist, a score is a tarn, a share is a channel of waters.

| Part | For | Inputs | Interaction | Accessibility |
|---|---|---|---|---|
| `TSRidge` | A time series over days | `values [Double?]` (nil breaks the line), `tint`, `band` (usual range as a mist strip, tint @ 10 %), `range` (fixed scale), `highlight` index, `labels` (axis captions), `behind` (a second series as a dashed line), `height` (120), `valueText` (callout text) | Tap a point or long-press and drag to read a value in a shore capsule above it; selection haptic | Axis labels are hidden from VoiceOver; the chart itself has no label or value of its own, so the host must put the numbers in text next to it |
| `TSBars` | Daily values | `values [Double?]`, `tint`, `highlight`, `band`, `range`, `height` (96) | None; the bars grow in with a 0.02 s stagger | Hidden from VoiceOver by design; the host states the numbers |
| `TSDepthGauge` | One score 0…1 (the tarn) | `value` (nil = empty dashed tarn), `tint`, `rings` (4), `seed`, `size` (132), `quick`, and a centre `label` | None; value changes settle with a damped spring | Not hidden or labelled: the centre `label` view is the accessible content, so it must carry the number and the word |
| `TSLevel` | A 0…1 progress, replaces the progress bar | `value`, `tint`, `mark` (target tick), `height` (8) | None | Hidden; the row it sits in states the figures |
| `TSSplit` | A share of a whole (macros, zones) | `[Part(id,value,color)]`, `height` (10) | None | Hidden; the host states the figures |

Scale of `TSRidge`: with no `range`, the minimum and maximum of the values (plus `band` and `behind`) padded by 18 % of the span. The curve is a
Catmull–Rom spline per run of non-nil values; a single isolated value is drawn as a 3 pt dot. The fill is `tint 34 % → 2 %`. `TSDepthGauge`
draws `TSContour` rings (`inset` 0 = shore, 1 = deepest point); ring 0 is stroked in the tint at 75 %, the others in `ink` at 16 %; the pool
is a radial fill of the tint (62 % → 26 %) whose `inset` is `1 − value`.

## 7. Navigation

### 7.1 The shared header
`TSHeader` (expanded, at the top of the scroll content over the plate) shows, top to bottom: the wordmark with trailing controls (`minHeight` 44);
the page name (`pageTitle`, header trait); the date line button ("Ma · december 13., vasárnap" style, chevron, opens the calendar) and, on a past
day, a mist "Vissza mára" capsule; the `TSWeekStrip`. `TSMainHeader` (app layer, `TSDay.swift`) fills it for a `TSTab`: the date line, the week and
the back-to-today action come from `TSDay.shared`, and the trailing slot always ends with the account button (`TSIconButton("person.crop.circle",
label: "Fiók")`, opens the existing account sheet through `openAccount`), preceded by whatever the page adds.

`TSWeekStrip` shows seven pebbles, Monday first (letters H K Sze Cs P Szo V). Tap selects (future days are disabled); a horizontal swipe of more
than 60 pt moves a week (`onWeek(±1)`), with a 0.35 follow-offset while dragging. The selected day is a sage pebble with a sage glow; today has a
1.6 pt `sageText` ring; the mark is `.none`, `.dot`, `.check` (small `sageText` marks) or `.level(0…1)` (the pebble fills like a pool, at least 6 %).
VoiceOver speaks the date, the mark ("rögzítve" or the page's `markHint`, or "N pont" for a level) and the selected trait. Marks are supplied by
each page from data it already holds.

`TSCompactHeader` (private to `TSPage`) is a 48 pt strong-mist capsule with the compact wordmark, "·", the page name (`pageTitleSmall`) and the
short date (opens the same calendar). It appears over scroll offsets 96 → 152 pt (`p = (offset − 96) / 56`), with opacity `p` and a 10 pt rise;
it takes touches only when `p > 0.6` and is hidden from VoiceOver below that.

### 7.2 The shared day (`TSDay.shared`)
One `@Observable` singleton. `day` is `nil` for the live today or the start of a selected past day; a future day is never kept (`select` clamps to today).
API: `select(_ date: Date?)`, `select(ymd:)`, `shift(weeks:)`, `week(marks:)` (Monday-first, `hu_HU`), `shown`, `isToday`, `ymd`, `pastYmd`, `dateLine`,
`compact` ("Ma" or "dec. 13."), `plateHour` (the clock today, 12 on a past day). The header writes it; each page host follows it with its own existing
day-change function (`.onChange(of: TSDay.shared.day, initial: true)` inside the Tengerszem branch) and calls `TSDay.shared.select(…)` when its own
calendar sheet picks a day. The clock comes from `BoopClock.now()`.

### 7.3 The bottom bar (`TSBar`) and the fold
Three round-cornered mist capsules in one row, height 58, 8 pt apart, 10 pt side padding:

1. **The five pages** — Ma · Étel · Napló · Edzés · Test: icon (19 pt) above a 10 pt label; the active one is `sageText`, medium weight and sits on a sage-soft `TSPebble` (46 pt) that slides under the selected tab (`component` spring). Others are `ink2`, light weight.
2. **Atlas** — a round entry with the Atlas mark and, once wide, the text "Kérdezd Atlastól" and a mic button (44 pt). Both the field and the mic open the chat (`open(.chat)`); the mic does not record by itself.
3. **The plus** — a 58 pt sage disc with an `onSage` plus; opens quick capture (`openCapture()`); labelled "Rögzítés".

**How `TSChrome.fold` is driven.** `TSChrome` is one `@Observable` per shell with `fold: CGFloat` (0 = open, 1 = folded) and `open()`. A page
(`TSPage`) writes it; only the bar reads it, so scrolling re-renders the bar and not the page. In `TSPage.scroller`:

- `onScrollGeometryChange` reports `contentOffset.y + contentInsets.top`. At offset ≤ 8 pt the fold is forced to 0. Otherwise `fold += delta / 72`, clamped to 0…1 — 72 pt of finger travel folds or opens the bar, in both directions, and it can stop and reverse mid-way.
- `onScrollPhaseChange` to `.idle` settles: `fold > 0.5` goes to 1, otherwise to 0, animated with `TSMotion.nav`.

**Between fold 0 and 1** (`p` = fold, `h` = 58, `gap` = 8, `w` = bar width):

| Element | p = 0 | 0 < p < 1 | p = 1 |
|---|---|---|---|
| Tabs capsule width | `w − 2h − 2gap` | linear to `h` | `h` (a single icon) |
| Atlas capsule width | `h` (mark only) | takes the freed width: `w − tabsW − h − 2gap` | from `h` out to the full middle |
| Tab slot positions | evenly in 5 slots | lerp to centre | all at the centre; only the active icon visible |
| Inactive tabs | full opacity | opacity `1 − min(2.2p, 1)`; not tappable above p 0.4; hidden from VoiceOver above p 0.4 | gone |
| Tab labels | 12 pt tall, opaque | opacity `1 − min(3p, 1)`, height shrinks | collapsed |
| Active pebble | under the active slot | slides to the left end | under the single icon |
| "Kérdezd Atlastól" text and mic | hidden | fade in from p 0.45 to 0.90 | fully visible |
| Plus | fixed, right edge | fixed | fixed |

**How it is restored:** a tap on the folded icon (p > 0.5) calls `chrome.open()` inside `TSMotion.nav`; scrolling back to the top (offset ≤ 8)
sets 0; a tab change calls `chrome.open()` in `TSShell.select`; scrolling up reopens it proportionally. `TSBarFloor` is a 132 pt gradient from clear
to 97 % ground under the bar so content never reads through the glass. The bar goes away (`opacity 0`, 90 pt down, no hit-testing, hidden from
VoiceOver) while the current tab has a pushed page.

### 7.4 Tab switching (`TSShell`)
`TSShell` keeps a `NavigationStack` per tab (`paths: [TSTab: [ShellPage]]`), builds a page the first time it is visited and keeps it after
(`visited`), and shows only the selected one (`opacity`, a 16 pt side drift in the direction of the tab order, `TSMotion.nav`; cross-fade under Reduce
Motion). The selected tab persists in `@SceneStorage("tstab")`. It routes exactly like the old shell: the same `ShellPage` cases (`room`, `aHeted`,
`testadatok`, `score`, `chat`), the same `shellPlace(for:)`, `RitmusRouter` destinations and `openScreen` names. Differences: the plain food room
request (`RoomEntry(.fuel)` with no sub or tab) lands on the Étel tab; a second tap on the tab you are on clears its pushed pages; every tab
change calls `chrome.open()`. It injects `\.tsChrome` and `\.tsLook = .tengerszem`, and `\.tsMainTab = true` for the food page.
DEBUG flags: `-vtab ma|etel|naplo|edzes|test`, `-tsFold <0…1>` (starts folded), and the old `-previewScore`, `-previewLayer`, `-previewAHeted`,
`-previewTestadatok`, `-previewRoom`.

## 8. Component library (public kit types)

| Type | Purpose · key parameters |
|---|---|
| `TSLook`, `\.tsLook` | The look switch (`eredeti` / `tengerszem`), read once at launch (`-look tengerszem`), `TSLook.on` |
| `TS` | Colour, spacing and radius tokens |
| `TSWeather` | `ma etel naplo edzes test`; `tint`, `tintText`, `plateAsset` |
| `TSMotion`, `TSType`, `.tsEyebrow(_:)` | Motion and type tokens; tracked-caps label modifier |
| `TSPebble(seed:)` | Superellipse "lake stone"; one of four fixed tilts by seed |
| `TSContour(inset:seed:)` | One depth ring; animatable `inset` |
| `TSAtlasMark(size:color:)` | The Atlas sign |
| `TSWaterline()` | A hairline with a shorter, fainter reflection line; section divider |
| `TSLevel(_:tint:mark:height:)` | Water-in-a-channel progress with a target tick |
| `.tsMist(in:strong:)`, `.tsShore(radius:)` | The two surface materials |
| `TSCard(padding:)`, `TSMistPane(padding:radius:)` | A shore card; a frosted pane over the plate |
| `TSPressStyle(tick:)` | Press sink (0.97), 0.82 opacity, light haptic tick |
| `TSButton(_:kind:icon:busy:wide:action:)` | `.primary` (sage fill) · `.secondary` (outlined) · `.ghost` · `.blush`; 50 pt min, radius 16, 45 % opacity when disabled |
| `TSIconButton(_:label:onPlate:action:)` | 44 pt round icon button; mist on a plate, `well` off it |
| `TSChip(_:on:icon:action:)` | A choice chip; selected = sage fill |
| `TSSectionHead(_:note:actionTitle:action:)` | Serif section name, optional quiet action |
| `TSStat(_:value:unit:note:tint:)` | Eyebrow, big monospaced value (numeric transition), unit, note; one VoiceOver element |
| `TSAtlasNote(_:large:whyTitle:onWhy:)` | Atlas speaking: mark + serif sentence + optional "Miért?" link |
| `TSRow(icon:tint:title:sub:action:){trailing}` | A row that opens something: pebble icon, two lines, trailing value, chevron when tappable; 52 pt min |
| `TSBadge(_:tint:filled:)` | Status pill |
| `.tsRise(_:shown:)` | Staggered entrance out of the fog |
| `TSFold(_:note:open:content:)` | An in-place expandable section (deep layer); the head is a serif title with a turning chevron, announced as "nyitva" / "csukva"; one fold per tail, never nested |
| `TSRidge`, `TSBars`, `TSDepthGauge`, `TSSplit` | Data parts (§6) |
| `TSPage(weather:title:compactDate:onCompactDate:profile:hour:plateHeight:refresh:header:content:)` | The page scaffold: ground, plate, scroll, compact header, drives `TSChrome.fold`; optional pull-to-refresh |
| `TSChrome`, `\.tsChrome` | Fold state shared by bar and pages |
| `TSHeader`, `TSWeekStrip`, `TSWeekDay`, `TSDayMark`, `TSWordmark` | Frame parts (§7.1) |
| `TSTab`, `TSBar`, `TSBarFloor` | The five tabs and the bar (§7.3) |
| `TSPlate(_:profile:hour:)` | The plate (§5.2) |
| `TSBone`, `TSSkeleton`, `.tsFog()`, `TSEmpty`, `TSProblem`, `.tsRipple` | State family (§9) |

App layer (`ios/Boop/Tengerszem`): `TSShell`, `TSDay`, `TSMainHeader(tab:marks:markHint:onCalendar:){trailing}`, `\.tsMainTab`.

## 9. Loading, empty, error, offline, success

| Part | Behaviour |
|---|---|
| `TSBone(width, height, radius)` | One placeholder shape filled with `TS.track`; default 14 pt tall, full width |
| `TSSkeleton(label){bones}` | Bones under `.tsFog()`; one VoiceOver element "<label> betöltése". Shown only when nothing is cached; the real content dissolves in over it (`.transition(.opacity)` with `TSMotion.fog` at the call site) |
| `.tsFog()` | A soft light band (white @ 55 % light, 8 % dark; 70 % of the width) crossing the placeholder every 2.6 s, masked to its shape; static under Reduce Motion |
| `TSEmpty(_:line:actionTitle:action:)` | Three still-water ripples (drawn), a serif title, one calm line, at most one secondary button |
| `TSProblem(_:line:retryTitle:retry:)` | A shore row with a `cloud.fog` icon in a blush pebble, bold title, small line and an outlined "Újra" capsule; never red, never a dead end |
| Stale / offline | Not a kit type: a quiet one-line note under the header in `ink3` (guide §3), written by each page |
| `.tsRipple(trigger:tint:)` | When `trigger` changes: three rings spread from the view, then a success haptic. Used for saved or completed things |

## 10. Light and dark

One token answers in both: `TS.dyn(light:dark:)` returns a single dynamic `Color`, so no view branches on colour scheme for colour. Views read the
scheme only where the *material* differs. What differs on purpose:

- **Ground and surfaces:** fog white `#EDF2F0` vs deep lake `#0F171B`; the shore card has a shadow in light and a 1 pt hairline in dark instead.
- **Roles swap luminance:** text colours are dark and saturated in light (`sageText #3A6558`) and pale in dark (`#93C7B8`); fills such as `sage` brighten in dark so dark ink (`onSage #0D1B18`) reads on them.
- **`TS.slate`** is a dark fill in light and a pale one in dark, so the Edzés tint stays visible against the ground in both.
- **Mist:** white veil in light, black veil in dark; the rim is brighter and wider in light.
- **Plates:** each weather has its own light and dark picture (a different time of day: dawn vs night), and the fade gradient is stronger at the top in dark (35 % vs 20 %).
- **Fog shimmer:** 55 % white in light, 8 % in dark.
- **Dark-mode ink3** is lighter than it looks (`#8A9DA1`), and passes AA everywhere; the light-mode miss is in §1.4.

## 11. Where the code departs from the guide

| What | Where | Guide says |
|---|---|---|
| `ink3` on `ground` is 4.41 : 1 in light | `TSTokens.swift:47` | "Facts … AA or better" (§1 table, §3) |
| `dusk`, `rose`, `ochre` fills are 2.8 / 2.6 / 2.3 : 1 against the light ground | `TSTokens.swift:68` comment says "≥ 3 : 1"; values `:77`, `:81`, `:85` | Data hues "read as fills on the ground" |
| `TSDepthGauge` settles with its own spring (0.7 / 0.82, or 0.15 / 0.95 for `quick`) | `TSCharts.swift:255-260` | §3 "TSMotion only … gauges settle with a damped spring" (no token for it) |
| `TSRipple` uses a literal `easeOut(0.9)` and the fog shimmer a 2.6 s loop | `TSStates.swift:83`, `:54` | §3 "TSMotion only" (no tokens for these) |
| Fixed font sizes in the bar, week strip and compact header (19, 10, 22, 8, 9 pt) | `TSBar.swift:87,89,161`; `TSPage.swift:122,313` | §3 "No fixed font sizes except the hero number and bar labels" (the 8 and 9 pt glyphs are neither) |
| `TSType.hero` exists but nothing in the kit uses it | `TSTokens.swift` | A page's one big number (pages must apply it) |
| `TSPlate(profile:)` is accepted and passed by `TSPage`, but only the fallback drawing uses it | `TSPlate.swift` | §8 "the data-shaped skyline of the first draft is dropped" |
| `TSRidge` has no VoiceOver value of its own; `TSBars`, `TSLevel`, `TSSplit` are hidden | `TSCharts.swift:88,202,286`, `TSShapes.swift:144` | §3 "VoiceOver … on every control" (the host must supply text) |
