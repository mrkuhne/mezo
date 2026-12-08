# Boop mezociklus life cycle — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, this session — munkamenet rule;
> subagent-driven only if the owner opts in). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The owner can see, create, pause, resume, edit (days, names, weeks, exercises, sets/reps/RIR) and delete his
mezociklusok and templates in the Boop app, with the server supporting a real `paused` state.

**Architecture:** Server first (contract → Liquibase → services → ITs) in `feature/train`, then the BoopCore client
ops with `StubTransport` tests, then the screens from the approved spike (`ios/Boop/Edzes/MezoEletutSpike.swift` on
`spike/boop-mezociklus-eletut`, reference only — it is never merged). The existing builder (`BlockBuilderPage`) is
restyled to the spike's editor; every control it has today stays.

**Tech Stack:** Spring Boot / JPA / Liquibase / OpenAPI (backend), SwiftUI + BoopKit (iOS), bd, Notion sync worker.

**Spec:** `docs/superpowers/specs/2026-12-08-boop-mezociklus-eletut-design.md` (§5 states, §6 server, §7 screens,
§9 checks, §11 terrain, §12 calls).

**Branch:** fresh `feat/boop-mezociklus-eletut` from latest `origin/main` (light-mode merges in). Carry the spec and
this plan over from the spike branch (`git checkout spike/boop-mezociklus-eletut -- docs/superpowers/{specs,plans}/…`).

## Global Constraints

