# Atlas: one shared week of gym and sport — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline (the repo's default,
> `munkamenet` §The flow). Steps use checkbox (`- [ ]`) syntax.

**Goal:** The Sport page goes away; its week, editor, load, recovery and log live on the Edzés tab, and a sport is set up
with one save.

**Architecture:** The spike's screens are kept and wired to the stores the app already has (`SportStore`,
`SportScheduleStore`, `SportBodyStore`, `SportJournalStore`, `TrainClient`). Pure logic sits in `BoopCore/Sport`. The server
gains one endpoint, one read flag and three optional draft fields; no migration.

**Tech stack:** SwiftUI (iOS 26), Swift Testing, Spring Boot, OpenAPI contract first, Testcontainers ITs.

**Spec:** `docs/superpowers/specs/2027-01-02-atlas-edzes-kozos-het-design.md` · **Issue:** `mezo-r36n9.640` ·
**Spike, kept:** branch `spike/atlas-edzes-kozos-het`

**OK 2:** 2027-01-02, „jó lesz, de az előzmények gomb nem kell”: no history button on the Edzés tab; its one door is
„Korábbi alkalmak” at the bottom of Terhelés.

## Amire most adsz engedélyt

- Merge to main and push, step by step; a server deploy after Tasks 1–3 (they work with the app he has today).
- Installing the app on his phone. He only has to unlock it.
- Removing the old Sport page once every part of it has its new place.
- **Production data:** nothing is written by hand and no schema changes. His own saves write, as today.
- No new cost, and nothing is sent in his name.
- Shared file with `mezo-r36n9.620` (Edzés tab cards): three places there change, as agreed in that issue.

## Global constraints

- Look: Atlas · Porcelán only, `docs/IZLES.md`, `kanon.md`. Visible texts Hungarian; never "Mezo", an emoji or an arrow.
- Only the iPhone 17 Pro Max is checked, at the default and the largest text size.
- A session's length: „120 perc”; from three hours „5 óra 30 perc” (`hetSpan`). A time: „7:00” (`hetClock`).
- Saving a sport replaces only that sport's slots; every other slot goes back untouched.
- Two sports may not start at the same minute of a day; any other overlap only warns.
- Two gym days of an A–B block: gym days come from `BlockDaysReader`, never from the weekday alone.
- Keep `SportStore.delivered()` and `.onAnyDayChange`. A slot's id changes on every save: never keep one across a save.
- Commits carry `(mezo-r36n9.640)`; the decision number is `#TBD` until the last rebase.

## Review focus

