# Boop — heti jóslatok az iPhone-on Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline, per the repo's `munkamenet` frame) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Boop's weekly predictions become number-based, close themselves (hit / miss / undecidable), show on the
phone in the Szakértők system as Boop's own voice (Monday Ma card, Jóslatok carousel, Mérleg), and take a
„Hasznos volt?” answer that the next week's generation reads.

**Architecture:** Backend `proactive` changes what is generated and how it closes (`PredictionGenerator`,
`PredictionValidationService`, `MetricWindowEvaluator.windowValue`, one nullable column). Backend `character` maps the
weekly stream (stored `expert_key` NULL) to the voice `boop` in the Szakértők read model and adds the `WEEKLY` card.
The app keeps the approved spike's views, moves the feedback answer into `SzakertokStore` and sends it through the
existing `szakertokAnswer` outbox kind to the existing `PUT /api/companion/feedback`.

**Tech Stack:** Spring Boot 3 / Java 21, Liquibase, JUnit 5 + Testcontainers ITs, ArchUnit; SwiftUI (iOS 26+),
Swift Testing, hand-written lenient JSON client over `RawJSONClient`.

**Spec:** `docs/superpowers/specs/2026-12-14-boop-heti-joslatok-design.md` · **Spike:** branch
`spike/boop-heti-joslat` (`adb909abd`), screenshots in `docs/superpowers/specs/2026-12-14-boop-heti-joslatok-spike/`.
**Issue:** `mezo-r36n9.457` · **Branch:** `feat/boop-elorejelzesek` (merge the spike branch in first, Task 5).

## Global Constraints

- User-facing word is **„jóslat” / „heti jóslat”**, never „előrejelzés” (that is capacity K4). Never „Mezo”, never emoji.
- Weekly rows keep `expert_key = NULL` in the database; every weekly query filters `expert_key IS NULL`, every
  expert query `IS NOT NULL`. The read model shows the weekly stream as `expertKey: "boop"`.
- Only **number-based** weekly rows (`target_value IS NOT NULL`) are shown, counted or used as a Monday result.
  Legacy direction rows and `expired` rows are never shown and never counted.
- `MetricWindowEvaluator.evaluate(...)` (used by experiment outcomes) must not change behaviour.
- Do not touch LLM model routing, `feature-models` config, or `LlmModelRoutingIT` (owned by `mezo-r36n9.453`).
- Thresholds (spec §4.1): plausible bands sleep 3–11 h, workouts 0–14, weight baseline ± 5 kg; „open” distance from
  last week: sleep 1.5 h, workouts 3, weight 2 kg. Thin-week minimums: sleep ≥ 4 nights, weight ≥ 2 weigh-ins;
  workout count is always a value.
- Undecidable: pending with no data until `valid_to + 7 days < today` → `expired`, `actual` = „nem volt elég adat”,
  `resolved_at` set, no notification.
- Feedback verdicts are `up` / `down` on `artifactKind = prediction`; the generator's `VISSZAJELZÉS` block lists at
  most 8 rated weekly predictions, newest first.