- Statuses: `planned` · `active` · `paused` · `archived`; deleted = `deleted=true`, never shown.
- Error codes: `TRAIN_MESO_NOT_ACTIVE` (409), `TRAIN_MESO_NOT_PAUSED` (409), `TRAIN_DAY_WORKOUT_RUNNING` (409),
  `TRAIN_MESO_WEEKS_OVERLAP` (409, carries the planned run's title), `TRAIN_MESO_WEEKS_INVALID` (422, Hungarian reason).
- Day name: 1–40 chars after trim; else 422 `TRAIN_DAY_NAME_INVALID`.
- Rep ranges (only these): 3–5, 5–8, 6–10, 8–12, 10–15, 12–20, 15–25, 20–30. Sets wheel 1–8, RIR wheel 0–4.
- Recommended range per edzésmód (main lift, accessory): style 0 → (6–10, 10–15); 1 → (10–15, 15–25);
  2 → (5–8, 8–12); 3 → (6–10, 8–12). It is the default for a newly added exercise.
- Warnings: > 5 sets on one exercise; reps 3–5 or 20–30; > 8 sets for one muscle in one session; > 22 sets in a day.
- Colours: `VK.fg` / `VK.ink*` / `hue.text` / `VK.shade()`, never literal `.white`/`.black` (deliberate white marked
  `// keep-white`); text on a hue badge = `VK.onHue`; inverted pill = `fill(VK.fg)` + `VK.ground` ink; text on a photo
  = `.white` on `.black.opacity(x)`. Every screen checked in light **and** dark.
- No emoji, no "Mezo" in visible strings, no personal health values in fixtures/docs/Notion.
- Kit tokens are read-only (vilagos-mod session). The `VKMuscleMark` change (Task 9) is agreed with that session
  first, by message, before editing.
- Commits: conventional subject with `(mezo-r36n9.288.28)`, ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **A deleted run with logged workouts** — records, last weight, recommended weight, Napló, Terhelés must be
   unchanged. Pinned by `MesocycleDeleteIT.deleteKeepsRecordsAndLastWeight` (Task 3).
2. **Paused run vs. every "active run" reader** — today's workout must show nothing, while the Mezociklus card,
   restart, close and the builder still find it. Pinned by `MesocyclePauseIT.pausedRunHasNoWorkoutToday` and
   `pausedRunStillListedAsCurrent` (Task 2).
3. **Resume after a long pause with a planned run behind it** — the planned run moves later, never overlaps. Pinned by
   `MesocyclePauseIT.resumePushesPlannedRunLater` (Task 2).
4. **Two runs ending up active/paused at once** (a planned auto-start, a restart or a template start while paused) —
   pinned by the DB index and `PlannedBlockStarterIT.doesNotStartWhilePaused`,
   `MesocyclePauseIT.startingAnotherClosesPausedWithReport` (Task 2).
5. **Shrinking weeks below the current week, or past a light week** — 422, light week moves to the new last week.
   Pinned by `MesocycleWeeksIT` (Task 4) and `BlockBuilderWeeksTests` (Task 7).

---

## Part A — Server

### Task 1: Contract + `paused` column set

**Files:**
- Modify: `api/feature/train/train.yml` (new ops after `discardMesocycle` `:100`; `status` enum gains `paused`;
  `MesocycleResponse` gains `pausedOn: date|null`, `pausedWeek: int|null`)
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/202612081200_mezo-r36n9.288.28_mesocycle_paused.sql`
- Modify: `backend/src/main/resources/db/changelog/1.1.0/1.1.0_master.yml` (append)
- Modify: `backend/.../train/entity/MesocycleEntity.java` (`pausedOn LocalDate`, `pausedWeek Integer`)
- Modify: the mapper that builds `MesocycleResponse` (`feature/train/mapper/`)

**Interfaces — Produces (operationIds):**
- `pauseMesocycle` `POST /api/train/mesocycles/{id}/pause` → `MesocycleResponse`
- `resumeMesocycle` `POST /api/train/mesocycles/{id}/resume` → `MesocycleResponse`
- `deleteMesocycle` `DELETE /api/train/mesocycles/{id}` → 204
- `updateMesocycleWeeks` `PUT /api/train/mesocycles/{id}/weeks` body `UpdateMesocycleWeeksRequest {weeks:int, lightWeek:int|null}` → `MesocycleResponse`
- `renameMesocycleDay` `PATCH /api/train/mesocycles/{id}/days/{dayId}` body `RenameMesocycleDayRequest {type:string}` → `MesocycleResponse`

SQL (one changeset):
```sql
ALTER TABLE mesocycle DROP CONSTRAINT ck_mesocycle_status;
ALTER TABLE mesocycle ADD CONSTRAINT ck_mesocycle_status CHECK (status IN ('active','planned','archived','paused'));
ALTER TABLE mesocycle ADD COLUMN paused_on date, ADD COLUMN paused_week int;
CREATE UNIQUE INDEX ux_mesocycle_one_current ON mesocycle (created_by)
  WHERE deleted = false AND status IN ('active','paused');
```
Before the index: `SELECT created_by, count(*) FROM mesocycle WHERE deleted=false AND status='active' GROUP BY 1 HAVING count(*)>1` on prod (read) must be empty; if not, stop — that is a production data change to ask about.

- [ ] Step 1: Edit the contract; run `./mvnw -q -pl backend generate-sources` (or the repo's generate step) — `TrainApi` gains the five methods.
- [ ] Step 2: Add the SQL + master entry + entity fields + mapper; `TrainController` gets the five methods throwing `UnsupportedOperationException` until Tasks 2–5.
- [ ] Step 3: Run `MesocycleDiscardIT` + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true` → PASS (schema boots).
- [ ] Step 4: Commit `feat(train): paused state, life-cycle ops in the contract (mezo-r36n9.288.28)`.

### Task 2: Pause / resume + "one current run"

**Files:**
- Create: `backend/.../train/service/MesocyclePauseService.java`
- Create: `backend/.../train/MesocyclePaused.java`, `MesocycleResumed.java` (records `(UUID owner, UUID mesocycleId)`, like `MesocycleClosed`)
- Modify: `TrainService.java` — `archiveActiveMesos` `:759` (also archives `paused`; closes via the same path as `closeMesocycle` `:474`: `closed_at`, frozen report through `MesocycleReportService`, `MesocycleClosed` event); `activateMesocycle` `:354`, `stampRun` `:251` treat paused like active
- Modify: `MesoTemplateService.java` `restart` `:153` / `requireActive` `:195` — accept `active|paused` as the source; `start` `:112` closes a paused one
- Modify: `PlannedBlockStarter.java` `:43` — return early if the owner has a `paused` run
- Modify: `MesocycleRepository.java` — add `Optional<MesocycleEntity> findCurrent(UUID createdBy)` (`status in ('active','paused')`, deleted=false)
- Modify — readers that mean "training today" stay on `"active"` (no change, paused is excluded automatically): `WorkoutService` `:213,236,688,895`, `WorkoutWindowQueryService` `:137,368`, `CapacityTrainAdapter` `:114,121`, `BlockPlan` `:61`, `PlannedSkipService` `:291`, `RecoveryReturnService` `:362` (kímélő does nothing on paused), `ContextSnapshotAssembler` `:309`, `BoopDayContext`, `EffectivePlanService`, week proposals, technique AI
- Modify — readers that mean "the current run" switch to `findCurrent`: `YearPlanService` `:291,325,438`, `SeasonTrainAdapter` `:203` (exposes `paused=true` so the season line reads „Mezociklus szünetel”)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/train/MesocyclePauseIT.java`; extend `PlannedBlockStarterIT`

**Interfaces — Produces:**
- `MesocycleResponse MesocyclePauseService.pause(UUID owner, UUID id)` and `resume(UUID owner, UUID id)`
- `MesocycleRepository.findCurrent(UUID)` (used by Tasks 3–5)

Resume rule: `shift = RecoveryReturnPolicy.shiftDays(start, today, pausedWeek)`; move `start_date`, `end_date`, the
unlogged template-day session dates and the linked year block by `shift`; then any `planned` run whose start is now
≤ the new end moves to `newEnd + 1 day` (keeping its length). Done days stay. Same-day resume → shift 0.

- [ ] Step 1: Write `MesocyclePauseIT`:
  - `pauseSetsPausedStatusDayAndWeek` — active run in week 3 → status `paused`, `pausedOn=today`, `pausedWeek=3`.
  - `pauseIsIdempotent` — second pause → 200, same fields.
  - `pauseOnPlannedRunIs409` → `TRAIN_MESO_NOT_ACTIVE`.
  - `pauseWhileWorkoutRunningIs409` → `TRAIN_DAY_WORKOUT_RUNNING`.
  - `resumeSameDayIsUndo` — dates unchanged, status `active`, pause fields null.
  - `resumeAfterTwoWeeksShiftsByWholeWeeks` — paused in week 3, resume 15 days later → start/end +14 days, current week 3.
  - `resumeOnActiveRunIs409` → `TRAIN_MESO_NOT_PAUSED`.
  - `resumePushesPlannedRunLater` — planned run starting the day after the old end → starts the day after the new end.
  - `pausedRunHasNoWorkoutToday` — `GET` today-workout returns the empty state.
  - `pausedRunStillListedAsCurrent` — `listMesocycles` returns it with `status=paused`; restart from it works.
  - `startingAnotherClosesPausedWithReport` — template start while paused → old run `archived`, `closed_at` set, report row exists.
  - `pauseThenResumeEvents` — `MesocyclePaused` / `MesocycleResumed` published once each.
- [ ] Step 2: Add `PlannedBlockStarterIT.doesNotStartWhilePaused`.
- [ ] Step 3: Run both → FAIL.
- [ ] Step 4: Implement the service, events, repository method, `TrainService`/`MesoTemplateService`/`PlannedBlockStarter`/reader changes listed above; wire the two controller methods.
- [ ] Step 5: Run `MesocyclePauseIT PlannedBlockStarterIT MesoRestartIT MesoTemplateIT MesocycleCloseReportIT RecoveryApiIT ArchitectureTest` (Testcontainers) → PASS.
- [ ] Step 6: Commit `feat(train): pause and resume a mezociklus (mezo-r36n9.288.28)`.

### Task 3: Delete any run

**Files:**
- Create: `backend/.../train/service/MesocycleDeleteService.java` (reuses the release helpers of `MesocycleDiscardService.discard` `:44` — extract them to package-private methods there rather than copy)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/train/MesocycleDeleteIT.java`

**Interfaces — Produces:** `void MesocycleDeleteService.delete(UUID owner, UUID id)`

One transaction, spec §6.2: soft-delete the run, its report, its **unlogged** sessions + their exercises, volume rows,
pending week proposals; release year block + season link; publish `BlockDaysChanged`. Logged sessions untouched.

- [ ] Step 1: Write `MesocycleDeleteIT`:
  - `deleteActiveRunReturns204AndHidesIt` — list no longer contains it.
  - `deleteKeepsRecordsAndLastWeight` — log a session with a set, delete → `ExerciseRecordService` record and last weight / recommended weight for that exercise unchanged; Napló day still lists the session.
  - `deletePausedAndPlannedAndArchived` — each state → 204.
  - `deleteReleasesYearBlockAndSeason` — linked year block is released as `discard` does.
  - `deleteWhileWorkoutRunningIs409` → `TRAIN_DAY_WORKOUT_RUNNING`.
  - `deleteKeepsTemplate` — the template the run came from still listed.
  - `deleteOtherUsersRunIs404`.
- [ ] Step 2: Run → FAIL.
- [ ] Step 3: Implement; audit joins on `mesocycle.deleted` in record / last-weight / Napló / capacity readers (`grep -rn "deleted" … | grep -i meso`) and drop a filter only where it hides logged history.
- [ ] Step 4: Run `MesocycleDeleteIT MesocycleDiscardIT ExerciseRecordServiceIT SetRecommendationServiceIT ArchitectureTest` → PASS.
- [ ] Step 5: Commit `feat(train): delete a mezociklus, keep its logged workouts (mezo-r36n9.288.28)`.

### Task 4: Weeks forward

**Files:**
- Create: `backend/.../train/service/MesocycleWeeksService.java`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/train/MesocycleWeeksIT.java`

**Interfaces — Produces:** `MesocycleResponse MesocycleWeeksService.update(UUID owner, UUID id, int weeks, Integer lightWeek)`

Validation: `MesoWeeksGuard.check(weeks, consolidation)`; for active/paused `weeks ≥ currentWeek + 1` and
`lightWeek == null || lightWeek > currentWeek`; else 422 `TRAIN_MESO_WEEKS_INVALID`. New end overlapping a planned run
→ 409 `TRAIN_MESO_WEEKS_OVERLAP` with `title`. Recompute the remaining weeks with the existing volume ramp (the code
path `stampRun` uses for the progression); done weeks untouched; `end_date` and year block follow. Light week is the
phase-curve entry — the implementer reads how `phaseCurve` marks it and writes the same marker.

- [ ] Step 1: Write `MesocycleWeeksIT`: `extendFiveToSixMovesEndAndYearBlock`; `cutBelowCurrentWeekIs422`; `lightWeekInPastIs422`; `noLightWeekAllowed`; `shrinkPastLightWeekMovesItToLastWeek`; `overlapWithPlannedIs409WithTitle`; `plannedRunEditableFreely`; `doneWeeksSetsUnchanged`.
- [ ] Step 2: Run → FAIL. Step 3: Implement + wire. Step 4: Run `MesocycleWeeksIT VolumeProgression* ArchitectureTest` → PASS.
- [ ] Step 5: Commit `feat(train): change the weeks and light week of a running mezociklus (mezo-r36n9.288.28)`.

### Task 5: Rename a day

**Files:** Modify `TrainService.java` (new `renameDay(UUID owner, UUID mesoId, UUID dayId, String type)`); Test `MesocycleDayRenameIT.java`.

- [ ] Step 1: IT: `renameTrimsAndSaves` („  Felső B  ” → „Felső B”); `emptyOrOver40Is422` → `TRAIN_DAY_NAME_INVALID`; `archivedRunIs409` → `TRAIN_MESO_NOT_ACTIVE`; `loggedSessionKeepsOldName`; `pausedAndPlannedAllowed`.
- [ ] Step 2: FAIL → Step 3: implement + wire → Step 4: PASS with `ArchitectureTest` → Step 5: commit `feat(train): rename a day of a mezociklus (mezo-r36n9.288.28)`.

### Task 6: Server docs + full suite

- [ ] Update `docs/features/` train feature doc (states, five ops, delete semantics), `docs/CODEMAP.md` (`node scripts/gen-codemap.mjs`), `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] Full backend suite in the background: `./mvnw clean test -Dmezo.test.use-testcontainers=true` → BUILD SUCCESS.
- [ ] Commit `docs(train): mezociklus life cycle (mezo-r36n9.288.28)`.

