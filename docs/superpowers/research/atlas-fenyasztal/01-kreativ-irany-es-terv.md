# ATLAS · Fényasztal — creative direction, architecture and build plan (working canon)

> Working canon of the experiment `mezo-r36n9.434`, branch `design/atlas-fenyasztal`, baseline `ebdd02570`
> (origin/main, 2026-12-13). Brief verbatim: [00-megbizas.md](00-megbizas.md). Reference: [kepek/referencia.jpg](kepek/referencia.jpg).
> **Read this first after a compaction**, then the last ÁLLAPOT in the issue. Every subagent gets this file as its brief.
> Owner answers (2026-12-13): one reference only · **„Minél hűbben a képhez”** (dense instrument wall) · image
> generation **max 1 USD**. Hard limits: no merge to main, no release, no phone install, no backend/API/schema change,
> no new AI features, no production write, earlier experiments untouched.

## 1. What the reference is, and why it works

Dark cyan holographic smart-home dashboard. Top to bottom: brand mark + title + cyan subtitle, small date over a big
thin clock · a **left rail** of icon+label cells (active cell = bright frame + glow) · a **hero stage**: a metal ring
on a layered plinth projecting a hologram, small telemetry widgets floating around it, a weather card top-right ·
a row of **four photo tiles** (glyph + label bottom-left) · **2-column instrument panels** (arc dial with big thin
number + stat column + mode buttons; big number + rising bar chart + three stats; wide image + transport controls +
slider; check rows + lock in concentric rings) · a bottom **dock** of icon+label cells.

Why it works: (1) one luminous hue on a near-black blue ground — lit means alive/active; (2) one central "world
object" that personifies the system; (3) instrument grammar — every panel has the same frame, header glyph + title,
thin numerals, units in small caps; (4) clear scale ladder: stage > tiles > panels > dock; (5) uniform framing keeps
a dense screen ordered. Colour other than cyan appears only as a signal (amber heat, green OK).

## 2. The concept — „Fényasztal” (Light Table)

**A napod hologramja.** ATLAS is a projection table: every main page opens on a **stage** where the Atlas ring on
its plinth projects that page's hologram, flanked by a left **rail** (section shortcuts of that page) and a right
column of **three score cells** (the page's three key readouts). Under it: photo **tiles** (doors to that page's
rooms) and a **wall of instrument panels**. Dark = a hologram in a dark room. Light = the same table by day: a
backlit drafting table with blueprint-ink line work (not an inverted dark mode).

Original ATLAS identity (not a copy): the ring + plinth is the brand object (Atlas carries the sphere); the brand
mark is a ring with a meridian; holograms are ATLAS's own (globe, bowl, day dial, weight, human figure); Hungarian
copy; the rail is functional (jumps to sections), the floating widgets are real data, never decoration.

## 3. Design system (kit `ios/BoopKit/Sources/BoopDesign/Fenyasztal/`, prefix `FA`)

### Colour tokens (dynamic dark / light)

| Token | Dark | Light |
|---|---|---|
| `ground` | #02070D | #EDF3F6 |
| `ground2` (stage mid) | #071521 | #DFEAF0 |
| `panel` fill | #0A1B28 @ 0.78 | #FFFFFF @ 0.82 |
| `panelDeep` | #06111B | #F6FAFC |
| `line` (panel stroke) | #3FE0FF @ 0.26 | #0B6E8C @ 0.28 |
| `lineStrong` | #3FE0FF @ 0.9 | #00708F |
| `light` (accent, lit things) | #3FE0FF | #00708F (text-safe) |
| `lightHi` | #A6F4FF | #19B8DC |
| `lightDeep` | #0E8FB8 | #0B5C78 |
| `ink` / `ink2` / `ink3` | #EAF7FF / #9DB8C7 / #5F7C8C | #062A3A / #3D6274 / #5F7F8E |
| `warm` (attention) | #FFA24A | #B55A00 |
| `ok` | #3EE08F | #0A7A45 |
| `alert` | #FF5D6C | #C2283A |
| macros P / C / F | #FF7AA8 / #FFC04A / #6FA8FF | #C22E64 / #9A6500 / #2D62C4 |