- Gates: focused backend ITs + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`; `xcodebuild test` for
  BoopKit and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale;
  `node scripts/check-ios-contract.mjs` green after the contract edit.

## Review Focus

1. **A week with exactly 3 logged nights** — no prediction on sleep that week (baseline), and a pending sleep
   prediction stays pending, then expires; never a verdict from 3 nights. (Tests in Task 1 and Task 3.)
2. **A model answer with `targetValue` as a string or a comma decimal („7,0”)** — parsed or dropped, never a crash or
   a 0 threshold. (Test in Task 2.)
3. **Monday when last week had only legacy direction rows** — the `WEEKLY` card has no result half (not a legacy
   „Bejött”). (Test in Task 4.)
4. **Feedback answered offline, then changed online** — the last answer wins on the server and on the card.
   (Test in Task 5.)
5. **An old app build reading the new page** — unknown `WEEKLY` kind skipped, weekly predictions still decode as
   plain predictions. (Test in Task 5: decode without the new fields and with an unknown kind.)

---

### Task 1: Week value + baseline column

**Files:**
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/202612141000_mezo-r36n9.457_prediction_baseline.sql`
- Modify: `backend/src/main/resources/db/changelog/1.1.0/1.1.0_master.yml` (append changeSet, rollback `alter table prediction drop column baseline_value`)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/entity/PredictionEntity.java` (field `baselineValue`, `BigDecimal`, column `baseline_value`)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/MetricWindowEvaluator.java`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/proactive/MetricWindowValueIT.java`

**Interfaces:**
- Produces: `public BigDecimal windowValue(UUID userId, String metricKey, LocalDate from, LocalDate to)` — sleep: mean
  `durationH` with ≥ 4 logged nights else null; weight: mean `weightKg` with ≥ 2 weigh-ins else null; training_volume:
  count of done workout dates (0 allowed, never null); unknown metric → null. Constants `MIN_SLEEP_NIGHTS = 4`,
  `MIN_WEIGHINS = 2`.
- Produces: `PredictionEntity.getBaselineValue()/setBaselineValue(BigDecimal)`.

- [ ] **Step 1: Write the failing IT** — `testWindowValue_sleepMean_whenFourNights` (4 nights 6,7,7,8 h → `7.000`),
  `testWindowValue_null_whenThreeNights`, `testWindowValue_weightNull_whenOneWeighIn`,
  `testWindowValue_workoutsZero_whenNoneDone` (→ `BigDecimal.ZERO`), `testEvaluate_unchanged` (one existing
  sleep compare returns the same `Verdict` as before).
- [ ] **Step 2: Run, expect FAIL** — `cd backend && ./mvnw -q test -Dtest=MetricWindowValueIT -Dmezo.test.use-testcontainers=true`
- [ ] **Step 3: Implement** the changeset (`alter table prediction add column baseline_value numeric(8,2)`), the
  entity field, and `windowValue` reusing the evaluator's existing repository reads.
- [ ] **Step 4: Run, expect PASS** (same command, plus `-Dtest=MetricWindowValueIT,PredictionValidationIT,PredictionPersistenceIT`).
- [ ] **Step 5: Commit** `feat(proactive): week value and prediction baseline column (mezo-r36n9.457)`

### Task 2: Number-based generation with feedback

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/WeeklyPredictionGuard.java` (pure)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/PredictionGenerator.java` (prompt, `ParsedPrediction`, `gather`, `generate`)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/repository/PredictionRepository.java`
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/PredictionJob.java` + `backend/src/main/resources/application.yml` (`mezo.proactive.prediction.cron: "0 30 6 * * MON,TUE"`)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/proactive/WeeklyPredictionGuardTest.java`, `PredictionGeneratorIT.java` (extend)

**Interfaces:**
- Consumes: `MetricWindowEvaluator.windowValue` (Task 1); `MessageFeedbackRepository.findByCreatedByAndArtifactKindAndArtifactIdInAndDeletedFalse` (companion feedback, existing).
- Produces: `WeeklyPredictionGuard.accept(String metricKey, String targetOp, BigDecimal targetValue, BigDecimal baseline) -> boolean`
  (constants per Global Constraints); `PredictionRepository.existsByCreatedByAndWeekStartAndExpertKeyIsNullAndTargetValueIsNotNull(UUID, LocalDate)`;
  `PredictionRepository.findByCreatedByAndExpertKeyIsNullAndTargetValueIsNotNullAndStatusInOrderByResolvedAtDesc(UUID, Collection<String>)`.
  Stored rows: `targetOp`, `targetValue`, `baselineValue`, `expectedDirection` (`gt`→`up`, `lt`→`down`).

- [ ] **Step 1: Failing guard tests** — `accept("sleep_avg","gt",7.0,6.9)` true; `("sleep_avg","gt",9.0,6.9)` false
  (open distance); `("sleep_avg","gt",12,11.5)` false (band); `("training_volume","gt",4,4)` true;
  `("weight_trend","lt",80.0,82.4)` false (distance 2.4 > 2); null op/value/baseline → false; unknown metric → false.
- [ ] **Step 2: Failing generator IT cases** (fake LLM answer, existing harness):
  `testGenerate_storesThresholdAndBaseline` (answer `{"title":…,"basis":…,"patternIndex":0,"metricKey":"sleep_avg","targetOp":"gt","targetValue":7.0}`, 4 nights avg 6.9 last week → row with `target_op=gt`, `target_value=7.00`, `baseline_value=6.90`, `expected_direction=up`);
  `testGenerate_dropsMetricWithoutBaseline` (3 nights last week → no sleep row);
  `testGenerate_parsesStringAndCommaValue` (`"targetValue":"7,0"` → 7.00; `"abc"` → dropped);
  `testGenerate_onePerMetric` (two sleep answers → one row);
  `testGather_listsLastWeekAndFeedback` (payload contains `MÚLT HÉT` with `sleep_avg: 6.9`, and `VISSZAJELZÉS` with a rated title and „hasznos”);
  `testGenerate_rerunsWhenOnlyLegacyRowsThisWeek` (a legacy direction row this week does not block; a number-based one does).
