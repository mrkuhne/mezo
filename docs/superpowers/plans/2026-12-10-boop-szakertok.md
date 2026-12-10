# Boop Szakértők — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, project default; subagent-driven only
> opt-in). Steps use checkbox (`- [ ]`) syntax. Run inside the `munkamenet` frame; after the owner's plan OK the plan runs
> to the end without questions (CLAUDE.md §Owner gates).

**Goal:** Boop shows the expert council's opinions on Ma and asks about them, lets an expert run a 14-day experiment with a
daily tick and a code-computed result, and lets experts make code-scored predictions with a visible record.

**Architecture:** Approach A of the spec: reuse `character_claim` feedback, the proactive `experiment` and `prediction`
tables, plus two small new tables. Everything Szakértők-specific (feed, answers, proposer, result rule, prediction judge)
lives in a new package `feature/character/service/szakertok/` — `character` already depends on `proactive`
(`CharacterMetaReads`), never the other way, so the slice stays cycle-free (`ArchitectureTest.feature_slices_are_cycle_free`).
iOS: `BoopCore/Szakertok/*` on the `TudasClient`/`TudasStore` pattern, writes through the existing `Outbox`; the spike views
are promoted to `ios/Boop/Szakertok/*`.

**Tech Stack:** Java 21 / Spring Boot / Liquibase / OpenAPI-generated controllers (backend); SwiftUI iOS 26, BoopKit (iOS).

**Spec:** `docs/superpowers/specs/2026-12-10-boop-szakertok-design.md` · bd `mezo-r36n9.362` (epic `mezo-r36n9`) · branch
`feat/boop-szakertok` · spike `spike/boop-szakertok` (`b9af663d6`, read with `git show spike/boop-szakertok:<path>`, never
check it out) · screens `docs/superpowers/specs/assets/2026-12-10-szakertok-*.png`.

## Global Constraints

