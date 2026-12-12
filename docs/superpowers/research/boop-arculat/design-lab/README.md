# Boop Design Lab — five visual directions, four screens, native and interactive

A throwaway **simulator-only** SwiftUI app (`BoopLab`, bundle id `io.mrkuhne.boop.arculatlab`) for comparing the five
directions of the visual-identity exploration (chapters 17–20 of the brief; issue `mezo-r36n9.413`). It shares nothing
with the shipped app: no account, no network, nothing stored. Every value is an invented preview fixture.
**The production app (`ios/`) is not touched and nothing here is merged to `main`.**

Hungarian results for the owner: [`../07-design-lab.md`](../07-design-lab.md). Direction specs:
[`../03-ot-irany.md`](../03-ot-irany.md). Content contract: [`TARTALOM-LELTAR.md`](TARTALOM-LELTAR.md).

## Run it

```bash
tools/lab-build.sh                 # builds everything, prints the .app path (build/ is gitignored)
tools/lab-build.sh C               # sandbox: only concept C is real, the other four are stubs
tools/lab-shot.sh <udid> <app> <out.jpg> -concept B -tab ma -appearance dark -chrome NO -scrollY 700
```

Launch arguments: `-concept A…E` · `-tab ma|naplo|edzes|test` · `-appearance light|dark` ·
`-state normal|loading|empty|offline|error` · `-scrollY <points>` · `-chrome NO` (hides the lab handle) ·
`-sheet capture|boop|calendar|account|score|yesterday|experts|checkin` · `-workout briefing|running|completion|done` ·
`-day 0…6` · `-gallery YES` · `-compare YES -with <letter>` · `-boop <state>` · `-clip origin|ignition|completion`.
Without arguments the app opens on the gallery: the five directions, the side-by-side comparison and the shared
library (Boop's mark in its seven states, the three motions, the graphics drawn in code).

## Layout

| Folder | What |
|---|---|
| `BoopLab/App/` | the app, `conceptRoot(_:)`, the gallery, the comparison |
| `BoopLab/Core/` | `Tokens` (concepts, palettes, fonts), `Content` (`enum Fx`: every fixture and string), `LabState` (all interactions), `Style` (per-concept type, shared buttons), `Artwork` (`InkArt`, `PaperGrain`, `InkMotion`), `Shell` (`LabPrototype`, `LabScroll`, the shared sheets, the workout flow) |
| `BoopLab/Graphics/` | `BoopMark` (the companion), `Charts`, `Fields` — everything drawn in code |
| `BoopLab/Concepts/<A…E>/` | one direction each: its root, its bottom bar, its four screens |
| `BoopLab/Resources/` | 44 ink maps (`ink-*.heic`), `tex-paper.heic`, six silent clips — written by `../creative-lab/scripts/ink-export.py` and `video-ink.swift` |

## Rules for building a concept

1. **Own folder only.** Edit nothing outside `BoopLab/Concepts/<X>/`. Prefix **every** type with the letter
   (`CMaScreen`, `CBar`…): all concepts compile into one module. The root is `Concept<X>Root` (no parameters).
2. **Use the shared state, never a copy.** `@EnvironmentObject var lab: LabState`, `@Environment(\.pal) var pal`.
   What a tap does is defined in `LabState` / the shared sheets, so the five prototypes behave the same.
3. **Every screen sits in `LabScroll { … }`**, and the root adds the bar with `.safeAreaInset(edge: .bottom)`.
   The bar keeps the shipped navigation: the four places (`lab.tab`), the "+" (`lab.open(.capture)`) and the
   "Kérdezd Boopot" accessory with a small `BoopMark` (`lab.open(.boop)`).
4. **Full content.** Every block, field and action of the shipped tab, in the same order — the checklists below.
   Do not reduce a screen to a few numbers and a hero graphic. Do not add a metric, a feature or a string that is
   not in `Fx` (short connecting words are fine). Never emoji, never the word "Mezo".
5. **States.** `lab.dataState`: `.loading` and `.empty` replace the content, `.offline` and `.error` show their
   notice above the (cached) content. Copy comes from `Fx.stateCopy(tab, state)`.
6. **Colour.** Signals only: `pal.load` (blue) = load, effort; `pal.recovery` (green) = recovery, health.
   Everything else is ink / graphite / pattern (hatching, dots, line weight). Sleep and food have no hue of their own.
   Never tell two things apart by colour alone (add shape, pattern or a word). Both the light page and the dark
   (chalk) page must work: only use palette colours.
7. **Type.** Only the helpers in `Tokens.swift` / `concept.type` (they scale with Dynamic Type). Layouts must survive
   the accessibility sizes: read `@Environment(\.dynamicTypeSize)` and stack rows when `isAccessibilitySize`.
8. **Accessibility.** A VoiceOver label on every control, 44-point targets (`.tapTarget()`), decorative graphics
   hidden, Reduce Motion respected (the shared graphics already are).
9. **Artwork comes from the data where it can** (the shared `Graphics`), and from the generated library where a
   plate is wanted (`InkArt(name:)`). The compositions of round 0 are art references, not UX specs.

### The owner's feedback on round 0 (2026-12-12) — binding

- Graphite Atelier, Kinetic Line and Bioform Atlas are the strong directions; Carbon Ledger and Daily Print are the
  comparison baseline.
- Both looks stay: light graphite and dark chalk.
- Boop is the **open graphite ring with the small dot** (`BoopMark`); it must never read as a loading spinner — the
  dot has its own character and state-dependent behaviour.
- Typography more unified: Kinetic Line's dramatic lettering is good, but it must not become a separate sports brand.
- Minimalism must not cost information richness or usability.

### Shared API in one screen

```swift
// State and actions (LabState)
lab.tab · lab.dataState · lab.open(.capture | .boop | .calendar(tab) | .account | .score("terheles"|"regeneracio"|"alvas")
        | .yesterday | .experts | .checkin(slot) | .otherDay | .outside("title of a page outside the comparison"))
lab.selectedDay(tab) · lab.isToday(tab) · lab.select(day:on:) · lab.dateLine(tab) · lab.day[tab] = nil   // back to today
lab.isHabitDone(title) · lab.toggleHabit(title) · lab.doneCount(chain) · lab.nextHabit(chain) · lab.learnDismissed
lab.waterText · lab.waterFraction · lab.addWater() · lab.caffeine / lab.alcohol · lab.step(\.caffeine, by: 1) · lab.countText(n, unit)
lab.journalDraft · lab.saveJournal() · lab.journal
lab.slotState(slot) · lab.slotSub(slot) · lab.checkinsDone · lab.answers[slot] · lab.averageText(question)
lab.workout (.idle/.running/.done…) · lab.workoutButton · lab.startWorkout() · lab.workoutProgress
lab.say("short confirmation")           // toast
lab.chrome                              // false in screenshot mode

// Look
pal.paper / plate / ink / graphite / faint / hair / load / recovery / loadTint / recoveryTint / inverse / onInverse / isDark
Font.avenir(size, .ultraLight…heavy, relativeTo:) · .condensed(size, .heavy…) · .serif(size, weight) · .sf(size, weight) · .mono(size, weight)
concept.type.display / number / title / body / voice / label · LabPrimaryButton(title:sense:action:) · LabQuietButton(title:action:)

// Artwork
InkArt(name: "ink-…", color: nil, fill: true, opacity: 1, alignment: .center)   // tinted with pal.ink by default
PaperGrain(strength: 0.05) · InkMotion(name: "origin" | "ignition" | "completion", loop: false, fill: false) { onEnd }
BoopMark(state: .jelen | .figyel | .gondolkodik | .valaszol | .pihen | .zavar | .unnepel, color: pal.ink, dot: nil)

// Drawn in code (all take colours as parameters)
Sparkline(values:band:color:bandColor:lineWidth:dot:scatter:) · RangeBar(value:band:top:color:track:bandColor:filled:weight:)
ArcGauge(value:band:top:color:track:bandColor:lineWidth:) · WeekBars(loads:current:color:track:corner:spacing:)
NightBars(nights:band:color:quiet:bandColor:) · SegmentBar(gym:sport:gymColor:sportColor:track:) · DayRuler(marks:now:color:quiet:accent:)
SleepStrata(stages:color:) · StepDots(total:done:current:color:track:size:spacing:square:)
ContourField(bumps:[Bump(x:y:amp:r:)], levels:color:lineWidth:index:) · OrbitRings(values:colors:track:lineWidth:start:)
DustPile(amount:seed:color:spread:) · DustField(count:gather:focus:seed:color:) · Hatch(spacing:color:lineWidth:rising:) · Halftone(level:mode:pitch:color:)
```

Ink maps: `ink-origin`, `-origin-2`, `-state-calm|balanced|charged`, `-force-arc`, `-force-arc-2`, `-force-smear`,
`-force-burst` (tall), `-force-tall` (tall), `-bioform` (tall), `-bioform-2` (tall), `-contour`, `-mesh`,
`-still-horizon|rings|wave`, `-still-tall` (tall), `-sleep-crescent|strata|drift`, `-sleep-tall` (tall),
`-food-bowl|three|seeds`, `-sport-ridge|route|wind|laps`, `-week-piles|rings`, `-celebration`, `-celebration-2`,
`-celebration-rise`, `-empty`, `-offline`, `-halftone`, `-brayer`, `-trace`, `-ring`, `-ring-2`, `-contour-core`, `-rub`.

### Content checklists (all names are in `enum Fx`)

**Ma** — reference implementation: `Concepts/B/BMaScreen.swift`. Header (date `Fx.dateTitle`, calendar → `.calendar(.ma)`,
account → `.account`) → three scores (`Fx.scores`, each opens `.score(id)`) → Boop's message (`boopEyebrow`, `boopTime`,
`boopHeadline`, `boopBody`, `boopTalk` → `.boop`, the row `yesterdayTitle` / `yesterdayPreview` → `.yesterday`) →
weekly learning unless `lab.learnDismissed` (`learnEyebrow`, `learnRange`, `learnStep` + `learnUnit`, `learnHeadline`,
`learnOld` → `learnNew`, seven days `learnDayLetters` / `learnGoodDays`, `learnNote`, `learnOpen` → `.outside`,
`learnDismiss`) → "A mai napod" (Kaja: `kajaScore`, kcal 0 / 2 400, three macros; Sport: `sessionTime`,
`sessionTitle`, `sessionDetail`, button `lab.workoutButton` → `lab.startWorkout()`, steps; Egészség: `healthCount`,
`healthWord`, `healthHeadline`, `healthSub`) → habits (`Fx.chains`: name, done/total, streak, every habit as a toggle,
"Most jön" + `habitDone`) → Rutin (`rutinWeek`, `rutinTitle`, 12-week road, `weightNow` kg, `weightGoal`,
`weightTrend`, `rutinFigures`) → experts (`expertLabel`, first claim, `expertAnswer`, `expertsMore` → `.experts`) →
timeline (`Fx.timeline`, nine moments: time, title, detail, done).