- [ ] **Step 3: Run, expect FAIL** — `./mvnw -q test -Dtest='WeeklyPredictionGuardTest,PredictionGeneratorIT' -Dmezo.test.use-testcontainers=true`
- [ ] **Step 4: Implement.** Prompt: replace the `expectedDirection` field with `"targetOp": "lt|gt", "targetValue": szám`,
  add the rules „metrikánként legfeljebb egy”, „a határ a MÚLT HÉT értékéhez közel legyen, hogy valóban kétesélyes”,
  „a cím mondja ki a számot”, „ha van VISSZAJELZÉS: a hasznosnak jelölt témák felé hajolj, a nem hasznosakat ne ismételd”.
  `ParsedPrediction.targetValue` is a `JsonNode`/`String`, parsed with `,`→`.`. Early-exit uses the new
  `exists…TargetValueIsNotNull`. Feedback block: last 8 resolved number-based weekly rows that have a verdict.
- [ ] **Step 5: Run, expect PASS** (same + `PredictionJobIT`, `PredictionGeneratorMemoryIT`).
- [ ] **Step 6: Commit** `feat(proactive): number-based weekly predictions that read feedback (mezo-r36n9.457)`

### Task 3: Closing number-based and undecidable weeks

**Files:**
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/PredictionValidationService.java`
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/WeekOutcomeText.java` (pure: „7,1 óra lett”, „5 edzés lett”, „82,1 kg lett”, Hungarian decimal comma, one decimal)
- Test: `PredictionValidationIT.java` (extend), `WeekOutcomeTextTest.java`

**Interfaces:**
- Consumes: `windowValue` (Task 1).
- Produces: weekly rows end `validated` / `missed` (strict `lt`/`gt`) or `expired`, always with `resolved_at`; legacy rows keep the direction verdict and now also get `resolved_at`.

- [ ] **Step 1: Failing tests** — `testValidate_threshold_hit` (gt 7.0, week avg 7.1 → validated, actual „7,1 óra lett”, resolved_at set);
  `testValidate_threshold_equalIsMiss` (gt 7.0, avg 7.0 → missed); `testValidate_staysPending_withinGrace`
  (3 nights, valid_to = today−3 → pending); `testValidate_expires_afterGrace` (no data, valid_to = today−8 → expired,
  actual „nem volt elég adat”, no `PREDICTION_OUTCOME` row); `testValidate_legacy_setsResolvedAt`;
  existing `testValidate_shouldSkipExpertRows` still green. `WeekOutcomeTextTest`: `sleep_avg 7.05 → "7,1 óra lett"`,
  `training_volume 5 → "5 edzés lett"`, `weight_trend 82.14 → "82,1 kg lett"`.
- [ ] **Step 2: Run, expect FAIL** — `./mvnw -q test -Dtest='PredictionValidationIT,WeekOutcomeTextTest' -Dmezo.test.use-testcontainers=true`
- [ ] **Step 3: Implement** in `validateClosedWindows` (branch on `targetValue != null`; expiry check for both kinds).
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** `feat(proactive): close number-based weeks, expire undecidable ones (mezo-r36n9.457)`

### Task 4: Szakértők read model — Boop's voice, WEEKLY card, feedback