- Boop speaks and names the expert: „Boop · az Edződ szerint”, „Boop · a Szomnológusod javasolja”, „Boop · az Edződ jósol”
  (decision #5, one voice). Experts are sources (own sky + glossy object + name), never chat characters.
- Ma: a permanent full-width carousel „Szakértők” in the Heti tanulás card look; title + chevron opens „Boop szakértői”.
- Card order: 1 tick · 2 experiment result · 3 prediction result · 4 experiment offer · 5 new prediction · 6 „Így van?” ·
  7 quiet fallback. **At most one card of kinds 2–6 per day** besides the tick; 7 only when 1–6 are empty.
- Answers: „Így van” → `TALAL`, „Már nem igaz” → `NEM_IGAZ` (retires), „Nem tudom” → `NEM_TUDOM` (no confidence change).
  Re-ask gap **60 days**; sensitive claims never asked; TALAL cap stays +0.05 / max 0.85.
- Experiment: `total_days = 14`, one at a time, verdict only with **≥ 5 „Igen” and ≥ 5 „Nem” days**, else „kevés adat” +
  extend by **7** days. Neutral wording „a te adataidban együtt járt”; show both means.
- Prediction: code decides, never the AI; conditional ones count only when the condition happened; missing data never a
  miss; record = resolved predictions only, card shows the last **5** as dots, page „n-ből k”, percentage **only n ≥ 10**.
- No notifications (neither push nor in-app `AppNotificationEmitter`) for anything Szakértők creates. Non-premium → row
  hidden. Never emoji, never „Mezo” in a visible string. Hungarian numbers with decimal comma (`7,4 vs 6,6`).
- Commit subjects: conventional, ending `(mezo-r36n9.362)`, e.g. `feat(api): szakertok feed with the opinion question (mezo-r36n9.362)`,
  `feat(boop): Szakértők row on Ma (mezo-r36n9.362)`, `docs(boop): ... (mezo-r36n9.362)`, `chore(boop): Notion sync (mezo-r36n9.362)`.
  Every commit ends with the `Co-Authored-By` line from the session's attribution reminder.
- `ios/Rpg*` untouched. Liquibase file names `{YYYYMMDDHHMM}_mezo-r36n9.362_{desc}.sql` in
  `backend/src/main/resources/db/changelog/1.1.0/script/`, registered in `1.1.0_master.yml` with a rollback; explicit
  constraint names (`pk_/fk_/uq_/ck_/idx_`). Read `docs/references/liquibase_conventions.md`, `testing_standards.md`,
  `integration_test_framework.md`, `security_conventions.md` before backend code.

## Builder's calls (decided here; list them in the final report)

1. **New column `character_claim.answered_at`** (owner's last answer of any kind) drives the 60-day re-ask gap.
   `reviewed_at` is also stamped by the council's claim ageing, so it cannot tell „the owner answered” apart.
2. **`NEM_TUDOM` doesn't change `updated_at`.** The council's publish guard compares `updated_at`
   (`CharacterCouncilService.publish`), so a „Nem tudom” tap during a nightly run must not abort it. TALAL/NEM_IGAZ keep the
   existing behaviour (they really change the claim).
3. **„One card per day” is stored in a new table `character_szakertok_day`** (owner, day, kind, ref). Otherwise the
   next-oldest opinion would replace the answered one on the next fetch. Answered state is derived at read time from the
   referenced row, so there is no answered flag to keep in sync.
4. **Experiments and predictions come from a dedicated post-council step, not from the konzílium prompts.**
   `SzakertokProposer` makes at most one LLM call per kind per day, grounded on the ACTIVE claims, with strict JSON
   validated by code. The 513/817-line proposal and verdict rounds and their tests stay untouched.
5. **Daily job `SzakertokDailyJob`** at 05:40 Europe/Budapest, run per premium user: close experiments → judge
   predictions → expire stale offers → propose. The proactive `ExperimentJob` is OFF in prod
   (`mezo.techcore.cron.proactive.experiment-job.enabled: false`), so it can't do the closing.
6. **Measured values (closed set): `sleep_avg`, `sleep_quality`, `energy`**, read per day by a new
   `DailyMetricReader`. `weight_trend` lags and `training_volume` is not a per-day value, so both are cut. Prod data is
   thin (about 10 of 30 nights logged), so the proposer only picks a value that has data on **≥ 10 of the last 14 days**.
7. **Day semantics:** tick day *d* = „tegnap este” (asked on *d+1*). The day's outcome = the metric read on *d+1*
   (the night after / the next day). The window is `start_date … start_date+total_days-1`. A day nobody answered counts
   on neither side.
8. **Council experiment writes live in `character`:** `POST /api/character/szakertok/experiment/{id}/decision`
   (`accept|dismiss|keep|drop|extend`) and `PUT /api/character/szakertok/experiment/{id}/day/{date}`. The proactive
   endpoints stay unchanged. `ExperimentOutcomeService` and `PredictionValidationService` skip council or expert rows,
   so they never re-score them or emit notifications.
9. **Result and record columns:** experiment gets `verdict` (`better|worse|same|insufficient`), `yes_mean`, `no_mean`,
   `yes_days`, `no_days`, `decision` (`kept|dropped`), `extended`. A completed „kevés adat” can be extended **once**.
10. **A kept experiment becomes a claim through the normal path:** a `CharacterObservationEntity` authored by the
    experiment's expert, salience 4. The next konzílium proposes the claim; no direct claim insert.
11. **Offer housekeeping:** an unanswered offer is dismissed silently after 3 days. A new offer comes only when no
    council experiment is proposed or active, no season experiment is running (`season_experiment.status='running'`), and
    the last council offer was dismissed ≥ 7 days ago.
12. **Predictions:** at most 1 new per day, at most 3 pending at a time. Shape: `metric_key` + `target_op` (`lt|gt`) +
    `target_value` on `valid_from…valid_to` (daily mean), optional condition (`condition_metric`, `condition_op`,
    `condition_value`, `condition_day`). Unresolvable after a 3-day grace → new status `expired` (never counts).
13. **Sensitive claims and the Szkeptikus are left out of both asking and the page.** The Szkeptikus's opinions are
    remarks about the other experts. Their opinions show if owner question 1 is answered with „mind”; see below.
14. **The S1 quiet fallback (no records yet):** „Öt szakértő figyel rád” + „N véleményük van rólad” + „Mind a
    szakértők”. From S3 on it becomes an expert's record once one exists.
15. **Glossy objects:** Pszichológus → `kaja-ikon-journal`, Doki → `kaja-ikon-heart-rate` (as in the spike). The
    expert table lives in one file, `ios/Boop/Szakertok/SzakertokExperts.swift`.
16. **Chip wrapping fix:** chips use `.lineLimit(1)` + `.fixedSize()` inside a wrapping `FlowLayout` (or the existing
    flow layout in BoopDesign, if there is one), and switch to a vertical stack at accessibility sizes.
17. **Offline answers:** one new `OutboxKind.szakertokAnswer` (payload `{action, ref, value, day?}`). The sender treats
    a 409 as sent (already retired, already decided). The tick PUT is idempotent.
18. **Child issues:** `mezo-r36n9.362.1/.2/.3`, one per slice, each with a `_jegyek.json` row. Commits still carry
    `(mezo-r36n9.362)`.

## Review Focus

- **Answering on Ma and then pulling to refresh** must keep the same card, now in „Rögzítve” state. It must not show a
  second question that day. Covered by S1 Task 2 `testToday_shouldKeepAnsweredPick_whenRefetchedSameDay`.
- **A tap while offline, then a relaunch** must keep the answer: queued in the Outbox, card stays answered, delivered
  later; a 409 on delivery is not an error. Covered by S1 Task 5 `testAnswer_queuesOutbox_whenOffline` +
  `SzakertokSenderTests.test409_isSent`.
- **An experiment with ticks on only some days** must give „kevés adat” and never a fake verdict: 4 Igen / 9 Nem →
  insufficient, 5/5 → verdict. Covered by S2 Task 2 `testClose_shouldBeInsufficient_whenFewerThanFiveYesDays`.
- **A conditional prediction whose condition never happened** must vanish from the record, not count as a miss.
  Covered by S3 Task 1 `testJudge_shouldExpire_whenConditionFalse`.
- **The largest accessibility text on the smallest iPhone** must turn the carousel into a stack with unbroken chip
  words, and the dot row must read as one sentence in VoiceOver. Checked by simulator walk-through in S1 Task 6 and
  S2 Task 5.

---

# S1 — The row and the question (`mezo-r36n9.362.1`)

### Task 1: `NEM_TUDOM` and the answer stamps (backend)

**Files:**
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/202612110900_mezo-r36n9.362_szakertok_claim_answers.sql`
  — `alter table character_claim add column answered_at timestamp with time zone;`
  `create table character_szakertok_day (id uuid pk default gen_random_uuid(), created_by uuid not null fk app_user on delete cascade, is_deleted boolean not null default false, created_at timestamptz not null default now(), day date not null, kind varchar(20) not null, ref_id uuid, expert_key varchar(40))`
  + `uq_character_szakertok_day_created_by_day (created_by, day)` + `ck_character_szakertok_day_kind` over
  `EXPERIMENT_RESULT|PREDICTION_RESULT|EXPERIMENT_OFFER|PREDICTION_NEW|CONFIRM`; master entry + rollback.
- Modify: `feature/character/entity/CharacterClaimEntity.java` (add `reviewedAt`, `answeredAt` fields mapped to the columns).
- Create: `feature/character/entity/CharacterSzakertokDayEntity.java`, `feature/character/repository/CharacterSzakertokDayRepository.java`.
- Modify: `feature/character/service/CharacterFeedbackService.java`, `api/feature/character/character.yml`
  (`CharacterClaimFeedbackRequest.kind` enum + `NEM_TUDOM`).
- Modify: `backend/src/test/java/io/mrkuhne/mezo/support/ResetDatabase.java` (TRUNCATE `character_szakertok_day`).
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/character/CharacterFeedbackIT.java`.

**Interfaces — Produces:** `CharacterClaimEntity.getAnsweredAt(): Instant`, `getReviewedAt(): Instant`;
`CharacterFeedbackService.KIND_NEM_TUDOM = "NEM_TUDOM"` (public);
`CharacterSzakertokDayRepository.findByCreatedByAndDay(UUID, LocalDate): Optional<CharacterSzakertokDayEntity>`,
`existsByCreatedByAndKindAndRefId(UUID, String, UUID): boolean`.

- [ ] **Step 1: Failing ITs** in `CharacterFeedbackIT`:
  - `testApply_shouldKeepConfidenceAndUpdatedAt_whenNemTudom`: confidence unchanged, `updatedAt` unchanged, `reviewedAt` and
    `answeredAt` ≈ now, status ACTIVE, one feedback event `NEM_TUDOM`, an observation with salience 3 whose text starts with
    „A felhasználó nem tudta megítélni:”.
  - `testApply_shouldStampReviewedAndAnswered_whenTalal`: both set; the confidence bump keeps the 0.85 cap.
  - `testApply_shouldStampAnsweredOnly_whenNemIgaz`: status RETIRED, `answeredAt` set.
  - `testApply_shouldRejectText_whenNemTudom`: 400 `VALIDATION_INVALID_VALUE`.
- [ ] **Step 2:** `cd backend && ./mvnw -q clean test -Dtest='CharacterFeedbackIT*' -Dmezo.test.use-testcontainers=true` → FAIL.
- [ ] **Step 3: Implement.** Write the migration and the entity fields. In `apply`, add a `case KIND_NEM_TUDOM`: salience
  `SALIENCE_TALAL`, observation text `"A felhasználó nem tudta megítélni: \"" + text + "\""`, no confidence change. Set
  `answeredAt = now` for every kind. Set `reviewedAt = now` for TALAL and NEM_TUDOM. Set `updatedAt = now` for every kind
  except NEM_TUDOM.
- [ ] **Step 4:** the same command → PASS; also `-Dtest='CharacterApiIT*,ClaimLifecycleIT,CharacterCouncilServiceIT*'`.
- [ ] **Step 5: Commit** `feat(api): Nem tudom answer and answer stamps on expert opinions (mezo-r36n9.362)`.

### Task 2: The feed — kinds 6 + 7 and the page (backend)

**Files:**
- Create: `feature/character/service/szakertok/SzakertokCatalog.java` holds the shown experts (`edzo, szomnologus,
  taplalkozo, pszichologus, doki, drill, antropologus`; trimmed to the spike's five if the owner answers question 1 that
  way), plus `boolean shown(String expertKey)`.
- Create: `feature/character/service/szakertok/SzakertokFeedService.java` (`@ConditionalOnProperty` CHARACTER_SWITCH).
- Create: `feature/character/service/szakertok/SzakertokCardPicker.java` (pure ordering, unit-testable).
- Modify: `feature/character/repository/CharacterClaimRepository.java` (`findAskable`), `feature/character/controller/CharacterController.java`,
  `api/feature/character/character.yml` (paths + schemas), then `api/openapi.yml` per `api_contract_conventions.md`.
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/character/SzakertokFeedIT.java` (`ApiIntegrationTest`),
  `SzakertokCardPickerTest.java`.

**Interfaces — Produces (contract, `character.yml`):**
- `GET /api/character/szakertok/today` → `SzakertokToday { available: bool, day: date, cards: [SzakertokCard] }`.
- `SzakertokCard { kind: enum[TICK, EXPERIMENT_RESULT, PREDICTION_RESULT, EXPERIMENT_OFFER, PREDICTION_NEW, CONFIRM, RECORD], expertKey: string, answered: bool, claimId?: uuid, experimentId?: uuid, predictionId?: uuid, title?: string, body?: string, value?: string, metricLabel?: string, days?: [enum[done, missed, pending, future, open]], dayIndex?: int, totalDays?: int, recent?: [bool], total?: int, hits?: int, verdict?: string, canExtend?: bool }`.
  S1 fills CONFIRM (`claimId`, `body` = claim text) and RECORD (`title`, `body`); the rest arrive in S2/S3.
- `GET /api/character/szakertok` → `SzakertokPage { available, experts: [string], opinionCount: int, running?: SzakertokExperiment, closed: [SzakertokExperiment], records: [SzakertokRecord], opinions: [SzakertokOpinion] }`;
  `SzakertokOpinion { claimId, expertKey, text }`; `SzakertokRecord { expertKey, total, hits, percent?: int, recent: [bool] }`;
  `SzakertokExperiment` is declared now and filled in S2.
- `CharacterClaimRepository.findAskable(UUID owner, Instant answeredBefore, Collection<String> experts, int limit)` (native):
  `status='ACTIVE' and not sensitive and not is_deleted and proposed_by in (:experts) and (answered_at is null or answered_at < :answeredBefore) order by coalesce(reviewed_at, updated_at), id`.
- `SzakertokCardPicker.pick(Candidates c): Optional<Pick>` where `record Candidates(Optional<UUID> experimentResult, Optional<UUID> predictionResult, Optional<UUID> offer, Optional<UUID> newPrediction, Optional<CharacterClaimEntity> confirm)` and `record Pick(String kind, UUID refId, String expertKey)`.

- [ ] **Step 1: Failing tests.**
  - `SzakertokCardPickerTest.testPick_shouldFollowSpecOrder` (all present → EXPERIMENT_RESULT; then remove one at a time).
  - `SzakertokFeedIT`:
    `testToday_shouldBeUnavailable_whenNotPremium` (`available=false`, `cards=[]`);
    `testToday_shouldAskOldestUnansweredOpinion` (three claims with different `updated_at`/`reviewed_at` → the oldest coalesce);
    `testToday_shouldSkipSensitiveAndRecentlyAnswered` (answered 59 days ago → skipped, 61 → asked);
    `testToday_shouldKeepAnsweredPick_whenRefetchedSameDay` (GET, POST feedback TALAL, GET → same claimId, `answered=true`, no second CONFIRM);
    `testToday_shouldShowRecordFallback_whenNothingToAsk` (one RECORD card, body „N véleményük van rólad”);
    `testToday_shouldBeUnavailable_whenCouncilNeverRan` (premium, no claims → `available=false`);
    `testPage_shouldListOpinionsWithoutSensitive`; `testPage_shouldNotLeak_whenOtherUser` (B-user sees none of A's).
- [ ] **Step 2:** `./mvnw -q clean test -Dtest='SzakertokFeedIT*,SzakertokCardPickerTest' -Dmezo.test.use-testcontainers=true` → FAIL.
- [ ] **Step 3: Implement.** `today(owner, day)`:
  - `available = user.premium && (any ACTIVE claim || any council experiment)`.
  - Read today's `character_szakertok_day` row. If missing, build the candidates, `pick`, and save
    (`uq` race → re-read).
  - Map the pick to a card, with `answered` derived from the claim (`answeredAt` on today, Europe/Budapest).
  - RECORD when there is no pick and no tick.
  - Text copy: CONFIRM `title` = „Boop · {az Edződ} szerint”, buttons are the client's.
  - `page(owner)`: opinions = ACTIVE, not sensitive, shown experts, confidence desc, max 20; records empty in S1.
  - The controller uses `currentUserId.get()`. The feed service is mandatory (CHARACTER_SWITCH, like the controller).
- [ ] **Step 4:** the same command → PASS.
- [ ] **Step 5: Commit** `feat(api): szakertok feed — the opinion question and the page (mezo-r36n9.362)`.

### Task 3: Contract to iOS + gates for the backend half

- [ ] Run `ios/scripts/sync-openapi.sh`. Add `getSzakertokToday`, `getSzakertokPage`, `submitCharacterClaimFeedback` (if
  missing) to `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml`.
- [ ] Backend gate (Karakter pattern + new tests + nested outers). First run
  `grep -l "@Nested" $(git diff --name-only origin/main -- backend/src/test)`; for each hit add `<ClassName>*` to the pattern.
  `./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='*Character*,DetectorTest,Konzilium*,ClaimLifecycleIT,ArchitectureTest,Szakertok*,CharacterFeedbackIT*,CharacterApiIT*'`
  → `BUILD SUCCESS`, 0 failures (paste the tail as evidence).
- [ ] Commit `chore(api): sync szakertok contract to BoopKit (mezo-r36n9.362)`.

### Task 4: BoopCore — wire, client, store

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Szakertok/SzakertokWire.swift`, `SzakertokClient.swift`, `SzakertokStore.swift`,
  `SzakertokSender.swift`.
- Modify: `ios/BoopKit/Sources/BoopCore/Ritmus/Outbox.swift` (new `case szakertokAnswer` + chain key
  `("szakertok|\(p.ref)", true)`), `ios/BoopKit/Sources/BoopCore/Ritmus/RitmusClient.swift` (optional
  `szakertok: SzakertokSender?`, like `kapacitas`).
- Test: `ios/BoopKit/Tests/BoopCoreTests/SzakertokWireTests.swift`, `SzakertokStoreTests.swift`, `SzakertokSenderTests.swift`.

**Interfaces — Produces:**
- `public struct SzakertokToday: Codable, Equatable, Sendable { available: Bool; day: String; cards: [SzCardData] }`
- `SzCardData` with `kind: SzKind` (unknown raw value → the card is dropped, lenient), the optional fields of the
  contract, and `expert: SzExpertKey` (unknown key → `.boop` fallback).
- `public struct SzakertokPageData: Codable, Equatable, Sendable`.
- `public struct SzakertokClient: Sendable { init(raw: Client); func today() async throws(PlanFetchError) -> SzakertokToday; func page() async throws(PlanFetchError) -> SzakertokPageData; func answerClaim(id: String, kind: String) async throws(PlanFetchError) }`.
  S2 adds `tick(experimentID:day:did:)` and `decide(experimentID:decision:)`.
- `@Observable public final class SzakertokStore { var today: SzakertokToday?; var page: SzakertokPageData?; var loadState; init(client: SzakertokClient?, cache: ServerCache?, outbox: Outbox?, clock:); func load(force: Bool) async; func loadPage() async; func answer(claimID: String, kind: SzAnswer) async; func clear() }`.
  `SzAnswer = .talal | .nemIgaz | .nemTudom`. Cache keys `szakertok/today` (date = day) and `szakertok/page`.
- `SzakertokAnswerPayload: Codable { action: String /* claim|tick|decide */; ref: String; value: String; day: String? }`.

- [ ] **Step 1: Failing tests.**
  - `SzakertokWireTests.testDecode_dropsUnknownKind` and `testDecode_toleratesMissingOptionals`.
  - `SzakertokStoreTests.testLoad_showsCacheFirst_thenFresh`.
  - `testAnswer_marksAnsweredOptimistically_andRollsBack_whenRefused` (400 → `answered=false`, error line set).
  - `testAnswer_queuesOutbox_whenOffline` (offline → one `szakertokAnswer` item, card stays answered).
  - `testClear_dropsAccountState`.
  - `SzakertokSenderTests.test409_isSent`, `test5xx_isRetryLater`, `testMalformed_isFailed`.
- [ ] **Step 2:** `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit -only-testing:BoopCoreTests/SzakertokWireTests -only-testing:BoopCoreTests/SzakertokStoreTests -only-testing:BoopCoreTests/SzakertokSenderTests` → FAIL.
- [ ] **Step 3: Implement** following `TudasStore` (load generation counter, `result{}` helper, `line(for:)`). Never rename
  existing `OutboxKind` raw values; append the new case at the end.
- [ ] **Step 4:** the same command → PASS.
- [ ] **Step 5: Commit** `feat(boop): Szakértők store with offline answers (mezo-r36n9.362)`.

### Task 5: Boop views — the Ma row and the page

**Files:**
- Create from the spike (`git show spike/boop-szakertok:ios/Boop/Szakertok/<f>`):
  - `ios/Boop/Szakertok/SzakertokExperts.swift` (the `SzExpert` table: name, `yours`, icon, art, hue, light, sky; plus
    drill → „a Drilled”/`kaja-ikon-…` if question 1 says so, and a `.boop` fallback).
  - `SzakertokCards.swift` (the cards, driven by `SzCardData`; S1 renders CONFIRM + RECORD, other kinds return
    `EmptyView`).
  - `SzakertokRow.swift` (carousel + page dots; becomes a `VStack` at `dynamicTypeSize.isAccessibilitySize`).
  - `SzakertokPage.swift` (hero, sections; S1: Mostani véleményeik + Mérleg empty line).
  - `szBol` moves to `SzakertokText.swift`.
- Remove: fixtures and `SzakertokSpike` (preview data moves to `#if DEBUG` preview args `-previewSzakertok`, following
  the `TudasPreview` pattern).
- Modify: `ios/Boop/Ma/MaSections.swift` (`case szakertok`; `maSections(..., hasSzakertok: Bool)` inserts it right after
  `.boop` when `isToday && hasSzakertok`), `ios/Boop/Ma/MaPage.swift` (render `SzakertokRow(store:)`, navigation to the page),
  `ios/Boop/RootView.swift` (create `SzakertokStore` beside `TudasStore` at both sites; `clear()` on sign-out; hand the
  outbox in).
- Test: `ios/BoopTests/MaSectionsTests.swift` (or the existing Ma sections test file),
  `ios/BoopTests/SzakertokTextTests.swift`.

- [ ] **Step 1: Failing tests:** `testSections_insertsSzakertokAfterBoop_whenTodayAndAvailable`,
  `testSections_noSzakertok_onPastDay`, `testSections_noSzakertok_whenUnavailable`;
  `testSzBol` (3 → „3-ból”, 5 → „5-ből”, 10 → „10-ből”, 20 → „20-ból”, 100 → „100-ból”).
- [ ] **Step 2:** `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app -only-testing:BoopTests/MaSectionsTests -only-testing:BoopTests/SzakertokTextTests` → FAIL.
- [ ] **Step 3: Implement.**
  - Buttons Így van / Már nem igaz / Nem tudom call `store.answer`; the answered card shows „Rögzítve”.
  - VoiceOver: each button gets its label; the card's `accessibilityElement(children: .contain)`; the chips get the
    chip-wrap fix (builder's call 16).
  - Reduced motion: no carousel paging animation (`.animation(reduceMotion ? nil : …)`).
  - Error: cached view + the standard retry row. Empty page: one calm line „A szakértők még nem írtak rólad.”
- [ ] **Step 4:** tests PASS; full `xcodebuild test` for BoopKit and Boop (README commands) → `** TEST SUCCEEDED **`.
- [ ] **Step 5: Commit** `feat(boop): Szakértők row on Ma and the Boop szakértői page (mezo-r36n9.362)`.

### Task 6: S1 verification, docs, ship

- [ ] Simulator walk-through (iPhone 17 Pro Max and iPhone SE / smallest width), with a screenshot each: Ma row
  (CONFIRM, answered, RECORD fallback), page, offline (airplane mode in the simulator: cached, answer queues), largest
  accessibility size (stack, no broken chip words), reduced motion, VoiceOver labels read via the accessibility
  inspector.
- [ ] Docs:
  - `docs/features/character.md` §4/§9/§10 (NEM_TUDOM, answered_at, feed endpoints).
  - `docs/features/boop-ios.md` (Szakértők row + page).
  - Feature-index row.
  - New handbook page `docs/boop-handbook/10-ai/szakertok.md` (format per that folder's README; link it from
    `ejszakai-konzilium.md`).
  - `_jegyek.json` rows for `.362.1/.2/.3`; `_funkciok.json` claim feedback → `app`.
  - Dated milestone entry.
- [ ] `node scripts/gen-codemap.mjs && node scripts/lint-docs.mjs` → 0 errors / 0 stale. Commit
  `docs(boop): Szakértők S1 docs (mezo-r36n9.362)`.
- [ ] Merge: `git fetch origin && git rebase origin/main` → re-run Task 3's backend gate and the two `xcodebuild test`
  runs → `git checkout --detach origin/main && git merge --no-ff feat/boop-szakertok -m "Merge feat/boop-szakertok: S1 the row and the question (mezo-r36n9.362)" && node scripts/gen-codemap.mjs` (commit if changed) `&& git push origin HEAD:main`,
  then `git checkout feat/boop-szakertok && git reset --hard origin/main`. The branch carries no unmerged work at this
  point; check with `git log origin/main..feat/boop-szakertok` = empty before the reset.
- [ ] `_kiadasok.json` row (merge sha). Deploy green: `gh run list --branch main --limit 3`. The pod runs the release:
  `KUBECONFIG=~/.kube/mezo-k3s.yaml kubectl get pods -n mezo -o jsonpath='{..image}'` shows the new tag (memory:
  env lands before image).
- [ ] Prod DB read: `select count(*) from character_szakertok_day;` ≥ 1 after the app opens Ma;
  `select count(*) from character_claim where answered_at is not null;` ≥ 1 after the owner's first answer.
- [ ] Phone: `ios/scripts/install-on-phone.sh` (phone unlocked), open Ma, see the row; walk-through noted in the report.

---

# S2 — Experiments (`mezo-r36n9.362.2`)

### Task 1: Schema + daily metric reader

**Files:**
- Create: `…/script/202612111000_mezo-r36n9.362_council_experiment.sql`:
  - `experiment` gets `expert_key varchar(40)`, `source_claim_id uuid`, `ask_text varchar(80)`, `verdict varchar(12)`,
    `yes_mean numeric(6,2)`, `no_mean numeric(6,2)`, `yes_days smallint`, `no_days smallint`, `decision varchar(8)`,
    `extended boolean not null default false`, `decided_at timestamptz`.
  - The `source` check gains `council` (drop and re-add the existing ck by its name; verify the name with `\d experiment`
    on the test DB).
  - `ck_experiment_verdict`, `ck_experiment_decision`.
  - `create table experiment_day (id uuid pk, created_by fk app_user cascade, is_deleted, created_at, experiment_id uuid not null fk experiment cascade, day date not null, did boolean not null, updated_at timestamptz not null default now(), uq_experiment_day_experiment_id_day)`.
  - `idx_experiment_day_experiment_id`.
- Modify: `feature/proactive/entity/ExperimentEntity.java` (fields + `SOURCE_COUNCIL`, `@Pattern` on source widened).
- Create: `feature/proactive/entity/ExperimentDayEntity.java`, `feature/proactive/repository/ExperimentDayRepository.java`.
- Create: `feature/proactive/service/DailyMetricReader.java` (same conditional as `MetricWindowEvaluator`).
- Modify: `feature/proactive/service/ExperimentOutcomeService.java` (skip `source='council'`), `ResetDatabase` (TRUNCATE `experiment_day`).
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/proactive/DailyMetricReaderIT.java`, `ExperimentOutcomeIT` (+1 case).

**Interfaces — Produces:**
- `DailyMetricReader.METRICS = List.of("sleep_avg","sleep_quality","energy")`.
- `Optional<BigDecimal> value(UUID owner, String metric, LocalDate day)`:
  - `sleep_avg` = mean `duration_h` of sleep rows on the night ending on `day`. **Verify the `sleep_log.date` convention
    in `SleepLogEntity` / `SleepLogService` first.** If `date` is the evening, read `day-1`.
  - `sleep_quality` = mean `quality` of the same rows.
  - `energy` = mean `energy` of `state='done'` check-ins on `day`.
- `int coveredDays(UUID owner, String metric, LocalDate from, LocalDate to)`.
- `String label(String metric)` → „alvás (óra)”, „alvásminőség”, „energia”.
- `ExperimentDayRepository.findByExperimentIdOrderByDay(UUID)`, `findByExperimentIdAndDay(UUID, LocalDate)`.

- [ ] Failing ITs: `testValue_shouldAverageTwoRows_whenTwoSleepLogsSameNight`; `testValue_shouldBeEmpty_whenNoData`;
  `testEnergy_shouldIgnoreSkippedCheckIns`; `testCoveredDays_counts`;
  `ExperimentOutcomeIT.testEvaluateClosed_shouldIgnoreCouncilRows`.
- [ ] `./mvnw -q clean test -Dtest='DailyMetricReaderIT,ExperimentOutcomeIT*' -Dmezo.test.use-testcontainers=true` → FAIL → implement → PASS.
- [ ] Commit `feat(api): council experiment schema and daily metric reader (mezo-r36n9.362)`.

### Task 2: Experiment lifecycle — decide, tick, result rule

**Files:**
- Create: `feature/character/service/szakertok/CouncilExperimentService.java` (decide, tick, close, expireOffers).
- Create: `feature/character/service/szakertok/ExperimentResultRule.java` (pure).
- Modify: `CharacterController.java`, `character.yml`.
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/character/CouncilExperimentIT.java`, `ExperimentResultRuleTest.java`.

**Interfaces — Produces:**
- `POST /api/character/szakertok/experiment/{id}/decision` body `{decision: enum[accept, dismiss, keep, drop, extend]}` → `SzakertokExperiment`.
- `PUT /api/character/szakertok/experiment/{id}/day/{date}` body `{did: bool}` → `SzakertokExperiment`. Errors: 404
  for a foreign or unknown id, 409 when not active, 400 when the date is outside `start…min(today-1, end)`.
- `SzakertokExperiment { id, expertKey, title, hypothesis, askText, metricLabel, status, startDate?, totalDays, days: [enum], dayIndex, verdict?, yesMean?, noMean?, yesDays?, noDays?, outcome?, decision?, canExtend }`.
- `ExperimentResultRule.evaluate(List<Pair> days, String expectedDirection, BigDecimal epsilon): Result`, where
  `record Pair(boolean did, BigDecimal value)` and `record Result(String verdict, BigDecimal yesMean, BigDecimal noMean, int yesDays, int noDays)`.
  Only pairs with a value count. Fewer than 5 on either side → `insufficient`. Otherwise
  `|yes-no| ≤ epsilon` → `same`; a move in the expected direction → `better`, else `worse`. Epsilon: 0.25 for
  `sleep_avg`; 0.5 for `sleep_quality` and `energy` (put them in `CharacterCouncilProperties` → new nested
  `szakertok`, with `@Validated`).
- `CouncilExperimentService.close(UUID owner, LocalDate today): int` closes active council rows when
  `today ≥ start + totalDays + 1`. It writes the verdict + outcome sentence: „A te adataidban az Igen napokon {label}
  átlag {yes} volt, a Nem napokon {no}.”, or „Kevés adat: {y} Igen és {n} Nem nap volt mérve.” It emits no notification.
- Decisions:
  - `accept` (proposed → active, `start_date = today`).
  - `dismiss` (proposed → dismissed).
  - `keep` / `drop` (completed, verdict ≠ insufficient or any, `decision` null → set + `decided_at`). `keep` also writes
    the observation (builder's call 10).
  - `extend` (completed + insufficient + `!extended` → active, `total_days += 7`, `extended = true`, verdict fields
    cleared).
  - Accepting while another council experiment is active → 409.

- [ ] Failing tests:
  - `ExperimentResultRuleTest`: `testEvaluate_shouldBeInsufficient_whenFewerThanFiveYesDays` (4/9),
    `testEvaluate_shouldBeBetter_whenUpExpectedAndYesHigher` (5/5, 7.4 vs 6.6), `testEvaluate_shouldIgnoreDaysWithoutValue`,
    `testEvaluate_shouldBeSame_insideEpsilon`.
  - `CouncilExperimentIT`:
    - `testAccept_shouldStartToday`.
    - `testTick_shouldBeIdempotent_whenSentTwice` (one row, last value wins).
    - `testTick_shouldReject_whenDateOutsideWindow`.
    - `testTick_shouldReturn404_whenOtherUser`.
    - `testClose_shouldBeInsufficient_whenFewerThanFiveYesDays`.
    - `testClose_shouldWriteMeans_whenFivePlusFive`.
    - `testExtend_shouldAllowOnce`.
    - `testKeep_shouldWriteObservationForExpert`.
    - `testAccept_shouldConflict_whenAnotherActive`.
- [ ] `./mvnw -q clean test -Dtest='CouncilExperimentIT*,ExperimentResultRuleTest' -Dmezo.test.use-testcontainers=true` → FAIL → implement → PASS.
- [ ] Commit `feat(api): council experiments — tick, result rule, keep or drop (mezo-r36n9.362)`.

### Task 3: The proposer + daily job (experiment half)

**Files:**
- Create: `feature/character/service/szakertok/SzakertokProposer.java`
  (`@ConditionalOnProperty` CHARACTER + COMPANION + PROACTIVE switches).
- Create: `feature/character/service/szakertok/SzakertokDailyJob.java` (+ CHARACTER_COUNCIL_JOB-style switch
  `mezo.techcore.cron.szakertok-job.enabled`, constant in `FeaturesConfiguration`).
- Modify: `application.yml`: `mezo.character.szakertok.cron: "0 40 5 * * *"`, zone Europe/Budapest, job switch `true`
  (off in the test profile like the others).
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/character/SzakertokProposerIT.java` (canned LLM output through
  the fake `CompanionLlm`, same setup as `CharacterCouncilServiceIT`).

**Interfaces — Produces:**
- `SzakertokProposer.proposeExperiment(UUID owner, LocalDate today): Optional<ExperimentEntity>`.
- The LLM call `LlmCallContext("character", "szakertok-experiment", "expert", null)`, prompt persona via `PromptPersona`
  (`{{NÉV}}`).
- Input: shown experts' ACTIVE non-sensitive claims as `[claimId] expert: text` + the allowed metrics with coverage.
- Output JSON `{claimId, expertKey, title(≤80), hypothesis(1 sentence), askText(≤60, „…tegnap?” form), metricKey, expectedDirection(up|down)}`.
- Code checks:
  - The claim exists, is ACTIVE and owned, and `expertKey == claim.proposedBy`.
  - The metric is in `METRICS` with `coveredDays(today-14, today-1) ≥ 10`.
  - The direction is valid.
  - Otherwise nothing is saved and a WARN is logged.
- Guards = builder's call 11.
- Saved row: `source='council'`, `status='proposed'`, `total_days=14`, `generated_at=now`.
- `SzakertokDailyJob.run(ZonedDateTime)` fans out with `users.forEachPremiumUser`:
  `experiments.close` → `experiments.expireOffers(today)` (proposed > 3 days → dismissed) → `proposer.proposeExperiment`.
  Each step has its own try/catch so one failure doesn't block the next. (S3 adds the prediction steps.)

- [ ] Failing ITs:
  - `testPropose_shouldSave_whenOutputValid`.
  - `testPropose_shouldDiscard_whenMetricNotAllowed`.
  - `testPropose_shouldDiscard_whenCoverageBelowTen`.
  - `testPropose_shouldSkip_whenCouncilExperimentOpen`.
  - `testPropose_shouldSkip_whenSeasonExperimentRunning`.
  - `testPropose_shouldSkip_whenDismissedWithinSevenDays`.
  - `testPropose_shouldSkip_whenClaimSensitive`.
- [ ] `./mvnw -q clean test -Dtest='SzakertokProposerIT*' -Dmezo.test.use-testcontainers=true` → FAIL → implement → PASS.
- [ ] Commit `feat(api): experts propose one experiment at a time (mezo-r36n9.362)`.

### Task 4: Feed kinds 1, 2, 4 + page sections (backend)

- [ ] Extend `SzakertokFeedService`:
  - **TICK** — active council experiment with `today-1` in its window. Fields: `days` (done = did, missed = !did,
    open = past unanswered, pending = yesterday unanswered, future), `dayIndex`, `totalDays`, `title`, `body = askText`,
    `answered` = yesterday's row exists.
  - **EXPERIMENT_RESULT** — completed, `decision` null. Fields: `value = "7,4 vs 6,6"` (Hungarian comma), `verdict`,
    `canExtend`.
  - **EXPERIMENT_OFFER** — proposed. Fields: `title`, `body = hypothesis`, `metricLabel`.
  - Wire the candidates into `SzakertokCardPicker`.
  - Page: `running`, `closed` (completed + decided, newest first, max 10).
- [ ] Failing ITs in `SzakertokFeedIT`:
  - `testToday_shouldPutTickFirst_andStillOnePick`.
  - `testToday_shouldShowResultBeforeOffer`.
  - `testToday_tickAnswered_afterPut`.
  - `testToday_valueUsesDecimalComma`.
  - `testPage_listsRunningAndClosed`.
- [ ] FAIL → implement → PASS (`-Dtest='SzakertokFeedIT*'`). Run `ios/scripts/sync-openapi.sh` + generator config
  (`decideSzakertokExperiment`, `tickSzakertokExperiment`). Commit
  `feat(api): experiment cards in the szakertok feed (mezo-r36n9.362)`.

### Task 5: iOS — tick, offer, result

- [ ] `SzakertokClient.tick(experimentID:day:did:)`, `decide(experimentID:decision:)`; `SzakertokStore.tick(did:)`,
  `decide(_:)` (optimistic; offline → Outbox `action: tick|decide`; the tick fills today's dot at once).
- [ ] Tests:
  - `SzakertokStoreTests.testTick_fillsDotOptimistically`.
  - `testTick_queuesOutbox_whenOffline`.
  - `testDecide_rollsBack_whenRefused`.
  - `SzakertokSenderTests.testTick_put_isSentOn200`.
- [ ] Cards from the spike:
  - Tick: `6/14 nap`, 14 dots, Igen / Nem, „Rögzítve”. VoiceOver on the dot row: „14 napból 5 kész, 1 kihagyva”.
  - Result: big value, sentence, Megtartom / Elengedem (or Még 7 nap / Elengedem when `canExtend`).
  - Offer: „Mérjük: alvásminőség”, Belevágok / Most nem.
  - Page sections Futó kísérlet and Lezárt kísérletek.
  - Test `testDotsAccessibilityLabel` in `SzakertokTextTests`.
- [ ] BoopKit + Boop `xcodebuild test` → `** TEST SUCCEEDED **`. Commit
  `feat(boop): experiment tick, offer and result cards (mezo-r36n9.362)`.

### Task 6: S2 gates, docs, ship

- [ ] Backend gate:
  `./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='*Character*,DetectorTest,Konzilium*,ClaimLifecycleIT,ArchitectureTest,Szakertok*,CouncilExperiment*,ExperimentResultRuleTest,DailyMetricReaderIT,ExperimentOutcomeIT*,Proactive*,ExperimentDetector*'`
  + `<Outer>*` for every touched `@Nested` class → green. Then the full suite once in the background:
  `./mvnw clean test -Dmezo.test.use-testcontainers=true` (proactive entity changed).
- [ ] Simulator walk-through like S1 Task 6 for the three new cards and the page (largest Dynamic Type: tick dots wrap
  into two rows of 7).
- [ ] Docs:
  - `docs/features/proactive.md` (council source, experiment_day, outcome skip) and `character.md` (proposer, job,
    endpoints).
  - `boop-ios.md`.
  - Handbook `szakertok.md` (the experiment section).
  - `_funkciok.json`.
  - Milestone line.
  - Then codemap + lint-docs. Commit.
- [ ] Merge, deploy and pod check as in S1 Task 6; `_kiadasok.json`.
- [ ] Prod DB read after the first 05:40 run:
  `select status, source, metric_key from experiment where source='council';` (0 or 1 row; 0 is legitimate if coverage
  is too thin — say so in the report). Phone install + walk-through.

---

# S3 — Predictions and records (`mezo-r36n9.362.3`)

### Task 1: Schema, judge, and the legacy skip

**Files:**
- Create: `…/script/202612111100_mezo-r36n9.362_expert_prediction.sql`: `prediction` gets `expert_key varchar(40)`,
  `source_claim_id uuid`, `target_op varchar(2)`, `target_value numeric(8,2)`, `condition_metric varchar(40)`,
  `condition_op varchar(2)`, `condition_value numeric(8,2)`, `condition_day date`, `resolved_at timestamptz`;
  `ck_prediction_target_op`/`ck_prediction_condition_op` (`lt|gt`); `idx_prediction_created_by_expert_key`.
- Modify: `PredictionEntity.java` (fields + `STATUS_EXPIRED = "expired"`).
- Modify: `PredictionRepository.findByCreatedByAndStatusAndValidToBefore` → add `AndExpertKeyIsNull`; check every other
  caller with `grep -rn "PredictionRepository" backend/src/main` and decide which should exclude expert rows: the
  weekly list, `PredictionCalibrationDetector` and `CharacterMetaReads` keep them.
- Create: `feature/character/service/szakertok/ExpertPredictionJudge.java`.
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/character/ExpertPredictionJudgeIT.java`, `PredictionValidationIT` (+1).

**Interfaces — Produces:** `ExpertPredictionJudge.judge(UUID owner, LocalDate today): int`. For pending expert rows
with `valid_to < today`:
1. Condition present and its value missing → wait until `valid_to + 3`, then `expired`.
2. Condition false → `expired`.
3. Target mean over `valid_from…valid_to` missing → wait / `expired` the same way.
4. Otherwise `validated` (comparator holds) or `missed`.

`actual` = „mért: 6,1 óra”, `resolved_at = now`. No notification.

- [ ] Failing ITs:
  - `testJudge_shouldValidate_whenTargetHolds`.
  - `testJudge_shouldMiss_whenTargetFails`.
  - `testJudge_shouldExpire_whenConditionFalse`.
  - `testJudge_shouldWait_thenExpire_whenDataMissing` (day `valid_to+1` pending, `+4` expired).
  - `PredictionValidationIT.testValidate_shouldSkipExpertRows`.
- [ ] `./mvnw -q clean test -Dtest='ExpertPredictionJudgeIT,PredictionValidationIT*' -Dmezo.test.use-testcontainers=true`
  → FAIL → implement → PASS. Commit `feat(api): code-judged expert predictions (mezo-r36n9.362)`.

### Task 2: Proposer (prediction half) + job wiring

- [ ] `SzakertokProposer.proposePrediction(UUID owner, LocalDate today): Optional<PredictionEntity>`.
  - LLM op `szakertok-prediction`.
  - Output `{claimId, expertKey, sentence(≤140), metricKey, targetOp, targetValue, dayOffset 1..7, condition?{metricKey, op, value}}`.
  - Code checks: claim/expert as in the experiment half, metric in `METRICS`, value inside a plausible range
    (`sleep_avg` 3–12, `sleep_quality`/`energy` 1–10).
  - The condition day = today; target window `today+dayOffset` (single day) — `valid_from = valid_to`.
  - `week_start` = the Monday of today; `basis` = sentence; `title` = sentence truncated to 200; `confidence` null.
  - Guards (builder's call 12): one per day, max 3 pending.
- [ ] `SzakertokDailyJob` adds `judge.judge` (before close) and `proposer.proposePrediction` (last).
- [ ] Failing ITs in `SzakertokProposerIT`:
  - `testPredict_shouldSave_whenValid`.
  - `testPredict_shouldDiscard_whenValueImplausible`.
  - `testPredict_shouldSkip_whenThreePending`.
  - `testPredict_shouldSkip_whenAlreadyOneToday`.
  - FAIL → implement → PASS.
- [ ] Commit `feat(api): experts make one checkable prediction a day (mezo-r36n9.362)`.

### Task 3: Feed kinds 3, 5 + records (backend)

- [ ] `SzakertokRecordService.records(UUID owner): List<Record>` covers resolved (validated|missed) expert predictions
  per expert: `total`, `hits`, `percent` = round(hits/total·100) only when `total ≥ 10`, `recent` = last 10 for the
  page; the feed card takes the last 5.
- [ ] Feed:
  - **PREDICTION_RESULT** — resolved in the last 7 days and never picked before (`existsByCreatedByAndKindAndRefId`).
    Fields: `value` „Bejött”/„Nem jött be”, `body = actual`, `recent` (last 5), `total`, `hits`.
  - **PREDICTION_NEW** — pending, generated today or yesterday, never picked. Fields: `body = sentence`,
    `title` „Boop · {az Edződ} jósol”, deadline line „Holnap este kiderül.” when `valid_to = today+1`, else
    „{valid_to, Hungarian month day}-én kiderül.”
  - **RECORD** fallback = the expert with the most resolved predictions („Edző mérlege: 4/5 bejött”), else the S1
    fallback.
  - Page `records`.
- [ ] Failing ITs in `SzakertokFeedIT`:
  - `testToday_predictionResultShownOnce`.
  - `testRecords_percentNull_whenFewerThanTen`.
  - `testRecords_expiredNotCounted`.
  - `testToday_recordFallbackUsesBestExpert`.
  - FAIL → implement → PASS. Sync the contract (`ios/scripts/sync-openapi.sh`).
- [ ] Commit `feat(api): prediction cards and expert records (mezo-r36n9.362)`.

### Task 4: iOS — prediction cards and record dots

- [ ] Cards from the spike:
  - New prediction (no buttons).
  - Prediction result (big „Bejött” / „Nem jött be”, last-5 dots, „az utolsó 5-ből 4” via `szBol`).
  - Page „Mérleg szakértőnként” (dots, „n-ből k”, percentage only when the server sends one).
  - VoiceOver dot rows: „az utolsó 5 jóslatból 4 bejött”.
- [ ] Tests: `SzakertokWireTests.testDecode_record_percentOptional`; `SzakertokTextTests.testRecordAccessibilityLabel`.
  BoopKit + Boop `xcodebuild test` → `** TEST SUCCEEDED **`.
- [ ] Commit `feat(boop): prediction cards and expert records (mezo-r36n9.362)`.

### Task 5: S3 gates, final review, docs, ship, Notion

- [ ] Backend gate: S2's pattern + `ExpertPrediction*,PredictionValidationIT*,PredictionCalibration*` + `<Outer>*`;
  then the full suite once (testcontainers).
- [ ] One final fresh-context review on the most capable model over `git diff origin/main...` for S3 (CLAUDE.md:
  subagents on sonnet by default, the most capable only for the final review). Fix the findings.
- [ ] Simulator walk-through for kinds 3, 5, 7 and the page; all states from S1 Task 6 re-checked only where S3 touched.
- [ ] Docs:
  - `proactive.md` (expert predictions, expired, skip).
  - `character.md`, `boop-ios.md`.
  - Handbook `szakertok.md` (predictions + records).
  - `_dontesek.json` if a new owner decision came in (owner questions below).
  - `_funkciok.json`, milestone line.
  - Then codemap + lint-docs.
- [ ] Merge, deploy, pod check, `_kiadasok.json`.
- [ ] Prod DB: `select status, count(*) from prediction where expert_key is not null group by 1;`.
- [ ] Phone install + walk-through.
- [ ] Close-out:
  - Close the bd issues.
  - `node scripts/check-beads-backup.mjs --fix` + commit.
  - Notion sync once through the `boop-notion-sync` worker (`node scripts/boop-notion-sync.mjs check` exits 0), commit
    `_notion-state.json`, `unlock`.
  - `git pull --rebase && bd dolt push && git push`.
  - Hungarian report.

---

## Kész, ha…

**UX/UI + performance**
- [ ] Every touched control has a VoiceOver label (answer buttons, Igen/Nem, Megtartom/Elengedem/Még 7 nap,
  Belevágok/Most nem, chevron). The dot rows read as one sentence („14 napból 5 kész, 1 kihagyva”; „az utolsó 5
  jóslatból 4 bejött”).
- [ ] At the largest accessibility size the carousel becomes a stack, chips don't break words, and nothing is truncated
  (simulator screenshot).
- [ ] Scrolling Ma stays smooth with the row (no visible hitch; Instruments only if a hitch shows). The cached cards show
  instantly and the fresh ones load behind. Nothing new runs at app launch: the store loads when Ma appears.
- [ ] Reduced motion: no paging or fill animation.

**What the owner sees**
- [ ] Each spike screen exists with real data: the 7 card kinds + the page.
- [ ] States:
  - Empty: non-premium or no council → row hidden, page shows one calm line.
  - Loading: cache first.
  - Error: cache + retry.
  - Offline: cache; answers queue and survive a relaunch.
- [ ] Smallest iPhone width checked. Never emoji, never „Mezo” (`grep -rn "Mezo" ios/Boop/Szakertok` → none in strings).
- [ ] At most one card of kinds 2–6 a day, stable after answering. The opinion question never repeats within 60 days and
  never shows a sensitive opinion.
- [ ] No notification of any kind from Szakértők.

**Parity**
- [ ] Every existing Ma section, the chat's „Szakértők” pill and the existing claim feedback (TALAL/NEM_IGAZ/PONTOSITOM)
  behave as before. Legacy proactive predictions and experiments keep their own scoring; the council no longer fails
  because of a „Nem tudom” tap.

**Gates (per slice)**
- [ ] Backend: the focused Karakter pattern + Szakértők/proactive tests + `<Outer>*` for `@Nested` classes + `ArchitectureTest`
  with `-Dmezo.test.use-testcontainers=true` green. Full suite once in S2 and S3.
- [ ] iOS: `xcodebuild test` for BoopKit and Boop (`ios/README.md` commands) `** TEST SUCCEEDED **`.
- [ ] `node scripts/gen-codemap.mjs` committed (also after each merge); `node scripts/lint-docs.mjs` 0 errors / 0 stale.

**Docs**
- [ ] `docs/features/boop-ios.md`, `character.md` and `proactive.md` updated; feature-index row; dated milestone entry
  per slice.
- [ ] Handbook `docs/boop-handbook/10-ai/szakertok.md`, linked from `ejszakai-konzilium.md`.
- [ ] `_jegyek.json` (`.362.1–.3`), `_kiadasok.json` per merge, `_funkciok.json`, `_dontesek.json` for owner answers.
  Notion synced once at the end.

**Shipped (per slice)**
- [ ] Merged to main with `--no-ff` from the worktree (detached HEAD), pushed.
- [ ] `deploy` green for that commit, the pod image = the release.
- [ ] Prod DB rows as listed in each slice's ship task.
- [ ] Installed with `ios/scripts/install-on-phone.sh` and walked through on the phone.

## Amire most adsz engedélyt

Ezzel a jóváhagyással a terv végig lefut, közben nem kérdezek:

- **Három beolvasztás a fő vonalba**, szeletenként egy: (1) a szakértői sor és a kérdés, (2) a kísérletek, (3) a
  jóslatok és a mérleg. Mindegyik a saját ellenőrzései után megy be.
- **A szerver frissítése élesben** mindhárom szelet után. Rövid, megszokott újraindulás, adatvesztés nélkül.
- **Telepítés a telefonodra** mindhárom szelet után. Ehhez a telefonnak feloldva kell lennie, amikor szólok.
- **Új mezők és két kis új tábla az adatbázisban** (a szakértői vélemények válaszideje, a napi kártya, a kísérlet napjai,
  a jóslatok szakértője és feltétele). A meglévő adataidhoz nem nyúlok és nem írom át őket. Egyetlen kivétel van: amikor
  az appban válaszolsz („Így van”, „Már nem igaz”, „Nem tudom”, „Igen/Nem”, „Megtartom/Elengedem”), az a válaszodat
  menti, és a „Már nem igaz” azonnal nyugdíjazza az adott véleményt.
- **Egy új napi ütemezett feladat** hajnalban (05:40): lezárja a kísérleteket, kiértékeli a jóslatokat, és legfeljebb
  egy új kísérletet és egy új jóslatot javasol.
- **Pénz:** nem kerül plusz pénzbe a szokásos AI-használaton felül. Az éjszakai szakértői tanács már most is fut; naponta
  legfeljebb két rövid, olcsó kérdés jön hozzá. Értesítést nem küld, előfizetést nem igényel.

## Owner questions (asked before the plan OK; answers recorded in `_dontesek.json`)

1. **Hány szakértő látszódjon?** A tervben öt szerepel, de a háttérben hét dolgozik: a Drill (fegyelem) és az
   Antropológus (életmód) is. Most nekik van a legtöbb véleményük rólad. *Ajánlásom:* mind a hét látszódjon, saját
   égbolttal és tárggyal, és a fejléc a valós számot mondja („Hét szakértő figyel rád”). Különben a vélemények egyharmada
   kimaradna.
2. **Kérdezze-e meg a kísérletnél a hiányzó mérést?** Az alvást az utóbbi hónapban nagyjából minden harmadik nap
   rögzítetted. Így egy 14 napos kísérlet gyakran „kevés adat” eredménnyel zárulna. *Ajánlásom:* ha aznap nincs mérés, a
   napi „Igen/Nem” mellett egy koppintással kérdezze meg az értéket is (például alvásminőség 1–10). Ez egy plusz sor a
   kártyán, de így lesz eredmény. Ha nem kéred, Boop csak olyan értékre javasol kísérletet, amire elég adatod van, és
   ritkábban fog javasolni.

## Owner answers (2026-12-10, plan OK)

Owner: „Mehet, mindkét ajánlással” — the plan, the „Amire most adsz engedélyt” list and both recommendations:
1. **All seven experts are visible** (Drill and Antropológus included), each with its own sky and glossy object; the page
   header says „Hét szakértő figyel rád”. Applies to S1 Task 5 (expert table) and every card.
2. **The experiment card asks for the missing measurement**: when day d+1 has no value for the experiment's measured
   value, the tick card shows one extra one-tap row for it (e.g. alvásminőség 1–10, energia 1–10; sleep hours as a
   stepper) and stores it through the normal check-in/measurement path. Applies to S2 Task 5 (and the S2 server task
   that accepts the tick: accept an optional value). This overrides the plan's earlier default „no”.
