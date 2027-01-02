# Atlas — the day-load ring (fourth Ma ring) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task,
> inline, in the session that wrote it (`munkamenet` flow). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A fourth ring on Ma shows the day's demand against today's capacity, with its own Porcelán page (one custom
drawing, three axes, protected time, proposals) and a learning loop fed from the page and the evening close.

**Architecture:** The shipped B7 capacity engine (`backend/.../feature/capacity`) stays the single source of numbers;
it gains pure calculators (axis totals, protected time, clashes, label learning) whose results ride on the brief's
existing `capacity` block and two new capacity endpoints. The phone reads them through `BoopCore` builders (pure,
tested) into new `ios/Boop/Porcelan/Kapacitas/` screens; the old hidden Kapacitás screens are deleted after parity.

**Tech Stack:** Spring Boot + Liquibase + OpenAPI (contract first), SwiftUI + BoopKit (`BoopCore`, `BoopDesign/Porcelan`).

**Spec:** `docs/superpowers/specs/2027-01-02-atlas-napi-teher-design.md` (read §7 content list and §8 rules first).
Issue `mezo-r36n9.643`. The spike (`spike/ma-negyedik-kor`, `ios/Boop/Porcelan/Kapacitas/PTeherSpike.swift`) is the
approved look; it is throwaway and is not merged.

## The approved look (OK 2, owner 2027-01-02: „tetszik, mehet”)

The second spike look on `spike/ma-negyedik-kor` (`PTeherSpike.swift`, stills `assets/2027-01-02-napi-teher/5-…`, `6-…`)
is what gets built; where a task below names a screen part differently, this section wins. The ring's name: **Hajtás**.

- **Hero:** a twelve-hour clock on a solid face with ordinary hands (`PTeherOra`): inner ring = morning (12 · 3 · 6 · 9),
  outer ring = afternoon and evening (24 · 15 · 18 · 21); an event's arc wears the colour of its main kind of load;
  a quiet porcelain line = sleep with the moon on it; a leaf on what feeds. Under it „86%” beside the verdict pill,
  then one sentence.
- **Three kinds of load, one colour each everywhere:** Mentális `PCHue.sky` · Társas `PCHue.food` · Fizikai
  `PCHue.load`; what feeds = `PC.better`. Three tinted gauges with the band word (kicsi / közepes / sok).
- **One „Atlas javaslatai” card** with one sentence and a red count; it opens the proposals page (one tile per
  proposal: mark and X on top, the sentence, one quiet wide button; „Kérek más javaslatot” when none is left).
- **„A napod és a várható terhelése”:** the whole day in time order, in front: one tile per event (start and end, a
  colour bar, the name, a three-slot meter per kind, „Feltölt” with a leaf, a red note on a clash), quiet rows for
  meals and bedtime, a „Most” line, a red line above a gapless chain. A tile opens the label drawer.
- **A carousel** (`PCCarousel`): A heted (seven bars) · Mi tölt, mi merít · Védett idők, each opening its page.
- Then Atlas's note. No „Fej · Társaság · Test”, no bare door rows, no 24-hour dial (`docs/IZLES.md`, 2027-01-02).

## Global Constraints

- `docs/IZLES.md`, `.claude/skills/atepites/kanon.md`, `design-taste`: one hero, no filler, nothing twice, one hue per
  drawing, a ring's name is one word, no sentence under the Ma rings, waiting places show `have / need`, never a
  countdown, every tap has a haptic, no emoji, no „Mezo”.
- iPhone 17 Pro Max only; default and the largest accessibility text size; always dark; VoiceOver label on every
  touched control; reduced motion honoured.