**Napló** — header (`naploTitle`, `lab.dateLine(.naplo)`, calendar → `.calendar(.naplo)`) → week strip
(`weekLetters`, `weekNumbers`, marks `naploMarks`, today = index 5, future days inactive, tap = `lab.select`) →
**if another day is picked:** `pastTitle` + `Fx.pastDays[i]` (Boop's line if any, the check-ins with time and
"Energia n / 10", the journal line or `pastJournalEmpty`) and `backToToday`; **today:** the four check-ins
(`fourEyebrow`, "`lab.checkinsDone` `fourOf`", `fourOpenLine`, the four `Fx.slots` with `lab.slotState` / `lab.slotSub`;
a missed slot has `catchUp`; any slot opens `.checkin(slot.id)`; primary button `fourFill` → `.checkin(1)`; `fourHint`) →
"A napod átlaga" (`averageTitle`; for each of `Fx.questions`: `lab.averageText(q)` + `averageOf`, the four per-slot
values Reggel · Délben · Délután · Este from `lab.answers[slot]?[q]` or "–"; for Energia also the weekly average
`energyWeekAverage`) → "Kézi rögzítés" (`manualTitle`: water `lab.waterText` + a level + `waterAdd`; caffeine and
alcohol steppers; `supplements` / `supplementsValue` → `.outside`; `sportLog` → `.outside`) → journal
(`journalTitle`, a text field bound to `$lab.journalDraft` with `journalPlaceholder`, `journalSave` →
`lab.saveJournal()`, `journalOtherDay` → `.calendar(.naplo)`, the entries of `lab.journal` or `journalEmpty`) →
"Automatikus" (`autoTitle`, the five `Fx.autoRows`; the Edzés row jumps to `lab.tab = .edzes`).