**Files:**
- Modify: `api/feature/character/character.yml` — `SzakertokPrediction`: `weekly` (boolean, default false), `baseline` (string, nullable), `feedback` (string enum up|down, nullable); card `kind` enum + `WEEKLY`; card: `result`, `prediction` (`$ref SzakertokWeeklyHalf`), `more` (integer, nullable); new schema `SzakertokWeeklyHalf` {predictionId (uuid, required), sentence, value, metricLabel, note, baseline, hit (boolean), feedback (enum up|down)}.
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/character/service/szakertok/SzakertokFeedService.java` (`pagePredictions`, `today`, `predatesJob`, weekly mapping)
- Modify: `.../szakertok/SzakertokRecordService.java` (Boop record), `.../szakertok/SzakertokCardPicker.java` (`WEEKLY` first)
- Create: `.../szakertok/WeeklyPredictionView.java` (pure mapping of a number-based weekly `PredictionEntity` + verdict → DTO pieces: value „> 7”, metricLabel „óra alvás · heti átlag” / „edzés a héten” / „kg · heti átlag”, baseline „múlt héten 6,9”, note „hétfő reggel kiderül” / `actual`)
- Modify: `ios/BoopKit/Sources/BoopAPI/openapi.yaml` via `ios/scripts/sync-openapi.sh`
- Test: `SzakertokFeedIT.java` (extend), `SzakertokCardPickerTest.java` (extend), `WeeklyPredictionViewTest.java`

**Interfaces:**
- Consumes: Task 2 repository finders; `MessageFeedbackRepository.findByCreatedByAndArtifactKindAndArtifactIdInAndDeletedFalse` (direct repository read, as `character` already reads `PredictionRepository`).
- Produces: page `predictions` order = pending weekly → pending expert (soonest deadline) → resolved of both by `resolved_at` desc, ≤ 10; `records` with `boop` first when Boop has ≥ 1 resolved number-based row; `today.cards` with one `WEEKLY` card on the **weekly day** = the local date of this week's first number-based weekly row's `generated_at` (normally Monday; Tuesday on a catch-up), or Monday when only a result resolved that morning. Day rows picked before that generation are re-picked on the next read.

- [ ] **Step 1: Failing tests.** `WeeklyPredictionViewTest`: the three metric labels, `gt 7.00 → "> 7"`, `lt 6.50 → "< 6,5"`,
  baseline `6.90 → "múlt héten 6,9"`. `SzakertokCardPickerTest`: `testPick_weeklyBeatsExperimentResult`.
  `SzakertokFeedIT`: `testPage_weeklyFirstAsBoop` (`expertKey=boop`, `weekly=true`, `baseline`);
  `testPage_hidesLegacyAndExpired`; `testPage_feedbackEchoed` (an `up` verdict → `feedback=up`);
  `testRecords_boopFromNumberBasedOnly` (2 number-based resolved + 3 legacy → `boop` total 2);
  `testToday_weeklyCardOnWeeklyDay` (result + prediction + `more` = 1 with two pending weekly);
  `testToday_noResultHalf_whenLastWeekLegacyOnly`; `testToday_noWeeklyCard_dayAfter`;
  `testToday_repicksAfterGeneration` (day row stored at 06:00, weekly row generated 06:30 → next read has `WEEKLY`).
- [ ] **Step 2: Run, expect FAIL** — `./mvnw -q test -Dtest='SzakertokFeedIT,SzakertokCardPickerTest,WeeklyPredictionViewTest' -Dmezo.test.use-testcontainers=true`
- [ ] **Step 3: Implement** (contract first, regenerate, then services). Store the `WEEKLY` pick as its own pick kind with no ref ids; resolve the halves at read time.
- [ ] **Step 4: Sync the iOS contract** — `ios/scripts/sync-openapi.sh`, then `node scripts/check-ios-contract.mjs` green.
- [ ] **Step 5: Run, expect PASS** + `ArchitectureTest`.
- [ ] **Step 6: Commit** `feat(character): weekly predictions in the Szakértők read model (mezo-r36n9.457)`

### Task 5: The app — spike views kept, feedback through the store

**Files:**
- Merge: `spike/boop-heti-joslat` into `feat/boop-elorejelzesek` (wire fields, `SzakertokWeekly.swift`, Ma card / page / sheet hooks, preview fixtures `weekly|weeklynew|weeklymiss|weeklydone`). Remove the screenshot folder from the build branch only if lint-docs objects; otherwise keep it as the spike record.
- Modify: `ios/BoopKit/Sources/BoopCore/Szakertok/SzakertokStore.swift` — `public func rate(predictionID: String, _ feedback: SzFeedback) async` (optimistic: updates `page.predictions[..].feedback` and `today` `WEEKLY` result half, persists cache, enqueues `OutboxItem(kind: .szakertokAnswer, payload: SzakertokAnswerPayload(action: "feedback", ref: id, value: "up|down"))`; enqueue failure → rollback + `errorLine`)
- Modify: `ios/BoopKit/Sources/BoopCore/Szakertok/SzakertokClient.swift` — `func rate(predictionID: String, verdict: String) async throws(PlanFetchError)` = `PUT /api/companion/feedback` body `{"artifactKind":"prediction","artifactId":…,"verdict":…}` (operationID `putFeedback`); `SzakertokSender` handles `action == "feedback"` (404 → `.sent`).
- Modify: `ios/Boop/Szakertok/{SzakertokPage,SzakertokMaCard,SzakertokRow}.swift` — drop the spike's local `@State` answers; pass `onFeedback: { id, f in Task { await store.rate(predictionID: id, f) } }`.
- Modify: `ios/Boop/Connect/PreviewTransport.swift` / `SzakertokPreview.swift` — accept `putFeedback` in the preview ops.
- Test: `ios/BoopKit/Tests/BoopCoreTests/{SzakertokWireTests,SzakertokSenderTests,SzakertokStoreTests}.swift`, `ios/BoopTests/SzakertokMaCardTests.swift`

**Interfaces:**
- Consumes: Task 4 JSON shapes; existing `Outbox` coalescing (one item per `ref`, last wins — verify; if the outbox does not coalesce `szakertokAnswer`, key the item by `"feedback|\(id)"` in `Outbox` dedupe rules).

- [ ] **Step 1: Failing tests.** Wire: `testDecode_weeklyCard_halves` (result hit + feedback up, prediction with baseline, more 1);
  `testDecode_prediction_withoutNewFields_defaults` (weekly false, nil baseline/feedback); `testDecode_unknownKind_dropped`.
  Sender: `testSend_feedback_putsCompanionFeedback` (method PUT, path `/api/companion/feedback`, body fields) and `404 → .sent`.
  Store: `testRate_updatesPageAndTodayAtOnce`; `testRate_offlineThenChange_lastWins` (two rates → one pending item with `down`).
  Ma card: `testDigest_weeklyLeads` (weekly + confirm + tick → lead is weekly).
- [ ] **Step 2: Run, expect FAIL** — `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=Boop · mezo-r36n9.457' -skipPackagePluginValidation -derivedDataPath ../build/kit 2>&1 | tail -30`
- [ ] **Step 3: Implement** store / client / sender / view wiring.
- [ ] **Step 4: Run both suites, expect PASS** — the BoopKit command above, then `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=Boop · mezo-r36n9.457' -skipPackagePluginValidation -derivedDataPath build/app 2>&1 | tail -30`
- [ ] **Step 5: Simulator round** on the preview states (`weekly`, `weeklynew`, `weeklymiss`, `weeklydone`, `empty`, `offline`, `error`): largest accessibility text size, smallest iPhone (iPhone 17e / SE-width simulator), reduced motion, VoiceOver labels on the threshold, outcome and both feedback buttons. Screenshots to the issue folder.
- [ ] **Step 6: Commit** `feat(boop): weekly predictions on Ma and Szakértők with feedback (mezo-r36n9.457)`

