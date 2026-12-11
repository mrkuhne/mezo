# Boop Szokások (Reggeli lánc · Esti lánc) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline, owner rule: one session) to
> implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring the server's habit engine into the Boop iPhone app as two chains (Reggeli lánc, Esti lánc) with a Ma
card, a Szokások room, a 7-step wizard, reminders, and Rutin / Szakértők wiring.

**Architecture:** The server keeps the engine (`feature/habit`); it gains one read endpoint (forgiving streaks) and a
nightly row materialisation. The app talks to it through a hand-written lenient client over `RawJSONClient` (as
`RutinClient`), caches the day in `ServerCache`, ticks through the shared `Outbox`, and keeps every rule that is pure
(chain building, "Most jön", re-anchoring, the Láncaid proposal, effort→number) in `BoopCore/Szokasok/`, unit-tested.
Screens port the approved spike (`spike/boop-szokasok`, `ios/Boop/Szokasok/SzokasokSpike.swift`, round 3 = commit
`3bab435c7`).

**Tech Stack:** Spring Boot 3 / Java 21, no schema change · SwiftUI iOS 26, BoopKit (BoopCore,
BoopDesign Világos `VK*` kit, Rutin `RT*` blocks), XCTest / Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-11-boop-szokasok-design.md` (decision #235). Issue `mezo-r36n9.380`.

## Global Constraints

- Visible names: **Szokások**, **Reggeli lánc**, **Esti lánc**. Never "rutin" for habits (Rutin is the plan), never
  "Mezo", never emoji, no points/levels/badges shown (the server `xp` field is stored as an effort number only).
- At most **5 active habits per chain** when adding; a chain already over 5 shows all with the hint „sok szokás —
  érdemes pihentetni egyet".
- App shows chains with daypart `MORNING` and `EVENING` only; `DAY` stays hidden. Derived habits are never hand-ticked
  (server 409 `HABIT_NOT_MANUAL`). Manual ticks for yesterday only from the room (server window = 1 day).
- Streak: a chain day counts when every active habit of that chain is `done`; **one miss per rolling 7 days is
  forgiven**; a second miss ends it; a paused chain day and a kímélő day are skipped, never a miss; an unopened day is a
  miss. After a break the copy is „Kezdjük újra"; best streak is kept. No red zero.
- Reminders: Reggeli = wake + 10 min, Esti = bed target − 60 min; wake/bed from the Rutin sleep step when there is a
  running Rutin, else 06:30 / 22:30; only when the chain has a pending habit; default strength Értesítés.
- Look: Világos kit + the spike's pieces (filling ring `SZRing`, week dots `SZStreak`, icon tiles `SZTile`, "miért?"
  bubble `SZWhy`, floating effort gauge, bead chain). Chain hue: Reggeli `VK.terheles`, Esti `VK.alvas`. Reduce Motion
  turns every float/burst/bounce into a fade. Dynamic Type to AX5; VoiceOver labels on every control.
- Release switch `SzokasokFeature` (UserDefaults key `szokasokEnabled`, default **off**) gates the Ma card, the room
  entry, the Rutin step and the Megtartom flow until the old-habit clean-up (Task 6) and S2 are done; flipped to default
  on in Task 15.
- Production data: reads free; writes only those listed under „Amire most adsz engedélyt".

## Review Focus

1. **His wake/bed habits never tick** — „Ébredés időben" and „Lefekvés időben" show 0 done in 30 days on production
   while he logs sleep. A ring that never fills kills the feature. Task 2 adds a test reproducing the evaluation with a
   real-shaped Health night and fixes the cause (window source or day assignment).
2. **Tick while offline, then the server says 409** (habit became derived, or day closed) — the optimistic tick must
   roll back and say so quietly, not loop in the outbox (Task 3 test `untickRollsBackOn409`).
3. **Day rollover with the app open** — after midnight Ma must read the new day, not tick yesterday's row (Task 3
   test `todayKeyFollowsClock`).
4. **A chain with every habit end-of-day or next-morning** (Esti) — "Most jön" must not be empty-but-blocking; it shows
   the first manual one or „este dől el" (Task 3 test `nextSkipsEndOfDay`).
5. **Rutin draft saved by the old build** (version 2) resumed after the update — must land on the same page (Task 12
   test `migratesV2DraftPastAlvas`).

---

## File Structure

Server (`backend/src/main/java/io/mrkuhne/mezo/feature/habit/`):
- `service/HabitStreakService.java` (new) — reads `habit_day` (365 d), chains, kímélő days; returns per-chain streaks.
- `service/HabitStreakCalculator.java` (new, pure) — the rule over a day list; unit-tested.
- `controller/HabitController.java` — `getHabitStreaks`.
- `service/HabitJob.java`, `service/HabitService.java` — `materializeDay(userId, date)` before `closePast`.
- `api/feature/habit/habit.yml` (+ merged `api/openapi.yml`) — `GET /api/habit/streaks`, schemas.

iOS core (`ios/BoopKit/Sources/BoopCore/Szokasok/`, new folder):
- `HabitWire.swift` — lenient Codable mirrors of `HabitResponse`, `HabitDayResponse`, `HabitCatalogResponse`
  (`HabitChainAdmin`/`HabitDefAdmin`), `HabitFormationResponse`, streaks, suggest; request bodies.
- `HabitClient.swift` — every call over `RawJSONClient`.
- `HabitChains.swift` — pure: catalog + day + streaks → `[SzChainView]`, `next(in:)`, active chain by clock.
- `HabitOutbox.swift` — `OutboxKind.habitTick` / `.habitUntick` payload + sender.
- `HabitStore.swift` — `@MainActor @Observable`: cached day (`ServerCache` key `szokasok/day`), refresh, optimistic tick.
- `HabitDraft.swift` — the wizard draft (versioned, resumable), effort→xp, build create/update requests.
- `ChainEdit.swift` — pure reorder with re-anchoring.
- `LancaidProposal.swift` — the Rutin step's proposal table.
- `HabitReminders.swift` — the two chain reminders' times.

iOS app (`ios/Boop/Szokasok/`): `SzokasokFeature.swift`, `SzokasokKit.swift` (ring, streak, tile, why bubble, burst,
float icon, gauge — lifted from the spike), `SzokasokMaCard.swift`, `SzokasokRoom.swift`, `SzokasHabitPage.swift`,
`SzokasVarazslo.swift`, `SzokasEditor.swift`, `LancSzerkeszto.swift`, `BoopJavasolSheet.swift`. The spike file itself
is never merged (it stays on `spike/boop-szokasok`); its views are copied in and renamed.

Touch points: `ios/Boop/Ma/MaSections.swift`, `ios/Boop/Ma/MaPage.swift`, `ios/BoopKit/Sources/BoopCore/Ritmus/Outbox.swift`,
`RitmusClient.swift`, `Reminders/Reminder.swift`, `ios/Boop/Emlekeztetok/ReminderHub.swift`,
`BoopCore/Rutin/{RutinFlow,RutinDraft}.swift`, `ios/Boop/Rutin/{RutinSteps,RutinHub,RutinFoodModel}.swift`,
`ios/Boop/Szakertok/SzakertokCards.swift`.

---

## S1 — Ma card, room, check-off, streak (behind the switch)

### Task 1: Server — forgiving streaks endpoint

**Files:**
- Create: `service/HabitStreakCalculator.java`, `service/HabitStreakService.java`
- Modify: `controller/HabitController.java`, `api/feature/habit/habit.yml`, `api/openapi.yml` (regenerate via `api/generate/merge.yml` flow)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/habit/HabitStreakCalculatorTest.java`, `HabitStreakApiIT.java`