Rule: gauges and charts are cyan; colour is a **signal** (warm = out of band / attention, ok = done / in band,
alert = failure). Glow (dark) = blur shadow of `light`; in light mode glow becomes a soft tinted shadow + a double
ink line.

### Type
Outfit (bundled) for numerals and titles: big readouts ExtraLight/Light, panel titles Medium. Manrope (bundled) for
body. Micro labels: Outfit Medium, uppercase, tracking 0.08em, 10–11 pt. Everything through `relativeTo:` so Dynamic
Type scales; 2-column grids fall back to 1 column at accessibility sizes.

### Shape, spacing, elevation
Spacing 4 · 8 · 12 · 16 · 24. Panel radius 14, cell radius 12, chip 8. 1 px hairline stroke + brighter **corner
brackets** (top-left, bottom-right) + faint top inner highlight. Elevation = light, not shadow: quiet panel → panel
→ active (bright stroke + glow).

### Components
`FAGround` (page ground: gradient + faint grid + horizon glow, drawn once) · `FAPanel` (header glyph + title +
accessory; styles standard / active / quiet; tappable) · `FAStage` (plinth + ring + hologram slot + idle motion) ·
`FARail` · `FAScoreCell` · `FAHeader` (brand mark, ATLAS, page name, date block = calendar entry, control slot;
compacts on scroll) · `FAWeekStrip` · `FADock` · `FAGauge` (270° arc dial with ticks and band) · `FARing` ·
`FABars` · `FASpark` · `FATile` (photo door) · `FAStat` · `FACheckRow` · `FAButton` (primary / secondary / ghost /
icon) · `FASegmented` · `FAStepper` · `FAProgress` · `FAChip` · `FASkeleton` · `FAEmpty` · `FAError` ·
`FAMotion` + `FAHaptics`. Icons: SF Symbols at light weight + the natively drawn brand mark and holograms.

### Motion tokens
micro 0.14 s ease-out (press, toggles) · component spring (response 0.28, damping 0.86) · navigation spring
(response 0.38, damping 0.88) · stage idle (ring sweep 9 s linear, hologram float ±3 pt 5 s) only while the stage is
on screen · numbers use `.contentTransition(.numericText())` · gauges animate from 0 on first appearance, then from
the old value · stagger 40 ms per panel on first load only. Reduce Motion: no idle motion, no stagger, cross-fades
instead of morphs. Everything interruptible (springs, no chained delays on interactive paths).

## 4. Information architecture — five main pages

Common frame on all five: `FAHeader` (ATLAS · page name · selected date · calendar) + `FAWeekStrip` (page-specific
marks) + stage (rail · hologram · three score cells) + tiles + panel wall + dock. The selected day is shared between
pages (`FADayContext`) where the page's own rules allow it.