## Part B — BoopCore (client logic, TDD with `StubTransport`)

### Task 7: Client ops + models

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Train/PlanClient.swift` — add
  `pause(id:) async throws(PlanFetchError) -> WireBlock`, `resume(id:) -> WireBlock`, `deleteBlock(id:)`,
  `updateWeeks(id:weeks:lightWeek: Int?) -> WireBlock`, `renameDay(blockId:dayId:name:) -> WireBlock`,
  `deleteTemplate(id:)` (existing `DELETE /meso-templates/{id}`)
- Modify: `PlanWire.swift` — `WireBlock` gains `pausedOn: String?`, `pausedWeek: Int?`
- Modify: `Mezociklusok.swift` — `MezoCard.Kind` gains `.paused`; `paused` card built from `status == "paused"`;
  model ops `pause(running:)`, `resume(paused:)`, `delete(card:)`, `deleteTemplate(_:)`; `homeState` →
  `enum MezoHomeState { running(MezoCard), paused(MezoCard, days: Int), plannedOnly(MezoCard), empty }`;
  `pausedDays(today:)`; `longPause` = ≥ 14 days
- Modify: `BlockBuilderModel.swift` — `renameDay(_ dayId:, to:)`, `setWeeks(_:lightWeek:)` (moves a cut light week to the last week and exposes `lightWeekMoved: Bool`), `repRange` / `recommendedRange(style:isMain:)`, `warnings(for day:) -> [DayWarning]` with the Global Constraints thresholds
- Create: `ios/BoopKit/Sources/BoopCore/Train/RepRanges.swift` (the eight ranges + meanings + `modeRanges`)
- Modify: `ios/Boop/EdzesTerv/PlanPreview.swift` — a stub per new op
- Test: `PlanClientTests` (each op's method/path/body), `MezociklusokModelTests` (`homeStateRunning/Paused/PlannedOnly/Empty`, `pauseThenUndo`, `deleteRemovesCard`, `longPauseAfter14Days`), new `BlockBuilderWeeksTests` (`cutLightWeekMovesToLast`, `cannotCutCurrentWeek`), new `RepRangesTests` (`recommendedFollowsStyle` for the four styles, `warningsThresholds`: 6 sets → warn, 5 → none; 3–5 and 20–30 → warn; 9 sets one muscle → warn; 23 day sets → amber)

- [ ] Step 1: Write the tests above → `xcodebuild test` BoopKit → FAIL.
- [ ] Step 2: Implement → PASS (`export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`, command per `ios/README.md`).
- [ ] Step 3: Commit `feat(boop): mezociklus life-cycle client ops (mezo-r36n9.288.28)`.

## Part C — Screens (from the approved spike, spec §7)

Each task: build in the own simulator (`Boop · mezo-r36n9.288.28`), check light + dark, largest Dynamic Type,
VoiceOver labels, smallest iPhone width, reduced motion; commit.

### Task 8: Home (replaces the S4 start page)

**Files:** Create `ios/Boop/Edzes/Mezociklus/MezoHomePage.swift` (hero per `MezoHomeState`, the two small stat cards
Rekordok / Eddig without captions → `MezoStatSheet`, Teendők tile grid + delete row, „…” → `MezoLibrarySheet`
„Új és korábbi mezociklusok”: Boop javasol, Tervezett, library, éves terv); Create `MezoStatSheet.swift`,
`MezoLibrarySheet.swift`; Modify `EdzesRoom.swift` (`fulStart`/`openMezo` point to the home); Delete
`ios/Boop/EdzesFul/EdzesFulStartPage.swift`; Modify `MezociklusokPage.swift` (library content moves into the sheet).
Empty state: drawn icon, „Még nincs futó mezociklusod”, three choice cards. Paused: dimmed hero, „Szünetel N napja —
a K. hétnél állt meg”, primary **Folytatás** (confirm shows the new end date). Pause = instant + undo toast.
Long pause (≥ 14 days): one wall card. Planned waiting: „Vár — a szünetelő mezociklus miatt”.

- [ ] Build, walk every state with preview stubs, commit `feat(boop): mezociklus home (mezo-r36n9.288.28)`.

### Task 9: Muscle card crop (kit, coordinated)

**Files:** Modify `ios/BoopKit/Sources/BoopDesign/Vilagos/VKMuscleMark.swift` — add `anchor: Double? = nil` (vertical
centre 0…1 of the whole body; when set the view shows the whole body scaled to its height and centred on that anchor,
as the spike r7 did with back-wide 0.3, chest-mid 0.24, shoulder-side 0.2, quad 0.6). Default `nil` keeps today's
behaviour for every other caller. **First** message the vilagos-mod session (`local_fd3b616e…`) and wait for its OK.
Also swap `.white.opacity(...)` in the outline fill for `VK.fg.opacity(...)` only if that session agrees.

- [ ] Message → OK → edit → BoopKit tests PASS → commit `feat(kit): VKMuscleMark anchor crop (mezo-r36n9.288.28)`.

### Task 10: Editor restyle (Izmok · Napok · Mezo) — every control kept

**Files:** Modify `ios/Boop/EdzesTerv/BlockBuilderPage.swift`, `DayEditSheets.swift`, `VKPlanParts.swift`; Create
`ios/Boop/EdzesTerv/DayPager.swift` (edge-to-edge pager: full-width `containerRelativeFrame`, content margins
0.29·W, `.viewAligned`, neighbours opacity 0.32 / scale 0.82, pencil → rename alert → `renameDay`),
`ExerciseSettingsSheet.swift` (gear next to ⋯: wheels sets 1–8, RIR 0–4, rep-range list with AJÁNLOTT),
`MuscleCard.swift` (`PlanArcGauge` 96 pt high, top padding 22, number 36 pt; `VKMuscleMark(anchor:)` 250 pt clipped to
92 pt; week row H…V lit in `VK.terheles` with set counts; card fits one screen), `WeeksEditor.swift` (Mezo tab:
weeks + light week, overlap/cut messages before save).
Day summary always shows perc · gyakorlat · technika · sorozat with drawn icons; reps + RIR visible on each row;
warnings amber on cells, row border, day face triangle, „N túl sok beállítás” pill. Heti keret without a card.
Parity check against `mezociklus-szerkeszto-leltar.md` (shared notes) — every listed control present: mezo
beállítás, napok, gyakorlatok, speciális szettek, AI segítségek és ajánlók.

- [ ] Build, walk all three tabs + sheets in light/dark, tick the inventory list item by item, commit
  `feat(boop): mezociklus editor restyle (mezo-r36n9.288.28)`.

### Task 11: Detail page + confirmations

**Files:** Modify `MezoDetailPage.swift` (planned/archived/template detail per spec §7.3, Szerkesztés / Indítás /
Törlés), `MezoRestartSheet.swift` (warn that a planned run is superseded); Create `MezoDeleteConfirm.swift`
(„A naplózott edzéseid és rekordjaid megmaradnak.”; template delete says runs are not touched). Colour fix: badges
use `VK.onHue`.

- [ ] Build, walk, commit `feat(boop): mezociklus detail and confirmations (mezo-r36n9.288.28)`.

## Part D — Ship

### Task 12: Gates, docs, review, merge, deploy, install, Notion

- [ ] `xcodebuild test` BoopKit + Boop → green; full backend suite already green (Task 6), re-run the touched ITs after rebase.
- [ ] Docs: `docs/features/boop-ios.md`, feature-index row, dated milestone entry, handbook page under `docs/boop-handbook/` (Edzés → Mezociklus), `_funkciok.json` (pause/resume/delete/weeks/rename → app), `_jegyek.json` row, `_kiadasok.json` (merge sha), `_dontesek.json` (the §12 calls the owner accepted); `gen-codemap`, `lint-docs`.
- [ ] Final fresh-context review on the most capable model; fix Critical/Important test-first; file minors under `mezo-r36n9`.
- [ ] `git fetch && git rebase origin/main` → detached `--no-ff` merge → `git push origin HEAD:main` → regenerate codemap → fast-forward the primary checkout's main.
- [ ] Deploy green for the merge commit, pod tag = release version; prod `SELECT` shows `ck_mesocycle_status` with `paused` and the new index.
- [ ] `ios/scripts/install-on-phone.sh`; walk home, the stat sheets, the library sheet and the editor (no save) on the phone; one Szünet → Visszavonás on his running run (same-day resume = no date change; item 3 of the permissions). Delete, rename and weeks are proven by the ITs, not on his data.
- [ ] One Notion sync through the `boop-notion-sync` worker (`check` exits 0), commit `_notion-state.json`, unlock.
- [ ] Delete the simulator, delete `spike/boop-mezociklus-eletut` (local + remote), `node scripts/check-beads-backup.mjs --fix`, `bd dolt push`, close `mezo-r36n9.288.28`, Hungarian report.

---

## Kész, ha…

- **UX/UI + teljesítmény:** largest Dynamic Type and VoiceOver labels on every touched control; smooth scroll on the
  editor's Napok pager and muscle carousel (Instruments if it stutters); cached list shows at once, fresh data behind
  it; nothing heavy at app launch.
- **Amit a tulaj lát:** home in all four states (fut / szünetel / nincs / csak tervezett), Rekordok + Eddig detail
  sheets, the „…” library sheet, editor's three tabs and every sheet, detail page, delete/resume confirmations; empty,
  loading, error, offline; smallest iPhone width; reduced motion; light and dark; no emoji, no "Mezo".
- **Paritás:** every control of today's builder present (inventory list ticked); no behaviour change outside the spec.
- **Kapuk:** backend ITs above + `ArchitectureTest` with Testcontainers, full suite green; `xcodebuild test` BoopKit
  and Boop green; `gen-codemap`; `lint-docs` 0/0.
- **Dokumentáció:** `boop-ios.md`, train feature doc, feature-index row, milestone entry, handbook page, json rows.
- **Kiszállítva:** merged to main, deploy green, version live, prod schema check done, app on the phone and walked
  through, Notion synced.

## Amire most adsz engedélyt

1. **Összefésülés a fő ágra, élesítés a szerverre, telepítés a telefonodra** — a lépések végén, kérdés nélkül.
2. **Adatbázis-szerkezet változás élesben:** egy új „szünetel” állapot és két új mező a mezociklusoknál, plusz egy
   szabály, hogy egyszerre csak egy futó vagy szünetelő mezociklusod lehet. A meglévő adataid nem változnak. Ha a
   beállítás előtt kiderül, hogy most kettő fut egyszerre, megállok és megkérdezlek.
3. **Egy próba a futó mezociklusodon:** a telefonon egyszer megnyomom a Szünetet, és rögtön visszavonom. Ugyanazon a
   napon a visszavonás semmit nem tol el, a mezociklusod pontosan ugyanott marad. Törlést, átnevezést és hét-átírást
   nem próbálok a te adataidon: azokat a szerver tesztjei bizonyítják. A mezociklusaidat csak te törlöd.
4. **A közös izomtérkép-rajz kiegészítése** (a világos mód munkáján belül) — csak az ottani munkamenet jóváhagyásával.