### Task 6: Docs, handbook, decisions

**Files:**
- Modify: `docs/features/proactive.md` (P1: number-based, feedback block, Tuesday catch-up, expiry), `docs/features/character.md` (Szakértők: Boop voice, `WEEKLY`), `docs/features/boop-ios.md` (Szakértők section), feature-index row if its text changes
- Modify: `docs/boop-handbook/10-ai/szakertok.md` (heti jóslat, mérleg, Hasznos volt?), `docs/boop-handbook/_funkciok.json` row `proactive-elorejelzesek` (`app: "Kész"`, new `mit_tud`/`app_megjegyzes`, `jegyek` + `mezo-r36n9.457`, `kezikonyv` + `10-ai/szakertok`), `docs/boop-handbook/_dontesek.json` (three owner decisions of 2026-12-14), `docs/superpowers/research/boop-standalone/14-decisions.md` (same three)
- Run: `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`

- [ ] **Step 1: Edit the docs** (Hungarian business language in the handbook; examples marked „például”, no real values).
- [ ] **Step 2: Run** codemap + lint-docs → 0 errors / 0 stale.
- [ ] **Step 3: Commit** `docs(boop): weekly predictions docs and handbook (mezo-r36n9.457)`

### Task 7: Ship

- [ ] **Step 1: Final gates on the final code** — backend: `./mvnw -q test -Dtest='MetricWindowValueIT,WeeklyPredictionGuardTest,PredictionGeneratorIT,PredictionGeneratorMemoryIT,PredictionValidationIT,WeekOutcomeTextTest,PredictionJobIT,SzakertokFeedIT,SzakertokCardPickerTest,WeeklyPredictionViewTest,SzakertokProposerIT,ArchitectureTest' -Dmezo.test.use-testcontainers=true`; both iOS suites; codemap; lint-docs.
- [ ] **Step 2: Fresh-context review** on the most capable model over `origin/main...HEAD`; fix Critical/Important with a failing test first; minors → bd issues under `mezo-r36n9`.
- [ ] **Step 3: Merge** — `git fetch && git rebase origin/main` → `git checkout --detach origin/main && git merge --no-ff feat/boop-elorejelzesek` → regenerate `docs/CODEMAP.md` if the merge dropped entries → `git push origin HEAD:main`; fast-forward the primary checkout's `main`; delete both branches.
- [ ] **Step 4: Deploy check** — `deploy` workflow green for the merge commit; the backend pod's image tag = the release version; Liquibase applied (`\d prediction` shows `baseline_value`).
- [ ] **Step 5: Install on the phone** — `ios/scripts/install-on-phone.sh` (exclusive; locked phone → finish the rest, name the install as the one remaining thing).
- [ ] **Step 6: Live check** — next 06:15: the 7 stuck rows are `expired` (prod `SELECT status, count(*) … expert_key IS NULL`). Next 06:30 run (Tuesday if deployed Monday): number-based rows with `target_value`, `baseline_value`; the phone shows the `WEEKLY` card and the page scene; a test „Hasznos” tap lands in `message_feedback` (`artifact_kind='prediction'`). If the check falls after the work session, record the exact queries in the issue and check at the next session start.
- [ ] **Step 7: Close out** — `_kiadasok.json` row (merge sha), `bd close mezo-r36n9.457`, bug issue for the Ma Egészség card overlap at the largest text size, `node scripts/check-beads-backup.mjs --fix`, Notion sync once via `boop-notion-sync`, `git pull --rebase && bd dolt push && git push`, delete the simulator `Boop · mezo-r36n9.457`, Hungarian report + push notification.