**Interfaces:**
- Produces: `GET /api/habit/streaks` → `HabitStreaksResponse { chains: [HabitChainStreak] }`,
  `HabitChainStreak { chainKey: string, daypart: MORNING|DAY|EVENING, streakDays: int, bestStreakDays: int,
  forgivenThisWeek: bool, lastCountedDate: date|null, week: [HabitStreakDay] }`,
  `HabitStreakDay { date, state: done|missed|forgiven|skipped|ahead }` (Monday-first, current ISO week — feeds the spike's
  week dots). operationId `getHabitStreaks`.
- `HabitStreakCalculator.compute(List<DayOutcome> oldestFirst, LocalDate today) -> Result`, where
  `DayOutcome(LocalDate date, Kind kind)` and `Kind { COUNTED, MISSED, SKIPPED }`.

- [ ] **Step 1: Write the failing unit tests** — `HabitStreakCalculatorTest`:
  `allCountedGivesLength` (5×COUNTED → streak 5, best 5); `oneMissIn7Forgiven` (C,C,M,C,C → streak 5, forgivenThisWeek
  true); `secondMissIn7Ends` (C,M,C,M,C → streak 1); `missesEightDaysApartBothForgiven` (M at day 1 and day 9 between
  COUNTED → unbroken); `skippedNeitherCountsNorBreaks` (C,S,S,C → streak 2); `todayPendingDoesNotBreak` (today has no
  outcome yet → yesterday's streak stands); `bestKeptAfterBreak` (10 C, 2 M in 3 days, 2 C → streak 2, best 10).
  A forgiven miss holds the streak but does not add a day.
- [ ] **Step 2: Run** `./mvnw -q test -Dtest=HabitStreakCalculatorTest` → FAIL (class missing).
- [ ] **Step 3: Implement the calculator** — one pass oldest→newest keeping the dates of misses in the last 7 days;
  a miss with another miss within the previous 6 days ends the run.
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Contract** — add the path + schemas to `habit.yml`, merge into `api/openapi.yml`, regenerate the
  server interfaces (`./mvnw -q generate-sources`).
- [ ] **Step 6: Write `HabitStreakApiIT`** (Testcontainers): seeds a MORNING chain with 2 habits; days: 3 perfect, 1 with
  one missed, 2 perfect, a kímélő day (`RecoveryPeriodEntity` covering it), today pending → expects `streakDays=5`,
  `forgivenThisWeek=true`, kímélő day `skipped`; a paused EVENING chain → `streakDays=0`, all its days `skipped`.
- [ ] **Step 7: Implement `HabitStreakService.streaks(UUID user)`** — day outcome per chain: SKIPPED when the chain is
  inactive, the day is in `RecoveryPeriodService.fuelDays(user, from, to)`, or the chain has no rows that day before its
  first ever row; COUNTED when all rows of active defs are `done`; else MISSED (pending rows of past days count as MISSED,
  today never). Window 365 days. Controller method `getHabitStreaks`.
- [ ] **Step 8: Run** `./mvnw -q verify -Dit.test=HabitStreakApiIT -Dmezo.test.use-testcontainers=true` → PASS.
- [ ] **Step 9: Commit** `feat(api): habit streaks endpoint with one forgiven miss a week (mezo-r36n9.380)`

### Task 2: Server — an unopened day is a real miss; wake/bed evaluation fixed

**Files:**
- Modify: `service/HabitService.java` (`materializeDay`), `service/HabitJob.java`, possibly `service/HabitEvaluator.java`
- Test: `HabitJobMaterializeIT.java`, `HabitEvaluatorIT.java` (extend)

**Interfaces:**
- Produces: `HabitService.materializeDay(UUID userId, LocalDate date)` — creates the missing rows of every active def in
  an active chain for `date`, only for a user who has any `habit_day` row in the last 30 days; idempotent.

- [ ] **Step 1: Failing IT** `unopenedYesterdayBecomesMissed`: habit user with rows on day −2, none on −1; run
  `HabitJob.runClose()` with clock = today → day −1 rows exist, manual ones `missed`, a satisfied derived one `done`.
  `neverUsedUserGetsNoRows`: a user with no rows → still zero rows.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** `materializeDay`; `runClose` calls it for `today.minusDays(1)` before `closePast`.
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Reproduce Review Focus 1** — read production (SELECT only) how his sleep rows and the
  `sleep_wake_window` / `bedtime_next_day` inputs look for 3 recent days (values stay out of the repo); write a failing
  `HabitEvaluatorIT` case with an invented night of the same shape; fix the cause in `HabitEvaluator`; PASS.
- [ ] **Step 6: Run** the habit ITs + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true` → PASS.
- [ ] **Step 7: Commit** `fix(api): materialise unopened habit days; wake/bed habits tick from Health sleep (mezo-r36n9.380)`

### Task 3: BoopCore — wire, client, chains, outbox, store

**Files:**
- Create: `BoopCore/Szokasok/{HabitWire,HabitClient,HabitChains,HabitOutbox,HabitStore}.swift`
- Modify: `BoopCore/Ritmus/Outbox.swift` (two kinds), `RitmusClient.swift` (route them)
- Test: `ios/BoopKit/Tests/BoopCoreTests/Szokasok/{HabitChainsTests,HabitStoreTests,HabitWireTests}.swift`

**Interfaces:**
- `HabitClient(raw:)`: `day(_ date: String) -> SzDay`, `catalog() -> SzCatalog`, `streaks() -> [SzStreak]`,
  `check(key:date:)`, `uncheck(key:date:)`, `formation(key:) -> SzFormation`, `createChain`, `updateChain(id:_:)`,
  `reorder(chainId:defIds:)`, `createDef(_:) -> SzDefAdmin`, `updateDef(id:_:)`, `deleteDef(id:)`,
  `suggest(_:) -> [SzSuggestion]`; all `throws(PlanFetchError)`.
- `OutboxKind.habitTick`, `.habitUntick` (append at the end; never rename), payload `HabitTickPayload { key, day }`.
- `HabitChains.build(catalog:day:streaks:) -> [SzChainView]` (MORNING then EVENING; DAY dropped);
  `SzChainView { key, daypart, title, hue: .morning|.evening, habits: [SzHabitView], done, total, streak: SzStreak?, overCap: Bool }`;
  `SzHabitView { key, defId, title, position, mode, metric, status, hint, anchorKey, anchorCopy, celebration, strengthPct, timing: .now|.endOfDay|.nextMorning }`.
- `HabitChains.next(in: SzChainView) -> SzHabitView?` — first pending by position with `timing == .now`; after a tick,
  a pending habit anchored to the ticked one wins.
- `HabitChains.active(_ chains:, now: Date, eveningFrom: DateComponents) -> SzChainView?` — morning until the Esti
  reminder time, then evening.
- `HabitStore` (`@MainActor @Observable`): `chains`, `phase: .cached|.fresh|.failed`, `refresh()`, `tick(_ key)`,
  `untick(_ key)`, `todayKey`.

- [ ] **Step 1: Failing tests** — `buildDropsDayChainAndOrdersByPosition`; `nextSkipsEndOfDay` (Esti: koffein-határ
  endOfDay, képernyő le manual pending, lefekvés nextMorning → next = képernyő le); `nextFollowsAnchorAfterTick`;
  `overCapFlagsSixHabits`; `untickRollsBackOn409` (StubTransport 409 `HABIT_NOT_MANUAL` → status back to pending,
  outbox item dropped as `.rejected`); `todayKeyFollowsClock` (store clock moved past midnight → `todayKey` changes and
  `refresh()` asks the new date); `wireDecodesLeniently` (unknown enum value / missing optional fields).
- [ ] **Step 2: Run** `swift test --package-path ios/BoopKit --filter Szokasok` → FAIL.
- [ ] **Step 3: Implement** wire + client (paths from `habit.yml`), `HabitChains`, outbox kinds + sender (map 409 →
  `.rejected`, offline → `.offline`), store (cache read first, refresh behind; optimistic tick writes the ledger then
  the outbox; `timing` from metric: `no_stim_after`, `last_meal_before` → endOfDay; `bedtime_next_day` → nextMorning).
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(boop): Szokások core — client, chains, offline tick (mezo-r36n9.380)`

### Task 4: The Ma card

**Files:**
- Create: `ios/Boop/Szokasok/{SzokasokFeature,SzokasokKit,SzokasokMaCard}.swift`
- Modify: `ios/Boop/Ma/MaSections.swift` (`case szokasok`, param `hasSzokasok`), `ios/Boop/Ma/MaPage.swift`
- Test: `ios/BoopTests/MaSectionsTests.swift` (extend)

**Interfaces:**
- `maSections(…, hasSzokasok: Bool = false)` puts `.szokasok` right after `.szakertok` (before `.tanulas`), today only.
- `SzokasokMaCard(store: HabitStore, onOpenRoom:, onOpenWizard:, onOpenLog: (SzLogTarget) -> Void)`;
  `SzLogTarget { weight, workout, breakfast, sleep, dayClose }` from the metric.

- [ ] **Step 1: Failing test** `szokasokSitsUnderSzakertok` and `szokasokTodayOnly`.
- [ ] **Step 2: Run** `xcodebuild test … -only-testing:BoopTests/MaSectionsTests` → FAIL.
- [ ] **Step 3: Implement** — lift `SZRing`, `SZStreak` from the spike into `SzokasokKit.swift`; the card as the spike's
  `SZMaCard`: two halves (ring, „N nap" or „Kezdjük újra", week dots with hollow = forgiven), „Most jön" row; button
  „Megvan" (manual → `store.tick`), „Rögzítem" (derived → `onOpenLog`), none for nextMorning („holnap reggel az
  alvásodból derül ki"); chain complete → „Tökéletes reggel/este" + his celebration line, `.sensoryFeedback(.success)`;
  empty state „Építsd fel a reggeli láncod" (opens wizard; before S2 opens the room). Card tap → room.
  `SzokasokFeature.enabled` gates the section. VoiceOver: „Fehérjés reggeli, még hátravan, koppints a pipáláshoz".
- [ ] **Step 4: Run** tests → PASS; build; simulator screenshots: filled / empty / complete / AX5 / iPhone SE width.
- [ ] **Step 5: Commit** `feat(boop): Szokások card on Ma (mezo-r36n9.380)`

### Task 5: The Szokások room and the habit page

**Files:**
- Create: `ios/Boop/Szokasok/{SzokasokRoom,SzokasHabitPage}.swift`
- Modify: navigation entry from the Ma card (`navigationDestination` + `.vkPage()`), Boop chat link if the chat has a
  room-link table (else skip, list in report)

**Interfaces:**
- `SzokasokRoom(store:)` — the spike's `SZRoom`: hero with two big rings + best streak, chain cards (rope, ticks,
  „adatból" badge, „miután: …", strength %), yesterday's manual ticks („Tegnap" toggle on manual rows), „Építs újat"
  tiles (wizard / Boop javasol — S2; before S2 hidden), Emlékeztetők group (S2; hidden before).
- `SzokasHabitPage(habit:client:)` — recipe sentence, formation from `formation(key:)`: four stages, „Még gyűlik az
  adat: N ismétlés a becslésig" under 5, range „még 3–6 hét", „Beérett: magától megy. Láncolj rá újat.", 8-week grid,
  weekday row, context signals.

- [ ] **Step 1:** Implement both from the spike, data from `HabitStore` / `HabitClient`; loading = cached chains,
  error = quiet line with „Újra", offline = cached + „nincs net" badge.
- [ ] **Step 2:** Build; simulator check of room, habit page (with and without formation data), AX5, Reduce Motion.
- [ ] **Step 3: Commit** `feat(boop): Szokások room and habit page (mezo-r36n9.380)`

### Task 6: Old habits clean-up (production, owner-approved list)

- [ ] **Step 1:** Apply exactly the owner's per-habit answer given with this plan's OK (chat 2026-12-11; the list is
  kept out of the repo): each „Kivezetjük" = `DELETE /api/habit/defs/{id}` through the app's own account (soft delete,
  history kept) or the admin service; „Átnevezzük" = `PATCH` title. No done-row is deleted.