| Page | Role | Stage hologram | Three score cells | Tiles (doors) | Panel wall |
|---|---|---|---|---|---|
| **Ma** | What do I need to know today? | Atlas globe (native, rotating) | Terhelés · Regeneráció · Alvás → score detail | Szokások · Rutin · Szakértők · A heted (each only when available) | Atlas üzenete (+ tegnapi értékelés) · Étel ma (kcal dial, macros, score) · Mozgás ma (session, Indítás, steps) · Most jön (habit step, Megvan) · Egészségfigyelő (shield ring + rows) · Heti tanulás · Rutin (curve, week dots, facts) · Szakértők · Idővonal |
| **Étel** | How do I eat, and how does it fit my life? | Bowl with the macro ring | Keret (kcal left) · Fehérje · Pontszám | from the audit (Receptek · Kamra · Italok · Hét …) | from the audit (`etel-audit.md`) |
| **Napló** | How am I, what happened? | Day dial: four check-in arcs | Energia · Hangulat · Feszültség (day averages) | Bejelentkezés · Esti zárás · A heted · Naplóírás | A nap négy bejelentkezése · A napod átlaga · Kézi rögzítés (víz, koffein, alkohol, kiegészítők, sport) · Mai bejegyzések · Automatikus · Atlas a napról |
| **Edzés** | What do I train, how do I progress? | Weight (kettlebell) / today's session | Kardió terhelés · Izom terhelés · heti edzések | Mezociklus · Egyedi edzés · Egyedi sport · Sport szoba | Mai edzés (Indítás / Folytatom / states) · Mezociklus (week bars) · A heted (terhelés, sport) · Izmok terhelése (8 groups, existing verified marks) |
| **Test** | What do my body's data say? | Human figure, male / female by the profile's sex field or a local preference, neutral fallback | Alvás · Súlytrend · Egészség n/m | Alvás · Súly · Testadatok és célok | Egészségfigyelő · Testösszetétel (2) · Szív és légzés (4) · Erőnlét és hőmérséklet (2) · beállításra hívó kártya |

Function source of truth: `15-fooldalak-funkcio-osszefoglalo.md` on `origin/spike/boop-atlas-ma` (four pages, copy in
the scratchpad `audit/doc15.md`) + the Étel audit. Every block of those inventories must have a home; moves are
recorded in the before/after function map (doc 03).

### Dock (5 tabs + Atlas + „+")
Open state, two tiers: tier 1 = the **„Kérdezd Atlastól"** capsule (Atlas mark, text, mic) + the round **„+"**;
tier 2 = five tab cells (icon + label; active = bright frame + glow). On scroll down the five cells fold left into
the active tab's icon and the row becomes: `[active icon] [Kérdezd Atlastól … mic] [+]`. Scroll up, reaching the top,
or a tap on the icon opens it again. One matched-geometry spring, interruptible.

## 5. Architecture

- **Look switch** `FALook.enabled` (UserDefaults `look`, default `fenyasztal` on this branch; `-look eredeti` shows
  the untouched app for comparison). `ShellView` mounts `FAShell` instead of `VilagosShell`.
- **Whole-app coherence through the old kit's tokens**: when the look is on, `VK.*` tokens answer with the Fényasztal
  palette (ground, ink, cards, hairlines, hues), so every sub-page and sheet that is not rebuilt still wears the new
  look in dark and light. No logic touched.
- **New pages** in `ios/Boop/Fenyasztal/` (`FAMaPage`, `FAEtelPage`, `FANaploPage`, `FAEdzesPage`, `FATestPage`,
  `FAShell`, `FADayContext`, assets `Fenyasztal.xcassets`): new compositions fed by the **same stores, pure builders
  and actions** as the old pages (`MorningStore`, `dailyScores`, `maSections`, `dayTimeline`, `KajaViewModel`, …).
  No business logic is copied; sub-pages, sheets and full-screen flows are the existing ones.
- Intelligence (feat/atlas-intelligence contracts): design-compatible slots only, sample data clearly marked
  „minta", behind `FAIntel.previewEnabled` (off unless `-faIntel YES`).
- Files are file-system-synchronised: new Swift files need no project edit. Never edit `Boop.xcodeproj`.

## 6. Assets (fal.ai, cap 1.00 USD new spend)
Tool: `docs/superpowers/research/boop-arculat/creative-lab/scripts/fal.mjs` on `origin/spike/boop-atlas-ma` (budget
gate + ledger); key `FAL_KEY` from the adforge `.env`, loaded into env, never printed; prompts carry no product,
person or project name and no personal or health data. Order: style definition → 4-image sample family → check →
the rest. Planned finals: figure male/female front (2), holograms bowl + kettlebell (2), photo tiles ~8. One asset
serves both looks: holograms are generated on black and used as luminance masks (cyan light in dark, ink in light).
Manifest + ledger in `docs/superpowers/research/atlas-fenyasztal/assets/`. Muscle-load visuals stay the existing
verified marks (`VKMuscleMark`), never a generated picture.

