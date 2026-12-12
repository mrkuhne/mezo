# 17 — Atlas · Graphite & Living Forms: reference analysis and working plan

> Round 7 (mezo-r36n9.419). The owner's brief: [16](16-atlas-graphite-megbizas.md). The four approved pictures:
> `kepek-atlas-graphite/ref-{ma,naplo,edzes,test}.jpg`. This file is the working plan: what each reference shows,
> block by block, what the app must keep, how it is built. **Look at the reference picture of a page before touching it.**
> Functional inventory of the four pages: [15](15-fooldalak-funkcio-osszefoglalo.md) — nothing in it may be lost.

## 1. Rules that never bend

- Visual truth = the four references. Functional truth = the running app (doc 15). Example numbers, dates and
  functions in the references never overrule the app; no invented health metric; no new feature; no backend change.
- Every screen is native SwiftUI. Generated pictures are illustrations only (no text, numbers, buttons, charts in them).
- New look = `VKLook.grafit` (`-look grafit`). Earlier looks stay as controls. Each main page branches on
  `VKLook.current.grafit` into a `*Grafit.swift` view fed by the **same stores, models, actions and routes**.
- Visible name: **Atlas** (never Boop) in the grafit look and, at step 9, in every user-visible string. No bundle id,
  schema, API or identifier change. Never emoji. SF Symbols only for line icons that the references show as line icons.
- Dark mode is its own composition (graphite night ground, chalk drawings, lit pigment), not an inversion.
- Status never by colour alone (mark or word too). Dynamic Type to the largest sizes, 44 pt targets, VoiceOver labels,
  reduced motion, no animation tied to scrolling.
- fal.ai: round cap 3.00 USD (spent so far 1.335). No personal data, no product or person name in a prompt.
- No main merge, no release, no phone install, no production write, no Notion sync on this branch.

## 2. What is common to all four references

