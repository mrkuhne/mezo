# Boop — Aznapi mozgás (the day's workouts page) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline, in the session that owns
> `mezo-r36n9.326` (repo rule: one piece of work = one session; `munkamenet` §After the plan OK). Steps use
> checkbox (`- [ ]`) syntax. Three slices, each ends merged, deployed (backend) and installed on the phone.

**Goal:** any past day with a done workout opens one „Aznapi mozgás” page from the Edzés day picker — a shared day
summary plus one block per workout (gym, sport, Health-only) — and the same gym block becomes page 2 of the
workout-close ceremony; heart curves, zones and recovery appear only where heart data exists.

**Architecture:** approach A of the spec — the server assembles the day. A new train read
(`DayMovementService`, endpoint pair under `/api/train/movement`) joins the logged gym/sport sessions with the day's
Health workouts and heart samples (through a consumer-owned port implemented in `wearable`) and Kaja's eaten/burned
numbers (a second port implemented in `meal`), so the numbers equal the Kaja page. Stars + verdict become stored
columns written by the finish call. The phone caches the day answer per date, shows it first, refetches behind it.

**Tech stack:** Spring Boot 4 + JPA + Liquibase + OpenAPI contract-first (backend); SwiftUI + swift-openapi-generator
+ the Világos/Napkelte kit (iOS).

**Spec:** `docs/superpowers/specs/2026-12-09-boop-napi-mozgas-design.md` (binding, incl. „Calls made after the
builder check”) · approved look: `git show origin/spike/boop-napi-mozgas:ios/Boop/Edzes/NapiMozgasSpike.swift`
(launch `-previewNapiMozgas YES`; the spike file is never merged).

## Global Constraints

- Contract first: edit `api/feature/train/*.yml` → `cd api/generate && npm run generate:api` → `ios/scripts/sync-openapi.sh`;
  new operationIds go into `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml`. Never hand-edit `api/openapi.yml`.
- `train` never imports `wearable` or `meal`: it reads them through consumer-owned ports in `feature/train/service`
  (the `WatchWorkoutEnergyPort` pattern); adapters live in `feature/wearable/service` and `feature/meal/service`.
  No class-level `@Transactional`, no `@Value`, no field injection (ArchUnit).
- Liquibase script in `backend/src/main/resources/db/changelog/1.1.0/script/` named
  `{UTC yyyyMMddHHmm}_mezo-r36n9.326_workout_session_stars.sql`, registered at the end of `1.1.0/1.1.0_master.yml`;
  explicit constraint names (`ck_…`); entity ↔ DDL in sync.
- The day = the start date in the owner's zone (`TrainOwnerZoneProperties`, Europe/Budapest), the same cut as
  `wearable_workout.date`; a workout crossing midnight belongs to its start day.
- Unknown stays hidden: no „nincs adat” cards, no invented number, no blended strain score.
- Day burned kcal = the Kaja page's number (`KajaDayService` → `KajaEnergy.activeKcal`, i.e. `BurnedEnergy.of`).
- Visible strings: Hungarian, plain, never emoji, never „Mezo”. Gold only for stars and records.
- Look: `VKGlassCard`, `VKHeroPanel(tone: .terheles)`, `edzesIcon`, `burnedEnergyArt`, `DayMacro.kcal.art`,
  `NKBodyMap`, `StarRow` — copy the spike's layout. Largest Dynamic Type, a VoiceOver label per card, Reduce Motion,
  smallest iPhone width.