## 7. Build plan (steps = commits)
1. Brief, reference, issue, baseline build ✔
2. This canon ✔
3. FA kit: tokens, ground, panel, gauges, bars, buttons, header, week strip, dock, stage (+ kit preview screen)
4. Look switch + VK token re-skin + `FAShell` (5 tabs, dock morph, routing parity with `VilagosShell`)
5. `FAMaPage` — the reference implementation every other page copies
6. Assets: sample family → finals → wired in
7. Étel · Napló · Edzés · Test pages (parallel builders, each in its own worktree, on top of step 5)
8. One representative detail page per main page + one data-entry flow in the FA look
9. Motion pass (20-item list of brief §27), light mode pass, Dynamic Type / VoiceOver / Reduce Motion
10. Verification in the simulator: screenshots light + dark, dock states, recordings; tests (`xcodebuild test`)
11. Handover docs (Hungarian): concept, design system, motion, asset manifest + cost, IA map with moves, function
    audit, checked / not checked states, known limits, self-critique, weighted score
12. Push the branch (no merge), Hungarian report, label `allapot:var-rad`, stop for approval

## 8. Implementation notes (decided while building — keep current)

- **Kit files written** (`ios/BoopKit/Sources/BoopDesign/Fenyasztal/`): `FATokens` (FALook, FA colours/spacing, FATone,
  FAFont, FAMotion, FAHaptics, FAPressStyle) · `FASurfaces` (FAGround, FAPanel/FAPanelHead/FAPanelBackground, FAPair,
  FATile, FAChip, FASectionLabel) · `FAInstruments` (FAGauge, FARing, FAHalo, FABars, FASpark, FAProgress, FAStat,
  FAReadout, FACheckRow, FADots) · `FAControls` (FAButtonStyle `.faPrimary/.faSecondary/.faGhost/.fa(kind,tone:,wide:)`,
  FAIconButton, FASegmented, FAStepper) · `FAStage` (FAStage, FAGlobe, FAHolo, FARail/FARailItem, FAScoreCell,
  FAStageRow) · `FAChrome` (FABrandMark, FAHeader, FAWeekStrip/FAWeekDay/FADayMark, FADock/FADockTab, FAAtlasDot) ·
  `FAStates` (faShimmer, faArrive, FABone, FASkeletonPanel, FAEmpty, FAErrorRow).
- **Type**: Outfit for numerals/titles/labels; running text = the system face (so not-yet-rebuilt pages read the same).
- **Build**: `scratchpad/build/b.sh <log-name>` (incremental xcodebuild, prints errors). A kit change recompiles most of
  the app (slow) — batch kit edits; page files in the app target rebuild fast. `swift build` of the kit on macOS does
  not work (UIKit).
- **No logic duplication — the page seam**: every old page keeps its wiring (stores, tasks, sheets, navigation); the new
  look is a second composition in an `extension` of the same page type living in `ios/Boop/Fenyasztal/`, chosen by
  `FALook.enabled` in the page's `body`. Needed edit in the old file: drop `private` from the members the extension
  reads. Ma = `MaPage` (state + `sections`, `section(_:)`, `pick`, `brief`, `waiting`, `problemNote`, `rutinState`,
  `yesterdayReview`). Étel = swap the one call at `KajaPage.swift:216` to an `FAEtelPage` with `KajaPage`'s init.
  Napló = `NaploPage`, Edzés = `EdzesFulView` (model from `EdzesFulBuilder`), Test = `TestPage`.