- Numbers are deterministic; the model only labels events and words sentences. No model call on a request thread.
- Contract first: `api/feature/boop/boop.yml`, `api/feature/capacity/capacity.yml`, then `ios/scripts/sync-openapi.sh`.
- Capacity reads other features only through `capacity/port/*`; `ArchitectureTest` must stay green.
- The calendar is read-only (#68); accepted changes go to the `day_adjustment` ledger (#67); a moved session only onto
  an empty day of the same week (#71).
- The Terhelés (training load) and Regeneráció maths are not touched (#225).
- Decision number stays `#TBD` until the final rebase. Fetch and rebase right before every merge; three other
  sessions edit `ios/Boop/Porcelan/Ma/PMaPage.swift`, so keep that diff to the ring row.
- Tests first for every rule (`superpowers:test-driven-development`); backend focused ITs with
  `-Dmezo.test.use-testcontainers=true`.

## Amire most adsz engedélyt

- Three merges to main, three server releases, three installs on the phone (one per step).
- Two new database tables, created by Liquibase in step 3 (`capacity_event_reflection`, `capacity_axis_reflection`).
  No existing row is changed or deleted. Rollback: drop the two tables.
- New fields on the brief's `capacity` block and three new capacity endpoints (additive).
- Deleting the old hidden Kapacitás screens (`ios/Boop/Kapacitas/*`, `ios/Boop/Nap/DayCapacity.swift`) once every
  function is reachable in the new ones.
- A small edit in `PMaPage.swift`, a file three other running works also edit (merge order agreed with them).
- No new spending. From the owner: an unlocked phone at each install.

## Review Focus

1. **No calendar access** → the ring still shows (body signals only) and the page says so in one sentence with the
   way to allow it. Test: `TeherContentTests.noCalendarSaysSo`.
2. **`capacity` is null (flag off, failed load)** → Ma shows the fourth ring waiting (a dash, „ma még nincs adat”),
   never a zero; the three siblings are untouched. Test: `DailyScoresTests.dayLoadWaitsWithoutCapacity`.
3. **Sleep and events crossing midnight** → a protected sleep block is split at midnight and each day gets its own
   part; an event is a clash only on the day it overlaps. Test: `ProtectedTimeCalculatorTest.sleepCrossesMidnight`.
4. **All-day, multi-day and „free” events** → never a clash and never a chain member. Test:
   `ClashDetectorTest.allDayAndFreeEventsAreNotClashes`.
5. **A reflection sent twice (offline resend)** → stored once per (owner, event key, day); the second write replaces
   the first. Test: `ReflectionIT.replayIsIdempotent`.

---

## Step 1 — the ring and its page

### Task 1: Axis totals on the server

**Files:** Create `backend/src/main/java/io/mrkuhne/mezo/feature/capacity/service/AxisTotals.java`; modify
`.../capacity/service/DemandCalculator.java`; test `backend/src/test/java/io/mrkuhne/mezo/feature/capacity/service/DemandCalculatorAxisTest.java`.

**Interfaces — Produces:** `record AxisTotals(double mental, double social, double physical)`;
`AxisTotals DemandCalculator.axisTotals(List<TimedDemand> items, LocalDate day, ZoneId zone)`;
`enum AxisBand { KICSI, KOZEPES, NAGY }`; `static AxisBand AxisBand.of(double units, double ownMedian)` — `< 0.7 ×`
median `KICSI`, `> 1.3 ×` median `NAGY`, else `KOZEPES`.

- [ ] Write `DemandCalculatorAxisTest`: two events of 60 and 90 minutes with (mental, social, physical) = (2, 1, 0) and
  (3, 3, 0) give mental `2×1.0 + 3×1.5 = 6.5`, social `1×1.0 + 3×1.5 = 5.5`, physical `0`; a planned training of 75
  minutes adds only to physical; an event crossing midnight counts only its hours on `day`; `AxisBand.of(6.5, 4.0)` is
  `NAGY`, `of(2.0, 4.0)` is `KICSI`. Run it, see it fail.
- [ ] Implement with the same clipping `DemandCalculator` already uses for the demand sum. Run, pass, commit.
- [ ] **A workout counted once (owner, 2027-01-02: „redundáns lenne kétszer felvenni őket”).** The app's planned and
  logged gym and sport sessions already enter the demand through `CapacityTrainPort.sessions`; nothing is typed into
  the calendar for them. New rule in `CapacityDayService`: a busy calendar event that overlaps a train session of the
  same day by ≥ 50 % of the shorter of the two is the same thing: the session stays, the event's units are dropped and
  the list shows one row (the session, with the event's title when the session has no label). Test first
  (`CapacityDayDuplicateWorkoutIT`): a 75-minute planned session 18:00 and a calendar event „Edzés” 18:00–19:15 give one
  item and the session's physical units only; an event 17:00–17:20 next to it stays its own item.

### Task 2: The wire

**Files:** Modify `api/feature/boop/boop.yml` (`BoopCapacity`, its demand item), `BoopCapacityPort`,
`BoopCapacityAdapter`, `CapacityDayService`; test `.../capacity/BoopCapacityAxesIT.java`.

**Interfaces — Produces** (all additive, nullable for old clients): `BoopCapacity.percent: integer` =
`round(100 × ratio)`; `BoopCapacity.axes: { mental, social, physical }` each `{ units: number, band: kicsi|kozepes|nagy }`;
demand item gains `end: date-time`, `mental`, `social`, `physical` (0–3), `restores: boolean`, `confidence: number`.

- [ ] IT first: a seeded day with the Task 1 events returns `percent` equal to `round(100 × ratio)` and the three axes;
  the brief hash changes when an axis band changes. Fail, implement, pass.
- [ ] `ios/scripts/sync-openapi.sh`; extend `Brief.Capacity` decoding in `BoopCore` (lenient: every new field
  optional). `node scripts/gen-codemap.mjs`. Commit.

### Task 3: The ring model on the phone

**Files:** Modify `ios/BoopKit/Sources/BoopCore/Scores/DailyScores.swift`; test
`ios/BoopKit/Tests/BoopCoreTests/DailyScoresTests.swift`.

**Interfaces — Produces:** `ScoreKind.napiTeher` (raw value `napiTeher`, `title` = the owner's chosen word, one
constant); `dailyScores(_:)` returns four rings, the new one last; `ScoreRing.estimate: Bool`.

- [ ] Tests: ratio 0.86 → `percent 86`, `over false`; ratio 1.3 → `percent 130`, `over true`; `capacity == nil` →
  `percent nil`, accessibility „<név>: ma még nincs adat”; `tanulo == true` → `estimate true` and the accessibility
  sentence ends „, becslés”; verdict words in the sentence: „laza nap”, „rendben lesz”, „szoros, de belefér”, „túl sok
  lenne”. Fail, implement, pass.
- [ ] Fix every exhaustive `switch` over `ScoreKind` the compiler reports (`PMaPage` `pcHue` → `.sky`,
  `PScoreDetailPage`, `PScoreInfoSheet`, old `Boop/Ma/ScoreDetail*`). Commit.

### Task 4: The page's content builder

**Files:** Create `ios/BoopKit/Sources/BoopCore/Kapacitas/TeherContent.swift`; test `.../BoopCoreTests/TeherContentTests.swift`.

**Interfaces — Produces:** `struct TeherContent { ring: ScoreRing; verdict: String; sentence: String; axes: [TeherAxis];
focus: [TeherEvent]; all: [TeherEvent]; factors: [TeherFactor]; state: TeherState }`,
`enum TeherState { ready, learning(have: Int, need: Int), noCalendar, noData }`, `func teherContent(_ brief: Brief?) -> TeherContent`.
`focus` = the two heaviest non-feeding events by `mental + social + physical` weighted by minutes, then the one
feeding event with the highest weight; fewer when there are fewer.

- [ ] Tests: the selection above on five invented events; `noCalendarSaysSo`; learning with `labelledDays 2` gives
  `.learning(have: 2, need: 5)`; a stored label reads „te: merít”. Fail, implement, pass, commit.

### Task 5: The screens

**Files:** Create under `ios/Boop/Porcelan/Kapacitas/`: `PTeherPage.swift` (the `PScoreDetailPage` skeleton),
`PTeherHero.swift` (the drawing the owner chose on the spike), `PTeherAxes.swift`, `PTeherEvents.swift` (the focus
card and the every-event page), `PTeherLabelSheet.swift`, `PTeherInfoSheet.swift` (capacity factors). Modify
`ios/Boop/Porcelan/Ma/PMaPage.swift` (ring row: four), `ios/Boop/Porcelan/PorcelanShell.swift`
(`.score(.napiTeher)` → `PTeherPage`).

- [ ] Build from the approved spike stills; take the drawing code from the spike as the starting point, feed it from
  `TeherContent`. Drawings use fixed-size labels; chips stack at accessibility sizes (`PTeherChips` in the spike).
- [ ] The label drawer writes through the existing `KapacitasStore` feedback call and `KapacitasReloadGate`.
- [ ] States: learning, no calendar, no data, failed, offline (cached brief first), past day read-only.
- [ ] Walk every screen in the simulator at both text sizes, VoiceOver labels, swipe-back; fix what breaks.
- [ ] Fresh-context review of the step's diff (most capable model); fix Critical and Important, tests first.
- [ ] Gates: focused ITs + `ArchitectureTest`, `xcodebuild test` BoopKit and Boop, codemap, `lint-docs`. Docs:
  `docs/features/capacity.md` §2, `boop-ios.md`. Merge, deploy, install, live check; ÁLLAPOT in the issue.

## Step 2 — protected time and proposals

### Task 6: Protected time and clashes (pure)

**Files:** Create `.../capacity/service/ProtectedTimeCalculator.java`, `ClashDetector.java`, `ProtectedBlock.java`;
modify `CapacityProperties` (`mezo.capacity.protected.wind-down-min 60`, `wake-min 30`, `meal-min 30`,
`break-min 15`, `clash-min 10`); tests `ProtectedTimeCalculatorTest`, `ClashDetectorTest`.

**Interfaces — Produces:** `record ProtectedBlock(Kind kind, LocalDateTime start, LocalDateTime end)` with
`Kind { WIND_DOWN, SLEEP, WAKE, MEAL, TRAINING, BREAK }`; `List<ProtectedBlock> ProtectedTimeCalculator.blocks(DayAnchors a)`
where `DayAnchors(LocalDate day, LocalTime wake, LocalTime bedtime, List<Window> meals, Window training, List<Window> busyChains)`;
`record Clash(String eventKey, ProtectedBlock block, int minutes)`;
`List<Clash> ClashDetector.clashes(List<ProtectedBlock> blocks, List<CalendarEventView> events)`.

- [ ] Tests with exact values: bedtime 23:00, wake 06:30 → `WIND_DOWN 22:00–23:00`, `SLEEP 23:00–24:00` today and
  `00:00–06:30` (next day's part), `WAKE 06:30–07:00`; a meal window of 20 minutes is widened to 30; a gapless chain
  09:00–12:15 yields `BREAK 12:15–12:30`; an event 12:15–13:00 against `MEAL 12:30–13:15` is a clash of 30 minutes, an
  overlap of 9 minutes is none; `sleepCrossesMidnight`; `allDayAndFreeEventsAreNotClashes`; the training event itself is
  no clash. Fail, implement, pass, commit.

### Task 7: Wire, ports, proposals

**Files:** Modify `api/feature/boop/boop.yml` (`BoopCapacity.protected[]` `{kind, start, end}`, `clashes[]`
`{eventKey, kind, minutes}`, `peakHint: string|null`), `CapacityDayService`, `ProposalGenerator`; create
`capacity/port/CapacityMealWindowPort.java` + its adapter in `meal`; tests `ProposalGeneratorProtectedTest`, `BoopCapacityProtectedIT`.

- [ ] Tests: a clash yields one calendar to-do proposal on a `rendben` day, counted inside `proposals.max-per-week`;
  no generated proposal's target time overlaps a protected block; on the page order clash proposals come first; the
  peak-hour hint appears when the heaviest head-axis event sits in the lowest third of the hourly curve and a free hour
  exists in the top third. Fail, implement, pass, commit.

### Task 8: The screens of step 2

**Files:** Create `PTeherProposals.swift` (cards: one quiet wide button, an X to decline, undo after accepting),
`PTeherEffectsPage.swift` („minden hatása”), `PHetTerhePage.swift` (the week: seven small dials, past moves and how
they turned out, „Kérek más javaslatot”; named „A hét terhe” because Ma already has a page called „A heted”),
`PVedettIdokPage.swift`; modify `PTeherHero.swift` (protected segments, the clash and the chain in the limit's red);
delete `ios/Boop/Kapacitas/*`, `ios/Boop/Nap/DayCapacity.swift`; modify `ios/Boop/Shell/HiddenAreas.swift`
(`.kapacitas` no longer hidden; check every `isHidden` caller so no old-look door re-opens).

- [ ] Accept / decline / undo / regenerate go through the existing `KapacitasClient` + `KapacitasOutbox`
  (offline-first, `clientRef`). Parity list from the spec §7 ticked in the issue.
- [ ] Walk-through at both sizes, review, gates, docs (`capacity.md`, `boop-ios.md`, `terkep.md` row), merge,
  deploy, install, live check; ÁLLAPOT.

## Step 3 — reflection and learning

### Task 9: Storage and the learner (pure)

**Files:** Create Liquibase `backend/src/main/resources/db/changelog/1.1.0/<stamp>_capacity_reflection.sql`
(`capacity_event_reflection(id, created_by, event_key, occurred_on, effect, source, created_at, unique(created_by, event_key, occurred_on))`,
`capacity_axis_reflection(id, created_by, day, mental, social, physical, created_at, unique(created_by, day))`);
`ResetDatabase`; create `.../capacity/service/EffectLearner.java`, `AxisFactorLearner.java`; tests `EffectLearnerTest`, `AxisFactorLearnerTest`.

**Interfaces — Produces:** `Optional<Effect> EffectLearner.effective(List<Vote> newestFirst)` (weight of the k-th
newest vote = `0.5^(k/8)`, tie → the newest); `Optional<Prior> EffectLearner.kindPrior(List<Vote> votesOfGroup, int distinctEvents)`
(needs ≥ 5 votes and ≥ 3 events; `strength = n / (n + 3.0)`); `boolean EffectLearner.askAgain(List<Vote> newestFirst, int occurrencesSinceAsked, boolean dayHeavier)`;
`double AxisFactorLearner.next(double current, List<AxisAnswer> lastWeek, int answeredDaysTotal)`.

- [ ] Tests: one vote `drains` → `drains`; votes newest-first `feeds, drains, drains` → `drains`; `drains, feeds` tie →
  `drains` (the newest); 4 votes over 3 events → no prior, 5 over 3 → strength `5/8`; stable answer + 2 occurrences since
  asked → `false`, 5 → `true`, any with `dayHeavier` → `true`; axis factor with 6 answered days stays `1.0`, with 7 days
  and five „nehezebb” moves from `1.00` to `1.05`, never above `1.3` nor below `0.7`. Fail, implement, pass, commit.

### Task 10: The reflection API

**Files:** Modify `api/feature/capacity/capacity.yml`; create `ReflectionService`, controller methods; modify
`EventScoringService.applyFeedback` (reads the effective label), `DemandCalculator` (axis factors),
`CapacityDayService` (base recomputed with the factors); tests `ReflectionIT`, `EffectsIT`.

**Interfaces — Produces:** `PUT /api/capacity/reflections/{date}` body `{ axes?: {mental?, social?, physical?: lighter|expected|heavier}, events?: [{eventKey, effect: drains|neutral|feeds}] }`
(date window today−7..today); `GET /api/capacity/reflections/{date}/ask` → `{ front: [event], rest: [event] }` (front =
the 3–5 heaviest plus low-confidence and not-yet-stable recurring ones, minus those `askAgain` rules out);
`GET /api/capacity/effects` → `{ drains: [item], feeds: [item], waiting: [{label, have, need}] }`, an item only from 3 votes.

- [ ] ITs: `replayIsIdempotent`; a page label and an evening vote for the same occurrence are one row; a second
  occurrence's opposite vote flips the series' effect in the next brief; `effects` lists „hat alkalomból ötször” data
  as counts (`of`, `times`), never a sentence. Fail, implement, pass, sync OpenAPI, commit.

### Task 11: The evening step and „Mi tölt, mi merít”

**Files:** Create `ios/Boop/Porcelan/Ritmus/PEsteTeherPage.swift`, `ios/Boop/Porcelan/Kapacitas/PToltMeritPage.swift`,
`BoopCore/Kapacitas/ReflectionModel.swift` (+ `OutboxKind.kapacitasReflection`, `clientRef` = `reflection-<date>`);
modify `ios/Boop/Ritmus/EsteFlow.swift` (one optional step after „A nap mérlege”, skipped silently when the day has
no event and no capacity); tests `ReflectionModelTests`.

- [ ] Tests: skipping the step sends nothing; answers queue offline and flush once; the step is absent without events.
- [ ] Screens from the spike stills: axis rows, event cards (front, then „mind”), no second day-level rating.
  „Mi tölt, mi merít”: two cards and the waiting tiles (`PCWaitTile`, whole-word counts).
- [ ] Walk-through at both sizes, final fresh-context review of the whole branch (most capable model), gates, docs
  (`capacity.md` §4–§9, `boop-ios.md`, feature index, roadmap row + milestone entry, decision `#` at the rebase,
  `atlas` skill table), merge, deploy, install, live check (production shows reflection rows after the first
  evening), tracker backup, final Hungarian report.

## Kész, ha

The acceptance list of `mezo-r36n9.643` (twelve items); each ticked with a test run, a still or a production read.