- Ground: mineral paper (`GR.canvas`), very faint grain, faint contour lines in corners and behind section breaks.
- Sections sit **open on the canvas**, divided by hairline rules; a section head is a bold title, often followed by a
  hairline running to the right edge („Izmok terhelése ———"). Cards (porcelain, hairline border, radius ≈ 22) only
  where a group of data needs one (Test charts, Edzés tiles, Napló average). Soft tinted organic tiles for choices.
- Type: bold grotesque headlines (Avenir Next Bold), medium figures, regular body. Brand line „A T L A S" letter-spaced.
- Colour: graphite ink; forest green = done / recovery / confirm; petrol + ocean blue = primary, sleep, load.
- Buttons: filled capsule (petrol „Beszéljük meg →", forest „Indítás", „Mentés", „+ Rögzítés"), outline capsule
  („Másik nap", „Részletek", „Választok ›"), small pill („Megvan ✓", „+2 dl"). Pager dots under every carousel.
- Illustrations are part of the composition: they bleed off the right edge, sit behind text, never a sticker in a card corner.
- Bar: **Ma · Napló · Atlas · Edzés · Test**, selected item forest green; round green „+" at the right. „Atlas" (centre)
  opens the existing chat. Implementation: the native `TabView` stays (the bar still folds on scroll), a fifth
  `ShellTab.atlas` is intercepted like the „+" and pushes the chat; the „Kérdezd…" accessory row is not shown in this look.

## 3. The pages, block by block (reference order → app block)

### Ma — Personal Observatory (`ref-ma.jpg`)
1. Header: round avatar with the bust engraving (= account button) · title „Ma" · under it the date with a chevron
   (= opens the calendar; a past day shows „Vissza a mai napra") · calendar button at the right. Hairline.
2. Three **open gauges** in one row with thin vertical rules between: arc ≈ 230° open at the bottom, figure in the
   middle, under it the name (bold) and the state line. Terhelés ocean, Regeneráció forest, Alvás petrol. Each opens its score page.
3. **Narrative, no frame**: big headline (the brief's headline), body text on the left ≈ 60 % width, petrol capsule
   „Beszéljük meg →" (= chat). The flow drawing fills the right side, bleeding off the edge, rising behind the gauges.
4. Row between hairlines: spark icon · „Atlas a tegnapodról" · chevron (= yesterday's review sheet; only when it exists).
5. Weekly learning / Monday scene: green eyebrow „HETI ÁTTEKINTÉS", headline, text, nautilus at the right (= `MaTanulasScene` data + dismiss).
6. „A heted": title, date range, „0/9", dotted progress line, text, „Kezdjük →", ginkgo sprig at the right (= `AHetedMaScene` when `cardOpen`).
7. „A mai napod": carousel of tinted organic tiles — Kaja (bowl), Sport (dumbbell), Egészség (heart) — title, one line, round chevron; dots.
8. „Szokások": two organic tiles (morning chain green wash, evening chain blue wash): name, „3/5", next habit with an
   empty circle, pill „Megvan ✓"; faint contours inside (= `SzokasokMaCard` data and actions).
9. „Rutin" + „7/12. hét": dot line of the weeks, a wave drawn of fine vertical hatch lines, then what the app's Rutin
   scene really shows (no invented „Stabil energia" items) (= `MaRutinScene`, opens the Rutin page).
10. „Atlas – Szakértők": title, one line, a row of engraved motifs with captions — the app's **real** experts — and
    „Válaszolok →" when a question waits (= `SzakertokRow`).
11. „Idővonal": one continuous vertical line with small rings; rows: time · tinted rounded icon · title + state word in
    green · check or empty ring at the right (= `MaTimeline`).
States kept: loading skeleton, empty, offline/failed note, past day, Rutin card states, problem note.

### Napló — Field Journal (`ref-naplo.jpg`)
1. Brand line „A T L A S", title „Napló", one-line subtitle; a flow ribbon top-right bleeding off.
2. Date row: calendar icon · full date · ‹ › day arrows. Week strip H…V with day numbers and a state ring under each
   (filled green check = recorded, empty ring), the selected day in a tinted rounded rectangle. Hairline.
3. „A nap négy bejelentkezése" + „2/4 kész": four engraved motifs on one flowing line (sunrise, sun, sun behind cloud,
   moon), under each the name and a state with a mark (✓ Kész · ○ Esedékes · ○ Később). Wide petrol „Most kitöltöm →".
4. „A napod átlaga": card with the nautilus, „Energia ⓘ", big „7,2 / 10", delta vs yesterday, the four check-in values; pager (the app's averages carousel).
5. „A heted": „4/7 nap rögzítve", year count at the right, a line with seven rings.
6. „Kézi rögzítés" (soft green wash behind the head): rows with engraved icons — Víz (glass, „+2 dl" pill), Koffein
   (cup, − n +), Alkohol (wine glass, − n +), Kiegészítők (capsules, ›), Sport rögzítése (dumbbell, ›); hairlines between.
7. „Mai bejegyzések": field „Mi történt ma?" + „Mentés"; entries with a green bar at the left, time, text, „…".
8. „Automatikus ⓘ": rows with engraved icons, value and a small ring — Lépés (shoe), Edzés (dumbbell), Kardió (heart),
   Stressz (flow lines), Kaja-pontszám (pomegranate).

### Edzés — Performance Lab (`ref-edzes.jpg`)
1. Header row: „A T L A S | EDZÉS" (EDZÉS green) · date button with calendar icon · settings icon.
2. Week strip H 13. … V 19. with a glyph under each day (green check done, dumbbell gym, runner sport, dot nothing); selected day tinted.
3. Hero, no frame: big dumbbell engraving at the right with blue brush strokes and faint contours, big two-line title
   at the left, meta row with line icons (start time | minutes | exercises), „▶ Indítás" (forest, large) + „Másik nap" (outline).
4. „Mezociklus ——" · block name with chevron · „3. hét / 8" + „Heti előrehaladás" · eight-segment bar with numbers.
5. „Szabad edzés ——": carousel of two cards — Egyedi edzés (kettlebell, „Választok ›"), Egyedi sport (shoe, „Rögzítem ›"); dots.
6. „A heted ——": carousel of cards with half-circle instruments (Kardió terhelés, Izom terhelés, Sport…) and their neutral range; dots.
7. „Izmok terhelése ——": legend (■ Edzőterem, ■ Sport), **two engraved figures (front, back) tinted by the real load**,
   then the table Izomcsoport · Terhelés (hét) · Megoszlás with a two-colour bar and „74% / 26%". Male or female figure
   by the body-figure choice; with the neutral choice no figure, the table and legend stay.

### Test — Human Atlas (`ref-test.jpg`)
1. „A T L A S" (+ small „GRAPHITE & LIVING FORMS" at the right), title „Test", subtitle; contour lines top-right.
2. Date with calendar icon and chevron; week strip with the selected day in a filled forest pill.
3. Sleep card (carousel, dots): „Alvás · tegnap éjjel", big duration, score ring, bed icon + times, moon engraving
   top-right with contour arcs, 14-night bars with the reference band and its legend, „Részletek" + „+ Rögzítés".
4. „Egészségfigyelő", no frame, soft wash: big „9/9" green, one line, the monitor figure at the right (male/female/neutral).
5. „Testösszetétel": card „Izomtömeg · 90 nap", figure with unit, muscle engraving, line chart with band; dots.
6. „Szív és légzés": card with two columns (Nyugalmi pulzus, HRV) each with a small chart; heart engraving; dots.
7. „Erőnlét és hőmérséklet": VO₂max and wrist temperature with charts; lungs engraving; dots.
8. „Testadatok és célok": soft tile with contours, one line, „Megnyitom".

## 4. Illustration family (round `kor-7`, model flux-3.1/fast, 0.015 USD each)

Raw: `creative-lab/raw-generations/kor-7/`. App names (`gr-<name>.heic` light, `gr-<name>-d.heic` dark, in
`ios/BoopKit/Sources/BoopDesign/Resources/Grafit/`, drawn with `GRArt("<name>")`):

- General: `nautilus armillary bust ginkgo ginkgo-sprig sunrise sun sun-cloud moon flow-morning flow-day flow-evening fern feather`
- Food and journal: `bowl glass cup capsules wine pomegranate`
- Training and sport: `dumbbell kettlebell shoe volleyball basketball football tennis bicycle goggles boot rings stopwatch whistle`
- Health and experts: `heart brain lungs muscle knee stomach scale thermometer stethoscope handaxe`
- Anatomy pairs (`anat-<plate>-m` / `-f`): `full-front full-back upper-front upper-back shoulder-back chest-torso arm lower thigh-glute composition monitor`
  — resolver `GRAnatomy.<plate>.asset(variant)`, choice `GRBodyChoice` (auto by profile · female · male · neutral).
- Source overrides: `ginkgo`, `dumbbell`, `heart` ← the style-trial `a7s-*-f31fast`; `shoe bust ginkgo-sprig anat-arm-m
  anat-arm-f anat-composition-m anat-upper-front-m` ← the `-x1` re-rolls; the four full-body plates ← the `-2` takes.
- Experts → motif: edző `whistle`, szomnológus `moon`, táplálkozó `pomegranate`, pszichológus `brain`, doki `stethoscope`,
  drill `stopwatch`, antropológus `handaxe`, the host `armillary`.
- Sport kinds → motif: volleyball, running `shoe`, cross `kettlebell`, trx `rings`, bike `bicycle`, swim `goggles`,
  football, basketball, tennis, hike `boot`, other `stopwatch`; gym `dumbbell`; rest day `feather`.

## 5. Muscle-load map

Real data, deterministic drawing: the engraved full-body plate (male or female, front and back) is the illustration;
over it the app draws its own region shapes per muscle group (`GRMuscleRegions`: polygons in the plate's normalised
coordinates, authored by hand per plate, mirrored left/right), clipped to the plate's own alpha, tinted by the real
weekly load (opacity) and the gym/sport share (blue/green). The generator never draws data. Every region set is
checked on an overlay sheet (`kepek-atlas-graphite/izomterkep-ellenorzes-*.jpg`). The list with numbers and legend stays.

## 6. Kit (`ios/BoopKit/Sources/BoopDesign/Grafit/`)

`GRTokens` (palette pairs with measured contrast, `GRTone`, fonts) · `GRArt` (art store, anatomy resolver, body choice) ·
`GRKit` (rule, section head, brand line, buttons, pill, dots, tiles, card, contours) · `GRInstruments` (open gauge,
half gauge, ring, segment bar, dot line, week strip) · `GRCharts` (line chart with band, bars, wave hatch) ·
`GRMuscleMap` (regions + map view).

## 7. Order and checkpoints

kit + assets → shell (bar, Atlas tab) → Ma → Napló → Edzés → Test → names (Boop → Atlas) → checks → handover (doc 18).
After each page: commit, simulator picture light + dark next to the reference, ÁLLAPOT in the ticket.