---

## Kész, ha…

- [ ] Hétfőn (vagy a pótló kedden) a Ma oldalon a Szakértők-kártya „A héted jóslata” blokkal indul: múlt heti eredmény + „Hasznos volt?”, alatta az új heti jóslat nagy számmal, „múlt héten …” és „hétfő reggel kiderül”.
- [ ] A Szakértők oldalon Boop heti jóslata a Jóslatok sor elején áll; a lezárt heti jóslatnál ott a „Hasznos volt?” sor; a Mérlegben Boop saját sora első.
- [ ] A régi, irányt mondó és a „nem dönthető el” jóslatok nem látszanak és nem számítanak; az augusztus óta elakadt 7 jóslat lezárul.
- [ ] Egy „Hasznos” / „Nem hasznos” koppintás azonnal látszik, net nélkül is megmarad, és a szerverre ér; a következő heti jóslat készítésekor a jóslatkészítő látja.
- [ ] A jóslatkészítő csak a múlt hét közelébe tett, számmal mondott jóslatot ment; metrikánként legfeljebb egyet.
- [ ] Minden képernyő-állapot rendben: üres, töltődik, hiba, offline; legkisebb iPhone; legnagyobb betűméret; csökkentett mozgás; felolvasó minden új gombnál és számnál; nincs emoji és „Mezo”.
- [ ] A szakértők napi jóslatai, kísérletei és véleményei pontosan úgy működnek, mint eddig.
- [ ] Kapuk zöldek (fenti parancsok), friss szemű átnézés kész, beolvasztva, élesítve, a telefonra telepítve, élőben ellenőrizve.
- [ ] Dokumentáció, kézikönyv, döntések, kiadás és Notion frissítve.

## Amire most adsz engedélyt

- **Beolvasztás a fő ágba és élesítés** (szerver + adatbázis: egy új, üres oszlop a jóslatoknál; visszaállítható).
- **A jóslatkészítő kedden is lefut egyszer**, ha hétfőn nem készült számmal mondott jóslat. Ez legfeljebb heti egy plusz AI-hívás, és csak akkor, ha a hétfői elmaradt. Ezzel már ezen a héten (kedd reggel) látod az elsőt, ha ma élesítünk; adatbázist kézzel nem módosítok.
- **Az augusztus óta elakadt 7 heti jóslat** „nem dönthető el” állapotba kerül. Ezt az új kód magától teszi az első reggeli futáskor; kézi adatbázis-módosítás nincs.
- **Telepítés a telefonodra** (ha zárva van, a végén szólok, hogy csak ez maradt).
- **A Szakértők-kártya és -oldal fájljai:** több arculatkísérlet a saját ágán szintén módosítja őket. Én csak hozzáadok, a meglévő kinézetet nem írom át; ha valamelyik kísérlet később beolvad, az ütközést az a munka oldja meg.
- Neked nincs teendőd, csak a telefont kell majd feloldani a telepítéshez.