- **Shell** `FAShell` (`ios/Boop/Fenyasztal/`): five tabs `FATab` (ma, etel, naplo, edzes, test), each its own
  `NavigationStack` in a ZStack, mounted on first visit and kept; tab change = cross-fade + small slide
  (`FAMotion.nav`). Routing copied from `VilagosShell` (`open/push/pop/route/openScreen/applyPreview`); `.room(.fuel)`
  → the Étel tab (`KajaRoot` as tab root, `sub` = start). Pushed pages reuse `vkZoomSource/vkZoomPage/vkPage`.
- **Dock** is an overlay at the bottom (pages keep ~150 pt bottom padding); it hides while a page is pushed
  (`paths[tab]` non-empty, or a pushed page says so through a preference set inside `vkPage()`). Folding: a scroll
  tracker per page (`onScrollGeometryChange`, hysteresis: fold after 28 pt down, unfold after 44 pt up or at the top)
  writes `FAChrome.folded` / `.compact` only on transitions.
- **Whole-app re-skin**: `VK.*` tokens answer with the FA palette and `VKGlass` draws `FAPanelBackground` when
  `FALook.enabled`.
- **Ma composition**: header + week strip · stage (rail · `FAGlobe` · Terhelés/Regeneráció/Alvás cells →
  `onScore`, `vkZoomSource(ShellPage.score(kind))`) · problem / empty · Atlas üzenete panel (headline `maiCopy(brief,
  .forma).headline`, text, time, „Beszéljük meg" → `onChat`, „Atlas a tegnapodról" → `yesterdayOpen`) · tiles
  (Szokások, Rutin, Szakértők, A heted — when available) · pair Étel (`brief.day.kcalSoFar/kcalTarget`, P/C/F as in
  `MaKajaSlide`, score `kaja?.score`) | Mozgás (item logic of `MaSportSlide`, steps) · pair Most jön (Szokások:
  embed/condense `SzokasokMaCard`) | Egészségfigyelő (`maHealthSummary(bodyInputs(...), load: testLoad(vitals))`, gap
  states of `MaHealthSlide`) · Heti tanulás (`TDWeeklyCard`: `tdSigned(stepKcal)`, `tdCardHeadline`, usableDays dots,
  old → new base, `tdSuspiciousLine`, Megnézem / Rendben) or `AHetedMaScene` · Rutin (`EvadOverview`: head.week/weeks/
  title, weight.series/projection/trendKg/targetKg, pillars food.trainDayKcal, sleep.needMin/bedtime,
  block.gymDays.count) · Szakértők (`SzakertokRow`) · Idővonal (`dayTimeline(brief)`). Section order still comes from
  `maSections(...)`.
- **Header = one short row** (owner, 2026-12-13, relayed from the Horizont experiment: „A header legyen nagyon rövid
  egy sor kb app név naptár ikon és beállítások és egyből jöjjön alatta a tartalom vagy nap választó”): Atlas mark +
  name · page controls · calendar icon (lit, with a warm dot, when a day other than today is picked) · settings icon
  (opens the account sheet). No page title, no date line, not even on scroll; VoiceOver still hears the page name and
  the picked day. `FAPage` draws it; pages pass only page-specific controls (usually none). This supersedes §4's
  „ATLAS · page name · selected date" header.
- **Painted Ma cards** (`MaPaintedCard`, `.maPainted`) draw `FAPanelBackground` when the look is on, so the embedded
  Szokások, Szakértők and Rutin cards sit on the same wall.
- **Images**: `ios/Boop/Fenyasztal/Fenyasztal.xcassets` (`fa-holo-*`, `fa-tile-*`), manifest and costs in
  `assets/README.md`. `faImage(name)` returns nil when an asset is missing, so a tile falls back to its glyph.
- **Simulator flags**: `-preview shell -appearance dark|light -fatab ma|etel|naplo|edzes|test -faScroll <anchor>
  -faFolded YES`, `-look eredeti` for the untouched old look.