- [ ] **Step 2:** Verify with a SELECT: active defs per chain = the approved list; done-rows count unchanged.
- [ ] **Step 3:** `bd comments add mezo-r36n9.380` with counts only (no titles).

**S1 merge:** rebase, local `--no-ff` merge, push, CODEMAP regenerate, deploy (backend), check `GET /api/habit/streaks`
live with his token returns his two chains.

---

## S2 — Wizard, editor, chain editor, reminders, AI

### Task 7: The wizard

**Files:**
- Create: `BoopCore/Szokasok/HabitDraft.swift`, `ios/Boop/Szokasok/SzokasVarazslo.swift`
- Test: `BoopCoreTests/Szokasok/HabitDraftTests.swift`

**Interfaces:**
- `HabitDraft { version = 1, step: Int, chainKey, anchor: SzAnchor (.habit(key) | .moment(String) | .own(String)),
  act: String, effort: [Int] (4 × 0…2), tick: .manual | .derived(metric), celebration: String, editingDefId: String? }`;
  `HabitDraftStore(directory:)` (`szokas-draft.json`).
- `HabitDraft.xp -> Int` = `5 + Int((Double(effort.sum) / 8 * 10).rounded())` (range 5…15).
- `HabitDraft.createRequest(chain: SzChainView) -> SzDefCreate` — `framework: FOGG`, `anchorHabitKey` for
  `.habit`, else `anchorCopy`; `celebration`; `mode`/`metric`; position = end.