**Edzés** — header (calendar → `.calendar(.edzes)`, `edzesTitle`, `lab.dateLine(.edzes)`, the settings button
`gymSettings` → `.outside`) → week strip (gym marks `gymWeek`: done / planned / missed / rest, sport marks `sportWeek`
— two layers that differ by shape, not only colour; every day can be picked) → **another day picked:** a day card
(weekday, `weekGymNames[i]`, `dayLine(i)`, `sportLine(i)`, `dayMovement` → `.outside`) → **today:** the workout
(`posterEyebrow`, `posterBadge`, `sessionTitle`, `posterFocus`, the three `posterFacts`, the primary button
`lab.workoutButton` → `lab.startWorkout()`, progress "`n` % megvan" while `lab.workout == .running`, `otherDay` →
`.otherDay`) → block (`mezoLabel`, `mezoWeek`, `mezoTitle`, `mezoSub`, `WeekBars(mezoLoads, current: mezoCurrent)`,
the current phase name `mezoPhases[mezoCurrent - 1]`; opens `.outside`) → the two free cards (`freeEyebrow`,
`freeCards`) → "A heted" (`weekTitle`: the two `loadGauges` with status word, value, band and `bandCaption`;
"Sport a héten": `sportDone` + `sportOf`, the `sportRows`, `details` and `record`) → muscles (`musclesTitle`, legend
`legendGym` / `legendSport`, the eight `Fx.muscles` with "N % terhelés" and the gym / sport split).
Empty state: `edzesBuildTitle`, `edzesBuildText`.