1. He logs yesterday's volleyball from a past day's card: it must land on yesterday → Task 2.
2. The week changes, or the slots reload, while the sport sheet is open: a save must not bring back old slots of other
   sports → Task 4 (`saveSport` writes into the store's current list, not the list the sheet opened with).
3. He moves a slot he had skipped this week: the skip must follow, an advice skip must stay → Task 4.
4. The same sport twice on one day, at 10:00 and 18:00: both survive an edit and a Rutin approve → Tasks 1 and 4.
5. The server answers for the gym but not for sport: the week card shows the gym and no made-up zero → Task 6.

## Files

| File | Change |
|---|---|
| `api/feature/season/season.yml`, `api/feature/train/{train,train-sport}.yml` | optional slot fields · PUT event · `planned` |
| `backend/.../season/entity/SeasonDraftJson.java`, `mapper/SeasonMapper.java`, `service/SeasonTrainAdapter.java` | slot fields written |
| `backend/.../train/service/{SportService,WorkoutWindowQueryService}.java`, `service/sport/SportReadService.java`, `controller/TrainController.java` | event edit, `planned` |
| `BoopCore/Sport/{SportPlan,SportScheduleStore,SportScheduleClient,SportWire}.swift` | plan logic, bulk save, event edit, flag |
| `BoopCore/Sport/HetWeek.swift` (new) | `HetAlkalom`, `HetNap`, count and clocks, moved out of the spike's `PKozosHetModel.swift` and built from `SportOverview` |
| `BoopCore/Sport/HetHistory.swift` (new) | the log by week: sport records, gym workouts, waiting ones |
| `BoopCore/Rutin/RutinDraft.swift`, `BoopCore/Evad/EvadWire.swift`, `Boop/Porcelan/RutinVarazslo/PRVEdzes.swift` | the draft holds a list |
| `Boop/Porcelan/Edzes/KozosHet/*` | the spike's pages with real data; the preview keeps its in-memory store |
| `Boop/Edzes/EdzesRoom.swift`, `Boop/Porcelan/Edzes/{PEdzesView,PEdzesParts}.swift`, `Boop/EdzesFul/EdzesFulBuilder.swift` | routes and cards |
| `Boop/Nap/{MaWall,MaiPath,NapView,AreaRoom}.swift`, `Boop/RootView.swift` | doors |
| `Boop/Porcelan/Sport/{PSportPage,PSportTabs,PSportText}.swift` | removed last; the views still used move to `KozosHet/` |

---

### Task 1: The Rutin keeps every sport slot

**Interfaces, produced:** contract `SeasonSportSlot` + optional nullable `kind` (`training|match`), `location` (≤ 120),
`intensityLabel` (the schedule slot's own enum); `SeasonDraftJson.SportSlot(dayOfWeek, time, durationMin, sport, kind,
location, intensityLabel)` plus the old 4-argument constructor; `EvadSportSlot` with the same three optionals;
`RutinDraft.sportSlots: [EvadSportSlot]` and `RutinDraft.replaceSport(_ plan: SportPlan)`.

- [ ] **Contract** first, then the sync script of `ios/README.md` for the phone's copy.
- [ ] **Failing ITs** in `SeasonPortsIT`:
  - `replaceSlotsKeepsTwoSportsWithTheirOwnHoursKindAndPlace`: a draft with volleyball Mon 18:00 120 match „Sportcsarnok” and
    running Wed 06:30 45 → the schedule holds exactly these two with these values.
  - `replaceSlotsKeepsBothSlotsOfOneSportOnOneDay`: volleyball Sat 10:00 and 18:00 with different places → both, each with its own.
  - `replaceSlotsFallsBackToTodaysKindAndPlaceWhenTheDraftHasNone`: old 4-field JSON → today's kind, place, intensity stay.
- [ ] `mvnw test -Dtest=SeasonPortsIT -Dmezo.test.use-testcontainers=true` → FAIL, then implement in `replaceSlots`: a
  field set in the draft wins; else the current slot of the same day + sport + **time**; else the same day + sport; else `training`/null. → PASS.
- [ ] **Failing phone tests** in `RutinTests`: `aRutinOpenedAndSavedKeepsEverySportSlot` (two sports, three different hours,
  a match, a place: draft in → `sport` out is equal) and `theSportStepChangesOnlyItsSport`.
- [ ] Implement: `sportSlots` is the one source. `sportOn`, `sportDays`, `sportSessions`, `sportMinutes`, `sportName` become
  read-only and derived (`sportSessions` = number of slots), so `MacroMath`, `WeekWarnings`, `PRVFoodLines`, `PRVAlvas` and
  `RutinMotion` keep their calls. `sportIntensity` stays one answer per sport and fills `sportDetails` as today.
- [ ] `PRVSport` shows the sport cards of `PHetiRendPage` and opens `PSportlapSheet` on the draft, with the intensity question
  kept in the step; „Hányszor egy héten?” goes; `PRVHet` loses the sport rows.
- [ ] `RutinTests`, `PRVWizardTests`, `PRVApproveTests` → PASS. Commit.

### Task 2: The check logs the shown day

**Produced:** `SportLogSheet(tonight:lastRpe:withWhen:plannedFor: SportLogDay?, saved:)`, where
`struct SportLogDay { date: String; time: String?; minutes: Int?; kind: SportKind }` is in `BoopCore/Sport/SportModel.swift`.
The spike's `date:` on `SportLogSheet` and `SportSkipSheet` already names the day and dates the payload; it becomes this.

- [ ] **Failing test** `aPastDaysCheckWritesThatDay` in `QuickSheetsWhenTests`: `plannedFor` 2026-12-07 18:00 120 volleyball →
  the payload's date is 2026-12-07, its start 18:00 local, 120 minutes, volleyball.
- [ ] Implement; `EdzesRoom`'s sheet (`fulSportLog`) passes the selected day's item. The card of a coming day has no check.
- [ ] The sheets' words: nil date → „Kihagyod a mai röplabdát?”; 2026-12-11 → „Kihagyod a pénteki röplabdát?” and
  „Péntek, december 11. · 18:00”. Test both.
- [ ] PASS, `CaptureSheetTests` too (the „+” menu unchanged). Commit.

### Task 3: A one-off event can be changed; a lane item says whether it was planned

**Produced:** `PUT /api/train/sport-events/{id}` (`updateSportEvent`, body `SportEventCreateRequest`, 200 `SportEventResponse`,
400/401/404 as its neighbours); `SportService.updateEvent(UUID owner, UUID id, SportEventCreateRequest)`;
`SportLaneItem.planned: boolean` (required, default true); phone `SportLaneItem.planned: Bool` (missing = true),
`SportClient.updateEvent(id:_:)`, `SportScheduleStore.updateEvent(_ id: String, _ draft: SportEventDraft)`.

- [ ] **Failing ITs** in `SportEventContractIT`: `testUpdateSportEvent_shouldChangeEveryField_whenOwned`,
  `…_shouldReturn404_whenAnotherOwners`, `…_shouldReturn400RequiredField_whenDateMissing`, `…_shouldReturn401_whenUnauthenticated`.
- [ ] **Failing ITs** in `SportReadContractIT`: `testGetSportOverview_shouldMarkAnUnplannedSessionAsNotPlanned_whenItIsLoggedOnAFreeDay`
  and `…_shouldKeepPlannedTrue_whenAPlannedSlotIsDoneOrSkipped`.
- [ ] Implement. `planned` is set where the window is made (`WorkoutWindowQueryService`): made from a slot, an event or a block
  day → true; from a session or a workout alone → false. `Window` gets the component and keeps a 5-argument constructor = true. The fallback gym item (`gymInstances`) is false.
- [ ] Both ITs, `SportServiceIT`, `ArchitectureTest` → PASS.
- [ ] Store test `anEventIsReplacedInPlaceAndTheListStaysSorted` → PASS. Commit.
- [ ] **Merge Tasks 1–3, push, deploy**; check the version live and, read-only, that his schedule rows are unchanged.

### Task 4: Plan logic and the one save

**Produced:** `SportPlan` as in the spike; `SportScheduleStore.saveSport(_ plan: SportPlan, skips: [SportLaneItem])`,
`deleteSport(_ plan: SportPlan)`, `restore()` (now the whole sport), `removed: SportPlan?`; `sportSkipMoves(before:after:skips:)
-> [SportSkipMove]` with `enum SportSkipMove { case undo(id: String), move(id: String, date: String, time: String) }`;
a new `GymTimeStore` (`BoopCore/Train/GymTimeStore.swift`) with
`save(_ slots: [WireGymSlotInput])` over `putGymSchedule`, which today nobody calls.

- [x] `SportPlanTests` (9 tests, written with the look review's fixes): the week goes round, so Sunday night meets Monday
  morning; rest counts the next morning; the same sport twice a day keeps both rows (`twiceADay`, `level()` does nothing);
  the gym sheet (`sportGymClash`) and the event sheet (`sportEventClash`) know the same overlaps; `sportEndTime` past midnight.
- [ ] **Failing tests**, `SportScheduleTests` with `StubTransport`: `savingASportSendsTheStoresCurrentOtherSlots` (the list
  reloads while the sheet is open) · `oneSaveForFourDays` (exactly one PUT) · `aFailedSaveKeepsTheList` · `restoreBringsEveryDayBack` ·
  `aMovedSkippedSlotTakesItsSkipAlong` · `aDeletedSkippedDayTakesItsSkipBack` · `anAdviceSkipStays` (no `skipId`).
- [ ] Implement, PASS, commit.

### Task 5: Heti rend with real data

**Consumes:** Tasks 3–4. **Produced:** `EdzesPage.hetiRend` (the room's existing page enum, `EdzesRoom.swift:31`).

- [ ] Wire `PHetiRendPage` and its sheets: slots, events and gym rows from the stores; cache first; offline read-only with its one
  sentence; a failed save keeps the form. The gym sheet saves through `GymTimeStore`, days unchanged; with no slot for a
  block day the row offers a time.
- [ ] `HetKondiNap` comes from the running block's days (`BlockDaysReader`'s read), the time from the gym schedule: a day without
  one has `time == nil`, never a made-up hour. `undoDelete` is the store's `restore()`; its failure stays on the page.
- [ ] Minors of the look review: one selection colour on the sport sheet · „Egyéb” reads the same as chip and as title ·
  VoiceOver focus goes to the day's card after a tap in the week card (Task 6).
- [ ] Snapshot-free view test `PKozosHetTextTests`: day sentence for VoiceOver, effect line, clash line, save problem.
- [ ] Route from the week card's foot button; the old Sport page stays reachable. Commit, merge.

### Task 6: The week on the Edzés tab and the session page

**Produced:** `hetWeek(overview: SportOverview?, gym: […], events: [SportEvent], today: String) -> [HetNap]`,
`hetCount(_:) -> (done: Int, planned: Int)?`, `EdzesPage.sportalkalom(HetAlkalom)`.

- [ ] **Failing tests**, `HetWeekTests`: count = planned without the skipped ones, an unplanned session raises neither number ·
  a past planned one without a log is missed · rows in time order, no time last · sport missing → gym rows only and
  `hetCount` nil · a Watch workout that is not logged is `recorded`, `extra` · an A–B week shows its own week's gym days.
- [ ] **Failing tests** for what the look review found: a session's id is day + sport + its place that day, so a changed start
  keeps the open page on it and a removed one resolves to nil (`PSportalkalomGone`) · illness, stomach, injury → `skipSerious` ·
  a skip without an id (Atlas's rearrangement) → `canUnskip == false` · `kcalIsEstimate` is carried over („kb. 812 kcal”).
- [ ] Implement, then wire the week card, the sport card, and the session page (log, edit, skip, „Mégis megyek”, „Kiegészítem”, „Miért?”).
- [ ] If `.620`'s Edzés slice is on main, build these three places on its cards; if not, land them in the look he approved here and
  note it on `mezo-r36n9.620`. Do not wait.
- [ ] `EdzesFulBuilderTests`, `PEdzesTextTests` updated; PASS. Commit, merge.

### Task 7: Terhelés, Izmok és pihenés, Előzmények

**Produced:** `hetHistory(sport: [SportSessionRecord], gym: […], waiting: […], today: String) -> [HetElozmeny]`, `EdzesPage`
cases `.terheles`, `.izmok`, `.elozmenyek`.

- [ ] **Failing tests**, `HetHistoryTests`: weeks start on Monday, across New Year too · newest first · count and minutes per week ·
  a waiting one is listed once, not twice after it is delivered · filter · four weeks, then four more.
- [ ] Implement; gym rows from `GET /api/train/workouts?from&to`; a row opens the recorded session's page (sport) or the
  existing workout detail (gym).
- [ ] The muscle card shows recovery when the server answers it, weekly load otherwise, as today.
- [ ] Scroll a year of rows in the simulator: smooth. Commit, merge.

### Task 8: Doors, removal, docs

- [ ] **Failing test** `noDoorLeadsToTheSportPage` (`BoopTests`): `RoomEntry(.sport)` resolves to the Edzés tab; Ma's sport pill and wall
  card carry the session.
- [ ] Re-point `MaWall`, `MaiPath`, `NapView`, `AreaRoom`, `EdzesRoom`, the debug arguments. „+”, Napló's Sport row and the detected-movement
  card keep the log sheet.
- [ ] Walk the Sport page's inventory (spec §5 and the agreed X list) item by item; then delete `PSportPage`, `PSportTabs`, `PSportText`
  and their dead tests. `git grep PSportPage` is empty.
- [ ] Docs: `boop-ios.md`, `train.md`, `season.md`, feature index, roadmap + milestone, `14-decisions.md` (#TBD), `IZLES.md`,
  `atlas` skill §6, `gen-codemap`, `lint-docs`.

### Task 9: Finish

- [ ] One full round: BoopKit, Boop, the focused ITs, `ArchitectureTest`; then the walk of all screens (default and largest text,
  VoiceOver, swipe-back, Reduce Motion, empty / loading / offline / failed save).
- [ ] A fresh review of what the look review did not see: Tasks 1–4, and the wiring of 5–8. Fix Critical and Important.
- [ ] Merge, deploy if the server changed since Task 3, install, live check, beads backup, report.
- [ ] New issue for „csak ezen a héten máskor”.

## Kész, ha…

- [ ] A sport is added on four days, and its hour changed on all four, with one save each; a day with its own hour keeps it.
- [ ] Two sports with different hours survive a Rutin approve unchanged (phone and server test).
- [ ] An event can be changed; another owner's cannot.
- [ ] The check on a past day logs that day.
- [ ] Every row of spec §5 is reachable, or in the list he agreed to leave out.
- [ ] No door leads to a missing page; swipe-back works from all new pages.
- [ ] Empty, loading, offline, failed-save and error states are seen on each new page.
- [ ] Largest text, VoiceOver and Reduce Motion are seen on each new page.
- [ ] The cached week shows at once; Előzmények scrolls smoothly; nothing is added at launch.
- [ ] All gates are green; docs, codemap and decision are in.
- [ ] Merged, deployed, installed and walked through on his phone; his schedule rows are unchanged until he saves.