- Privacy: fixtures, tests and docs use invented values marked „például” in docs; never the owner's real health
  values, never the real `source_name` strings (they contain a person's name) — tests use `"HUAWEI Health"` /
  `"Teszt Apple Watch"`.
- Backend gates: focused ITs + `ArchitectureTest`, `./mvnw test -Dmezo.test.use-testcontainers=true -Dtest=…`.
  iOS gates (with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`):
  `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'id=02C9689A-C3CE-4355-BA89-6098092E18DC' -skipPackagePluginValidation -derivedDataPath ../build/kit`
  and `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'id=02C9689A-C3CE-4355-BA89-6098092E18DC' -skipPackagePluginValidation -derivedDataPath build/app CODE_SIGNING_ALLOWED=NO`.
  Then `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs` (0 errors / 0 stale).
- Edit `ios/Boop` and `ios/BoopKit` only, never `ios/Rpg*`.
- Merge flow per slice (no PR): `git fetch origin && git rebase origin/main` on the feature branch → gates →
  `git checkout --detach origin/main && git merge --no-ff <branch> && node scripts/gen-codemap.mjs` (commit if it
  changed) `&& git push origin HEAD:main`. Commits: `feat(train): … (mezo-r36n9.326)`.

## Review Focus

1. **Duplicate Health workouts** (Huawei writes the same workout twice; or one Huawei + one Apple Watch row for the
   same gym session) → one block, kcal equal to the ceremony's kcal, the day total equal to Kaja. Test in Task 3
   (`…_shouldKeepOneBlock_whenTwoHealthRowsMatchOneSession`).
2. **A Health workout that overlaps a logged session but does not match it** (activity mismatch, e.g. walking during
   a gym session) → ignored, no extra block. Test in Task 3 (`…_shouldIgnoreHealthRow_whenItOverlapsUnmatched`).
3. **A gym session auto-closed or without `finishedAt`/`startedAt`** (old rows, auto-close) → the block shows with
   the times it has, no crash, no „00:00”. Test in Task 4 (`…_shouldShowBlockWithoutTimes_whenStartedAtNull`).
4. **Opening a day offline that was never opened** vs **one opened before** → offline state vs cached page with the
   offline note; an older cached answer is replaced when the refetch lands. Test in Task 6 (`NapiMozgasStoreTests`).
5. **Late or edited data for a past day** (a Health upload two days later, a sport session edited) → the next open
   shows it; the calendar dot appears for a Health-only day. Test in Task 4 (`testListMovementDays_shouldIncludeHealthOnlyDay`)
   and Task 6 (refetch replaces cache).

---

## File structure

Backend (`backend/src/main/java/io/mrkuhne/mezo/…`):
- `api/feature/train/train-movement.yml` (new fragment, tag `Movement`) + `api/generate/merge.yml` entry;
  `api/feature/train/train.yml` (finish body → `WorkoutFinishRequest`; S3: heart fields).
- `feature/train/service/DayMovementService.java` — assembles the day; `MovementMath.java` — pure formulas
  (load level, cardio TRIMP, effort, zones, body-weight share); `DayMovementHealthPort.java`, `DayFuelPort.java` —
  ports; `HealthWorkoutView.java` — the port's record.
- `feature/train/controller/MovementController.java` — implements generated `MovementApi`.
- `feature/wearable/service/DayMovementHealthAdapter.java`; `feature/meal/service/kaja/KajaDayFuelAdapter.java`.
- `feature/train/entity/WorkoutSessionEntity.java` (+`stars`, `verdict`), `service/WorkoutService.java`,
  `controller/TrainController.java`, `service/sport/SportReadService.java` (+`dayBody`),
  `service/LoggedSessionReadPort.java` (effort helper moved to `MovementMath`), `service/AthleteBodyPort.java`
  (+`weightOnOrBefore`), `feature/biometrics/profile/service/TrainAthleteBodyAdapter.java`,
  `repository/WorkoutSessionRepository.java` (two derived queries).

iOS:
- `ios/BoopKit/Sources/BoopCore/Train/DayMovement.swift` — Codable models + `MovementCopy` (all visible strings that
  depend on data); `TrainClient.swift` (+2 reads, mappers); `TrainPayloads.swift` (finish stars/verdict);
  S2: `DayMovement+Session.swift` (local gym block from the frozen session).
- `ios/Boop/Edzes/NapiMozgas/` — `NapiMozgasStore.swift`, `NapiMozgasPage.swift`, `NapiMozgasSummary.swift`,
  `NapiMozgasBlocks.swift`, S3 `NapiMozgasHeart.swift`, `NapiMozgasFixtures.swift` (DEBUG).
- `ios/Boop/EdzesFul/EdzesFulModel.swift`, `EdzesFulBuilder.swift`, `EdzesFulView.swift`, `EdzesFulLayers.swift`;
  `ios/Boop/Edzes/EdzesRoom.swift`; `ios/Boop/Connect/PreviewTransport.swift`; S2 `ios/Boop/Edzes/WorkoutCeremonyDetails.swift`.

---

# Slice S1 — server day read, stored stars, the page from the day picker

Branch `feat/boop-napi-mozgas-s1` from `origin/main`. Before code: `bd update mezo-r36n9.326 --acceptance "<the Kész, ha… list below>"`,
claim, `bd label add mezo-r36n9.326 allapot:…` per the boop-notion rules; add the `_jegyek.json` row
(„Aznapi mozgás: egy nap minden edzése egy oldalon”, *mit kapsz*, session name).

### Task 1: Contract — the movement reads and the finish body

**Files:**
- Create: `api/feature/train/train-movement.yml`; Modify: `api/generate/merge.yml:16` (add the fragment after `train-sport.yml`)
- Modify: `api/feature/train/train.yml:2329-2360` (finish `requestBody` → `WorkoutFinishRequest`), schemas near `:6148`
- Modify: `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml:138-142` (+`getDayMovement`, `listMovementDays`)
- Generated: `api/openapi.yml`, `ios/BoopKit/Sources/BoopAPI/openapi.yaml`

**Interfaces — Produces** (generated Java `io.mrkuhne.mezo.api.dto.*`, Swift `Components.Schemas.*`):
- `GET /api/train/movement/{date}` · `getDayMovement` → `DayMovementResponse` · 401
- `GET /api/train/movement?from&to` · `listMovementDays` → `MovementDaysResponse { dates: [date] }` · 400
  `TRAIN_INVALID_DATE_RANGE` when `from > to` or the range is longer than 400 days · 401
- `WorkoutFinishRequest { note?: string(max 1000, nullable), stars?: number(0.5–5, multipleOf 0.5, nullable), verdict?: string(max 40, nullable) }`
  — only the finish uses it; `WorkoutNoteRequest` stays for `PUT …/note`.
- `DayMovementResponse` (required: `date, workoutCount, movementMinutes, muscles, crossEffects, blocks, muscular`):
  `burned?: { kcal: int, source: enum[day, estimate] }` · `muscular: { volumeKg: int, loadKg: int, ratio?: number,
  level?: number, basisDays: int, bodyweightKnown: bool }` · `cardio?: { trimp: int, level: number, fromSamples: bool }` ·
  `muscles: [{ muscle, sets: int, level: number, sportOnly: bool }]` ·
  `crossEffects: [{ kind: enum[eaten_burned, protein], eatenKcal?, burnedKcal?, proteinG?, proteinTargetG? }]` ·
  `blocks: [MovementBlock]`.
- `MovementBlock` (required: `id, kind, minutes`): `id: string` (`gym:<uuid>|sport:<uuid>|health:<uuid>`),
  `kind: enum[gym, sport, health]`, `title?` (gym: the instance title), `activity?` (sport wire or Health
  `activity_type`), `startAt?`, `endAt?` (date-time), `activeSeconds?`, `minutes: int`,
  `energy?: { kcal: int, source: enum[watch, estimate, logged] }`, `device?: enum[huawei, apple_watch, other]`
  (null = no matched Health workout), `stars?: number`, `verdict?: string`, `volumeKg?: int`,
  `records: [Medal]` (existing schema), `comparison?: { date, volumePct?: int, repsDelta: int, minutesDelta?: int }`,
  `effort?: { score: int, meanRir: number, nudge: int }`, `exercises: [{ name, muscle, record: bool, sets: [{ weightKg?: number, reps: int }] }]`,
  `distanceM?: int`, `avgHr?: int`, `maxHr?: int`.

- [ ] **Step 1:** write the fragment and the finish change; `cd api/generate && npm run generate:api`; `ios/scripts/sync-openapi.sh`.
  Expected: generator exits 0; `grep -c "getDayMovement" api/openapi.yml` ≥ 1.
- [ ] **Step 2:** `cd backend && ./mvnw -q generate-sources` → `MovementApi`, `DayMovementResponse`, `WorkoutFinishRequest` exist
  under `target/generated-sources`; the build now fails only on `TrainController.finishWorkout`'s parameter type (fixed in Task 2).
- [ ] **Step 3:** commit `feat(api): day movement reads + finish stars (mezo-r36n9.326)` together with Task 2 (the backend must compile at each commit).

### Task 2: Stars and verdict stored at finish

**Files:**
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/<ts>_mezo-r36n9.326_workout_session_stars.sql`; Modify: `1.1.0/1.1.0_master.yml` (append)
- Modify: `feature/train/entity/WorkoutSessionEntity.java:105-107` (after `activeSeconds`): `BigDecimal stars` (`numeric(2,1)`), `String verdict` (`varchar(40)`)
- Modify: `feature/train/service/WorkoutService.java:1260` · `feature/train/controller/TrainController.java:529-533`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/train/WorkoutFinishStarsApiIT.java` (new, `ApiIntegrationTest`)

DDL (exact): `alter table workout_session add column stars numeric(2,1); alter table workout_session add column verdict varchar(40);
alter table workout_session add constraint ck_workout_session_stars check (stars is null or (stars >= 0.5 and stars <= 5));`

**Interfaces — Produces:** `WorkoutInstanceResponse finishWorkout(UUID createdBy, UUID workoutId, String closingNote, BigDecimal stars, String verdict)`;
the 3-arg overload stays and passes `null, null`. Stars/verdict are FILL-IF-EMPTY like the note (idempotent finish).
`DayMovementService` reads them from the entity (Task 4).

- [ ] **Step 1: failing tests** in `WorkoutFinishStarsApiIT`:
  - `testFinishWorkout_shouldStoreStarsAndVerdict_whenBodyCarriesThem` — POST finish `{"stars":4.0,"verdict":"Erős nap."}` →
    200; reload entity: `stars` = `4.0`, `verdict` = `"Erős nap."`.
  - `testFinishWorkout_shouldKeepFirstStars_whenRefinishedWithOther` — finish with 4.0, again with 2.5 → still 4.0.
  - `testFinishWorkout_shouldStoreNothing_whenOldAppSendsNoteOnly` — body `{"note":"x"}` → `stars` null, note stored.
  - `testFinishWorkout_shouldReturn400_whenStarsOutOfRange` — `{"stars":6}` → 400.
- [ ] **Step 2:** run `./mvnw test -Dmezo.test.use-testcontainers=true -Dtest=WorkoutFinishStarsApiIT` → FAIL (columns missing).
- [ ] **Step 3:** migration + entity + service overload + controller (`workoutFinishRequest != null ? …getStars()/getVerdict() : null`).
- [ ] **Step 4:** run `-Dtest='WorkoutFinishStarsApiIT,WorkoutFinishNoLevelUpApiIT,WorkoutServiceIT,CustomWorkoutIT'` → all PASS.
- [ ] **Step 5: commit** (with Task 1) `feat(train): store workout stars + verdict at finish (mezo-r36n9.326)`.

### Task 3: The Health and Kaja ports and their adapters

**Files:**
- Create: `feature/train/service/DayMovementHealthPort.java`, `HealthWorkoutView.java`, `DayFuelPort.java`
- Create: `feature/wearable/service/DayMovementHealthAdapter.java`, `feature/meal/service/kaja/KajaDayFuelAdapter.java`
- Modify: `feature/train/service/AthleteBodyPort.java` (+method), `feature/biometrics/profile/service/TrainAthleteBodyAdapter.java`,
  `feature/biometrics/weight/repository/WeightLogRepository.java` (+`findFirstByCreatedByAndDeletedFalseAndDateLessThanEqualOrderByDateDescCreatedAtDesc`)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/wearable/DayMovementHealthAdapterIT.java`, `…/feature/meal/KajaDayFuelAdapterIT.java`

**Interfaces — Produces:**
```java
public record HealthWorkoutView(UUID id, String activityType, Instant start, Instant end, Integer kcal,
                                Integer avgHr, Integer maxHr, Integer distanceM, Device device) {
    public enum Device { HUAWEI, APPLE_WATCH, OTHER }
}
public interface DayMovementHealthPort {
    /** The day's Health workouts after de-duplication: matched by logged-session id, plus standalone ones. */
    DayHealth day(UUID userId, LocalDate date, List<LoggedSession> logged);
    Set<LocalDate> workoutDates(UUID userId, LocalDate from, LocalDate to);
    record DayHealth(Map<UUID, HealthWorkoutView> matched, List<HealthWorkoutView> standalone) {}
}
public interface DayFuelPort {
    /** Kaja's own numbers for the day; empty when the day cannot be read. */
    Optional<DayFuel> fuel(UUID userId, LocalDate date);
    record DayFuel(int eatenKcal, Integer burnedKcal, int proteinG, int proteinTargetG) {}
}
// AthleteBodyPort
Optional<BigDecimal> weightOnOrBefore(UUID userId, LocalDate date);
```
Adapter rules (`DayMovementHealthAdapter`, uses `WearableWorkoutRepository.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate`
and `WorkoutReconciler.match` exactly as `WatchWorkoutEnergyAdapter` does):
1. Each Health row is run through `reconciler.match(row, logged)`. For one logged session with several matches the
   one with the **largest kcal** wins (ties: earlier start) — the same pick as `WatchWorkoutEnergyAdapter`, so the
   block's kcal equals the ceremony's kcal; the others are dropped as duplicates.
2. An unmatched row that overlaps any logged session's `[start, end]` is dropped; among unmatched rows that overlap
   each other the largest kcal stays. The rest are `standalone`.
3. `Device`: `source_name` lower-cased contains `huawei` → HUAWEI; contains `apple watch` → APPLE_WATCH; else OTHER.
`KajaDayFuelAdapter` calls `KajaDayService.day(owner, date, false)` and maps `energy.eatenKcal`, `energy.activeKcal`,
`macros.p`, `macros.targetP`; any exception → empty (logged at warn).

- [ ] **Step 1: failing tests** — `DayMovementHealthAdapterIT` (populators: `TrainPopulator`, `WearableWorkoutPopulator`):
  - `testDay_shouldKeepOneBlock_whenTwoHealthRowsMatchOneSession` — gym 18:00–19:00, Health strength rows 18:01–18:59
    (kcal 300) and 18:02–18:58 (kcal 280) → `matched` has the session with kcal 300; `standalone` empty.
  - `testDay_shouldIgnoreHealthRow_whenItOverlapsUnmatched` — gym 18:00–19:00 + Health `walking` 18:10–18:30 → both lists without it.
  - `testDay_shouldReturnStandalone_whenHealthOnly` — one `running` row, no logged sessions → `standalone.size()==1`, device from source name.
  - `testWorkoutDates_shouldReturnDistinctDates_whenRangeHasRows`.
  - `KajaDayFuelAdapterIT.testFuel_shouldEqualKajaDay_whenMealsAndWorkoutExist` — `fuel(...)` equals
    `kajaDayService.day(owner, date).getEnergy()` eaten/active and macros p/targetP.
  - New `backend/src/test/java/io/mrkuhne/mezo/feature/biometrics/TrainAthleteBodyAdapterIT.java`: `testWeightOnOrBefore_shouldIgnoreLaterWeighIn`.
- [ ] **Step 2:** run them → FAIL (classes missing).
- [ ] **Step 3:** implement ports, adapters, repository method.
- [ ] **Step 4:** run `-Dtest='DayMovementHealthAdapterIT,KajaDayFuelAdapterIT,TrainAthleteBodyAdapterIT,ArchitectureTest'` → PASS (no new slice cycle).
- [ ] **Step 5: commit** `feat(train): health + kaja ports for the day movement read (mezo-r36n9.326)`.

### Task 4: `DayMovementService`, `MovementMath` and the controller

**Files:**
- Create: `feature/train/service/MovementMath.java`, `feature/train/service/DayMovementService.java`, `feature/train/controller/MovementController.java`
- Modify: `feature/train/service/LoggedSessionReadPort.java:64-76` (`gymRpe` uses `MovementMath.effortBase`; make `gym(…)`/`sport(…)` usable from the service — package-private is enough, same package)
- Modify: `feature/train/service/sport/SportReadService.java:160` (+`public List<SportMath.MuscleHeat> dayBody(UUID user, LocalDate date)`, reusing the private `gymSessions`/`sportFacts`/`sportSessions`)
- Modify: `feature/train/repository/WorkoutSessionRepository.java` (+`findFirstByCreatedByAndTemplateSessionIdAndStatusAndDateBeforeOrderByDateDescCreatedAtDesc`,
  +`findFirstByCreatedByAndTypeAndStatusAndDateBetweenAndTemplateSessionIdIsNotNullOrderByDateDescCreatedAtDesc`)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/train/service/MovementMathTest.java`, `…/feature/train/DayMovementApiIT.java`

**Interfaces — Produces:**
```java
public final class MovementMath {
    static final double[] ZONE_FLOORS = {0.50, 0.60, 0.70, 0.80, 0.90};   // share of max HR, zones 1..5
    public static int maxHr(int age)                                       // 220 − age
    public static int zone(int bpm, int maxHr)                             // 0 below 50 %, else 1..5
    public static int trimpFromAverage(int avgHr, int minutes, int maxHr)  // minutes × zone(avgHr)
    public static double cardioLevel(int trimp)                            // min(1, trimp / 250.0)
    public static Optional<Double> effortBase(Collection<Integer> rirs)    // clamp(10 − mean, 5, 10); empty when no RIR
    public static Optional<Effort> effort(Collection<Integer> rirs, Collection<Integer> workloads)
    public record Effort(int score, double meanRir, int nudge) {}          // nudge: >½ workload==3 → +1, >½ ==1 → −1; score clamp 1..10, base rounded half-up
    public static double bodyweightShare(String exerciseName)              // pull-up/chin-up/dip family 1.0, push-up 0.65, other 0.5
    public static Optional<Double> loadRatio(long dayLoadKg, List<Long> recentTrainingDayLoads) // empty when < 4 days; day ÷ median
    public static double loadLevel(double ratio)                            // min(1, ratio / 2)
}
@Service public class DayMovementService {
    @Transactional(readOnly = true) public DayMovementResponse day(UUID userId, LocalDate date)
    @Transactional(readOnly = true) public MovementDaysResponse days(UUID userId, LocalDate from, LocalDate to)
}
```
`bodyweightShare` name match (lower-case, contains): `húzódzkodás`, `tolódzkodás`, `pull-up`, `pullup`, `chin`, `dip` → 1.0;
`fekvőtámasz`, `push-up`, `pushup` → 0.65; any other catalog exercise with `equipment = 'bodyweight'` → 0.5. Javadoc
states the table and why (owner can override later).

Assembly rules in `day(...)` (one method per part, all reads batched for the day):
- Logged: `findDoneInstancesBetween(user, date, date)` (gym) and `SportSessionRepository.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc`
  (sport); `run_session_log` is not read (no clock time, zero rows in use — spec ruling below). Logged sessions as
  `LoggedSessionReadPort.gym/sport(…, zone)`; Health via `DayMovementHealthPort.day(...)`
  (`ObjectProvider.getIfAvailable()`, absent → no Health).
- Gym block: title = `getType()`; times from the entity; `activeSeconds`; `minutes` = active seconds ÷ 60 else the
  `LoggedSession.minutes`; energy = `WorkoutEnergyService.energyOf(user, instance)` (WATCH → `watch`, ESTIMATE →
  `estimate`); `device`/`avgHr`/`maxHr` from the matched `HealthWorkoutView`; stars/verdict from the entity;
  `volumeKg` = Σ `SetTonnage.of(set, legTonnage)` over non-skipped working sets (the ceremony's „kg megmozgatva”
  basis — no body weight here); records = `MedalService.forSessions(user, gymIds)` with tier RECORD, grouped by
  `workoutSessionId`, an exercise is `record` when a record medal names it; effort = `MovementMath.effort(rirs of
  working sets, workloads from ExerciseFeedbackRepository.findByCreatedByAndWorkoutSessionIdIn)`; comparison =
  previous completed instance of the same `templateSessionId` before `date`, else same `type` within the 180 days
  before → `volumePct` = round((now − prev) / prev × 100) (null when prev volume 0), `repsDelta`, `minutesDelta`
  (null when either has no active seconds); exercises in template order with their sets
  (reuse `WorkoutService.getWorkoutDetail` shaping — call it per instance and map, no duplicate join logic).
- Sport block: `activity` = sport wire; minutes = `durationMin`; energy = matched Health kcal > 0 → `watch`, else
  session `kcal` → `estimate` when `kcalIsEstimate`, else `logged`; HR/distance/device from the match.
- Health block (standalone): `activity` = `activity_type`, minutes = end − start, energy `watch` when kcal > 0.
- Order blocks by start time, nulls last.
- Summary: `movementMinutes` = Σ block minutes; `burned` = `DayFuel.burnedKcal` → `day`; when null and any block
  has energy → Σ block kcal → `estimate`; else absent. `muscles` from `SportReadService.dayBody` (level =
  `together`, `sportOnly` = gymLoad 0 and sportLoad > 0) with `sets` = count of the day's non-skipped working sets by
  exercise muscle. `muscular.loadKg` = volume + Σ body-weight sets (`weightOnOrBefore` × share × reps; unknown
  weight → added load only, `bodyweightKnown=false`); `ratio/level` against the median of training-day loads in
  `[date−28, date−1]` (same formula, one batched read). `cardio` = Σ `trimpFromAverage` over blocks with `avgHr`
  (max HR from `AthleteBodyPort.bodyAt(...).age()`, absent body → cardio absent), `fromSamples=false`; absent when
  no block has heart data. `crossEffects` = `[eaten_burned]` when `DayFuel.eatenKcal > 0` and a burned number exists.
- `days(from, to)`: validate (400 `TRAIN_INVALID_DATE_RANGE`, as `WorkoutService.listWorkouts` does) → union of
  `findDoneInstanceDates`, sport session dates, `workoutDates(...)`, sorted ascending.

- [ ] **Step 1: failing unit tests** `MovementMathTest`:
  `testZone_shouldBeFive_whenAtNinetyPercent` (`zone(176, 196)==5`, `zone(97,196)==0`, `maxHr(24)==196`);
  `testEffort_shouldBeEight_whenMeanRirTwo` (`[2,2,2]`, no workload → score 8, nudge 0);
  `testEffort_shouldClampAtFive_whenMeanRirSix`; `testEffort_shouldAddOne_whenMajorityTooMuch` (`[2,2]`, `[3,3,1]` → 9);
  `testEffort_shouldBeEmpty_whenNoRir`; `testLoadRatio_shouldBeEmpty_whenThreeDays`; `testLoadRatio_shouldDivideByMedian`
  (`7200` over `[4000,6000,8000,9000]` → 1.0); `testBodyweightShare_shouldBeOne_forHuzodzkodas`.
- [ ] **Step 2: failing ITs** `DayMovementApiIT` (invented values; populators as Task 3; `DailyMetricPopulator`, `MealPopulator`):
  - `testGetDayMovement_shouldReturn401_whenUnauthenticated`.
  - `testGetDayMovement_shouldReturnGymBlockWithWatchKcal_whenHealthMatches` — gym with 3 working sets and a matched
    Huawei row kcal 360 → one `gym` block, `energy` {360, watch}, `device` huawei, `stars` from entity, `volumeKg`
    = Σ kg×reps, `burned.kcal` == `KajaDayService.day(...).getEnergy().getActiveKcal()`.
  - `testGetDayMovement_shouldShowBlockWithoutTimes_whenStartedAtNull` — completed instance without times → block with null `startAt`, minutes from `durationEst`.
  - `testGetDayMovement_shouldReturnHealthOnlyBlock_whenNoLog` — standalone running row → `health` block, `distanceM`, `avgHr`, `cardio` present, `fromSamples=false`.
  - `testGetDayMovement_shouldHideCardio_whenNoHeartData` — gym + Huawei row with null `avgHr` → `cardio` absent.
  - `testGetDayMovement_shouldCompareWithPreviousSameDay_whenEarlierInstanceExists` — `volumePct`, `repsDelta` exact.
  - `testGetDayMovement_shouldReturnEmptyBlocks_whenRestDay` — 200, `blocks` empty, `workoutCount` 0.
  - `testGetDayMovement_shouldNotLeakForeignRows_whenOtherUserTrained` (B-user rule: user B's sessions and Health rows never appear).
  - `testListMovementDays_shouldIncludeHealthOnlyDay` and `testListMovementDays_shouldReturn400_whenFromAfterTo`.
- [ ] **Step 3:** run `-Dtest='MovementMathTest,DayMovementApiIT'` → FAIL.
- [ ] **Step 4:** implement `MovementMath`, `DayMovementService`, `MovementController implements MovementApi`
  (`currentUserId.get()`), `SportReadService.dayBody`, repository queries.
- [ ] **Step 5:** run `-Dtest='MovementMathTest,DayMovementApiIT,DayMovementHealthAdapterIT,BoopDayAssemblerIT,Sport*IT,WorkoutEnergyServiceIT,ArchitectureTest'` → PASS.
- [ ] **Step 6:** `node scripts/gen-codemap.mjs`; update `docs/features/train.md` §4 (endpoints, columns) + §10 (files)
  and the feature-index row; `node scripts/lint-docs.mjs` → 0/0. Commit `feat(train): day movement read (mezo-r36n9.326)`.

### Task 5: iOS client — models, reads, finish stars

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Train/DayMovement.swift`
- Modify: `ios/BoopKit/Sources/BoopCore/Train/TrainClient.swift:51-66` (new reads after `history`), mappers near `:263`,
  `sendFinish` `:596-607`; `ios/BoopKit/Sources/BoopCore/Train/TrainPayloads.swift:130-134`
- Test: `ios/BoopKit/Tests/BoopCoreTests/DayMovementClientTests.swift`, `MovementCopyTests.swift`; extend `TrainOutboxTests.swift`

**Interfaces — Produces:**
```swift
public struct DayMovement: Codable, Equatable, Sendable { date: String; workoutCount: Int; movementMinutes: Int
    burned: Burned?; muscular: Muscular; cardio: Cardio?; muscles: [Muscle]; crossEffects: [CrossEffect]; blocks: [MovementBlock] }
public struct MovementBlock: Codable, Equatable, Sendable, Identifiable { id: String; kind: Kind (gym|sport|health); title: String?
    activity: String?; startAt: Date?; endAt: Date?; activeSeconds: Int?; minutes: Int; energy: Energy?; device: Device?
    stars: Double?; verdict: String?; volumeKg: Int?; records: [Record]; comparison: Comparison?; effort: Effort?
    exercises: [Exercise]; distanceM: Int?; avgHr: Int?; maxHr: Int? }
extension TrainClient {
    public func dayMovement(date: String) async throws -> DayMovement
    public func movementDays(from: Date, to: Date) async throws -> Set<String>
    static func map(_ r: Components.Schemas.DayMovementResponse) -> DayMovement
}
public enum MovementCopy {
    static func energyLabel(_ e: MovementBlock.Energy, device: MovementBlock.Device?) -> String
        // watch+huawei „Huawei mérte”, watch+apple_watch „Apple Watch mérte”, watch+other/nil „az órád mérte”, estimate „becslés”, logged „rögzítve”
    static func heartMissing(_ device: MovementBlock.Device?) -> String
        // huawei „A Huawei ehhez az edzéshez nem küld pulzust.”, else „Ehhez az edzéshez nincs pulzusadat az órádtól.”
    static func duration(minutes: Int) -> String         // 138 → „2 ó 18 p”, 45 → „45 p”
    static func clock(seconds: Int) -> String            // 5179 → „1:26:19”
    static func loadWord(ratio: Double) -> String        // < 0.75 könnyű · < 1.15 közepes · < 1.5 erős · else nagyon erős
    static func cardioWord(trimp: Int) -> String         // < 50 könnyű · < 120 közepes · < 200 erős · else nagyon erős
    static func formulaLine(_ d: DayMovement) -> String  // „Izom: szettek × ismétlés × súly.” + cardio part or why it is missing (per device)
    static func activityName(_ activity: String?) -> String  // SportKind(wire:) first, then running Futás, walking Séta, cycling Kerékpár, swimming Úszás, strength kinds Edzőterem, else Mozgás
}
public struct WorkoutFinishPayload { workoutRef; note: String?; stars: Double?; verdict: String? }  // optional fields: old queued items still decode
```
- [ ] **Step 1: failing tests:** `DayMovementClientTests.dayMovementMapsGymAndHealthBlocks` (stub `getDayMovement` with an
  invented JSON: one gym block with energy watch/huawei, one health running block → fields mapped, dates parsed);
  `movementDaysReturnsSet`; `dayMovementThrowsUnauthorized`. `MovementCopyTests`: every case of each function above with the
  exact strings. `TrainOutboxTests.finishSendsStarsAndVerdict` (stub captures the body: `"stars":4,"verdict":"Erős nap."`)
  and `finishPayloadWithoutStarsStillDecodes` (old JSON `{"workoutRef":…}`).
- [ ] **Step 2:** BoopKit `xcodebuild test` → FAIL (types missing).
- [ ] **Step 3:** implement; `sendFinish` passes `.json(.init(note: p.note, stars: p.stars, verdict: p.verdict))`.
- [ ] **Step 4:** BoopKit `xcodebuild test` → `** TEST SUCCEEDED **`.
- [ ] **Step 5: commit** `feat(boopkit): day movement client + finish stars (mezo-r36n9.326)`.

### Task 6: The Aznapi mozgás page and its store

**Files:**
- Create: `ios/Boop/Edzes/NapiMozgas/NapiMozgasStore.swift`, `NapiMozgasPage.swift`, `NapiMozgasSummary.swift`, `NapiMozgasBlocks.swift`, `NapiMozgasFixtures.swift` (`#if DEBUG`)
- Modify: `ios/Boop/Connect/PreviewTransport.swift:860` (`trainOps` + `getDayMovement`, `listMovementDays`), `trainReply` `:878`
- Test: `ios/BoopTests/NapiMozgasStoreTests.swift`, `ios/BoopTests/NapiMozgasPageTests.swift`

**Interfaces — Produces:**
```swift
@MainActor @Observable final class NapiMozgasStore {
    enum State: Equatable { case loading, loaded(DayMovement, stale: Bool), offline, failed }
    init(date: String, train: TrainClient?, cache: ServerCache?)
    private(set) var state: State
    func load() async   // cache first (`ServerCache.get(DayMovement.self, endpoint: "train-movement", date:, maxAge: .infinity)`) → .loaded(stale: true);
                        // then always fetch; success → put + .loaded(stale: false); no connection → keep cached (stale) or .offline; other error → keep cached or .failed
}
struct NapiMozgasPage: View { init(date: String, marks: Set<String>, onBack: () -> Void, onPick: (String) -> Void) }
struct NapiMozgasSummaryCard: View { init(day: DayMovement, short: Bool = false) }     // short = S2 ceremony form
struct NapiMozgasGymBlock: View { init(block: MovementBlock, startsOpen: Bool) }
struct NapiMozgasSportBlock: View { init(block: MovementBlock) }                      // sport + health blocks
```
Page layout = the spike: hero (`VKHeroPanel(tone: .terheles)`: back button, „Aznapi mozgás”, date line via
`EdzesFulBuild.dateLine`, the week strip of that week with dots from `marks` (a dotless day is not tappable),
three stats: `MovementCopy.duration`, burned kcal with `burnedEnergyArt` (label „kcal égetés”, „kcal (becslés)” when
`source == .estimate`, the stat hidden when `burned == nil`), workout count) → Összesítő card (Izomterhelés bar with
`loadWord`, or the plain „8,4 t megmozgatva” line when `ratio == nil`; Szívterhelés bar only with `cardio`; the
`formulaLine`; `NKBodyMap(views: .both)` + muscle lines, sport-only muscles say „sport”) → Kereszthatások card only
when `crossEffects` is non-empty (S1: „Evés és égetés”: „Evett 2420 · égetett 1010 → +1410 kcal” shape from the
numbers) → blocks (gym first open, others closed). Gym block: header (`edzesIcon("dumbbell.fill")`, „EDZŐTEREM ·
20:31–21:57”, title), stars row only when `stars != nil` with the verdict, grid (aktív idő, teljes idő, kcal +
`energyLabel`, megmozgatott súly), then when open: Új csúcsok chips (gold), comparison „A legutóbbi … óta (dátum)”,
effort ring (only with `effort`; line „A hagyott ismétlésekből (átlag N) …”), Gyakorlatok with set capsules, and
the `heartMissing` line (S1 always, since the heart section is S3). Sport/health block: header with the activity
icon and name, grid (táv, tempó from distance ÷ minutes, kcal + label, „átlag / csúcspulzus” only when `avgHr`).
States: loading (skeleton cards, no numbers), offline-never-seen (`NKNotLiveYet`-style line „Most nem érem el ezt a
napot. Ha visszajön a net, itt lesz.”), failed („Most nem sikerült betölteni.” + „Újra”), loaded+stale+offline
(page + the usual offline note), a day with zero blocks („Ezen a napon nem volt edzés.”). Each card one VoiceOver
element with a spoken summary; chevrons are buttons with labels („Részletek kinyitása”); Reduce Motion → no
expand animation.

- [ ] **Step 1: failing tests** `NapiMozgasStoreTests` (stub transport + temp `ServerCache`):
  `showsCacheThenReplacesWithFresh` (cached `.loaded(stale: true)` first, then fresh value written and shown);
  `offlineWithoutCacheShowsOffline`; `offlineWithCacheKeepsStalePage`; `serverErrorWithoutCacheShowsFailed`.
  `NapiMozgasPageTests` (pure helpers extracted as `static` funcs on the page): `burnedStatHidden_whenNoBurned`,
  `loadBarReplacedByVolume_whenRatioNil`, `crossEffectsHidden_whenEmpty`, `starsHidden_whenNil`.
- [ ] **Step 2:** Boop `xcodebuild test` → FAIL.
- [ ] **Step 3:** implement the store, the views and the preview fixtures (invented values, one Huawei gym day and
  one Apple Watch run day); DEBUG launch arg `-previewNapiMozgas <date>` opens the page straight from `RootView`
  (fixture day `2026-12-08`).
- [ ] **Step 4:** Boop `xcodebuild test` → `** TEST SUCCEEDED **`; screenshot the simulator page (fixture) and compare
  with the spike by eye; fix visible differences once.
- [ ] **Step 5: commit** `feat(boop): Aznapi mozgás page (mezo-r36n9.326)`.

### Task 7: Entry from the Edzés day picker and the calendar marks

**Files:**
- Modify: `ios/Boop/EdzesFul/EdzesFulModel.swift:39-58` (`EdzesFulToday` + `var movement: Bool = false`), `:119-135`
  (`EdzesFulActions` + `var movement: () -> Void = {}`)
- Modify: `ios/Boop/EdzesFul/EdzesFulBuilder.swift:114` (`otherDay(_:today:overview:gymDone:movementDays:)`)
- Modify: `ios/Boop/EdzesFul/EdzesFulView.swift:254-265` (actions row), `ios/Boop/EdzesFul/EdzesFulLayers.swift:20`
  (`enum EdzesFulLayer { case plan, custom, movement(String) }`)
- Modify: `ios/Boop/Edzes/EdzesRoom.swift:121-126` (`@State private var movementDays: Set<String> = []`), `:497-500`,
  `:533-539` (`fulCalendarMarks` ∪ `movementDays`), `:541-551` (`fulModel` passes `movementDays`), `:575-…`
  (`fulTodayCard`: `.done`/`.sport` today with today ∈ `movementDays` → `movement = true`), `:640-656`
  (`fulActions.movement`), `:659` (`fulLayerView` `.movement(date)` → `NapiMozgasPage`), `.task` at `:513`
  (load `movementDays` for the last 180 days through cache key `"train-movement-days"`), `sendFinish` `:1112-1126`
  (`WorkoutResult(session)` → `stars`, `verdict` in the payload)
- Test: extend `ios/BoopTests/EdzesFulBuilderTests.swift`

Rules: a past picked day in `movementDays` → its card keeps its current title/line and gets `movement = true`; the
„Ennek a napnak az edzéseit a Napló mutatja.” line for a day outside this week is replaced by „Ezen a napon mozogtál.”
when the day is in `movementDays`. The view shows `movement` as `EdzesFulBigButton(title: "Aznapi mozgás",
icon: "figure.mixed.cardio", filled: false)` when `primary == .none`, else as a `link("Aznapi mozgás")` under the
primary (today's done card keeps „Megnézem a mai eredményt”).

- [ ] **Step 1: failing tests** in `EdzesFulBuilderTests`: `otherDayOffersMovement_whenDayHasMovement` (past day in
  `movementDays` → `movement == true`); `otherDayOutsideWeekSaysMoved_whenInMovementDays`; `futureDayNeverOffersMovement`;
  `otherDayWithoutMovementUnchanged` (old expectations with `movementDays: []`).
- [ ] **Step 2:** Boop `xcodebuild test` → FAIL; **Step 3:** implement; **Step 4:** both iOS test commands → `** TEST SUCCEEDED **`.
- [ ] **Step 5:** simulator walk (preview transport): pick a past day in the week strip → card → page → back; pick a
  Health-only day in the calendar sheet (dot present) → page with the health block; largest Dynamic Type; iPhone SE
  (3rd gen) width; Reduce Motion; VoiceOver labels.
- [ ] **Step 6:** docs: `docs/features/boop-ios.md` (§2 behaviour, §4 the two operations in the generator-filter list,
  §10 files), handbook page `docs/boop-handbook/07-edzes/22-aznapi-mozgas.md` (format per that folder's README; Hungarian,
  invented „például” values), `07-edzes/21-edzes-ful.md` link, `_funkciok.json` `train-elozmenyek` → app „Kész” note
  updated + new row `train-aznapi-mozgas` (server + app „Kész”); `gen-codemap`, `lint-docs` 0/0.
  Commit `feat(boop): open Aznapi mozgás from the Edzés day picker (mezo-r36n9.326)`.

### Task 8: S1 ship

- [ ] Full round against **Kész, ha…** (S1 items) on the final build; backend `-Dtest='*Movement*,*Finish*,WorkoutServiceIT,CustomWorkoutIT,Sport*IT,ArchitectureTest'`
  with Testcontainers → `BUILD SUCCESS`; both iOS commands → `** TEST SUCCEEDED **`.
- [ ] Merge flow (Global Constraints) for `feat/boop-napi-mozgas-s1`; `_kiadasok.json` row keyed by the merge short sha
  (Hungarian: „Visszanézheted bármelyik nap edzéseit”), committed in the same push.
- [ ] Deploy check: `gh run list --workflow deploy --branch main --limit 1 --json conclusion,headSha` → `success` for the
  merge sha; `KUBECONFIG=~/.kube/mezo-k3s.yaml kubectl -n mezo get deploy backend -o jsonpath='{.spec.template.spec.containers[0].image}'`
  equals the `image:` in `git show origin/main:k8s/backend/deployment.yaml` (env may roll first — wait for the image);
  `kubectl exec -n mezo postgres-0 -- psql -U mezo -d mezo -c "\d workout_session"` shows `stars`, `verdict`.
- [ ] `ios/scripts/install-on-phone.sh` (exit 0); on the phone: open a real past gym day (Huawei) → kcal says „Huawei
  mérte”, no heart section, the quiet line; the hero kcal equals the Kaja page of that day; finish a workout later →
  `SELECT stars, verdict FROM workout_session WHERE … ORDER BY finished_at DESC LIMIT 1` non-null (read only).
- [ ] bd ÁLLAPOT (≤ 10 lines) on `mezo-r36n9.326` (this project keeps bd, not pk).

---

# Slice S2 — ceremony page 2 shows the gym block and the short day summary

Branch `feat/boop-napi-mozgas-s2` from `origin/main` (after S1 is merged). iOS only.

### Task 9: A gym block built from the frozen session

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Train/DayMovement+Session.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/MovementLocalBlockTests.swift`

**Interfaces — Produces:**
`extension MovementBlock { public static func gym(session: WorkoutSession, energy: WorkoutEnergy?, closedAt: Date) -> MovementBlock }`
— `id "gym:<session.ref>"`, title, `startAt = session.startedAt`, `endAt = closedAt`, minutes, energy (`watch` →
`.watch` with `device: nil` → „az órád mérte” until the server block arrives; `estimate` → `.estimate`),
`stars`/`verdict` from `WorkoutResult(session)`, `volumeKg` = Σ kg × reps of `loggedSets` (same rule as
`WorkoutCeremonyFacts.totals`), exercises from `session.all` (working sets only), `record` from
`set.verdict == .record`; no comparison, effort or HR (they come with the server block).

- [ ] **Step 1: failing tests:** `localBlockCarriesStarsAndVolume` (fixture session with two exercises → stars equal
  `WorkoutResult(session).stars`, volume exact), `localBlockMarksRecordExercise`, `localBlockWithoutEnergyHasNoEnergy`.
- [ ] **Step 2:** FAIL → **Step 3:** implement → **Step 4:** BoopKit tests PASS → **Step 5:** commit
  `feat(boopkit): local gym block from the closing session (mezo-r36n9.326)`.

### Task 10: Ceremony page 2 on the shared components

**Files:**
- Modify: `ios/Boop/Edzes/WorkoutCeremonyDetails.swift:7-175` (body: back button, `NapiMozgasGymBlock`, `NapiMozgasSummaryCard(short: true)`, note row, done button)
- Modify: `ios/Boop/Edzes/WorkoutCeremony.swift:50-80` (pass `date` and a `NapiMozgasStore` into details)
- Modify: `ios/Boop/Edzes/NapiMozgas/NapiMozgasSummary.swift` (short mode: hero-less — movement, kcal, the two bars and the body map; no cross effects)
- Test: `ios/BoopTests/WorkoutCeremonyDetailsTests.swift` (new)

Rules: page 2 shows the local block at once; it opens a `NapiMozgasStore(date: today)` and, when the day answer
contains this session's block (`id == "gym:<server id>"`, matched by start time within 2 minutes when the server id is
not yet known), swaps it in (comparison, effort, device label appear) without a jump (no animation under Reduce
Motion). The short summary shows only once the day answer exists; until then the old muscle card
(`facts.heat` + `facts.muscleRows`) stays, so nothing is lost offline. The note row, „Vissza” and the done button
keep their current behaviour (parity). Review mode (`review: true`, from the „megvolt” card) behaves the same.

- [ ] **Step 1: failing tests:** `detailsUseServerBlock_whenDayAnswerHasSession`, `detailsKeepLocalBlock_whenOffline`,
  `detailsShowMuscleCardUntilSummaryArrives` (pure selection helper `static func pick(local:day:sessionStart:) -> MovementBlock`).
- [ ] **Step 2:** FAIL → **Step 3:** implement → **Step 4:** both iOS commands PASS.
- [ ] **Step 5:** simulator: `-previewHome edzes` ceremony flow (`CeremonyPreview.step == 2` launch args in
  `WorkoutCeremony.swift:303-306`), late-kcal arg, offline arg; Dynamic Type max; smallest width; Reduce Motion.
- [ ] **Step 6:** docs (`boop-ios.md` ceremony section, handbook `07-edzes/03-edzeslejatszo.md` closing part and
  `22-aznapi-mozgas.md`), `gen-codemap`, `lint-docs` 0/0; commit `feat(boop): ceremony page 2 shows the day block (mezo-r36n9.326)`.
- [ ] **Step 7: ship** — merge flow, `_kiadasok.json` row, no backend deploy needed (verify `deploy` did not fail on the
  push anyway), `install-on-phone.sh`, finish a real workout on the phone and walk page 2 (local block → server block).

---

# Slice S3 — the heart section, heart-rate recovery, cross effects

Branch `feat/boop-napi-mozgas-s3` from `origin/main` (after S2). Before starting: check whether the load or
regeneration engines have landed — `git log origin/main --oneline | grep -i -E "terhel|regener"` and
`bd list --label terheles-szamitas` / `regeneracio-szamitas`. Landed → Task 13 wires them; not landed → those
cross effects stay hidden and a bd follow-up under `mezo-r36n9` records it (spec call 8).

### Task 11: Server heart buckets, zones and recovery

**Files:**
- Modify: `api/feature/train/train-movement.yml` (`MovementBlock.heart?: MovementHeart`; `MovementHeart { maxHr: int,
  points: [{ at: date-time, bpm: int }], zones: [{ zone: 1..5, seconds: int }], recovery1min?: int }`)
- Modify: `feature/train/service/DayMovementHealthPort.java` (+`List<HeartPoint> heartRate(UUID userId, Instant from, Instant to)`,
  +`Optional<Integer> recoveryOneMinute(UUID userId, Instant end)`, `record HeartPoint(Instant at, Instant until, int bpm)`)
- Modify: `feature/wearable/service/DayMovementHealthAdapter.java` (uses `HealthSampleRepository.findWindow(owner, "heart_rate", from, to)`
  and `findWindow(owner, "hr_recovery_1min", end − 5 min, end + 60 min)`, first value)
- Modify: `feature/train/service/MovementMath.java` (+`zoneSeconds(List<HeartPoint>, Instant from, Instant to, int maxHr) -> int[5]`,
  +`trimpFromSamples(...)`), `DayMovementService.java`
- Test: extend `MovementMathTest`, `DayMovementHealthAdapterIT`, `DayMovementApiIT`

Rules: the window is the matched Health workout's `[start, end]`, else the logged session's; samples are the 5-minute
buckets whose start lies in the window; zone seconds = each bucket's overlap with the window counted in its bpm's zone
(below zone 1 not counted); `heart` is set only when ≥ 1 bucket exists; `cardio` switches to
`trimpFromSamples` (Σ overlap minutes × zone) with `fromSamples = true` for blocks with samples, the average-HR
rule stays for the rest.

- [ ] **Step 1: failing tests:** `MovementMathTest.testZoneSeconds_shouldSplitBucketsByZone` (three invented buckets
  140/160/180 bpm at max 196 → zones 3, 4, 5 each 300 s); `testZoneSeconds_shouldClipToWindow`;
  `DayMovementHealthAdapterIT.testHeartRate_shouldReturnBucketsInWindow`, `testRecovery_shouldPickFirstAfterEnd`;
  `DayMovementApiIT.testGetDayMovement_shouldReturnHeart_whenSamplesExist` and
  `testGetDayMovement_shouldOmitHeart_whenHuaweiGymHasNoSamples` (`HealthSamplePopulator.createSample`).
- [ ] **Step 2:** FAIL → **Step 3:** contract regenerate (`generate:api`, `sync-openapi.sh`), implement →
  **Step 4:** `-Dtest='MovementMathTest,DayMovement*IT,ArchitectureTest'` PASS → **Step 5:** commit
  `feat(train): heart section of the day movement read (mezo-r36n9.326)`.

### Task 12: The heart section on the phone

**Files:**
- Create: `ios/Boop/Edzes/NapiMozgas/NapiMozgasHeart.swift` (`struct NapiMozgasHeartSection: View { init(heart: MovementBlock.Heart, start: Date?, end: Date?) }`)
- Modify: `DayMovement.swift` (+`Heart`), `TrainClient.swift` mapper, `NapiMozgasBlocks.swift` (heart section inside a block
  when `heart != nil`, else the `heartMissing` line), `MovementCopy` (+`recoveryLine(_ bpm: Int) -> (title: String, text: String)`:
  „Pulzus-visszaállás: −N / perc” + ≥ 30 „Kiváló: a szíved gyorsan megnyugszik a terhelés után.”, 20–29 „Jó: rendben
  megnyugszik a szíved.”, < 20 „Lassabban nyugszik meg most a szíved, ez egy fáradtabb napon előfordul.”), `NapiMozgasFixtures.swift`
- Test: extend `DayMovementClientTests` (heart mapped), `MovementCopyTests` (recovery lines)

Look = the spike's `hrChart` (zone lines at the five floors of `maxHr`, gradient curve, three time labels),
`zones` rows (5 → 1, longest bar full width) and `recovery`. The chart is one VoiceOver element: „Pulzus: átlag N,
csúcs M, a legtöbb idő a 3-as zónában”. Under Reduce Motion the curve draws without animation.

- [ ] **Step 1:** failing tests → **Step 2:** FAIL → **Step 3:** implement → **Step 4:** both iOS commands PASS →
  **Step 5:** simulator: the run fixture shows curve, zones, recovery; the Huawei gym fixture shows only the quiet line;
  commit `feat(boop): heart section on Aznapi mozgás (mezo-r36n9.326)`.

### Task 13: Cross effects — protein note, and the engines if they landed

**Files:**
- Modify: `feature/train/service/DayMovementService.java` (crossEffects), `api/feature/train/train-movement.yml`
  (enum values only for kinds that are wired), `NapiMozgasSummary.swift` / page cross-effects card, `MovementCopy`
  (+`proteinLine(proteinG:targetG:)`)
- Test: `DayMovementApiIT.testGetDayMovement_shouldAddProteinNote_whenGymBlockAndMeals`,
  `…_shouldOmitProteinNote_whenSportOnly`; `MovementCopyTests.proteinLine…`

Rules: `protein` is added when the day has a gym block (muscle trained) and `DayFuel.proteinTargetG > 0`; the phone
line: below target „Ma N g fehérje jött össze a M g-ból: egy fehérjés vacsora segít a regenerációban.”, at/above
target „Ma N g fehérje: ez elég a regenerációhoz.” Bedtime and „holnapra” only if the engines landed (read their
service output through their own port; no numbers invented here); else nothing. If the load engine landed,
`muscular` switches to its numbers (one source) and the formula line follows it.

- [ ] **Step 1:** failing tests → **Step 2:** FAIL → **Step 3:** implement → **Step 4:** backend `-Dtest='DayMovement*IT,ArchitectureTest'`
  and both iOS commands PASS → **Step 5:** commit `feat(train): protein cross effect on the day page (mezo-r36n9.326)`.

### Task 14: S3 ship and series close

- [ ] Full round against the whole **Kész, ha…** list; all gates; `gen-codemap`; `lint-docs` 0/0.
- [ ] Docs: `train.md` §4/§10 (heart fields), `boop-ios.md`, feature index, dated milestone entry in
  `docs/milestones/roadmap.md`, handbook `22-aznapi-mozgas.md` (heart, recovery, cross effects, what is left out:
  sharing image, week/month trends, Napló link), `_funkciok.json` (`wearable-egyedi-meresek` note: heart buckets now
  shown in the app), `_kiadasok.json` row for this merge.
- [ ] Merge flow, deploy check (as Task 8), `install-on-phone.sh`, walk a real Huawei day (no heart section) and,
  if any exists, a day with heart samples (heart section present).
- [ ] Notion: once, through the `boop-notion-sync` worker (`check` exits 0), commit + push `_notion-state.json`, unlock.
- [ ] Tracker backup `node scripts/check-beads-backup.mjs --fix` + commit; `bd dolt push`; close `mezo-r36n9.326`
  (or leave the follow-ups open); `git status` up to date with origin; Hungarian report.

---

## Kész, ha…

**What the owner sees**
- [ ] The Edzés day picker: a past day with a workout shows „Aznapi mozgás” one tap away; the calendar sheet has a dot on
  Health-only days and opens them; today's done card links to it too.
- [ ] The page matches the spike: hero (date, week strip, movement time, kcal, count), Összesítő (two bars or the plain
  volume, formula line, body map with per-muscle sets, sport muscles marked), Kereszthatások only when it has content,
  one block per workout in its domain look, gold only for stars and records.
- [ ] A Huawei gym block: kcal „Huawei mérte”, no heart section, no cardio bar, the quiet line; a block without
  stored stars shows no stars.
- [ ] Ceremony page 2 shows the gym block and the short summary (S2); heart curve, zones, recovery only where data exists (S3).
- [ ] States: loading, empty day, error with „Újra”, offline never seen, offline seen before (cached + note);
  smallest iPhone width; reduced motion; never emoji, never „Mezo” in visible text.

**UX and performance bar**
- [ ] Largest Dynamic Type and a VoiceOver label on every touched card and control; smooth scroll on a two-block day
  with all sections open (Instruments Time Profiler pass on the page, no hitch over 1 frame repeated); a cached day
  shows instantly and refreshes behind; nothing new at app launch (the movement-days read runs when the Edzés room opens).

**Numbers**
- [ ] The day's kcal equals the Kaja page's „égetett” for three real days (read from the app, not copied anywhere);
  the gym block's kcal equals the ceremony's kcal for the same workout.

**Parity**
- [ ] Every control and field of the Edzés page and both ceremony pages still present (stars, verdict, kcal, muscle map,
  note, back, done, week strip, calendar, other-day actions); no behaviour change outside the spec.

**Gates**
- [ ] Backend focused ITs + `ArchitectureTest` with Testcontainers; `xcodebuild test` BoopKit and Boop;
  `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.

**Docs**
- [ ] `docs/features/boop-ios.md`, `docs/features/train.md`, the feature-index row, a dated milestone entry, handbook
  page `docs/boop-handbook/07-edzes/22-aznapi-mozgas.md` (+ links from `21-edzes-ful.md`, `03-edzeslejatszo.md`),
  `_jegyek.json`, `_kiadasok.json` (one row per merge), `_funkciok.json` rows.

**Shipped**
- [ ] Three merges on main; `deploy` green for each backend merge and the pod on the release image; `workout_session`
  has `stars` and `verdict`; a new finish stores them; the app installed with `ios/scripts/install-on-phone.sh` and
  walked through after each slice; Notion `check` exits 0.

## Amire most adsz engedélyt

- **Három beolvasztás a fő ágba**, szeletenként egy (szerver + oldal, aztán a lezáró képernyő, aztán a pulzus), és
  mindegyik feltöltése.
- **Két szerverfrissítés** (az első és a harmadik szeletnél), amelyek élesbe mennek.
- **Egy adatbázis-bővítés**: az edzések táblája két új, üres mezőt kap — „hány csillag” és „egy rövid értékelés” —, hogy
  a lezáráskor kapott csillagok megmaradjanak. A régi edzéseidhez nem írunk semmit (azoknál nem lesz csillag), más
  éles adatot nem változtatunk; a bővítés visszafordítható, mert csak új, üres mezőket ad hozzá.
- **Az új app telepítése a telefonodra** mindhárom szelet után (te oldod fel a telefont).
- **Közös fájlok szerkesztése**, amelyekhez más munka is nyúl: a szerver összevont leírása, az iPhone-os hívások listája,
  az adatbázis-változások listája, az iPhone-dokumentáció.
- **Notion frissítése** egyszer, a sorozat végén.
- Nincs új költség, nincs új előfizetés, nem küldünk semmit a nevedben.

## Spec rulings made while planning (session's calls; owner may override)

1. **Which Health row a session keeps:** the spec says „the largest overlap wins … like the energy adapter”, but the
   energy adapter keeps the largest **kcal**. The plan follows the energy adapter, so the block's kcal always equals
   the ceremony's kcal (anti-goal: numbers that differ).
2. **„a terv 92%-a”** in the spike needs the plan ratio, which is not stored (only stars + verdict are approved). The
   gym block shows the stars and the verdict text; the percentage is dropped.
3. **Day kcal when Kaja has none** (no Health at all): the hero shows the sum of the blocks' estimates labelled
   „becslés”; Kaja shows nothing that day, so no two numbers can disagree.
4. **Runs from the running log** are not read: no clock time, so nothing can be matched; the table has no rows in use.
   A watch-recorded run arrives as a Health workout block.
5. **Records** = the existing per-set record replay (`MedalService`, tier RECORD) for that workout; the trophy is per
   exercise (the medal carries no set id).
6. **Max heart rate:** the profile has no stored value, so the age formula (220 − age) is used; the zones are 50/60/70/
   80/90 % of it — exactly the spike's lines.
7. **„Megmozgatott súly”** shown in a block = Σ weight × reps (the ceremony's own number); the body-weight share counts
   only in the muscular-load bar.
8. **Cardio level scale** is not in the spec: fixed TRIMP bands (könnyű < 50, közepes < 120, erős < 200).
9. **Body weight** for body-weight exercises: a new „latest weigh-in on or before that day” read, because the existing
   body read returns the latest weigh-in overall.
10. **Finish body:** a new finish-only request (`WorkoutFinishRequest`) instead of widening the note request that the
    note endpoint shares.

## Eltérések a tervtől

(filled during the build)