- `HabitDraft.needsPark(chain:) -> Bool` — chain active count ≥ 5.
- Derived metrics offered in plain words: `weight_logged_today` „Mérlegelés", `training_done_today` „Edzés",
  `breakfast_protein` „Fehérjés reggeli", `sleep_wake_window` „Ébredés időben", `bedtime_next_day` „Lefekvés időben",
  `no_stim_after` „Koffein-határ", `last_meal_before` „Konyha zárva", `ritual_closed` „Napzárás", plus the remaining
  `HabitEvaluator.SUPPORTED_METRICS` with names chosen by the builder.

- [ ] **Step 1: Failing tests** `xpMapsEffortToFiveFifteen` (all 0 → 5, all 2 → 15, sum 4 → 10);
  `createRequestAnchorsToHabit`; `createRequestFreeTextAnchor`; `parkNeededAtFive`; `draftRoundTripsOnDisk`.
- [ ] **Step 2: Run** → FAIL. **Step 3:** implement. **Step 4:** PASS.
- [ ] **Step 5:** Screens from the spike round 3: steps lánc / horgony (icon tiles, „miért?" with reserved height so
  nothing jumps) / pici tett (size meter, idea tiles, dictation via the app's existing voice input) / nehézség (one card,
  floating gauge above „Tovább" that shrinks while scrolling, `onScrollPhaseChange`) / pipálás / ünneplés / vállalom
  (bead chain, the new bead drops in; when parking, the owner picks which habit „pihen" → `updateDef(isActive:false)`
  before create). „Félbehagyod?" keeps the draft. Save: create (+ park), then `store.refresh()`, success haptic, close.
  Editing opens at „Vállalom" with the def's fields; a CLEAR habit opens in the editor (Task 8), never the wizard.
- [ ] **Step 6:** Simulator walk of all 7 steps, resume after close, AX5, Reduce Motion, SE width.
- [ ] **Step 7: Commit** `feat(boop): Szokás varázsló (mezo-r36n9.380)`

### Task 8: Habit editor and chain editor

**Files:**
- Create: `BoopCore/Szokasok/ChainEdit.swift`, `ios/Boop/Szokasok/{SzokasEditor,LancSzerkeszto}.swift`
- Test: `BoopCoreTests/Szokasok/ChainEditTests.swift`

**Interfaces:**
- `ChainEdit.move(_ habits: [SzHabitView], from: Int, to: Int) -> (order: [String], anchorUpdates: [String: String?])`
  — re-anchors every habit that was anchored to its old predecessor to its new one; foreign / free-text anchors kept.

- [ ] **Step 1: Failing tests** `moveReanchorsPredecessorChain`, `moveKeepsForeignAnchor`, `moveFirstClearsAnchor`.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Editor (title, act, anchor, tick mode, celebration, effort; CLEAR fields shown read-only-correct,
  switching recipe names what is lost) and chain editor (up/down → `reorder` + `updateDef` anchor updates, pause chain,
  rename, delete habit with two taps, „Új szokás ebbe a láncba").
- [ ] **Step 6: Commit** `feat(boop): habit and chain editors (mezo-r36n9.380)`

### Task 9: Chain reminders

**Files:**
- Create: `BoopCore/Szokasok/HabitReminders.swift`
- Modify: `BoopCore/Reminders/Reminder.swift` (`ReminderLink.habitChain(daypart: String)`), `ios/Boop/Emlekeztetok/ReminderHub.swift`
  (done keys + tap routing), room's Emlékeztetők group
- Test: `BoopCoreTests/Szokasok/HabitRemindersTests.swift`, `ReminderPlannerTests` (extend)

**Interfaces:**
- `HabitReminders.times(wake: DateComponents?, bed: DateComponents?) -> (morning: DateComponents, evening: DateComponents)`
  — wake + 10 min / bed − 60 min; nil → 06:30 / 22:30 as the source.
- `HabitReminders.seed(existing: [Reminder], times:) -> [Reminder]` — ensures one `.habitChain` reminder per chain
  (title „Indul a reggeli láncod" / „Jön az esti láncod", note = first pending habit), keeps his own overrides.
- Done keys: a chain with no pending `timing == .now` habit marks today's occurrence done.

- [ ] **Step 1: Failing tests** `defaultsWhenNoRutin`, `wakePlusTen`, `bedMinusSixty`, `seedKeepsOverride`,
  `doneChainSkipsOccurrence`.
- [ ] **Step 2–4:** FAIL → implement → PASS; recompute after every tick, on app open and background refresh (existing
  hub entry points). Tap → room with that chain open and „Most jön" highlighted.
- [ ] **Step 5: Commit** `feat(boop): Reggeli/Esti lánc reminders (mezo-r36n9.380)`

### Task 10: Boop javasol + formation notification

**Files:** Create `ios/Boop/Szokasok/BoopJavasolSheet.swift`; possibly modify the HABIT_FORMATION notification routing.

- [ ] **Step 1:** Sheet → `suggest`; each card opens the wizard pre-filled; 503 → quiet „Most nem érek rá javasolni" card.
- [ ] **Step 2:** Check whether HABIT_FORMATION reaches the iPhone push/notification path (grep the notification
  dispatch for app channels). If web-push only, route it to the app path with a deep link to the habit page; otherwise
  only add the deep link handling.
- [ ] **Step 3:** Simulator check; **Commit** `feat(boop): Boop javasol szokást; formation deep link (mezo-r36n9.380)`

**S2 merge** (+ deploy if the server changed).

---

## S3 — Rutin „Láncaid", Rutin tile, Megtartom

### Task 11: Láncaid proposal (pure)

**Files:** Create `BoopCore/Szokasok/LancaidProposal.swift`; test `BoopCoreTests/Szokasok/LancaidProposalTests.swift`.

**Interfaces:**
- `LancaidProposal.make(goal: EvadGoalKind, existing: [SzChainView]) -> (morning: [SzProposedHabit], evening: [SzProposedHabit])`
  — morning core `sleep_wake_window`, `weight_logged_today`, `breakfast_protein`; evening core `no_stim_after`,
  `last_meal_before`, `bedtime_next_day`; lean bulk / izomépítés drop `last_meal_before`; existing habits kept, only
  missing core added; never over 5 per chain. `SzProposedHabit { metric, title, isNew }`.

- [ ] **Step 1: Failing tests** `fogyasGetsBothCores`, `bulkDropsKitchenClosed`, `keepsExistingAddsMissing`,
  `neverOverFive`. **Step 2–4:** FAIL → implement → PASS. **Step 5: Commit.**

### Task 12: Rutin wizard step „Láncaid"

**Files:** Modify `BoopCore/Rutin/RutinFlow.swift`, `BoopCore/Rutin/RutinDraft.swift`, `ios/Boop/Rutin/RutinSteps.swift`
(+ a new `ios/Boop/Rutin/RutinLancaid.swift` like `RutinArany.swift`), `ios/Boop/Rutin/RutinFoodModel.swift`
(`afterApprove`), `RTJovahagy` recap row. Tests: `BoopCoreTests/Rutin/RutinFlowTests.swift`, `RutinDraftTests.swift`.

**Interfaces:**
- `RutinStep.lancaid` after `.alvas`, numbered (count 21 → 22).
- `RutinDraft.currentVersion = 3`; `lancaid: LancaidChoice (.accept | .edited([SzProposedHabit], [SzProposedHabit]) | .skip)`;
  `migrate()`: v1 → existing shift, then v2 → `if step > flowIndex(.alvas) { step += 1 }`; store accepts 1, 2, 3.
- `afterApprove` creates the accepted chains/habits best-effort (missing MORNING/EVENING chain created first); a failure
  leaves the Rutin and sets a flag the Ma card reads („Fejezd be a láncaid").

- [ ] **Step 1: Failing tests** `lancaidIsNumberedAfterAlvas`, `migratesV2DraftPastAlvas` (v2 draft at the approve page
  reopens on approve), `migratesV2DraftBeforeAlvasUnchanged`, `v1StillMigrates`.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Step screen (two chains as bead previews, Így jó / Átírom / Most kihagyom), only when
  `SzokasokFeature.enabled`; otherwise the step is skipped in the flow. Simulator walk through a fresh Rutin and a modify.
- [ ] **Step 6: Commit** `feat(boop): Rutin Láncaid step (mezo-r36n9.380)`

### Task 13: Rutin page tile

- [ ] **Step 1:** In `RutinHub.swift` tiles add **Szokások** (both small rings + streaks) next to Edzésblokk / Étel / Alvás;
  tap → room. **Step 2:** simulator check. **Step 3: Commit.**

### Task 14: Megtartom → habit

**Files:** Modify `ios/Boop/Szakertok/SzakertokCards.swift` (`resultRecorded`), the Szakértők decide flow.

- [ ] **Step 1:** On `.keep` (when `SzokasokFeature.enabled`) open the wizard pre-filled: act = experiment `title`,
  chain = Esti when the experiment's ask/metric is evening-ish (bed, screen, caffeine, dinner keywords), else Reggeli;
  anchor = last habit of that chain; starts at „Vállalom".
- [ ] **Step 2:** Toast: „Rögzítve · beépült a láncodba" only when the wizard saved, else „Rögzítve".
- [ ] **Step 3:** Simulator check with a fixture experiment; **Commit.**

---

### Task 15: Switch on, docs, gates, ship

- [ ] **Step 1:** `SzokasokFeature.defaultOn = true` (Task 6 done, S2 merged).
- [ ] **Step 2:** Docs: rewrite `docs/features/habit.md` for the iPhone; `docs/features/boop-ios.md` (Szokások section);
  feature-index row; handbook pages (new `docs/boop-handbook/02-ma/szokasok.md` or the section the README dictates,
  Rutin page, Szakértők page); `_funkciok.json` habit rows → app status; `_kiadasok.json` per merge; `_jegyek.json` row
  for `mezo-r36n9.380`; milestone entry.
- [ ] **Step 3:** Gates: backend focused habit ITs + `ArchitectureTest` (Testcontainers); `xcodebuild test` BoopKit + Boop;
  `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0/0.
- [ ] **Step 4:** Final fresh-context review (most capable model) of the whole branch; fix Critical/Important with a
  failing test first; minors as bd issues under the epic.
- [ ] **Step 5:** Merge, push, deploy, live check (streaks endpoint, his chains), install on the phone, walk Ma card →
  tick → room → wizard → Rutin tile. Notion sync once (`boop-notion-sync`), beads backup, `bd dolt push`, delete own
  simulator, Hungarian report.

## Kész, ha…

- [ ] Ma card: ring, „Most jön", streak with week dots, celebration, empty state, offline tick, cached instantly;
      SE width; AX5; VoiceOver labels; Reduce Motion.
- [ ] Room, habit page (formation stages, under-5 message), chain editor, wizard (resume after „Félbehagyod?"),
      editor; loading / error / offline states.
- [ ] Streak rules proven by server tests (forgiven miss, second miss, skipped kímélő day, paused chain, unopened day).
- [ ] His wake and bed habits tick from real Health sleep (Review Focus 1) — seen on production after one night.
- [ ] Reminders fire only with a pending habit; recomputed after a tick; per-chain switch respected.
- [ ] Rutin „Láncaid": accept / edit / skip; v2 draft migration; a failing habit write leaves the Rutin intact.
- [ ] Megtartom opens the pre-filled wizard; the toast never promises what did not happen.
- [ ] Old habits: production active list = the approved one; no done-row deleted.
- [ ] Gates green (backend ITs + ArchitectureTest; BoopKit + Boop tests; codemap; lint-docs 0/0).
- [ ] Docs + handbook + `_funkciok/_kiadasok/_jegyek/_dontesek` true; Notion `check` exits 0.
- [ ] Merged, deployed, live version checked, installed on the phone and walked through.

## Amire most adsz engedélyt

1. Merge to main after each slice (S1, S2, S3) and **deploy** the server after S1 (and S2/S3 if they touch it).
2. **Install** the app on the phone at the end (this session is the one that ships).
3. **Production data change:** the old-habit clean-up exactly as answered per habit with this OK (soft delete +
   one rename; done-rows untouched).
4. Production SELECTs of his sleep inputs for Review Focus 1 (reads; values stay out of the repo).