**Test** — header (calendar → `.calendar(.test)`, `testTitle`, `lab.dateLine(.test)`) → week strip (weigh-in marks
`weighIns`) → the three scenes, all reachable (Alvás: `sleepEyebrow`, `sleepLength`, `sleepTimes`, `normal`,
`sleepScore`, `NightBars(nights, nightBand)`, `details` → `.score("alvas")`, `record` → `.outside`; Súly:
`weightEyebrow`, `weightGoalLine`, `weightNow` kg, `weightPace`, `weightToday`, `weightDelta`, `weightLeft`,
`details`, `weigh`; Testadatok: `bodyEyebrow`, `baseLabel`, `baseValue` kcal, `baseLine`, `Sparkline(baseHistory)`,
`baseFoot`, `open`) → Egészségfigyelő (`watchEyebrow`, `watchHeadline`, `watchSentence`, `healthCount`, `healthWord`)
→ the three `Fx.metricGroups` with all eight metrics (title · span, value + unit, status, the trend over the usual band).

## Checking a concept

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
UDID=$(xcrun simctl create "Boop · lab-<X>" "iPhone 17 Pro Max"); xcrun simctl boot $UDID
APP=$(tools/lab-build.sh <X> | tail -1)        # prints compile errors and "BUILD FAILED" instead of a path on failure
tools/lab-shot.sh $UDID "$APP" /tmp/…/x-ma-0.jpg -concept <X> -tab ma -chrome NO
tools/lab-shot.sh $UDID "$APP" /tmp/…/x-ma-700.jpg -concept <X> -tab ma -chrome NO -scrollY 700
xcrun simctl ui $UDID content_size accessibility-large   # then back: … content_size large
xcrun simctl delete $UDID                                # when done
```

Look at the pictures: overlapping or clipped text, labels that wrap badly, empty areas, weak contrast, anything that
is in the checklist but not on the screen, the dark page, one state (`-state empty`), one large type size.
