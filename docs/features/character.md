---
title: Karakter (user character dossier)
type: feature-domain
status: shipped
updated: 2027-01-02
tags: [character, karakter, ai, llm, backend, frontend, phase-3]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/character
  - api/feature/character/character.yml
  - backend/src/main/resources/db/changelog/1.1.0/script/202612110900_mezo-r36n9.362_szakertok_claim_answers.sql
  - backend/src/main/resources/db/changelog/1.1.0/script/202612111100_mezo-r36n9.362_expert_prediction.sql
  - backend/src/main/java/io/mrkuhne/mezo/feature/companion/CharacterPromptSource.java
  - backend/src/main/resources/db/changelog/1.0.0/script/202608272000_mezo-1gim.1_create_character_tables.sql
  - backend/src/main/resources/db/changelog/1.1.0/script/202609262200_mezo-a9bo7.11_character_maturity_week.sql
related: [companion, proactive, insights, me, _platform-api-backend]
---

> **2027-01-02 — the experts know the day behind their signals (`mezo-r36n9.585`, slice 7, [`lifelog.md`](lifelog.md)).**
> - **Observation** (`CharacterObservationService`): every expert gets the last two days as background before the numbered
>   signals (`AiFeature.OBSERVATION`, at most 8 000 characters, no people). It may explain a signal (illness, a trip, another
>   sport); an observation is still written from a numbered signal only. The pass reads in one short transaction, asks the
>   models outside any, and saves in a second one.
> - **Experiments and predictions** (`SzakertokProposer.lived`): the last two weeks in headlines, with the claims listed.
> - **Replies** (`CharacterReplyEvaluation.lived`): the conversation picture; its sensitive areas open by his own text and the
>   sentence he answers.
> - **Team chat** (`TeamChatVoiceWriter`, `TeamChatReplyVoiceWriter`): the picture stands last and only so that a line does
>   not contradict it; the lines do not speak of it (`mezo-r36n9.573`).
> - **The council turns are not given the days:** they weigh observations that were made with the day in view.

> **2027-01-02 — The experts count what was eaten (`mezo-r36n9.585`, slice 6).** `CharacterSignalReads.meals` adds up the logged amount (`MealMapper.contribution`), as every page does, instead of the label's portion. `ClaimFindingReader` and `ObservationFindingReader` offer the active claims and the fresh observations to the findings shelf ([`lifelog.md`](lifelog.md) §3); the character engine itself is not told the findings of others.
>
> **2026-12-31 — one source for every AI feature, the base (`mezo-r36n9.585`, slice 2).** Every character call is
> named by an `AiFeature` constant (same stored labels). No behaviour changed. Details: [`lifelog.md`](lifelog.md).

> **2026-12-28 — Atlas 5.3 in the council (`mezo-r36n9.485.26`, `.28`).** With `trust-fence` on, a record page the council reads is fenced as data and stays one JSON object (`MemoryFence.wrapJson`), so `CharacterCouncilEvidenceTools.successfulToolNames` still counts it. `CharacterReplyService.flat` and `MemorySourceRepairQuery.flat` normalise whitespace the same way, so the nightly repair does not rewrite an unchanged reply.

> **2026-12-28 — clearer input for the council, the team chat and the Szakértők (`mezo-r36n9.573`, no schema or API change).**
> - **Judges see the source lines:** `KonziliumProposalRound.Result` carries the lines each expert was given, and `KonziliumVerdictRound` appends them (bounded: 12 lines per expert, 900 chars a line, 9000 in all; claim ids stripped) for the Szkeptikus and the chair, plus a hint of which record sources carry the topic. On Claude the self-audit wording is added only when a self-audit proposal is in the round; the other providers keep the measured wording and get no source hint. Also, a missing source or failed read is said not to refute the observation.
> - **Direction is checked:** a `DOWN` proposal that does not lower (or `UP` that does not raise) the current confidence is dropped; a chair number moving the wrong way is ignored, so the lifecycle's own step applies. The chair's reason is shown unless it is a bare agreement.
> - **Reads:** the council gets compact record pages (`CharacterCouncilEvidenceTools` sets `compactRecords`), and a read refused over budget is recorded so the integrator sees it never ran.
> - **Team chat:** a `RESOLVE` line is voiced from `FlagTraceCopy.voiceText` (whole counts, named window; the template the user reads stays `clearText`), an opening with a guest gets no `tudás` block, and `EditionVoiceGuard` does not count a trailing emoji as a sentence.
> - **Szakértők:** the daily question of a proposed experiment must be a question that says „tegnap” (front or end; „tegnapelőtt” does not count), or the offer is dropped. Model JSON is read through `ModelJson`.

> **2026-12-23 — Atlas 4.2 sensitivity gate (`mezo-r36n9.485.13`, switch `sensitivity-gate`, off).** With it on, `CharacterPromptAssembler` renders only the claims whose area the conversation opened: the always-allowed part stays in the cached half, the opened part joins the turn's half; the councils' and team chat's own messages never carry relationship or special claims. The claims themselves, their evidence and the dossier page are untouched. Rule: [`MEMORY_SECURITY_AND_PRIVACY.md`](../atlas-memory/MEMORY_SECURITY_AND_PRIVACY.md) §Sensitive memories.

> **2026-12-17 — log hygiene (`mezo-r36n9.491`).** `CharacterObservationService` and the Konzílium rounds
> (`KonziliumCrossTalkRound`, `KonziliumProposalRound`, `KonziliumVerdictRound`), `EditionVoiceWriter` and
> `SzakertokProposer` log only counts and failure kinds; the model's answer text no longer reaches the server log.

> **2026-12-15 — Atlas 1.2 current-fact rule (`mezo-r36n9.485.2`).** `CharacterHistoryReads.addFacts` keeps only current facts while `mezo.companion.atlas.current-rule` is on. See [companion.md](companion.md).

> **2026-12-14 — Cross-talk round off (`mezo-r36n9.486`).** `mezo.character.council-debate.cross-talk` (boolean,
> unset = off; production `false`, the test profile `true`): with it off `KonziliumCrossTalkRound.runForPeriod` returns no
> reaction and makes no call, for every caller (daily council, monthly, bootstrap, conference). The reactions were never
> shown in the app (no iOS reader) and cost ~17 calls a night; the verdict round rules on the proposals alone, as it
> already did when nothing was contested. Test: `KonziliumCrossTalkSwitchTest`. Rollback: `cross-talk: true`.

> **2026-12-14 — Boop's weekly predictions in the Szakértők read model (`mezo-r36n9.457`).** The number-based weekly stream (proactive `prediction`, `expert_key` NULL, `target_value` set — see [proactive.md](proactive.md)) is shown under the voice **`boop`** without changing the stored key. Page `predictions`: pending weekly (by `valid_to`) → pending expert (soonest deadline) → resolved of both by `resolved_at` desc, ≤ 10; weekly items carry `weekly: true`, `sentence` = the row's title, `value` „> 7”, `metricLabel` „óra alvás · heti átlag” / „edzés a héten” / „kg · heti átlag”, `baseline` „múlt héten 6,9”, `note` „hétfő reggel kiderül” (once `valid_to` has passed and the row waits in the 7-day grace: „kevés volt az adat, jövő hétfőn újra megnézem”) or `actual`, `feedback` up|down (pure `WeeklyPredictionView`). Legacy direction rows and expired rows are never listed or counted. `SzakertokRecordService.records` puts Boop's record first (number-based resolved rows only; `weeklyResolved`, `recordOf("boop")`); the quiet RECORD fallback names it „Boop”. Ma: new card kind **`WEEKLY`** with `result` / `prediction` (`SzakertokWeeklyHalf`) and `more`, computed **at read time** on the weekly day (the local day this week's first number-based row was generated — Monday, or Tuesday after the catch-up — or Monday when only last week's result exists); it replaces the day's pick without storing or consuming it, so a pick made before the 06:30 generation is superseded on the next read (the `character_szakertok_day` kind check is untouched). „Hasznos volt?” answers are read directly from `MessageFeedbackRepository` (`artifact_kind = prediction`). Tests: `SzakertokFeedIT` (+8), `WeeklyPredictionViewTest`.

> **2026-12-14 — `get_exercise_catalog` counts as training (`mezo-r36n9.449`).** `ChatToolDomains` maps the new catalogue read tool to `edzes`.

> **2026-12-11 — Szakértők „adatra vár” signal (`mezo-r36n9.362`).** `SzakertokProposer.dataStatus(owner, today)` is the single coverage count (covered days per metric in the last 14, paused days excluded; `coverage()` now derives from it); `waiting` = no metric reaches `min-covered-days`. `GET /szakertok/today` appends one extra card `WAITING` (never stored, not part of the pick, always last) when waiting AND no experiment runs / is offered / awaits a decision AND no expert prediction is pending: title „Boop · a kísérlet és a jóslat adatra vár”, `value` „2/4”, body, `dataStatus`. `GET /szakertok` carries `dataStatus {needed, waiting, metrics[{key,label,covered}]}`. Tests: `SzakertokFeedIT` (+3).

> **2026-12-11 — Szakértők after the phone walk (`mezo-r36n9.362`).** `mezo.character.szakertok.min-covered-days` is **4** in production (was 10): with ~5 sleep and ~2 check-in days in 14, nothing was ever proposed; the daily tick card asks the missing measurement anyway. Tests keep 10 (`src/test/resources/application.properties`). iOS: the opinion quote sizes by length (`szQuoteFont`) and shrinks to fit; a body over 110 characters makes the row 420 pt tall.

> **2026-12-11 — Szakértők S3: predictions and records (`mezo-r36n9.362`).** `SzakertokProposer.proposePrediction` (marker `SZAKERTOK-JOSLAT-FELADAT`, op `szakertok-prediction`) makes at most **one** prediction a day and keeps at most 3 pending: strict JSON `{claimId, expertKey, sentence ≤ 140, metricKey, targetOp lt|gt, targetValue, dayOffset 1..7, condition?}`, CODE-validated (claim is ACTIVE, not sensitive, the expert's own; metric has data on ≥ 10 of the last 14 days; threshold plausible: sleep 3–12 h, 1–10 scales). `ExpertPredictionJudge` (daily job, before closing experiments) judges after the window: condition false → `expired`; missing data waits `valid_to + 3` days then `expired`; else `validated`/`missed` by strict comparison of the daily mean, `actual` „mért: 6,1 óra". `SzakertokRecordService`: resolved predictions only; `percent` from 10 on; page `records` (last 10 dots), Ma cards last 5. Feed: PREDICTION_RESULT (resolved ≤ 7 days ago, never picked) > … > PREDICTION_NEW (generated today/yesterday, never picked); the quiet fallback becomes the best expert's record („Edző mérlege: 4/5 bejött”). New card field `note` (deadline line / measured value). Both new steps skip while learning is paused (`SzakertokDailyJobPauseTest`). Tests: `ExpertPredictionJudgeIT`, `SzakertokProposerIT`, `SzakertokFeedIT`, `SzakertokDeadlineTest`.
> **2026-12-11 — Szakértők S3 review fixes (`mezo-r36n9.362`).** An auto-expired offer (3 days) is dismissed with `decided_at` empty — only the owner's „Most nem” starts the proposer's 7-day quiet period. The picker puts an open offer before a prediction result older than today (the result is shown once the offer is answered/expired). `ExpertPredictionJudge`, `CouncilExperimentService.close` and the proposer's 14-day coverage/averages skip days a learning pause touched (a window paused throughout → `expired`; experiment day pairs with a paused tick or measurement day count on neither side). `SzakertokFeedService.today` re-picks once when the stored pick predates the daily job's time (05:40, from `mezo.character.szakertok.cron`) and the job time has since passed. The new-prediction card says when it resolves: „Holnapután reggel kiderül.” (judged the morning after the window). Expert predictions are excluded (`expert_key IS NULL`) from the old weekly readers (`CharacterMetaReads`, `TeamEditionReads`, memoir, weekly review + digest, the predictions GET).


> **2026-12-11 — Szakértők ready card + page predictions (`mezo-r36n9.362`, owner feedback from the phone).** While no experiment runs / is offered / awaits a decision and no expert prediction is pending, `SzakertokFeedService.statusCard` always appends one WAITING card: `ready=false` while no value reaches `minCoveredDays` (as before), `ready=true` once one does — title „Boop · holnap reggel érkezik” (or „ma reggel” before the daily job time parsed from `mezo.character.szakertok.cron`), `value` = the headline („Az első kísérlet és jóslat úton van”, „Új …” after a closed experiment or resolved prediction), `body` = when it arrives. Contract: `SzakertokCard.ready`, new `SzakertokPrediction` and `SzakertokPage.predictions` (pending by deadline, then the last 10 resolved, newest first). Tests: `SzakertokFeedIT` (+3: ready before/after the job time, not-ready + suppressed by a pending prediction, page prediction order).

> **2026-12-11 — Szakértők S2: experiments (`mezo-r36n9.362`).** Experts propose **one** 14-day experiment at a time (`SzakertokProposer`, marker `SZAKERTOK-KISERLET-FELADAT`, cron `mezo.character.szakertok.cron` 05:40 Budapest via `SzakertokDailyJob`: close → expire offers after 3 days → propose; every step isolated). `CouncilExperimentService` owns the life cycle: offer → `accept` (starts tomorrow-evening ticks) / `dismiss`; running → daily `tick` (`PUT /api/character/szakertok/experiment/{id}/day/{date}`, body `{did?, value?}`, idempotent; a `value` is stored for tick day + 1 through the sleep / check-in services, and alone does not mark the day answered); closed when `today ≥ start + total + 1` → result by `ExperimentResultRule` (≥ 5 Igen and ≥ 5 Nem days with values, else `insufficient`; the average gap ≤ epsilon → `same`; epsilon 0.25 h sleep, 0.5 on 1–10 scales) → `decide` (`keep` / `drop` / `extend` +7 days, once; `keep` writes a salience-4 observation for the expert). Feed: TICK card first (carries `ask` when day d+1 has no value for the metric: alvásminőség / energia 1–10, sleep hours), then one pick (EXPERIMENT_RESULT > PREDICTION_RESULT > EXPERIMENT_OFFER > PREDICTION_NEW > CONFIRM); the page adds `running` and `closed` (max 10). Endpoints `decideSzakertokExperiment`, `tickSzakertokExperiment`. Tests: `CouncilExperimentIT`, `SzakertokProposerIT`, `SzakertokFeedIT`, `ExperimentResultRuleTest`, `DailyMetricReaderIT`, `ExperimentOutcomeIT`.

> **2026-12-11 — Szakértők S1 (`mezo-r36n9.362`, spec `2026-12-10-boop-szakertok-design.md`, plan `2026-12-10-boop-szakertok.md`).** The owner can now answer an expert opinion from Boop. `POST /api/character/claim/{id}/feedback` gained kind **`NEM_TUDOM`** (records the answer + a salience-3 observation, changes neither confidence nor status, and leaves `updated_at` alone so the council's publish guard never aborts on a tap). `CharacterClaimEntity` now maps `reviewed_at` (TALAL and NEM_TUDOM stamp it) and the new **`answered_at`** (every kind stamps it; drives the 60-day re-ask gap). New table **`character_szakertok_day`** (owner, day, kind, ref, `uq (created_by, day)`) stores the day's single pick so a refetch keeps the answered card. Package `service/szakertok/`: `SzakertokCatalog` (all seven experts shown, the Szkeptikus is not; Hungarian „az Edződ” forms), `SzakertokCardPicker` (pure order: experiment result, prediction result, offer, new prediction, „Így van?”), `SzakertokFeedService` (`GET /api/character/szakertok/today` — S1 fills CONFIRM and the RECORD fallback „Hét szakértő figyel rád”; `GET /api/character/szakertok` — the opinions page; both hidden for non-premium accounts or before the council ran). Sensitive opinions are never asked or listed. Tests: `SzakertokFeedIT`, `SzakertokCardPickerTest`, `CharacterFeedbackIT` (+4).

> **2026-12-10 — the dossier on every chat question + claims for attribution (`mezo-r36n9.321`).** The conversation-first chat now appends `CharacterPromptSource.render` to every question's context, and the new `CharacterPromptSource.claims(userId)` (implemented by `CharacterPromptAssembler`) lists the expert claims `render` injects (same qualifying rule and size budget; the META self-audit and sensitive claims left out) with the expert's display name, for the companion's after-answer „Szakértők” attribution ([companion.md](companion.md)). No character rule changed.

> **2026-12-09 — reviewed after `mezo-r36n9.312` (no character rule changed).** `CharacterSignalReads` takes the no-goal nutrition targets from the user's own profile (`PersonalNutritionFallback`) instead of a fixed 3100 kcal.
>
> **2026-11-28 — reviewed after Boop Sport S2 (`mezo-r36n9.202`).** `SportInterferenceDetector` keeps its behaviour and numbers but now delegates the heavy-session rule and the 14-day decline-pair count to train's pure `train/service/sport/SportInterference`, which the Sport area's `SPORT_LOAD_DECLINE` hint shares ([`train.md`](train.md) §4).

> **2026-11-26 — Meso adherence follows the ledger (Boop B7 K3 final review, `mezo-r36n9.17`).** `CharacterSignalReads.gatherMeso` passes the effective planned gym dates over the whole trend window (`trendStart..day`, 8 weeks — the motivation detector asks for every check-in day back to `trendStart`; K3 re-review) (`EffectivePlanService.plannedGymDates` over `TrainDayAdjustmentPort.effectiveSessions`, the flags' rule) as `MesoContext.plannedDates`; `MesoAdherenceDetector` and `MotivationFollowThroughDetector` ask `MesoContext.planned(date)`, so a moved session done on its new day is never a miss. Test: `DetectorTest.mesoAdherence_judgesTheEffectivePlannedDates`.

> **2026-11-24 — reviewed after `mezo-r36n9.161` (no change).** The day's changeset folder gained `202611241400_mezo-r36n9.161_workout_session_client_ref.sql`; nothing of the character slice is affected.
> **2026-11-25 — reviewed after Boop B7 K3 Task 20 (`mezo-r36n9.17`).** The shared changelog folder gained `202611251400_mezo-r36n9.17_capacity_live_state.sql` (the capacity live loop's memory); nothing in character changed.
>
> **2026-11-21 — reviewed after Boop B7 K3 Task 17 (`mezo-r36n9.17`).** The shared changelog folder gained `202611251300_mezo-r36n9.17_capacity_proposal_fingerprint.sql`; nothing in character changed.

> **2026-11-21 — reviewed after Boop B6 Évad S4 (`mezo-r36n9.16`).** The shared changelog folder gained `season_experiment` (the season's experiments); nothing in character changed.

> **2026-11-21 — reviewed after Boop B6 Évad S3 (`mezo-r36n9.16`, no dossier change).** The shared `1.1.0/script` folder gained `202611231000_mezo-r36n9.16_season_menu.sql` (`season_menu_week`, `season_menu_meal`, `shopping_list`, `shopping_item`, `season_staple`); nothing here reads them.
> **2026-11-21 — reviewed after Boop B6 Évad S2 (`mezo-r36n9.16`, no dossier change).** `ChatToolDomains` maps the new companion tool `get_season` to the `cel` topic (same as `get_goal`), so asking about the season does not read as a topic shift.
> **2026-11-21 — reviewed after the Boop Pénz weekly review (`mezo-r36n9.120`) and the `.119` review round (no dossier change).** The shared `1.1.0/script` folder gained `202611211600_mezo-r36n9.120_penz_weekly_review.sql` (`penz_weekly_review`), and the unmerged `.119` changeset's index on `penz_invest_txn.transaction_id` became a partial unique index; no character table or behaviour changed.

> **2026-11-21 — reviewed after Boop Pénz investment ↔ money account (`mezo-r36n9.119`, no dossier change).** The shared `1.1.0/script` folder gained `202611211400_mezo-r36n9.119_penz_invest_account_link.sql` (one nullable column on `penz_invest_txn`); no character table or behaviour changed.

> **2026-11-20 — reviewed after Boop Pénz L7 (`mezo-r36n9.105`, no dossier change).** The shared `1.1.0/script` folder gained `202611202000_mezo-r36n9.105_penz_practice.sql` (`penz_paper_trade`) and `202611202010_mezo-r36n9.105_penz_proposals.sql` (`penz_product`, `penz_proposal`) — owned by [`penz.md`](penz.md); no Karakter table, detector or signal reads paper trades, the catalog or proposals.
> **2026-11-20 — reviewed after Boop B6 Évad S1 (`mezo-r36n9.16`, no dossier change).** The shared `1.1.0/script` folder gained `202611211000_mezo-r36n9.16_season.sql` (`season`, `season_allowed_recipe`, `season_revision`) — season-owned, not read by the character dossier. See [`season.md`](season.md).

> **2026-11-20 — reviewed after Boop Pénz L6 (`mezo-r36n9.104`, no dossier change).** The shared `1.1.0/script` folder gained `202611201600_mezo-r36n9.104_penz_portfolio.sql` (seven `penz_*` tables: holdings, investment transactions, holding events, quotes, news articles, digests, provider status — owned by [`penz.md`](penz.md)); no Karakter table, detector or signal reads money or news.

> **2026-11-19 — reviewed after `mezo-r36n9.66`:** the new `exercise_discomfort` / `gym_profile` changesets under `backend/src/main/resources/db/changelog/1.1.0/script` are train-owned and not part of the character dossier; no character behaviour changed (see [`train.md`](train.md) §4).

> **2026-11-21 — reviewed after the rest-pause technique (`mezo-r36n9.125`, no character change).** The changelog gained `202611211100_mezo-r36n9.125_rest_pause.sql` (widens the two technique check constraints with `rest_pause`, owned by [`train`](train.md) §4). A `rest_pause` set carries a technique like any other, so `RirCalibrationDetector` skips it already; no character table is touched.

> **2026-11-19 — reviewed after T3 (`mezo-r36n9.81`, one small change).** `CharacterSignalReads` now flags working sets that carry an intensity technique (`DetectorInput.SetPoint.technique`) and `RirCalibrationDetector` skips them (planner-placed techniques make them reachable without a manual pick); nothing else in the character feature changed ([`train.md`](train.md) §4 *Technique planner and challenge*).

> **2026-11-19 — reviewed after `mezo-r36n9.63` (no character change).** The shared `1.1.0/script` folder gained `202611191400_mezo-r36n9.63_pantry_source_ai_estimate.sql` (one more allowed `pantry_catalog.source` value) and `202611191410_mezo-r36n9.63_recipe_client_ref.sql` (`recipe.client_ref`); neither touches a character table, and `CharacterSignalReads` reads pantry names only.

> **2026-11-18 — reviewed after `mezo-r36n9.78` (no character change).** The shared `1.1.0/script` folder gained `202611181400_mezo-r36n9.78_week_proposal_groups.sql` (`groups jsonb` on `meso_week_proposal`, owned by [`train.md`](train.md)); nothing about the character dossier changed.

> **2026-11-18 — reviewed after T1 (`mezo-r36n9.79`):** a train-owned Liquibase changeset landed in the shared `1.1.0/script` folder; nothing about the character dossier changed.

> **2026-11-18 — `mezo-r36n9.77` (no character change).** The 1.1.0 changelog gained `202611181000_mezo-r36n9.77_sport_groups.sql` (`sport_groups` on `meso_template`/`mesocycle`, owned by [`train.md`](train.md)).

> **2026-11-18 — `mezo-r36n9.80` (no character change).** The 1.1.0 changelog gained `202611181600_mezo-r36n9.80_techniques.sql` (technique columns on `exercise`/`meso_template`/`mesocycle`/`exercise_set` and the `exercise_set_leg` table, owned by [`train`](train.md) §4 *Intensity techniques*); no character table is touched.
> **2026-11-17 — reviewed after `mezo-7ahl8`:** two derived queries with no caller anywhere (main or tests) were removed — `CharacterClaimRepository.findByIdAndCreatedByAndStatus` and `CharacterConferenceRepository.findFirstByCreatedByOrderByGeneratedAtDesc`. No behaviour changed.

# Karakter (user character dossier) — Feature Documentation

> **2026-12-28 — Sport names in the edition (`mezo-r36n9.581`).** `EditionCandidateCollector` names a sport in Hungarian (`SportKindNames`), not by its stored kind.

> **Change 2026-12-14 (paid tiers + credit, `mezo-r36n9.458`):** councils, conferences, observations, monthly runs and the Szakértők daily job run through `forEachUserAllowed(COUNCIL)` (Plus Wed+Sun, Pro daily, a bought extra opens one day); the feed's premium check is gone. See [credit](credit.md).

> **2026-11-19 — reviewed after Boop Pénz L4 (`mezo-r36n9.102`, no dossier change).** A new changelog script (`202611191400_mezo-r36n9.102_penz.sql`, nine `penz_*` tables) landed in the shared script folder; no Karakter table, detector or signal reads money yet.

> **2026-11-19 — the XP world left the server (`mezo-r36n9.97.5`, #52).** The `quest-completion-calibration` META detector is deleted together with the quest reads of `CharacterMetaReads` (`MetaWindow` has no `quests` any more); its stored claims stay in the database. `get_growth` is gone from `ChatToolDomains`. See [`growth.md`](growth.md) §9.

> **2026-11-13 — Boop B4 Étel (`mezo-r36n9.14`): the digestion disclaimer is softened; no other dossier change.** The `food-digestion` signal now closes with „nem orvosi diagnózis” instead of „nem ételintolerancia-diagnózis” (table in §3, detector list), because the meal coach may now name a sensitivity the owner recorded himself ([`_platform-language.md`](_platform-language.md)); the detector, its guards and thresholds are untouched. The slice's four new `1.1.0` changesets (`pantry_catalog.allergens`/`barcode`, `recipe.allergens`/`steps`/`source_url`, `stored_image`, `client_ref` on `meal`/`water_log`/`supplement_intake`, the `sensitivity_profile` table) add no dossier table; see [`fuel.md`](fuel.md), [`pantry.md`](pantry.md). *(2026-11-16: `mezo-r36n9.48` added a fifth `1.1.0` changeset — `pantry_catalog.lactose_free` / `recipe.lactose_free` — which likewise adds no dossier table.)*

> **2026-11-12 — reviewed after Boop B3 (`mezo-r36n9.13`).** No change to the dossier; B3 only adds Liquibase changesets under `1.1.0/script` (check-in snapshot, client refs, `day_close`, conversation channel) — see [`dayclose.md`](dayclose.md) and [`boop-ios.md`](boop-ios.md).

> **2026-11-11 — Nightly pass + council quota repair (Boop B0, `mezo-r36n9.10` / `mezo-o8tcu`).** The nightly observation pass FAILED 49 nights running (2026-09-23 → 11-10) for the main account: `CharacterSignalReads.gatherChatToolCalls` dereferenced the lazy conversation of a message whose conversation had been **soft-deleted** (`@SQLRestriction` hides it) → `EntityNotFoundException` → rollback-only → `UnexpectedRollbackException`; the daily council failed the same way, since it heals the nightly pass first. The read now uses `AiMessageRepository.findLiveConversationRowsInWindow` (fetch-join on live conversations). Separately, the Szkeptikus call hit `CHARACTER_COUNCIL_QUOTA_EXHAUSTED` 17× because cross-talk kept a flat reserve of 2 while its evidence reads — charged to the same per-cycle cap — ate it; cross-talk now reserves `Session.verdictReserve()` = 2 + remaining tool calls, and `council-budget.cycle-calls` went 14 → 20 (daily caps unchanged). `proactive_advice` being silent since 2026-09-23 is intended (`mezo.proactive.advice-card.enabled=false`, `mezo-a9bo7.25`).

> **2026-12-10 — Soft read-budget refusal (`mezo-r36n9.323`).** The Szkeptikus call failed 28 of 42 times in ten days (cross-talk 5 of 213) with `CHARACTER_COUNCIL_TOOL_BUDGET_EXHAUSTED`: once cross-talk had spent the shared `council-debate.max-tool-calls` (8) evidence reads, the next read **threw** out of the tool callback, aborting the whole LLM call and refusing the cycle quota. `CharacterCouncilEvidenceTools` now answers an over-budget read with `RecordingToolCallback.BUDGET_EXHAUSTED` ("answer from what you already read"), like the chat tools, without recording a read or touching the cycle quota (since `mezo-r36n9.573` the refusal is put on the audit record, so the integrator sees the read never ran). The message key stays for old log rows.

> **2026-11-10 — `mezo-r36n9.7` (no character change).** The 1.1.0 changelog gained `boop_brief` and `workout_time_override` (Boop S3, owned by [`boop-ios.md`](boop-ios.md)) and `fix(api): name the boop_brief CHECK constraint` named its CHECK `ck_boop_brief_regen_count`. No character table, job or read changed.

> **2026-11-10 — `mezo-r36n9.2` (no character change).** The 1.1.0 changelog gained the Boop wearable tables (`daily_metric`, `wearable_workout`, `calendar_event`) and widened `sleep_log` (`apple_health` source, `external_id`); owned by [`boop-ios.md`](boop-ios.md); `202611100100_mezo-r36n9.2_wearable_check_naming.sql` then renamed their CHECKs to `ck_*` (`mezo-6byhm`). No character table, job or read changed.
>
> **2026-10-12 — `mezo-n4wf5.11` (no character change).** The 1.1.0 changelog gained `app_user.language` (`202610111200_mezo-n4wf5.11_app_user_language.sql`, `'hu'` / `'en'`, default `'hu'`; owned by [`_platform-language.md`](_platform-language.md)). No character table, job or read changed.

> **2026-10-07 — Kihagyás S3 (`mezo-q4xt2.3`).** `CharacterSignalReads.gatherMealDays` reads the Fuel mode per date (`RecoveryPeriodService.fuelDays`): a `GUIDANCE`/`ESTIMATE` day is **omitted from `mealDays` entirely**, so *every* detector built on `mealDays` (macro adherence and the rest, not just one) skips it; a `MAINTENANCE` day is projected against the maintenance target. No detector class changed. The Falat edition post omits its „A napi célod …" sentence on an unjudged day (`TeamEditionReads.unjudgedDay`). See [`fuel.md`](fuel.md) §2 "Kihagyás S3".

> **2026-10-06 — `mezo-lhqw7` (no character change).** The 1.1.0 changelog gained `weekly_review.went_well`/`watch_out` (proactive-owned, [`proactive.md`](proactive.md) weekly review); the character feature reads neither.

> **2026-09-30 — Kihagyás S2 (`mezo-q4xt2.2`).** No character-detector change; the 1.1.0 changelog folder gained the `recovery_period`/`recovery_day_release` migration (see [`train.md`](train.md) §2 "Kihagyás S2").

> **2026-11-21 — Boop B7 K3 (`mezo-r36n9.17`).** No character change. The migration that adds `KAPACITAS` to the `planned_skip` reason check (`202611251200_mezo-r36n9.17_planned_skip_kapacitas.sql`) lives in the shared `1.1.0` folder, so this doc's key_file shows it.

> **2026-09-29 — Kihagyás S1 (`mezo-q4xt2.1`).** No character-detector change — the new `planned_skip` table lives in the same `1.1.0` changelog folder as `character`'s own S1 migration, which is why this doc's key_file directory shows commits it doesn't otherwise concern (the table and its follow-up `idx_` index rename). See [`train.md`](train.md) "Kihagyás (S1)".

> **2026-09-29 — `mezo-mobji` (no character change).** The 1.1.0 changelog gained three train-owned `exercise` columns (`replaces_exercise_id`, `added_in_workout_id`, `saved_to_plan`, [`train.md` §4](train.md)); `CharacterSignalReads` resolves exercise names by id and keeps working for the new instance-scoped rows.

> **2026-09-28 — S8 chat memory (`mezo-d6ivw.12`).** The csapatfal reply's "Megjegyeztem" chip (`ReplyAfterlife`) now renders through the shared `MemoryChip` (`surface="csapatfal"`, [`insights.md`](insights.md)) with no visible change; `teamChatHooks.ts` only had a comment updated. The 1.1.0 changelog gained `ai_message.forgotten_memories` + `extraction_blocked` (companion-owned, [`companion.md`](companion.md)); nothing in the character feature reads them.

> **2026-09-28 — Check-in 2.0 detectors (`mezo-ck2`).** Seven new detectors over the new check-in items — `pain-map` (doki), `sleep-need` (szomnologus), `craving-trigger` and `food-digestion` (taplalkozo), `mood-text-calibration` (pszichologus), `motivation-follow-through` (drill), `soreness-recovery` (edzo) — and three changed ones: `people-mood-link` (reads `mood`, falls back to `mental`; new `connection` arm), `comfort-eating` (low mood = `mood <= 4 OR stress >= 7`, `mental` only as fallback; new direct craving arm), `self-calibration` (new rested × sleep-quality pair). The catalog is now **47** detectors (`DetektorokPage`). `DetectorInput.CheckinDayPoint` carries the new day means + `painRegions`; `CharacterSignalReads` fills them. §1 „Check-in 2.0 round". **Follow-up A (2026-09-28):** `CharacterDetector.checkInNeeds()` (default empty) lets a detector tell the check-in's question of the day which item it waits on and why — `craving-trigger` (sóvárgás), `food-digestion` (emésztés), `soreness-recovery` (izomláz), `pain-map` (fájdalom) declare one each; `DetectorCheckInNeedSource` (`@Order(2)`, character switch, per-key kill switches honoured like `DetectorRegistry`) serves them ([`me.md` §4](me.md)). Spec [`2026-09-27-checkin-2-design.md`](../superpowers/specs/2026-09-27-checkin-2-design.md) §3.4b–§3.7.

> One-line: a synthesis layer over everything mezo already remembers — a persisted,
> dimension-structured picture of *who Daniel is*, built by a visible team of 7 domain-expert
> personas + a Szkeptikus, chaired by Mezo. **Status: backend ✅ S1–S7 (schema/reads, detectors +
> nightly pass, weekly konzílium, bootstrap + monthly deep read, `[Karakter]` prompt block on
> all four narrative surfaces, claim feedback loop, widened bootstrap corpus, detector polish);
> FE: `/mezo/karakter` opens on **Üzenőfal**, with **Rólad** and **Csapat** as the other primary destinations. The social feed uses actual authors, stored reactions and persistent contextual replies. Evidence opens a GlassBox. **Hogyan működik?** retains run/source/detector detail; existing subpage URLs remain valid. See [ADR 0047](../decisions/0047-character-contextual-replies.md).
> **`mezo-1gim.15` round 1 ("Edzés & test") ✅ shipped**: eight new detectors
> (`rir-calibration`, `niggle-map`, `sport-interference`, `meso-adherence`,
> `progression-adherence`, `hr-recovery-trend`, `sleep-performance-chain`, `avoidance-pattern`)
> wired onto real gym/sport/run/sleep/meso domain reads, taking the catalog from 5 to 13
> detectors; `inventory.ts`'s round-1 checklist row is now gone, its data sources moved into
> `AdatforrasokPage`'s Bekötve segment. **Round 2 ("Fuel & ciklus") ✅ shipped**: seven more
> detectors (`comfort-eating`, `macro-adherence`, `hydration-consistency`,
> `protein-training-mismatch` — all `taplalkozo`; `late-eating-pattern` — `szomnologus`;
> `stack-skip-pattern` — `drill`; `med-cycle-covariance` — `doki`, ÉRZÉKENY) wired onto real
> meal/water/stack/check-in/medication-cycle domain reads, taking the catalog from 13 to 20
> detectors; round 2's four inventory rows are gone the same way round 1's were. **Round 3
> ("Psziché & viselkedés-meta") ✅ shipped**: twelve more detectors (`self-calibration`,
> `decision-profile`, `streak-break-response`, `needs-domain-imbalance` — all `pszichologus`,
> `self-calibration` ÉRZÉKENY; `promise-vs-delivery`, `decision-review-backlog`,
> `restart-pattern`, `retro-logging-ratio`, `checkin-latency`, `checkin-slot-drift` — all
> `drill`; `gratitude-focus` — `antropologus`; `night-activity` — `szomnologus`) wired onto real
> daily-intention/decision-journal/gratitude/Életjel/check-in/chat-timestamp domain reads, taking
> the catalog from 20 to 32 detectors; round 3's eight inventory rows (plus the round-4 preview's
> `Életjel-gyűrűk` row, pulled forward via `needs-domain-imbalance`) are gone the same way rounds
> 1–2's were. **Round 4 ("Kapcsolatok & AI-meta") ✅ shipped**: a new `META` dimension kind
> (`self-audit`, "A társ önvizsgálata", owned by the Szkeptikus via the new
> `CharacterExpertCatalog.SKEPTIC` record — see
> [ADR 0034](../decisions/0034-meta-dimension-companion-self-audit.md)) plus the last eight
> detectors — `people-mood-link`, `mention-context-shift`, `weekend-gap` (all `antropologus`),
> `chat-topic-shift` (`pszichologus`) — claims ABOUT DANIEL — and the four szkeptikus-owned,
> META-dimension detectors `knowledge-rejection-pattern` (ÉRZÉKENY), `prediction-calibration`,
> `quest-completion-calibration`, `experiment-outcome-ledger` — claims ABOUT THE SYSTEM — wired
> onto real people-mention/sleep-clock/chat-tool-call/Tudástár-decision/prediction/quest/
> experiment/challenge domain reads, taking the catalog from 32 to **40** detectors — the
> `MINDENT be` inventory (`INVENTORY_ROUNDS`) is now exhausted. See §3/§4/§9/§10's Gépterem
> subsections below.** Driving spec:
> [`docs/superpowers/specs/2026-08-27-user-character-dossier-design.md`](../superpowers/specs/2026-08-27-user-character-dossier-design.md)
> (bd epic `mezo-1gim`); the backend slice plans (`docs/superpowers/plans/2026-08-2*-character-slice*.md`,
> `2026-08-3*-character-slice*.md`), the FE slice plan
> (`docs/superpowers/plans/2026-09-01-character-slice8-fe.md`), the Gépterem slice plan
> (`docs/superpowers/plans/2026-09-01-character-slice9-gepterem.md`), the round-1 design spec
> (`docs/superpowers/specs/2026-08-31-character-round1-edzes-test-design.md`), the round-2
> design spec
> (`docs/superpowers/specs/2026-09-01-character-round2-fuel-ciklus-design.md`), the round-3
> design spec
> (`docs/superpowers/specs/2026-09-01-character-round3-psziche-viselkedes-design.md`), and the
> round-4 design spec
> (`docs/superpowers/specs/2026-09-01-character-round4-kapcsolatok-ai-meta-design.md`) are the
> point-in-time build record. **This doc reflects the code as it stands after `mezo-1gim.15`
> round 4's Task 9** (docs ship-prep) — `mezo-1gim.15` is now closed.

## 1. Summary

Mezo already remembers a lot — L1 episodic embeddings, confirmed knowledge facts, the
statistical pattern engine, life-event graph nodes, memoir, predictions, weekly review (all
[companion](companion.md)/[proactive](proactive.md)-owned). Karakter is the **synthesis layer**
on top: it doesn't add new raw signal, it turns existing signal into a structured, evolving
opinion about the user, dimension by dimension, claim by claim.

- **Dual consumer, equal rank** (spec §1): (a) the user — a future Én-tab surface where he
  watches the profile being built and gives feedback (not built yet, §9); (b) the AI — a
  deterministically rendered `[Karakter]` block injected into the companion chat prompt and all
  three proactive narrative generators (memoir, prediction, weekly review).
- **Structure**: 7 fixed CORE dimensions (seeded, never deleted) + **1 fixed META dimension**
  (`self-audit`, "A társ önvizsgálata", owned by the Szkeptikus — claims ABOUT THE SYSTEM:
  prediction calibration, quest calibration, fact-triage hit rate, experiment outcomes; round 4,
  `mezo-1gim.15`) + AI-opened CHAPTER dimensions (proposed by the weekly konzílium, survives the
  Szkeptikus, can later be retired by the monthly pass).
- **Built by a visible AI team**: 7 named domain-expert personas + a cross-cutting Szkeptikus
  (devil's advocate in the konzílium AND, since round 4, the observer/proposer of the META
  dimension) + Mezo as Integrátor/chair. **The konzílium's judgement round splits the question in
  two** (mezo-lghn): the Szkeptikus owns *is it true* — evidence sufficiency alone, graded
  `KEEP`/`WEAKEN`/`KILL` with a suggested confidence strength; Mezo owns *do we write it down, and
  how* — duplication against the existing dossier, contradiction with an existing claim, how far a
  confidence number may move, whether a claim belongs in a person's permanent dossier at all
  (the sensitive-claim question), and whether a topic earns its own chapter. The Szkeptikus
  deliberately sees no dossier block and no peers' cross-talk stances — its job is the proposal
  judged purely against its own evidence, and widening its input would re-merge the two roles the
  split exists to keep apart. (A proposal that moves an existing claim does name that one claim's
  current text and confidence word — a verdict on an unnamed move would be meaningless — but that
  is not the dossier: no other claim, no history, no user feedback.) IDENT-1 is preserved —
  experts do not start direct conversations; the user can now answer their work through contextual replies, evaluated by Mezo (feed, konzílium
  transcript).
- **Unit of truth**: the **claim** — confidence, evidence refs, a status
  (`ACTIVE`/`RETIRED`), a lifecycle. Dimension portrait prose is written FROM claims, never the
  other way around.
- **User feedback is claim-level** (`TALAL`/`NEM_IGAZ`/`PONTOSITOM`) and is itself fed back into
  the pipeline as a `character_observation` — the team has to reckon with being told it's wrong.

All seven backend slices (`mezo-1gim.1` schema+reads, `.3` detectors+nightly, `.5` weekly
konzílium, `.6` bootstrap+monthly, `.8` prompt block, `.10`/S6 claim feedback, `.11`/S7
consolidation — exact ids per the slice plans) are shipped. The detector catalog is still
**narrower than the spec's v1 wishlist** (§9) — spec §5 names ~22 detector keys (some as
variants of one bullet), and, after round 1 of `mezo-1gim.15` ("Edzés & test") landed eight more
(`rir-calibration`, `niggle-map`, `sport-interference`, `meso-adherence`,
`progression-adherence`, `hr-recovery-trend`, `sleep-performance-chain`, `avoidance-pattern`),
round 2 ("Fuel & ciklus") landed seven more (`comfort-eating`, `macro-adherence`,
`hydration-consistency`, `protein-training-mismatch`, `late-eating-pattern`,
`stack-skip-pattern`, `med-cycle-covariance`), and round 3 ("Psziché & viselkedés-meta") landed
twelve more still (`self-calibration`, `promise-vs-delivery`, `decision-profile`,
`decision-review-backlog`, `gratitude-focus`, `streak-break-response`, `restart-pattern`,
`retro-logging-ratio`, `night-activity`, `checkin-latency`, `checkin-slot-drift`,
`needs-domain-imbalance`), and round 4 ("Kapcsolatok & AI-meta") landed the last eight
(`people-mood-link`, `mention-context-shift`, `weekend-gap`, `chat-topic-shift`,
`knowledge-rejection-pattern`, `prediction-calibration`, `quest-completion-calibration`,
`experiment-outcome-ledger`), **40 of them were implemented** — the `MINDENT be` inventory is
exhausted; only the `weight-gap` variant remains (`mezo-1gim.12`). **Check-in 2.0 (`mezo-ck2`,
2026-09-28) added seven more — 47 in all** (see „Check-in 2.0 round" below). Round 4 reads seven more
sources — people mentions (context label), sleep bedtime/wakeup clocks, the assistant's executed
tool calls (+ conversation title as evidence), Tudástár fact decisions + pattern events,
predictions, quests, experiment/challenge outcomes — the last four through a second read
composer, `CharacterMetaReads`, nested into `TrendWindow.meta`. The `[Karakter]` block now
reaches all four narrative
surfaces (chat, memoir, prediction, weekly review) and the bootstrap evidence corpus now matches
the spec's full source list (daily summaries, patterns, facts, weekly reviews, journal entries,
life events). The round-1 detectors read gym/sport/run/sleep/meso domain data over the standard
14-day window, except `hr-recovery-trend`, which reads an additional 8-week run-log window for
its HR-recovery trend band; all eight are **stateless per-call gates** — no detector persists
its own prior-fired state, so a detector that only fires "on change" (`hr-recovery-trend`'s
band-change rule) recomputes yesterday's band from the same domain reads every time rather than
reading back its own last signal. The round-2 detectors read meal/water/stack/check-in/
medication-cycle domain data over a single **8-week raw series** (`TrendWindow`, one record per
day, no separate 14-day copy for these sources) because every one of them evaluates its own
state twice — as of the observed day and as of the day before — and each evaluation needs a full
trailing 14-day window; see §9 for why the state-change gate, not the "new data today" gate, is
round 2's primary overfiring protection. Round 3 reads seven more sources — daily intentions
(focus/reflection), the decision journal, gratitude entries, Életjel (`NeedsDayEntity`) days,
check-in slot rows, the user's own chat timestamps, and the logging-latency series (the
"day this is about" vs "day it was written" pair, gathered across eleven sources) — and pushes
the state-change-gate idiom
further still: seven of its twelve detectors carry **no** new-data pre-filter at all, because for
them absence IS the signal (see §9's round-3 gate rule).

### Check-in 2.0 round (`mezo-ck2`, 2026-09-28)

Inputs: `DetectorInput.CheckinDayPoint` gained the day means of `mood, rested, soreness,
painIntensity, motivation, hunger, craving, digestion, connection, dayRating` (null when nobody
answered that day — never „közepes") plus `painRegions` (distinct `PainRegion`s of the day);
`CheckinSlotPoint` gained the row's own `motivation`/`digestion` (slot-level answers);
`GymDay.sessionType` and `MealPoint.itemNames` were added for the soreness and digestion
groupings. All filled by `CharacterSignalReads` (`CharacterSignalReadsIT`). Every new detector is
a switch-gated `@Component`, uses the 8-week series and the state-change gate, and carries the
**Whoop guard** (no finding until ≥ 5 answers per compared group, or the detector's own `MIN_*`).

| Key | Expert | What it finds (guards) |
|---|---|---|
| `pain-map` | doki | a self-reported pain region on ≥ 3 distinct days of the trailing window; adds one clear-cut context (gym day / day after, weekday vs weekend) — the self-reported twin of `niggle-map` |
| `sleep-need` | szomnologus | the personal sleep need: 30-min duration buckets of the night before vs morning `rested`; ≥ 14 paired nights, ≥ 5 per bucket, a real spread and a longer bucket above the plateau; salience rises when it suggests updating the sleep goal (never writes it) |
| `craving-trigger` | taplalkozo | which prior factor (short sleep, previous-day high stress, previous-day low protein vs target) precedes strong-craving days (`craving >= 7`), ≥ 5 days per group |
| `food-digestion` | taplalkozo | which ingredient / NOVA class recurs in the 1–5 h before a low digestion answer (`<= 4`), ≥ 5 low and ≥ 5 OK paired answers; **the disclaimer was softened 2026-11-13 (Boop B4, `mezo-r36n9.14`)**: the signal's closing clause is now „Együttjárás a saját adataidban, nem orvosi diagnózis” (it used to say „nem ételintolerancia-diagnózis”), because the owner can now record a known sensitivity himself and the coach may name it — the detector still only reports a co-occurrence in his own data, never a cause, and the wording must not read as either a diagnosis or a denial of one. Paired with the meal coach's prompt rule in [`_platform-language.md`](_platform-language.md) (the coach never attributes a complaint to a sensitivity). |
| `mood-text-calibration` | pszichologus | check-in `mood` vs the journal/chat `text_signal.mood` (1–5 rescaled to 1–10), ≥ 8 paired days; agreement band + direction |
| `motivation-follow-through` | drill | morning motivation vs done/planned (planned gym day + habits), ≥ 5 low- and ≥ 5 high-motivation days |
| `soreness-recovery` | edzo | per session type, days until soreness returns to the user's own baseline, ≥ 5 episodes per type |

Changed: `people-mood-link` (mood with `mental` fallback + a `connection` arm under the Whoop
guard), `comfort-eating` (low mood `mood <= 4 OR stress >= 7`, `mental <= 4` only for days with no
mood; direct craving arm = NOVA-4 share on `craving >= 7` days), `self-calibration` (third pair:
`rested` × the night's `sleep_log.quality`, ≥ 5 days each side). Tests:
`detector/CheckinTwoDetectorTest` (positive / negative / small-n per detector). The Gépterem
`DetektorokPage` lists all 47 with their new lines.

### Social navigation and contextual replies (mezo-njcgs)

The primary reading order is Üzenőfal → a post's evidence/conversation → optional personal reply → processing outcome → Rólad. The user cannot create a new post. Feed cards retain real author identity (including **Te** for self-report), show stored conference peer reactions only when their claim matches, and offer **Miből látszik?** through `CharacterEvidenceSheet`. The interface uses the menu’s original Boop avatar family (five hues shared across nine role-marked personas) and theme-aware Clay/Mozaik materials, with reduced-motion-aware transitions. A single editorial evening scene (the esti kiadás moved this from morning to 21:00, csapatfal H1 — see [ADR 0052](../decisions/0052-esti-kiadas.md)) previews an actual post and links to that same conversation; it does not create a second list of invented highlights. Technical history and archived councils remain available.

`CharacterReplyThread` persists replies through `useCharacterReplies`; failed saves retain both the draft and idempotency key. Saved/processing replies poll while mounted. Failed or stalled processing can retry the saved reply. Updated/withdrawn outcomes earn the **Közösen pontosítva** marker; unchanged or clarification outcomes do not claim a profile change. `Pontosítom` on claims uses this same durable flow; **Talál** and **Nem igaz** retain the existing feedback endpoint.

Reply sources are `OBSERVATION`, `CLAIM`, `CONFERENCE_CHANGE`, or `CONFERENCE_ITEM` with owner-resolved source ID and index. `POST /api/character/replies` records an immutable context snapshot, a user-authored observation and client request ID before dispatching processing. Contextual-reply observations remain knowledge inputs but are excluded from the top-level feed, so replies stay in their original thread. `GET /api/character/replies` returns the owned thread; `POST /api/character/replies/{replyId}/retry` reuses the same reply. Status is `SAVED`, `PROCESSING`, `FAILED`, `NEEDS_CLARIFICATION` or `COMPLETED`; outcome is separately `UPDATED`, `WITHDRAWN`, `UNCHANGED` or `NEEDS_CLARIFICATION`.

Two relevant experts can answer a saved reply before Mezo evaluates the original topic with the original expert’s domain context and earlier thread history. Their validated comments persist on the reply and appear between the user’s message and the final outcome; older replies have no fabricated discussion. The processing lease prevents stale workers from committing twice. Claim lifecycle and portrait changes are committed together with the reasoned outcome. Self-report reaches character prompts and the existing memory projection, independently of evaluation success; it is explicitly attributed rather than treated as a measured fact. No reply writes underlying health logs or plans. AI unavailability retains the saved reply and exposes failure/retry honestly. A recovery job revisits saved or expired processing rows every 60 seconds through `UserFanOut`; failed replies require an explicit retry. `mezo.character.reply.lease-seconds` defaults to 300 and `history-limit` to 20. Same-source replies process in order and inherit any claim created by an earlier reply. Weekly lifecycle writes and immediate feedback refresh locked claims, while portrait writes serialize by dimension to preserve concurrent corrections.

### Daily council, evidence tools and reversible profile changes (mezo-zwy6v)

An optional dated owner request (`mezo.character.council.owner-run-date`, mezo-ntl60)
starts today's council on application readiness before the normal opening time. It requires
an eligible owner, successful prior nightly input and no existing edition for today.
It uses the same quota, pause, lease and publication path. The evening edition stays scheduled.

The daily council publishes `DAILY` conferences into the same social feed. Each persisted proposal
is addressed by `CONFERENCE_ITEM` + conference UUID + original item index, so even rejected
proposals retain their actual discussion and reply target. The UI loads that conference rather
than attaching the latest meeting’s comments to unrelated posts. Failed loading exposes retry.

`CharacterCouncilProcessing` persists an owner/day lease and processing token; only its current
worker can publish. Model work precedes the publication transaction. `CharacterCouncilService`
checks claim versions and unconsumed inputs before atomically storing discussion, profile writes
and consumption. The owned `GET /api/character/council` distinguishes waiting, processing,
completed, quiet and failed. A quiet edition requires successful (`character_run.status=SUCCESS`) nightly input and either no
pending evidence or a valid, complete expert review with no proposed change. The latter stores
its transcript and consumes the checked inputs so they do not replay indefinitely. Invalid/failed observations persist FAILED with failure count; valid empty
model output is distinct. Fifteen-minute prerequisite retries stop after three failed attempts.
Historical run rows are UNKNOWN until a fresh successful evaluation. Weekly synthesis reads the
week’s stored daily discussions/outcomes as prior interpretation alongside unconsumed evidence;
repetition is never labelled new independent data.

`KonziliumCrossTalkRound` invites relevant experts across dimensions, retains recipient, round
and participation reason, and permits author responses. Defaults cap debate at three rounds,
four participants and six calls. Daily, weekly, monthly, bootstrap and contextual replies share
the evidence-tool catalogue: owned personal records and deterministic period comparison for
recorded sleep and completed gym sessions. Comparison includes inclusive windows, measured
coverage and source fingerprints; missing logs are unknown, not proof of inactivity. Successful
tool names accompany comments; raw tool responses remain transient. Eight tool calls bound a session; personal-record retrieval caps registered references at 24, while period comparison bounds its source rows by the configured date window. The chair uses the smart tier for sensitive, challenged or substantial
revision work; ordinary agreement follows the cheaper route and existing central budget controls.
`CharacterCouncilBudget` additionally charges each tagged call and conservative tool continuation:
14 units/4 smart calls per cycle, 90 autonomous and 120 total per user/Budapest day, leaving 30
units reserved for user replies. Reservations persist across failures and profile rollbacks;
32-day counter retention bounds storage. Debate reserves closing capacity; unavailable portrait
capacity falls back to a literal excerpt of current active claims, saved through the normal portrait revision path. Daily profile mutations and undo invalidate stale portraits until synthesis refreshes them.

`ClaimLifecycle` implements `NEW`, `UP`, `DOWN`, `RETIRE`, `REVISE` and `MOVE`. UP/DOWN outcome
text stays equal to the persisted claim; REVISE changes text and optional observation/validity
periods; MOVE changes the real dimension. NEW deduplicates normalized text in the same dimension
and observation window. Explicit self-report attribution survives revision. Inclusive validity
bounds exclude future/expired claims from the prompt; a potentially outdated portrait cannot
mask the filtered claims. Omitting dates preserves known bounds.

Owner-scoped transaction advisory locks serialize all profile mutation entrypoints before row
locks; the daily publisher additionally validates the pre-model active-claim ID/version snapshot.
Actual applied outcomes bind newly created claim IDs back to proposal indices, so a subsequent
reply targets the saved claim. A uniquely matching legacy outcome can provide the same binding;
ambiguous or foreign references remain unbound.

Every actual lifecycle/reply mutation records a complete before/after `character_claim_revision`.
The revision GlassBox shows text, confidence, status, chapter and period differences, including
changes with identical text. `GET /claims/{id}/revisions` lists owned history and
`POST /revisions/{id}/undo` compensates only an unchanged latest snapshot (409 on conflict).
Undo is idempotent, restores all recorded fields and invalidates affected portraits; undoing a
creation retires it. Its exact text/dimension/observation window is blocked from automatic recreation. No profile action writes a workout, routine or goal.

`CharacterFollowupService` stores questions and hypotheses in the conference's typed `followups`
JSONB, tied to the original proposal index. The feed shows the question, required evidence and
next check date. Due items accompany the next daily discussion; a successful revisit links its
new conference. Without fresh pending input, the same item remains WAITING and is rescheduled,
never automatically refuted. A completed contextual answer closes that post's QUESTION items;
HYPOTHESIS items remain for evidence review. Defaults are three due items, a three-day recheck
and a thirty-day maximum horizon. `ConferenceResponse.followups` exposes this owned state.

**No gap without a habit (`mezo-r36n9.378`, 2026-12-11).** Three false "something is missing" sources:
- `logging-gap` and `journal-silence` fired for accounts that never logged anything. Both now need earlier
  activity in the 8-week trend window (a meal; a journal entry or check-in).
- `DetectorInput.mealDates` was derived from the judged `mealDays`, so a kímélő-mód day with logged meals
  looked unlogged. It now comes from the raw meal read.
- `stack-skip-pattern` scored every day without a `supplement_intake` row as a skip. Only days with at least
  one tick exist in `StackContext.days` and only those are judged; on such a day a protocol item eaten as a
  meal line counts as taken. Trade-off: a day on which nothing was ticked is never reported as skipped.
Claims already published from the false signals are not rewritten; `StaleClaimReview` and owner feedback age them.

**Premium gate, fresh window and claim ageing (`mezo-r36n9.344`, 2026-12-10).** Prod showed 34 of
36 conferences empty: most runs were on near-empty accounts, the owner's nights died in the
skeptic round (fixed in `.323`), the queue debated month-old observations, and claims never aged.
- `app_user.premium` (default false; Liquibase set it for role `OWNER`). The observation, daily
  council, weekly and monthly jobs fan out with `UserFanOut.forEachPremiumUser`; other accounts
  get no nightly council AI work.
- `findPending` reads only the last `mezo.character.council.fresh-days` (14) days, newest first.
  Older unconsumed observations stay behind for good (an observation whose expert proposed
  nothing in a non-empty discussion is never consumed, so oldest-first built a backlog).
- `JournalSilenceDetector` counts a day with a Boop check-in as not silent (journal entries
  stopped when the check-in replaced them; the detector kept saying "you stopped logging").
- `StaleClaimReview`: each night up to `stale-claims-per-night` (2) ACTIVE claims whose
  `coalesce(reviewed_at, updated_at)` is older than `stale-claim-days` (60) go to the expert of
  their chapter (else the proposer, else Drill) as supplemental evidence, also on a night with no
  new observation. The normal pipeline keeps, lowers, revises or retires them; after publish
  `character_claim.reviewed_at` is stamped by a native update that leaves `updated_at` alone
  (the publish guard compares it). `reviewed_at` is deliberately not mapped on the entity.
  Only claims an expert actually answered (its id in a returned turn's `refIds`) are stamped, inside
  the publish transaction, so a failed expert call or a lost lease leaves them due.
- The esti kiadás (`TeamEditionService.run`) is called from the council job's loop, so it is
  premium-only too; Boop does not show it, and without a council it has nothing new to publish.

### Esti kiadás (csapatfal H1, `mezo-a9bo7.12`, [ADR 0052](../decisions/0052-esti-kiadas.md))

The daily council moved from morning to **21:00** (Europe/Budapest, `mezo.character.council.ready-at`)
and now feeds a second, wider publication step: `TeamEditionService.run`, invoked by
`CharacterCouncilJob` in its own `try` right after `council.run`, independent of whether that run
was quiet or failed. Idempotent per `(created_by, day)` — a second call for a day with an existing
`team_edition` row returns immediately; `uq_team_edition_day` makes a concurrent race a no-op, not
an error, and the next `*/15` tick retries any real failure until 23:45.
The edition **waits for today's council to settle** (`mezo-a9bo7.17`): it is only attempted once the
`character_council_edition` row is `COMPLETED`/`QUIET`, or a non-`PROCESSING` row has used up
`max-attempts`, or the nightly observation input for the day failed for good. Otherwise a quietly
failed first council run would let the 21:00 edition publish without the konzílium threads, and the
successful retry could never join it (one edition per day). From `mezo.character.council.edition-deadline`
(**23:30**) the edition publishes regardless, so a stuck council never costs the day its edition.

- **Jelöltgyűjtés** (`EditionCandidateCollector`, read-only, no LLM call): one `EditionCandidate`
  per source — a proposed pattern (`kerdes`, waiting), a freshly confirmed pattern
  (`megfigyeles`), a monitored pair with `5 ≤ n < minN` ("gyűlik", `sejtes`), a resolved
  prediction (`elorejelzes`), an active experiment on its day-1/half/last milestone (`kiserlet`),
  and every thread of the day's `DAILY` conference (`konzilium`, its lead expert as the character,
  `claimChange=true` when the outcome touched the thread's dimension). Metric domains route
  through `TeamCharacter.forMetricDomain`; the proactive generators' own `sleep_avg` /
  `training_volume` / `weight_trend` metric keys are mapped explicitly
  (`EditionCandidateCollector.GENERATOR_METRIC_DOMAIN`) since they are not `MetricKey` wire keys.
  A pattern's `changedAt` (freshness + the 7-day repeat ban's "changed since shown") is its
  lifecycle moment, never `lastDetectedAt` (`mezo-a9bo7.18`): the newest `confirmed` pattern event
  for a confirmed row (its `lastDetectedAt` freezes at confirmation), the birth or newest `revised`
  event for a proposed one (its `lastDetectedAt` moves nightly, which reposted it daily as the
  rank-1 poster). `lastDetectedAt` is only the fallback for event-less legacy rows.
- **Falat és Derű napi műsora (H5, `mezo-a9bo7.16`):** two more sources, both read through
  `TeamEditionReads` (character → meal/nutrition/train/biometrics repositories and read-only
  services; `MealCoachService` is NOT used — it calls an LLM).
  - **Falat — `ertekeles`** (`sourceKind=fuel_day`, `sourceId=<day>`, route `/fuel`): 0 meals on
    the day → no candidate. Otherwise up to three data-built sentences, each only when its data
    exists: *the plate* — `"Eddig ma %d étkezésed van, átlagosan %d pontos."` (meal count + the
    HALF_UP-rounded mean of the non-null `MealEntity.score`s — stored on a 0..1 scale, spoken ×100 like the Fuel screen; skipped when no meal is scored);
    *the goal* — `"A napi célod %d kcal, eddig %d kcal ment be."` (`FuelDayService.dailyTargets`
    `.kcal()` vs. the day's Σ item kcal via the canonical `MealMapper.contribution`, read as
    `EditionMeal(loggedAt, score, kcal)` from the fetch-join day finder); *training* —
    `"Ma volt edzésed (<labels>)."` when a `WorkoutWindowQueryService.Window` is `done`, else
    `"Ma <labels> edzés van betervezve."` for a scheduled one (labels omitted when null).
    `facts` = the sentences' numbers as strings; `changedAt` = the latest `loggedAt`.
  - **Derű — `keres`** (`sourceKind=checkin_coverage`, `sourceId=<day>`, route `/nap/checkin`):
    `TeamEditionReads.checkinDays(day-13, day)` counts DISTINCT check-in dates (several check-ins
    on one day count once); `< 8` → `"14 napból %d napról tudom, hogy vagy. Egy rövid bejelentkezés
    ma este sokat segítene."`, `facts=["14","<days>"]`. `changedAt=null`: the request is not a
    source change, so it gets no freshness bonus and, as a filler, ranks behind the `sejtes`
    "gyűlik" candidates. **Weekly once:** `TeamEditionService.run` drops the Derű request before
    selection when any edition of the previous 6 days (day-6..day-1) carried a `deru`/`keres` post.
  - **Mezo — `ertekeles`** (`sourceKind=team_chat_day`, `sourceId=<day>`, route
    `/mezo/elo?d=<day>`; Act III Task 15, mezo-a9bo7.25): the day's team-chat recap. Reads
    `TeamEditionReads.teamChatThreads` → `TeamChatReads.threadsTouchedOn`, which returns
    `DayThreads(from, to, threads)` — the ügyek whose `opened_at` OR `closed_at` falls in the local
    day (`TeamChatProperties.zone`) AND that `[from, to)` window, so the collector classifies with
    the very window the rows were fetched with (via `ObjectProvider` — empty when
    `mezo.feature.team-chat.enabled=false`). Counted (n) = opened that day OR RESOLVED that day; an
    ügy whose only touch is its EXPIRED closure does not count. r = RESOLVED with `closed_at` that
    day, o = still OPEN at run time. Invariant `n == r + o` is enforced: on violation (e.g. opened
    and already EXPIRED the same day) the candidate is skipped with a `log.warn` — the post's numbers
    are never wrong. None counted → no candidate. Otherwise
    `"Ma %d ügyön dolgoztunk: <FlagCatalog labels, distinct>. %d rendeződött, %d nyitva maradt."`,
    `facts=[n, r, o]`; `changedAt` = the latest open/close instant inside the window.
- **Hatás-meglátás — `megfigyeles`, source `effect`** (Emlékezet S5, `mezo-d6ivw.5`,
  `EditionCandidateCollector.effectCandidate`): reads `TeamEditionReads.gatedEffects(owner)` — a
  thin pass-through to companion's `EffectLinkService.gatedEffects` ([`companion.md`](companion.md)
  §3, an `ObjectProvider` since `REFLECTION_SWITCH` is a narrower gate than this facade's own
  CHARACTER+COMPANION pair, `List.of()` when absent) — and takes the **single strongest** row
  (`gatedEffects` is already strongest-first; no per-subject enumeration). Body is code-authored, not
  model-rewritten for this genre: `"<subjectLabel> és a <metricLabel>: az ilyen napokon általában
  magasabb/alacsonyabb (<strengthBand> együttjárás, <subjectDays> nap — együttjárás, nem
  ok-okozat)."` — the same hedge discipline `ProactiveMemoryBlock`'s apropó block enforces via a
  model instruction ([`proactive.md`](proactive.md) §3 "The apropó matcher" — same underlying data,
  the two consumers never import each other), baked directly into the candidate text here instead.
  Character is hardcoded `TeamCharacter.DERU` (not derived from the subject/metric domain); title
  `"Együttjárás"`; route `/me/people/<personId>` for a person subject, else `/nap/mezo`. No
  `EditionCandidate.facts`/`refs` (empty lists) — the number-guard check therefore has nothing to
  verify against for this source, which is fine because this candidate is never voice-rewritten by
  an LLM (see Tény-őr below — the guard runs on every candidate regardless of source, but an
  unmodified record body trivially passes it). Repeat suppression is `EditionSelector`'s existing
  7-day-repeat-ban + per-source-key cap — no dedicated state of its own.
- **Válogatás** (`EditionSelector`, pure function): scores waiting > claim-change > kísérlet >
  előrejelzés > értékelés > megfigyelés > konzílium > kérdés > sejtés > kérés, freshness bonus
  since the last edition; caps at **2 posts/character**, **1 post/source record**; a **7-day
  repeat ban** unless the source's `changedAt` is after its last showing; **3–6 posts**, filler
  genres (`sejtes`/`keres`) only top up when the main candidates fall short of 3; a silent day
  (no candidates at all) publishes a `QUIET` edition with zero posts, never a fabricated one.
- **Publish** (`TeamEditionService.publish`, `@Transactional`, self-injected so
  `uq_team_edition_day` conflicts surface to the caller's try/catch): one `team_edition` row +
  ranked `team_edition_post` rows, then a `character_run` row with `kind='EDITION'`
  (`CharacterRunLog.record`).
- **Hang (H3, `mezo-a9bo7.14`):** `EditionVoiceWriter.write` rewrites the ranked candidates in the
  characters' own voices from **one** LLM call per edition (`character_edition` slug — on the
  `throttled-features` list; `CSAPATFAL-ESTI-KIADAS` marker as the prompt's first line, mirrored
  literally in `FakeCompanionLlm`). The characters' registry (`TeamCharacter`) carries the voice
  data the prompt needs: display name, area, own emoji set (base code points, no U+FE0F) and a
  one-sentence voice rule per character, condensed from the hangkönyv
  (`docs/features/insights.md` §2.0a). The call rides `CharacterCouncilBudget.run` but is made
  **after** `council.run` returns, so it opens its OWN cycle and never eats the council's calls.
- **Tény-őr:** `EditionVoiceGuard.check` (pure) qualifies every post — every number in the body
  must appear in the candidate's `facts[]`/`recordText` (decimal comma normalised to a dot), 2–4
  sentences (a part with no letter or digit, such as a closing emoji, does not count), emoji only from the character's own set (none for the Szkeptikus), and no jargon
  (`intake`, `korreláció`, `p-érték`, `±`, `baseline`, …; "deficit" deliberately excluded). A model
  title rides the same content rules without the sentence count (`checkTitle`). Any failure — a
  rejected post, an unparseable answer, an LLM error, an exhausted budget — falls that post (or the
  whole edition) back to `voiced=false` + the record's own text. The writer NEVER throws and always
  returns exactly one `VoicedText` per candidate, so the edition is published either way (ADR 0049:
  dry beats invented).
- **Vendég-sorok (H4, `mezo-a9bo7.15`):** a post can carry up to **2 guest lines** — two
  characters talking. The collector plants `GuestSeed(character, fallbackText)`s on the candidate
  (`EditionCandidate.guests`, capped at `MAX_GUESTS=2`): a **konzílium thread** seeds the first peer
  reaction of its lead item whose `forPersona` character is postable and differs from the lead
  (fallback = that reaction's `argument`), plus the **Szkeptikus** when the skeptic round gave a
  verdict (fallback = its `argument`; a blank argument keeps the seed with a null fallback); a
  **two-domain pattern / gathering pair** seeds the B-side `forMetricDomain` character when it
  differs from the A-side host (null fallback — nothing to quote). Predictions and experiments get
  none. The writer lists the seeds as a `vendégek: <name>; <name>` line in the post block; the answer
  contract grows an optional `"guests":[{"character":"<TeamCharacter key>","body":"…"}]`. Per seed,
  in seed order: the model's line for that character wins if it passes `EditionVoiceGuard.checkGuest`
  (the same number/emoji/jargon rules against the CANDIDATE's facts + record text, but **1–2
  sentences**) → `voiced=true`; otherwise the non-blank fallback text with `voiced=false`; otherwise
  the guest is dropped. Lines for characters not seeded are ignored, and a guest line never affects
  the post (nor vice versa). The whole-call fallback (LLM error / unparseable / empty) still carries
  the fallback guests. `publish` writes them to `team_edition_post.guests`
  (`EditionGuestsEnvelope.Guest(characterKey, body, voiced)`). The fake answers
  `FakeCompanionLlm.EDITION_GUEST_BODY` per listed guest, mapping display names back to keys with a
  literal `TeamCharacter` mirror (companion must not import character).
- **Switch:** `mezo.feature.team-edition.enabled` (default `true`) gates the `TeamEditionService`
  bean on top of the character + companion switches; off ⇒ the council still runs its
  dossier-decision role, just without the edition step. `EditionCandidateCollector` is gated by
  the character + companion switches ONLY (no `TEAM_EDITION_SWITCH`) — it collects read-only, so
  there is nothing edition-specific to turn off in it independently of its caller.
- **Surface:** `GET /api/character/edition?from=&to=` (62-day range cap, same shape as `/runs`) and
  the `EDITION` row in Gépterem Futások; since H2 (`mezo-a9bo7.13`) the csapat-üzenőfal itself shows
  the edition on its day (`docs/features/insights.md` §3).
- **Értesítés (H2, `mezo-a9bo7.13`):** after a PUBLISHED edition with at least one post, `run` emits
  ONE `team_edition` notification („Megjött az esti kiadás” · „N bejegyzés a csapattól” · `/mezo`,
  dedup key `team_edition:<day>`, refId = the edition). A `QUIET` evening notifies nothing, and the
  idempotent re-runs cannot produce a second row. It rides the `pattern` push family — the
  `observation_new` precedent ([_platform-notifications.md](_platform-notifications.md)).

### Csapat-chat (all-day team chat, Csapatfal Act III `mezo-a9bo7.21`–`.23`, spec `docs/superpowers/specs/2026-09-26-csapat-elo-beszelgetes-design.md` §5)

The engine behind the day's "ügy" (case/thread) model — package
`service/chat/` — retires the old single daily advice card
(`mezo.proactive.advice-card.enabled=false`, see [proactive.md](proactive.md)): a raised
`companion.flags` rule now opens a live, all-day thread owned by one of the five characters
instead of writing one advice message, and its clear resolves that same thread. The **evening
recap** of the day's ügyek (`team_chat_day` esti kiadás candidate) is already documented above,
in Mezo's own bullet — this subsection is the chat engine itself.

- **Ügy lifecycle (`TeamChatService`, `TeamChatThreadEntity`):** `OPEN` → `RESOLVED` (a clear, or —
  since S7 (`mezo-d6ivw.7`) — a code-decided close on a reply, below) or `EXPIRED` (still `OPEN`
  after `expireAfterDays`, a nightly sweep). A `RESOLVED` close carries `closeReason`
  (`DATA`/`REPLY`/`EXCUSED`, max 8 chars) and `closeNote` (max 60 chars, truncated); a clear from
  data still writes the `RESOLVE` line as before, but a reply-close writes no separate line kind —
  the `KIND_REPLY` line answers, and `closeReason`/`closeNote`/`closedAt` are set directly on the
  thread row (`TeamChatReplyService.close`). `open(userId, flagKey, at)` no-ops when the flag has no
  owner (`all_healthy`), an ügy for that flag is already `OPEN`, the supplied time is inside quiet
  hours, the day's line cap is reached (below — the thread itself is never created in that case,
  not just its line), or `InterventionService.pick` finds no eligible
  library entry; otherwise it persists the thread (`ownerCharacter`, `guestCharacter`,
  `adviceKey`, the offered `actions[]` from `AdviceActionCatalog`) and writes the `OPEN` line (+
  optional `GUEST`/`SKEPTIC` lines, below). `resolve(userId, flagKey, evidence, at)` flips the one
  `OPEN` thread for that flag to `RESOLVED` and writes a `RESOLVE` line — unless the line cap is
  reached, in which case the status flip still happens (a cleared rule must never linger open)
  but the line itself is dropped. `expire(now)` (`TeamChatExpiryJob`, daily `expiry-cron`) closes
  every thread still `OPEN` past `expireAfterDays` as `EXPIRED` — one global age-cutoff query
  (row-locked, `TeamChatThreadRepository.lockStaleOpen`, `mezo-d6ivw.11`: a reply-close holding an
  ügy's lock wins and the sweep then no longer sees it as `OPEN`), no
  per-user fan-out.
- **Owner map (`TeamChatCast`, spec §5.2):** an explicit `Map<FlagKey, TeamCharacter>` — NOT
  `TeamCharacter.forMetricDomain`, since `FlagCatalog` domains (`training` etc.) are not the same
  keys — covering all 15 flags that have an owner (Szunya: `sleep_debt`, `ignored_nudge`; Falat:
  `late_eating`, `energy_dip_meal_timing`, `protocol_lapse`, `meal_rhythm_drift`; Mocor:
  `load_fuel_mismatch`, `joint_overuse`, `missed_workouts`; Derű: `rapid_weight_loss`,
  `acute_bad_day`, `sustained_stress`, `recovery_needed`; Mezo: `momentum_at_risk`,
  `logging_gap`); `all_healthy` (the 16th `FlagKey`) is deliberately unmapped — it never opens an
  ügy. A separate `GUEST` map seeds cross-talk on 6 of those flags (e.g. `late_eating` →
  guest Szunya, `momentum_at_risk` → guest Mocor) — the same "a second character reacts" idea as
  the esti kiadás's own guest lines, but keyed by flag rather than by candidate shape.
- **Events:** the existing `FlagRaisedEvent` opens an ügy outside quiet hours; a raise during
  22:00–07:00 is persisted but its ügy waits until 07:00. The `FlagClearedEvent`
  (`userId, flagKey, ClearEvidence, at` — published by `FlagTraceWriter` inside the same
  transaction as the trace row, whenever a rule's trace transitions TO `clear`, from any previous
  state) resolves one. `TeamChatEventListener` wires both — `AFTER_COMMIT` + `@Async`, the
  `InterventionEventListener` template: a chat failure is only ever a `log.warn`, never something
  that can delay or break the check-in save that triggered the flag evaluation.
- **API (`TeamChatService`):** `open(userId, flagKey, at)` (pushes) / the `allowPush=false`
  overload (silent, catch-up only); `resolve(userId, flagKey, evidence, at)`; `expire(now)`
  (returns the count expired); `catchUp(now)` / `catchUpUser` / `catchUpMissedOpens` /
  `catchUpMissedResolves` (below); `reply(userId, threadId, text)` — a `USER` line on the caller's
  own ügy, 1–1000 chars; the line by itself never resolves anything, but it triggers the async S7
  reply pipeline below, which *can* close the ügy once the owner's answer is voiced and concrete
  (never on the raw USER line, never on a template fallback); `apply(userId, threadId, actionKey)` — applies
  one offered action exactly once via `AdviceApplyService.applyPort` (409 if not offered, 409 if a
  *different* action was already applied, idempotent no-op on the same one again, row-locked via
  `TeamChatThreadRepository.lockOwned` to serialize a concurrent double-tap).
- **Push policy (`TeamChatPushPolicy.shouldPush`, spec §5.5), pure static, not a bean:** the
  first push of the day always fires; at `maxPushesPerDay` (`TeamChatProperties`, default **2**)
  no more push that day; a push between those two only when the candidate ügy's flag key
  `AdvicePriority.outranks` **every** flag key already pushed today (the user's local day,
  `TeamChatProperties.zone`) — one weak candidate cannot sneak a second push in behind a strong
  first one. `TeamChatService.decidePush` is the only caller, invoked from `open` alone —
  `resolve` never pushes (a resolution is good news, not urgent). **Final review
  (`mezo-a9bo7.25`):** `open` is deliberately NOT transactional — `openThread` commits the ügy
  and its lines in its own transaction, then `decidePush` runs in a second, short
  `REQUIRES_NEW` one under a per-user advisory lock
  (`TeamChatThreadRepository.lockPushBudget`, `pg_advisory_xact_lock(hashtext('team_chat_push:'||userId))`),
  re-reads today's pushed ügyek and only then applies the policy — parallel raises from one
  evaluation can never both read "nothing pushed yet" (pinned by
  `TeamChatServiceIT.parallelOpens_neverExceedThePushPolicy`, which fails without the lock), and
  a push can never outlive a rolled-back ügy. Before the budget, a library entry with
  `channel: feed` never pushes (`AdvicePick.pushAllowed()`). An overnight raise is not opened or
  pushed until `mezo.character.team-chat.quiet-hours` ends; a still-raised flag is opened
  with the morning publication timestamp and then follows the ordinary daily push budget.
- **Budget & safety caps (`TeamChatProperties`, `mezo.character.team-chat.*`):**
  `zone: Europe/Budapest` (the day boundary for the line cap and the push budget);
  `expire-after-days: 7`; `daily-line-cap: 12` (character lines of any kind per user per local
  day — the hard safety backstop, separate from the LLM spend cap: hitting it drops lines/whole
  opens rather than ever exceeding it); `max-pushes-per-day: 2`; `monthly-usd-cap: 1.00` — the
  `team_chat` LLM feature's own 30-day spend ceiling (`TeamChatBudget.hasRoom`, checked **before**
  every `TeamChatVoiceWriter` call, independent of `CharacterCouncilBudget`; `team_chat` sits on
  the `throttled-features` list, [application.yml](../../backend/src/main/resources/application.yml)) —
  over the cap every line falls back to the honest template text (`voiced=false`); `expiry-cron`
  (`"0 10 4 * * *"`, 04:10 daily), `catchup-cron` (`"0 20 * * * *"`, hourly at :20), and
  `morning-release-cron` (`"0 0 7 * * *"`, 07:00 daily).
- **Voice (`TeamChatVoiceWriter`, spec §5.3–5.4):** ONE guarded LLM call per `OPEN`/`RESOLVE`
  event writes the owner's line, the guest's line and — only on an `OPEN` whose raise's own frozen
  payload shows a genuine coverage gap (`skepticGap`: under-logged nights for `sleep_debt`,
  under-logged kcal/sleep days for `load_fuel_mismatch`, under-counted weigh-ins for
  `rapid_weight_loss` — never `recovery_needed`, whose rule only fires when everything it needs
  was observed) — one dry Szkeptikus line. Owner-first: an owner line the fact/emoji/jargon guard
  (`EditionVoiceGuard.check`) rejects sends the **whole** event back to the template, with no guest
  or Szkeptikus line beside it; a rejected guest/Szkeptikus line alone is just dropped. Never
  throws — no budget room, an LLM error, or an unparseable answer all fall back to the raw
  template text (the library's `textHu` on open, `FlagTraceCopy.clearText` on resolve; the model's own
  task sentence on resolve is `FlagTraceCopy.voiceText`) with
  `voiced=false` (ADR 0049: dry beats invented).
- **Catch-up sweep (`TeamChatExpiryJob.runCatchUp` → `TeamChatService.catchUp`, hourly, Task 11
  `mezo-a9bo7.23`):** a safety net for a raise/clear the async listener missed (e.g. an app
  restart mid-flight). Per active user (`UserFanOut.forEachActiveUser`, each in its own
  transaction via the `self`-injected-proxy idiom, so one user's failure never rolls back
  another's): `catchUpMissedOpens` re-walks every `CompanionFlagLogEntity` raise in the last 2 h
  (`CATCH_UP_LOOKBACK_HOURS` — the sweep is hourly, so 2 h covers one missed run; the original
  24 h would have re-opened, on the first run after the deploy, every pre-deploy raise that
  already got the retired advice card) with no thread opened at/after it, and opens daytime raises
  with `allowPush=false` (the moment for paging the user already passed); overnight raises wait for
  the morning release described below. `catchUpMissedResolves`
  resolves every still-`OPEN` thread whose flag's latest trace row is a `clear`, backdated to that
  row's own `occurredAt` (so the chip reads when the flag actually cleared, not when the sweep
  happened to notice) — but never before the ügy's own `openedAt` (a stale clear older than the
  raise that opened it). Idempotent — a second run changes nothing.
  `TeamChatExpiryJob.runMorningRelease` runs at 07:00. Both it and the hourly catch-up re-read
  the preceding night's persisted raises and publish only flags whose latest trace is still raised.
  A morning publication opens at its actual publication time and may push then;
  the repeated scan skips any raise already represented by a thread. This recovers a missed 07:00
  run after an application restart. A flag cleared before morning produces no ügy.
- **Knowledge seam (`TeamChatKnowledgePort.forArea(owner, area)`):** background sentences for the
  voice's context block — Character owns *when/where* a line speaks, Emlékezet owns *what it
  knows*. Since S7 (`mezo-d6ivw.7`) `TeamChatKnowledgeAdapter` replaces the earlier
  `NoopTeamChatKnowledge`: for a postable character area it reads the Tudástár's own-area owner
  facts, plus up to `MEZO_MAX=2` Mezo-owned facts, capped at `MAX=6` total
  (`facts.promptFactsForOwners`); for Mezo itself (and Szkeptikus, whose `key()` matches no owner)
  it returns Mezo facts only, up to the same cap. Fail-open: any `RuntimeException` yields an empty
  list, never a thrown error.
- **Reply → answer → close/remember (S7, `mezo-d6ivw.7`, package `service/chat/`).** A `USER`
  line triggers `TeamChatRepliedEvent`; `TeamChatReplyListener`
  (`@TransactionalEventListener(AFTER_COMMIT)`) submits the answer to Boot's
  `applicationTaskExecutor` after `reply-debounce-ms` (default **1500 ms**) — a delayed submit
  (`CompletableFuture.delayedExecutor`, `mezo-d6ivw.11`), never a sleeping pool thread — so a
  burst of quick lines gets ONE answer — from the newest unanswered `USER` line only
  (`TeamChatReplyService.isUnansweredNewest`/`pendingUserLines`, re-checked in `commit` in case the
  burst grew mid-debounce) — then calls `TeamChatReplyService.answer` as the event's user
  (`LlmActorContext.runAs`, so the voice call's cost lands on the right owner). The flow is
  claim (short `readOnly` tx) → voice (no tx) → commit (short tx, row-locked via
  `TeamChatThreadRepository.lockOwned`): `TeamChatReplyVoiceWriter` (marker `CSAPATFAL-VALASZ`,
  `LlmCallContext(TeamChatBudget.FEATURE, "reply", "team_chat_thread", threadId)`) writes ONE
  guarded 1–2 sentence line classified into a verdict (`concrete_context`/`mood`/`disagreement`/
  `question`/`other`); `EditionVoiceGuard.checkGuest` runs with the user's own reply text passed in
  as an extra whitelist argument, so a number/name the user already typed doesn't trip the guard on
  the owner's answer. No budget room, an LLM error, an unparseable answer, or a guard rejection all
  fall back to a fixed Hungarian template line (`voiced=false`, `verdict=null`). The proposed
  `factText` passes the same guard on its own (`TeamChatReplyVoiceWriter.guardedFact`,
  `mezo-d6ivw.11`: no invented number, no foreign emoji, no jargon, ≤2 sentences, ≤160 chars) — it
  lands in every later prompt; a failing one is dropped (`null`), so the reply stays voiced but only
  answers. The fallback never
  closes anything (closing requires a **voiced** `concrete_context` verdict,
  `TeamChatReplyDecision.decide`). Caps: `reply-voiced-per-thread-day` (default **4**) — past it a
  template answers instead of the LLM; `reply-daily-cap` (default **20**, all `REPLY` lines per user
  per local day) — its own budget, separate from and never counted against the shared
  `daily-line-cap`. No push on a reply, ever.
  - **Code-decided close (`TeamChatReplyDecision`).** Only a voiced `concrete_context` verdict with
    a non-blank `contextTag` (that also normalizes to a non-empty tag — an emoji/punctuation-only tag
    only answers) and non-blank `factText`/`keywords` (each keyword 3–24 chars after
    `TeamChatExceptionMatcher.cleanKeywords`; 2-letter substrings match nearly any day) can close; every other verdict, an `OFFER_REVIEW`
    thread, or a vetoed same-tag exception all resolve to `ANSWER_ONLY` (the ügy stays `OPEN`). A
    closing verdict sets `closeReason=REPLY` + a truncated `closeNote` (≤60 chars) directly on the
    thread row — **no separate `RESOLVE` line** (unlike a data-driven clear, which still writes one).
    The close also opens a new `team_chat_exception` (`ownerCharacter`, `contextTag`,
    `normalizedTag`, `factText`, `keywords`, `active=true`, linked to the source thread/line), writes
    a `knowledge_fact` (`source=team_chat`, `owner`=the character key, `provenance` = a structured
    team-chat envelope carrying the line/thread id, `createdBy`=the user —
    `KnowledgeFactService.captureFromTeamChat`, in its OWN transaction (`REQUIRES_NEW`,
    `mezo-d6ivw.11`) and fail-open — a failed capture degrades the outcome to `ANSWER_ONLY`: the
    REPLY line still commits, the ügy stays open, nothing is remembered; the `ck_knowledge_fact_source` CHECK it needs was last
    re-cut by `202609291200_mezo-d6ivw.13_knowledge_fact_person_fact.sql`, which keeps `team_chat`
    and adds the chat's „Rólam is" `person_fact` source), and records one `team_chat_exception_hit`
    (`source=REPLY`). An **inactive** exception on the same tag is a veto — undone via
    `.../remembered` (below), STOP-ped on a review, or its fact muted/forgotten in the Tudástár — and
    a later reply on that tag answers `ANSWER_ONLY` (no hit, no re-capture) for as long as it stays
    inactive. On an `EXCUSE` offer ügy a free-text reply whose tag matches the offer's
    exception is the tap (`EXCUSE_TAP_EQUIVALENT`: `closeReason=EXCUSED`, a `TAP` hit on the ügy's
    `openedAt` local day) — but only while that exception is still active; a withdrawn one (undo /
    STOP) degrades to a plain answer, as the tap endpoint 409s.
  - **Next occurrence (`TeamChatExceptionService.gate`, called inside `claimThread` on every
    open).** The exception MIRRORS its knowledge fact (`mezo-d6ivw.11`,
    `TeamChatFactMirrorListener` → `TeamChatExceptionService.followFact`, async after every
    `KnowledgeFactChangedEvent`): a fact muted, refuted, merged away or forgotten → the exception goes
    inactive; turned back on in the Tudástár (even after an undo or a STOP) → active again with a
    fresh review window (`windowStartedAt=now`, so old hits don't fire the review at once); an
    edited fact text → the exception's `factText` (the chip) follows, when it fits 160 chars. The
    gate additionally skips any active exception whose fact is not live
    (`KnowledgeFactService.liveInPrompt`) — the belt for the mirror's async gap. Order: an active exception with `≥ exception-review-hits` (default **4**) hits
    inside the last `exception-window-days` (default **30**) that hasn't already offered a review in
    that SAME rolling window (since max(`windowStartedAt`, the floor day's start) — an ignored,
    expired or data-closed review therefore silences reviews only until it rolls out of the window)
    → a `REVIEW` offer (two quick-answer buttons); else the day's texts
    (`NarrativeNoteSource` notes across every injected source + that day's own `USER` lines) already
    name the context (`TeamChatExceptionMatcher.matches`) → a silent `NOTES` hit, no ügy opens at
    all; else an already-hit-today exception → skipped; otherwise an `EXCUSE` offer — a one-tap "ma
    is ez volt?" question ügy, opened without a push. Quick answers land on
    `POST /api/character/team-chat/threads/{threadId}/answer {choice: EXCUSED|KEEP|STOP}`; undo on
    `DELETE /api/character/team-chat/threads/{threadId}/remembered` — veto (deactivate the
    exception), mute the knowledge fact, delete that thread's `REPLY` hit, and reopen the thread
    (only if it was `RESOLVED` with `closeReason=REPLY` and no other `OPEN` thread shares the flag).
    A raise of the same rule that opens a new ügy between that check and the reopen trips the
    one-OPEN-per-rule index; the undo maps it to a retryable **409** (`mezo-d6ivw.11`), never a 500.
    Reads (`TeamChatReads`) keep an undone exception on its source ügy's `remembered` (inactive —
    the FE's "Visszavonva" confirmation) but drop one a REVIEW "Nem, figyelj rá" (STOP, close note
    `kivétel kikapcsolva`) withdrew: that was never an undo, and the review ügy's own REPLY line
    says what happened.
    Lock order: the ügy row lock (`TeamChatThreadRepository.lockOwned`) is always taken before the
    per-user exception advisory lock (`TeamChatExceptionRepository.lockUserExceptions`) in `answer`/
    `undoRemembered`; `gate` itself never locks the thread row, only the exception lock, and only
    once a matching active exception is already known to exist. The catch-up sweep runs its resolves
    before its opens specifically to avoid a lock-order deadlock against this path
    (`TeamChatExpiryJob.runCatchUp`).
- **Intervention-key adapter (`TeamChatInterventionKeyAdapter`):** the team-chat side of
  `TeamChatInterventionKeySource` — resolves a line id to its ügy's `advice_key`, owner-scoped on
  both the line and the thread, for whatever downstream feedback/reward wiring keys off the
  original intervention entry rather than the chat line itself.
- **Surface:** `GET /api/character/team-chat?date=` (`TeamChatDay{date, lines[], openThreads[],
  pushesToday, pushBudget}` — the day's lines in time order, every still-open ügy of *any* day, and
  the push count against `maxPushesPerDay`; honestly empty, never 404, with the switch off);
  `POST /api/character/team-chat/threads/{threadId}/reply` (`TeamChatReplyRequest{text}` →
  `TeamChatLine`, 400 empty/oversized, 404 foreign/unknown); `POST
  /api/character/team-chat/threads/{threadId}/apply/{actionKey}` (→ `TeamChatThread`, 404
  foreign/unknown, 409 not-offered/conflicting); since S7, `POST
  /api/character/team-chat/threads/{threadId}/answer` (`{choice: EXCUSED|KEEP|STOP}`) and `DELETE
  /api/character/team-chat/threads/{threadId}/remembered` (the review/excuse quick-answer + undo
  above). All are `CHARACTER_SWITCH`-gated at the
  controller (`CharacterController`), with the write two additionally 404ing when
  `TEAM_CHAT_SWITCH` leaves `TeamChatService`'s `ObjectProvider` empty. Consumed by
  `frontend/src/data/character/teamChatApi.ts` + `teamChatHooks.ts` (`useTeamChat` — dual-mode,
  60s real-mode refetch; `useTeamChatActions` — reply/apply mutations, mock no-ops) from the room
  page (`features/insights/pages/TeamChatPage.tsx`, `/mezo/elo`) and the wall's live strip
  (`features/insights/components/feed/LiveStrip.tsx`); the Nap → Beszélgetés hand-off row that
  replaced the retired advice card is documented in [today.md](today.md) §2.
- **Switch:** `mezo.feature.team-chat.enabled` gates every bean in `service/chat/` on top of the
  character + companion + proactive + intervention switches; the expiry/catch-up job additionally
  needs `mezo.techcore.cron.team-chat-expiry-job.enabled`. It is switched on together with
  `mezo.proactive.advice-card.enabled=false` — the chat is now the teendő's only home.
  **Rollback lever:** both keys live in `application.yml`, so the rollback is two env overrides on
  the Deployment (Spring relaxed binding drops the dashes): `MEZO_FEATURE_TEAMCHAT_ENABLED=false`
  + `MEZO_PROACTIVE_ADVICECARD_ENABLED=true` — **they must flip together** (chat off alone = a raise
  says nothing; card on alone = every raise speaks twice). `TeamChatProductionSwitchIT` pins the
  production combination (exactly one raise listener bean). The async listener runs both bodies
  as the event's user (`LlmActorContext.runAs`), so the voice call's `llm_log.created_by` is the
  owner and `TeamChatBudget`'s monthly cap actually sees the spend (`TeamChatListenerActorIT`).

## 2. User-facing behavior

> **2026-09-26 — Üveg U10 (`mezo-me75u.10`).** The evidence („Miből látszik?”) and revision („Mi változott?”) dialogs ride the shared glass GlassBox in lavender; the Konzílium archive sheet is `<Sheet glass>` with a council-icon head.

The main `/mezo` entry is the csapat-üzenőfal (`TeamFeedPage`, [insights](insights.md) §3, `mezo-a9bo7.10`) — it no longer embeds `KarakterHubPage`, but its cold start calls the same `useCharacterBootstrap()` mutation; `/mezo/rolad` embeds `DimensionsPage`. Their optional `embedded` prop removes only the duplicate character navigation. Legacy `/mezo/karakter/*` URLs and all real reply/reaction/evidence flows remain. `GeptermPage` is the common engine entrance (back chip → „A csapat”, the dock tab that owns it) and links to memory layers/costs and coaching observers alongside character runs/sources/detectors and AI call audit, plus the „Összes funkció” tile → `/mezo/karakter/gepterem/osszes`, the old 12-tile menu as a dev-menu (`mezo-a9bo7.10`).

The social surface follows the approved Clay/Mozaik v3 prototype: warm author-led feed cards, compact topic rows and a shared glass evidence popup.

- **Karakter** (`/mezo/karakter`, `KarakterHubPage`): populated dossiers open the feed. An empty dossier (`isDossierEmpty`) retains bootstrap intro/progress/reveal; its CTA opens the first council. Feature-off remains a quiet degraded card.
- **Dimenziók** (`/mezo/karakter/dimenziok`, `DimensionsPage`) — **label clash note (U9b `mezo-zpxv7`, 2026-09-26):** this page's own on-screen label is „Dimenziók”, not „Rólad” — the real `/mezo/rolad` (`BoopAboutPage`, [`insights.md`](insights.md) §2.0b) is the dock's Rólad page, the team's common picture + decision inbox; `DimensionsPage` sits one door behind it („A csapat képe rólad, dimenziónként →”), no longer embedded directly. All current CORE/META/CHAPTER dimensions as compact topic rows;
  each opens its own dimension page
  (`/me/karakter/dimenzio/:key`, `DimensionPage`) — a tinted hero (persona orb + maturity
  count-up, the `self-audit` dimension's subtitle reading "a társ önvizsgálata · Szkeptikus"), the
  portrait prose (only when non-empty), and every ACTIVE claim as a `ClaimTile`:
  a confidence-word chip (`biztos`/`valószínű`/`figyeljük`, never a raw number), the claim text
  (an ÉRZÉKENY frame for `sensitive` claims), and the three feedback pills — **Talál** (thanks
  microcopy, disables), **Nem igaz** (a locally-retired dashed face + toast — the API serves
  ACTIVE claims only, so a "nem igaz" verdict removes the claim from the live cache; the dimension consumes the refreshed active-claim list, so completed contextual replies cannot leave stale claims onscreen), **Pontosítom** (an inline textarea → `Küldés`). A
  "Beszélgess erről Mezóval" chip hands off to `/mezo/chat` (plain navigation — no anchored
  chat-context idiom exists yet for a claim/dimension).
- **Üzenőfal** (`/mezo/karakter/feed`, `CharacterFeedPage`): chronological author-led cards, filters for observations/outcomes, progressive display of the loaded feed, GlassBox evidence and persisted contextual reply threads. Conference changes link to their exact conference and show matching stored peer reactions.
- **Csapat** — retired (Üvegesítés U9, `mezo-me75u.9`, owner 2026-09-25). The 9-persona
  roster (`CsapatPage`) and the in-page Karakter tab strip (`CharacterHeader`) are gone: the team
  is the csapatfal's five characters now, and `/mezo/karakter/csapat` redirects to `/mezo/csapat`
  (`TeamPage`). Every persona on the Karakter/Konzílium/Gépterem surfaces is DISPLAYED as the
  character it folds into — `personaCharacter.ts` (`personaCharacter`/`personaName`, on top of
  `features/insights/logic/team.ts` `characterForPersona`; a key that already is a TEAM id maps to
  itself), `PersonaOrb` draws that character's figure in its `tf-av` accent well, and
  `expertColor` returns its accent. Display only: the API, the persona keys and every call are
  unchanged.
- **Konzílium** (`/me/karakter/konzilium`, `KonziliumPage`, `mezo-sp9w`): one decision-first
  page, no separate list route. Without an explicit `?id=` the page opens the most recent
  conference (`conferences[0]` off the `generatedAt`-descending summary list); a header stepper
  (`‹`/`›`) walks to the older/newer meeting, and tapping the date button opens
  `ConferenceArchiveSheet` — a **bottom sheet, not a route** — grouped by month with a year
  separator row inserted only when the year changes between adjacent rows. This collapses what
  used to be a list-page-plus-transcript-view into a single screen with exactly one back
  control, which was the defect the redesign set out to fix.
  The page renders four layers in order:
  1. **Mi ez** (`KonziliumWhatIs`, inside `KonziliumRoundMap.tsx`) — a fixed one-sentence card
     with three hand-written variants keyed by meeting kind (`WEEKLY`/`MONTHLY`/`BOOTSTRAP`),
     never generated text.
  2. **Hogyan zajlott** (`KonziliumRoundMap`) — a round map showing the four rounds' real counts
     (Javaslat/Kereszt-vita/Szkeptikus/Mezo dönt), computed by the single shared
     `deliberationStats(threads)` function (`deliberationStats.ts`), itself derived from
     `partitionDeliberation(threads)`'s four lists — the same partition
     `KonziliumConversationView` consumes below, so the two can never disagree with each other.
     The 4th cell (`Mezo dönt`) reads `N elfogadva · M elvetve` — it describes the meeting's
     DECISIONS, not dossier effects, because an accepted item can be a retirement, and labelling
     that "bekerült" would contradict the outcome card directly above it (I1, mezo-sp9w
     branch-review).
  3. **Mi változott a dossziédban** — reads the open conference's `changes[]` array directly
     (`CharacterConferenceResponse.changes`), bucketed into elfogadva/nyugdíjazva/portré átírva
     plus a catch-all "egyéb" line for any other change kind — never a fabricated 4th named
     cell.
  4. The discussion threads (`ConferenceThreadCard`, one per thread), each expandable into its
     proposal → peer stances → Szkeptikus verdict → Mezo ruling chain. The expanded chain shows
     the persona **clay orbs** (`PersonaOrb`), not plain dots, and every step carries a stance
     chip (`.kr-thchip`, tones `sup`/`cha`/`nua`/`acc`/`rej`/`non`) — supports/challenges/
     nuances/accepted/rejected/no-ruling — sharing its label/tone maps
     (`deliberationLabels.ts`) with the conversation view. **The Szkeptikus and Mezo steps stay
     honest about who said what** (mezo-lghn, the FE half of the §1 judgement split): the
     Szkeptikus's chip names its verdict grade (`Kukázta`/`Gyengítette`/`Meghagyta`,
     `SKEPTIC_LABEL` in `deliberationLabels.ts`) plus a confidence word when it suggested one —
     never for a `KILL`, which has no strength to suggest. The Mezo step collapses into the fixed
     short form "A Szkeptikus érvét elfogadom, nem teszek hozzá." whenever the chair's ruling
     added nothing beyond ratifying that verdict (`chairAddedSomething`); otherwise it shows the
     chair's own reason, prefixed with the dissent/integration-note grounds (`NOTE_LABEL`, same
     module) when either fired — including a guardrail-blocked accept, which always renders in
     full and never collapses into the short form.

  A segmented control (`Áttekintés` / `Beszélgetés`) switches the thread list above for
  `KonziliumConversationView` — a chronological, round-by-round replay of the same threads where
  each cross-talk reaction quotes the exact claim it responds to
  (`„{quoted text}" — {expert name}`), instead of only showing the reaction on its own.

  **Two honesty rules govern this page, deliberately, and are not simplifications to "fix"
  later:**
  - The round map's numbers and the "Mi változott a dossziédban" card's numbers are two
    different true things computed from two different sources — the round map counts the
    meeting's own `deliberation` (how the discussion actually unfolded), the dossier card
    counts the meeting's `changes[]` (what the discussion actually changed). They are
    intentionally never merged and never recomputed from one another, and carry distinct
    labels so a reader never mistakes one for the other.
  - A conference held before the cross-talk round existed (`deliberationSource: DERIVED` or
    `null` — see §4), OR one of a kind that never has a cross-talk round at all (`MONTHLY`,
    `BOOTSTRAP` — only `WEEKLY` runs one), shows **"nem volt ilyen kör"** ("there was no such
    round") for the cross-talk cell, never `0 hozzászólás`. A zero would tell the reader the
    round ran and nobody spoke, which is false; the point is the round didn't exist for that
    meeting at all.
    `crossTalkRan = conference.kind === 'WEEKLY' && conference.deliberationSource === 'STORED'`
    gates this in both `KonziliumRoundMap` and `KonziliumConversationView` — the two conditions
    stay separate on purpose: one says "this kind of meeting has the round at all", the other
    says "these threads are this meeting's own, not read back out of an old prose transcript".
    A `STORED` `MONTHLY`/`BOOTSTRAP` conference is a real, reachable backend state (both
    `CharacterMonthlyService` and `CharacterBootstrapService` persist their thread envelope with
    an honestly empty reaction list, since neither kind runs cross-talk), and would otherwise
    read as "0 hozzászólás" — a round that ran and produced silence, when in truth the round
    never happened for that kind (C1, mezo-sp9w branch-review). Fed into
    `KonziliumConversationView`, the same distinction picks between two different empty-state
    sentences: **"Ebben a körben senki nem szólt hozzá más felvetéséhez."** when the round ran
    and nobody spoke, vs. **"Ezen a tanácskozáson nem volt kereszt-vita kör."** when the round
    never existed for this meeting — one neutral sentence that is true both for a pre-cross-talk
    `WEEKLY` and for a `MONTHLY`/`BOOTSTRAP`, rather than a third code path per case.

  A line inside a turn's text that starts with the backend's own `"FELHASZNÁLÓ VÁLASZA — "`
  marker (`KonziliumProposalRound.USER_FEEDBACK_PREFIX` — user-neutral since S6, `mezo-qw37.6`;
  there is no structured "this is the user's own words" field on `ConferenceTurn`) is detected
  and re-styled with the gold rail — the legacy `"DANIEL VÁLASZA — "` literal is still matched
  for conference transcripts written before S6, which are never rewritten in place. Conferences
  with no stored `deliberation` at all fall back to the old prose transcript view
  (`TranscriptTurn`): the Kimenet outcome as 3 stat cells (elfogadva/nyugdíjazva/portré átírva,
  mapped off `changes[].kind`; any other change kind — `CLAIM_CONFIDENCE_UP/DOWN`,
  `CHAPTER_OPENED`, `CHAPTER_RETIRED`, `BOOTSTRAP` — renders as an extra text line, never a
  fabricated 4th cell), phase labels derived from each turn's persona kind ("Javaslatok" for
  EXPERT turns, "A Szkeptikus" for the evidence-only verdict, "Döntés" for Mezo's dossier-write
  ruling — the FE's own naming for the same is-it-true/do-we-write-it-down-and-how split the
  backend enforces, §1), and persona-railed bubbles (the Szkeptikus gets the graphite face,
  Mezo's ruling gets the full-width coral tint); its closing honesty note ("A fenti a valódi
  beszélgetés...") makes explicit that the transcript is the real exchange, never re-dramatized.

- **Gépterem** (`/me/karakter/gepterem`, `GeptermPage`) — the geek-transparency sub-hub, reached
  from the feed's Hogyan működik? link (its own
  graphite/slate-green technical tone marks it as a different info layer). A hero line renders
  the current week's last run in plain language (`runLabels.lastRunLine`), above a 4-tile mosaic:
  - **Futások** (`/me/karakter/gepterem/futasok`, `FutasokPage`) — a `?start=` ISO-Monday
    week-stepped, day-grouped run timeline (the `WeekHubPage` idiom) plus a "Ritkább futások"
    section (MONTHLY/BOOTSTRAP rows) fetched over the widest 62-day window the range endpoint
    allows. A day inside the browsed week with NO run row renders "nincs adat erről az
    éjszakáról" (honest-missing); a REAL zero-count NIGHTLY row renders its own proud quiet-night
    row — the two states are never conflated.
  - **Run detail** (`/me/karakter/gepterem/futas/:id`, `RunPage`) — a narrative hero sentence
    derived only from the run's real counts, a `RunFlowStrip` (jel → hívás → megfigyelés, NIGHTLY
    only — see the callCount honesty ruling below), `SignalChainCard`s (the KÓD detector chip +
    summary → LLM persona + observation text two-tone chain, "N forrás-hivatkozás" from
    `refCount`) for NIGHTLY signal nights, a called-experts opchip row (all kinds), a "Teljes
    transzkript megnyitása" link for conference-kind runs, and an AI-napló deep-link row
    (`/me/ai-usage`, unfiltered — `AiCallFilters`' `filters` state is a plain `useState`, not
    URL-driven, so no `?feature=` param exists to pass). An unknown/foreign `:id` (`useCharacterRun`
    404 → `null`) renders the feature's one shared `.kr-degraded` face, never a crash.
  - **Adatforrások** (`/me/karakter/gepterem/adatforrasok`, `AdatforrasokPage`) — a Bekötve |
    Tervezett segmented control. Bekötve is a single sage card — the 4 original read cadences
    (éjszakai kör, vasárnapi konzílium, havi mélyolvasás, bootstrap) plus, since round 1 of
    `mezo-1gim.15` landed, its five domain-read rows (gym szettek+feedback, sport-sessionök,
    futás-logok, alvás, mezociklus-kontextus — with volume/cadence chips), plus, since round 2
    landed, its six domain-read rows (étkezés-napok, makró-célok, víz-logok, kiegészítő-stack,
    check-in skálák, gyógyszerciklus — round 2's rows are `8 hét`-chipped, reflecting the
    8-week-only series §1 describes), plus, since round 3 landed, its seven domain-read rows
    (napi fókusz+napzárás, döntésnapló, hála-bejegyzések, Életjel-napok, check-in sorok,
    naplózási latencia, chat-időbélyegek), plus, since round 4 landed, its seven domain-read rows
    (említések, alvás bedtime/wakeup, chat-eszközhívások, Tudástár-döntések + minta-események,
    predikciók, questek, kísérlet/kihívás-kimenetek), all real, wired reads. Tervezett is now an
    **honest empty state** — `INVENTORY_ROUNDS` is `[]` (round 4 was the last round), so the
    segment renders one `kr-laterline` eyebrow, "Mind a négy kör bekötve." — never a
    `kr-degraded`-styled placeholder for an empty list — followed by the unchanged "+ még N
    terület később" tail into `INVENTORY_LATER` (now Szezonalitás and Memoár, each with its own
    reason: an 8-week window is a fraction of an annual cycle with zero repetitions, and the
    memoir has no structured field, only prose). The `/kor/:n` route
    (`/me/karakter/gepterem/adatforrasok/kor/:n`, `KorPage` — a path param, matching
    `DimensionsPage`'s `/dimenzio/:key` sibling idiom for discrete indexed items, deliberately
    NOT FutasokPage's `?start=` continuous-range idiom) keeps its not-found branch for an
    unknown/out-of-range `:n`, now unreachable via the emptied index but still a real guard.
    All of this content is STATIC (`frontend/src/features/character/inventory.ts`) — see that
    file's own header for why: it IS the `mezo-1gim.15` ("MINDENT be") working checklist, not a
    live read off any backend catalog.
  - **Detektorok** (`/me/karakter/gepterem/detektorok`, `DetektorokPage`) — the 47 REAL (40 + the 7 Check-in 2.0 ones),
    `DetectorRegistry`-discovered detectors, one line each (key, one-line semantic, owning expert
    in their domain color), closing with "A kód csak észlel — az értelmezés mindig az adott
    szakértő LLM-hívása." This is the runtime truth `inventory.ts` explicitly is NOT.
  - The social feed exposes evidence directly in GlassBox and links to exact conferences. Run/source/detector detail stays accessible through Hogyan működik?; the old guessed date-to-run association is no longer displayed as a source link.

The claim-level **Talál / Nem igaz** UI uses `POST /api/character/claim/{id}/feedback`. **Pontosítom** uses the persistent reply endpoint and immediate targeted evaluation described above. The legacy `PONTOSITOM` feedback API remains compatible and still enters weekly evidence; new UI corrections do not wait for that weekly pass. Accepted claims continue to influence character-prompt consumers.

**Deliberately deferred / out of v1** (see §9): the "Történet" portrait-revision timeline, the
hero's self-portrait bio line (no backend field to source it from), and a konzílium
read/unread notification beyond the hub tile's "newer than 3 days" heuristic. Outcome counts on
the conference **list** row shipped with the `mezo-sp9w` redesign — `CharacterConferenceSummary`
now carries a pre-aggregated `outcome: ConferenceOutcomeCounts` field (§4) so the archive sheet
never needs to fetch every conference's detail just to summarize it.

## 3. Architecture & data flow

No `view → hook` path exists (§2). The backend flow is:

```
nightly:  domain reads (14-day window) → DetectorRegistry → per-expert cheap-tier LLM call
          → character_observation rows (no LLM call on a quiet day)

weekly:   unconsumed character_observation rows (grouped by expert)
          → KonziliumProposalRound (per-expert cheap-tier call, ≤3 proposals each)
          → KonziliumCrossTalkRound (mezo-xlvr): for chapters ≥2 experts touched, one
             cheap-tier call per involved expert reacting to its PEERS' proposals in that
             chapter (never its own) — support/challenge/nuance + one-sentence argument;
             capped at KonziliumCrossTalkRound.MAX_CROSS_TALK_CALLS (6) calls per conference,
             most-contested chapters first; a call an expert never reaches (cap hit) or a
             single failed/unparsed call just drops that expert's reactions, never the round
          → KonziliumVerdictRound: Szkeptikus (Claude Haiku, KEEP|WEAKEN|KILL + javasolt bizalom,
             unchanged by cross-talk — it never sees peer reactions or the dossier) →
             Mezo/Integrátor (Claude Opus for both integrate and integrate-complex, measured against Sonnet in
             docs/superpowers/research/claude-compare/council-chair.md; a dosszié birtokában: accept/confidence/
             effect (RETIRE only: REMOVE|LOWER)/reason/dissent/
             note + optional chapter proposal; its prompt also renders the peers' cross-talk
             stances per proposal, when any exist)
          → DeliberationAssembler assembles the three rounds' output into a
             ConferenceDeliberationEnvelope (chapter-grouped threads: proposal → peer
             reactions → Szkeptikus verdict → Mezo ruling per claim)
          → ClaimLifecycle.apply (NEW/UP/DOWN/RETIRE → character_claim rows)
          → PortraitWriter.rewrite (one smart-tier call per touched dimension)
          → character_conference (transcript + outcome diff + deliberation) persisted;
             observations marked consumed — ALL of the above in ONE @Transactional method
             (all-or-nothing)

          (the monthly and bootstrap konzíliums assemble and store the same structure, with an
           empty reaction list — they have no cross-talk round)

monthly:  same proposal/verdict/portrait tail, but reads ACTIVE claims (not fresh observations)
          and steers toward UP/DOWN/RETIRE; then a separate stale-CHAPTER-retirement pass

bootstrap: one-time; same proposal/verdict/portrait tail over CharacterHistoryReads.gatherHistory
          (daily summaries + confirmed patterns + prompt-eligible facts + weekly reviews +
          journal entries + active LIFE_EVENT graph nodes)

consume:  CharacterPromptAssembler.render(userId) → deterministic "[Karakter]" text block
          → injected into ChatService / MemoirGenerator / PredictionGenerator /
             WeeklyReviewGenerator system prompts
```

**Gépterem run-log write path** (S9, `mezo-1gim.14`): each of the four pipelines above, on
completion (including a quiet nightly pass that produced nothing), calls
`CharacterRunLog.record(owner, kind, day, observationCount, callCount, detectorKeys, expertKeys,
conferenceId)` — its own `REQUIRES_NEW` transaction, idempotent per `(created_by, kind, day)`
(an existing live row is a no-op), and it never throws into the caller (catch + `log.warn`,
mirroring the `DailySummaryJob` per-unit isolation idiom). This is the honesty spine the FE's
Gépterem sub-hub reads from: a day the pipeline genuinely never ran has NO row at all (renders
"nincs adat erről az éjszakáról"), while a day it ran and found nothing gets a real
`(0, 0, [], [])` row (renders the proud "csendes éjszaka" face) — the two are structurally
different facts, not styling choices. The nightly pass's early-return-on-quiet-day path was
moved to run AFTER the record call specifically so a quiet night still gets logged.

**Thread view + legacy derivation** ([ADR 0037](../decisions/0037-konzilium-cross-talk-round.md),
`mezo-xlvr`): a conference written by this pipeline carries a structured `deliberation`
column beside the prose `transcript` (§4) — a real record of the tanácskozás, not a
re-dramatization of it. A conference persisted BEFORE this column existed has `deliberation
== null`; `CharacterService.conference()` derives its threads at READ time instead, via
`LegacyTranscriptParser.parse(transcript.turns())`, walking the prose turns in order. Those
derived threads group by EXPERT, not by chapter — the prose transcript never carried chapter
membership, only expert voice — so a legacy thread's `dimensionKey` is `null` and its title is
the expert's display name. No migration ever backfills `deliberation`; the derivation is
computed fresh on every read of an old row, never written back.

Every LLM call in this pipeline flows through the same `CompanionLlm` port
([companion.md](companion.md)) and is audited under the `character` feature tag
(`feature/llmlog`) — Karakter adds no new LLM adapter, only new callers. The choreography
(proposal → Szkeptikus → Mezo ruling → portrait rewrite) is real code, not a single "do
everything" prompt — it is the same "no theater" idiom the spec calls out (§3): the persisted
`character_conference.transcript` is the actual multi-turn exchange that ran, never
re-dramatized after the fact.

## 4. Data model & API

Owned tables (`feature/character/entity/`) — the original five below, plus the ones later slices
added (`character_run`, `character_reply`, `character_claim_revision`, `character_council_edition`,
`team_edition`/`team_edition_post`, `team_chat_thread`/`team_chat_line`, `character_maturity_week`) — all house idioms (UUID PK, `@SQLDelete`/
`@SQLRestriction` soft delete, `created_by`, typed jsonb via `@JdbcTypeCode(SqlTypes.JSON)`).
Migration: `db/changelog/1.0.0/script/202608272000_mezo-1gim.1_create_character_tables.sql`
(the 5 tables + the CORE-7 seed) plus two later unique-index fixes,
`202608311000_mezo-1gim.6_character_conference_monthly_unique.sql` and
`202608311100_mezo-1gim.6_character_conference_bootstrap_unique.sql`.

- **`character_dimension`** — `key` (unique per live user row), `title`, `kind`
  (`CORE`/`CHAPTER`/`META` — the third value added by round 4's migration below,
  [ADR 0034](../decisions/0034-meta-dimension-companion-self-audit.md)), `expert_key` (nullable
  for chapters), `portrait text` (default `""`),
  `maturity smallint` (default 0; written by `PortraitWriter`, and **zeroed** by the daily council,
  undo/revise and a new CHAPTER until the next portrait rewrite — so it only gates the prompt's
  portrait digest now. Every READ (overview, dimension, maturity history) computes maturity live
  via `MaturityFormula.compute(activeClaims)` = `min(100, round(20 × activeCount + 40 ×
  meanActiveConfidence))`, the single definition, mezo-a9bo7.11),
  `version int`, `updated_at`.
- **`character_maturity_week`** (csapatfal érettség-görbe, `mezo-a9bo7.11`,
  `1.1.0/script/202609262200_mezo-a9bo7.11_character_maturity_week.sql`) — a periodic snapshot,
  grain (owner, `dimension_id`, ISO `week_start` Monday): `maturity`, `claim_count`,
  `mean_confidence` (null with no active claim), `updated_at`; unique
  `uq_character_maturity_week` (live rows). Written by `CharacterMaturityJob` (cron
  `mezo.character.maturity.cron` = 23:55 Europe/Budapest, switch
  `mezo.techcore.cron.character-maturity-job.enabled`, CHARACTER only — no LLM) through
  `CharacterMaturityService.snapshot`, an upsert: every night refreshes the current week, the Sunday
  run finalises it. No filler rows, no backfill. Read by `GET /api/character/maturity-history?weeks=8`
  (1..26, else 400 `CHARACTER_RUN_RANGE_INVALID`): the stored weeks oldest first plus the current
  week computed live (`live: true`).
- **`character_claim`** — `dimension_id` FK, `text`, `confidence numeric(3,2)`, `status`
  (`ACTIVE`/`RETIRED`), `origin_conference_id` FK, `proposed_by` (expert key), `sensitive
  boolean`, and three typed-jsonb envelopes: `evidence` (`ClaimEvidenceEnvelope` — a list of
  `{kind,id,label}` refs), `user_feedback` (`ClaimFeedbackEnvelope` — a list of
  `{kind,text,at}` events), `confidence_history` (`ClaimConfidenceHistoryEnvelope` — a list of
  `{value,cause,at}` points).
- **`character_observation`** — `expert_key` (`user` for feedback-originated rows too),
  `dimension_keys jsonb` (`ObservationDimensionKeysEnvelope{List<String> keys}` — a **typed
  jsonb wrapper**, not a raw `text[]` array column; fixed post-hoc at `mezo-1gim.1` after the
  List<String>-onto-ARRAY mapping leak, see the commit history on this file), `day`, `text`
  (expert voice), `salience smallint` 1–5, `signals jsonb` (`ObservationSignalsEnvelope` — a
  list of `{detectorKey,summary,refIds}`), `consumed_by_conference_id` FK (nullable).
- **`character_conference`** — `kind` (`BOOTSTRAP`/`WEEKLY`/`MONTHLY`), `week_start date`
  (nullable for BOOTSTRAP; **MONTHLY reuses this column for the month's first day** —
  `CharacterMonthlyService`), `transcript jsonb` (`ConferenceTranscriptEnvelope` — ordered
  `{persona,text,refIds}` turns), `outcome jsonb` (`ConferenceOutcomeEnvelope` — a list of
  `{kind,dimensionKey,claimId,summary}` changes; the feed's diff source), `deliberation jsonb`
  (nullable; `ConferenceDeliberationEnvelope` — chapter-grouped threads of
  `{index,expertKey,text,kind,claimId,sensitive,reactions,skeptic,chair}` items; added by
  [ADR 0037](../decisions/0037-konzilium-cross-talk-round.md), migration
  `202609070900_mezo-xlvr_conference_deliberation.sql`, a plain nullable `add column` with no
  default and no backfill — unlike `transcript`/`outcome` it carries neither `@NotNull` nor
  `nullable = false` on the entity, genuinely optional on old rows), `generated_at`.
  Partial unique indexes: one LIVE row per user+week (WEEKLY) and per user (BOOTSTRAP).
- **`character_portrait_revision`** — `dimension_id` FK, `version int`, `portrait text`,
  `conference_id` FK, `created_at`. Every successful portrait rewrite appends one; a blank/failed
  rewrite leaves the dimension entirely untouched (no revision, no version bump).
- **`character_run`** (S9, `mezo-1gim.14`; migration
  `202608311600_mezo-1gim.14_create_character_run.sql`) — the Gépterem honesty-spine table, one
  row per pipeline EXECUTION (never per intent — a row only exists if the pipeline actually ran).
  `kind varchar(10)` CHECK `NIGHTLY|WEEKLY|MONTHLY|BOOTSTRAP|EDITION` (the last added by the
  esti kiadás migration below), `day date` (the anchor: the
  observed day for NIGHTLY, `week_start` for WEEKLY, the month's first day for MONTHLY, the run
  date for BOOTSTRAP, the edition day for EDITION), `observation_count int` (the published post
  count for EDITION), `call_count int`, `detector_keys jsonb`
  (`RunDetectorKeysEnvelope{List<String> keys}`), `expert_keys jsonb`
  (`RunExpertKeysEnvelope{List<String> keys}`, the distinct posting characters' keys for EDITION),
  `conference_id uuid` (soft ref, null for NIGHTLY), `generated_at timestamptz`. Partial unique
  index `uq_character_run_created_by_kind_day` on `(created_by, kind, day) where is_deleted =
  false` — the idempotency backstop `CharacterRunLog.record` relies on (see §3).
- **`team_edition`** / **`team_edition_post`** (csapatfal H1, `mezo-a9bo7.12`, migration
  `db/changelog/1.1.0/script/202609241200_mezo-a9bo7_team_edition.sql`, [ADR 0052](../decisions/0052-esti-kiadas.md))
  — see the Esti kiadás subsection above for the full shape (`status PUBLISHED|QUIET`, ranked
  posts with `character_key`/`genre` CHECKs, `facts`/`refs`/`guests` typed jsonb). Unique
  `(created_by, day)` on live editions; unique `(edition_id, rank)` on live posts.

### Gépterem API (S9, `mezo-1gim.14`)

The two run-timeline endpoints below are `CHARACTER_SWITCH`-gated only, same as every other read
in §4's table — run reads work with the companion switch off too (`CharacterApiCompanionOffIT`
covers this). `GET /api/character/edition` is no different: it reads the same repositories
(always-beans, no conditional wiring) behind only `CHARACTER_SWITCH` — `TEAM_EDITION_SWITCH`
gates the writer (`TeamEditionService`/`EditionCandidateCollector`), not this read (see the Esti
kiadás subsection above).

| Method + path | Returns | Notes |
|---|---|---|
| `GET /api/character/runs?from=&to=` | `CharacterRunSummary[]` | Both dates required, day-desc order; `400 CHARACTER_RUN_RANGE_INVALID` if `to < from` or the span exceeds 62 days; `[]` honest empty; `EDITION` rows included (`kind` enum widened, csapatfal H1) |
| `GET /api/character/run/{runId}` | `CharacterRunResponse` (`{summary, observations[]}`) | Observations resolved by `(created_by, day)` for NIGHTLY rows, by `consumed_by_conference_id` for conference-kind rows; each `CharacterRunObservation.signals[]` carries `refCount` (a COUNT, not raw ref ids — the v4.1 "N forrás-hivatkozás" decision, raw ids stay backend-side); `404 CHARACTER_RUN_NOT_FOUND` for unknown/foreign ids |
| `GET /api/character/edition?from=&to=` | `TeamEdition[]` (`{day, status, posts[]}`) | Csapatfal H1 (`mezo-a9bo7.12`, [ADR 0052](../decisions/0052-esti-kiadas.md)); same 62-day range cap and day-desc order as `/runs`; a day with no row means no edition ran that day, never fabricated; `CHARACTER_SWITCH`-gated only, same as `/runs` — `TEAM_EDITION_SWITCH` gates the writer, not this read |

**`callCount` is honest-per-kind, not uniformly precise** — a deliberate ruling, not an
oversight: NIGHTLY's `callCount` is exact (one LLM call per fired expert that night).
WEEKLY/MONTHLY/BOOTSTRAP rows record `callCount: 0` by design (`CharacterConferenceService`'s
javadoc states this explicitly) — a precise per-call count isn't cheaply available at that
level (proposal-round experts + the Szkeptikus + Mezo + N portrait rewrites), so rather than
guess, those rows point at the AI-napló (`feature/llmlog`, `feature=character`) as the
call-level truth instead. The FE mirrors this: `RunPage.flowSteps` only ever renders a "hívás"
flow-strip cell for NIGHTLY; WEEKLY gets a single honest "megfigyelés" cell (its
`observationCount` genuinely is one); MONTHLY/BOOTSTRAP get no flow strip at all (their counts
are re-evaluated-claims / kezdő-állítás counts, not observation counts — labeling either
"megfigyelés" would contradict the narrative hero sentence two lines above it).

### API (`api/feature/character/character.yml`)

Every `character.yml` operation (20 as of 2026-09-26: the original seven, the Gépterem
run-timeline and esti kiadás reads, replies, council status, claim revisions and the csapat-chat —
the later ones document any extra switch in their own sections) is gated on
`CHARACTER_SWITCH` (`mezo.feature.character.enabled`); reads still
work with the companion switch off (S1 deliberately kept dossier reads companion-free —
`CharacterController` class javadoc), only `POST /api/character/bootstrap` needs
`COMPANION_SWITCH` too (degrades to 404 via an absent `ObjectProvider<CharacterBootstrapService>`
bean, never a silent 200).

| Method + path | Returns | Notes |
|---|---|---|
| `GET /api/character` | `CharacterOverviewResponse` (all dimensions) | Lazily seeds the 7 CORE dimensions on first read |
| `GET /api/character/dimension/{key}` | `CharacterDimensionResponse` | Portrait + ACTIVE claims + recent revisions; 404 unknown key |
| `GET /api/character/feed?limit=` (1–100, default 30) | `CharacterFeedItem[]` | Observations + latest conference outcome diff, merged/sorted desc; `[]` honest empty, never 404 |
| `GET /api/character/conference` | `CharacterConferenceSummary[]` | Summaries + `outcome: ConferenceOutcomeCounts` per row (`mezo-sp9w`) |
| `GET /api/character/conference/{id}` | `CharacterConferenceResponse` | Full persisted transcript + `changes[]` + `deliberation` + `deliberationSource`; 404 unknown |
| `POST /api/character/claim/{id}/feedback` | `CharacterClaimDto` | `{kind: TALAL\|NEM_IGAZ\|PONTOSITOM, text?}`; 400 malformed, 404 unknown, 409 already-retired |
| `POST /api/character/bootstrap` | `CharacterConferenceResponse` \| 204 | 409 if a live BOOTSTRAP conference already exists; 204 if there is no history to read |

**`ConferenceOutcomeCounts`** (`CharacterConferenceSummary.outcome`, `mezo-sp9w`) — four
required `int32` counters built server-side from that meeting's `changes[]`:
`accepted`/`retired`/`portraitRewritten`/`other` (the last a catch-all so the archive sheet
never implies the three named kinds are exhaustive). This is a **different count from the
round map's numbers** on the detail page — see the honesty rule in §2; do not conflate them.

**`deliberationSource`** (`CharacterConferenceResponse.deliberationSource`, `mezo-sp9w`) —
nullable enum `STORED | DERIVED`. `STORED` means this meeting's `deliberation` (the
chapter-grouped thread structure) was persisted at conference-write time; `DERIVED` means it
was reconstructed at read time from the old prose transcript by `LegacyTranscriptParser`
(§3/§9); `null` means neither is possible (nothing parseable at all — the FE treats `null` the
same as `DERIVED` for the cross-talk gate, since both mean "don't trust this as a real
cross-talk round"). The FE only shows Kereszt-vita counts when `conference.kind === 'WEEKLY' &&
deliberationSource === 'STORED'` (see §2's second honesty rule) — `STORED` alone is not enough,
since `MONTHLY`/`BOOTSTRAP` rows can also be `STORED` with an honestly empty reaction list
(neither kind runs cross-talk); `deliberation` itself stays nullable on the wire independent of
this field, per §9's null-means-no-thread-view rule.

Confidence is **never** returned as a raw number for display purposes in prose (the FE, once
built, is expected to render human words — the Minták precedent); the wire DTO does carry the
raw `0..1` decimal (`CharacterClaimDto.confidence`) for the FE to translate.

## 5. Integrations

- No coupling to the B7 K1 capacity tables (`calendar_event_score`, `day_adjustment`, `capacity_*`, added under `1.1.0/script`); the character detectors do not read them yet ([`capacity.md`](capacity.md)).

- **B1 touch-up (2026-11-11):** the `1.1.0/script` directory gained Boop B1 changesets (`health_sample`, `apns_device`, widened wearable/sleep/calendar/weight tables). None touch the character tables; this doc is unchanged in substance (verified).

### Memória mindenhol S10 (`mezo-eq85.10`, 2026-09-19) — both konzíliums read the memory platform

`CharacterBootstrapService` and `CharacterMonthlyService` each append one `[Hosszú távú memória]`
block to every expert's evidence, retrieved through `MemoryContextBlock` under
`ConsumerPolicy.CHARACTER_EVIDENCE` (`deep=true`, reranked, 1200-token budget). The query is the
bootstrap's capped narrative digest (`CharacterHistoryReads.narrativeQueryText`, ≤ 800 chars —
the cap matters, see below) and, for the monthly pass, the dimension's ACTIVE-claims text.

Two things about this wiring are load-bearing:

- **One `LlmCallContext CONTEXT` constant per service, whose `feature()` is also what is handed
  to `MemoryContextBlock.render`.** Both stay `character`. The slug is matched literally against
  `mezo.llm-log.budget.throttled-features`, so a drifted or invented label silently changes
  whether the konzílium's retrieval is suspended on a budget-throttled account. Generation and
  retrieval share the one constant precisely so they cannot drift.
- **`run()` is no longer `@Transactional`.** `MemoryContextService` fans its four retrievers out
  to `applicationTaskExecutor`, each taking its OWN pooled JDBC connection; retrieving inside the
  old single transaction exhausted the pool, and the symptom was a HANG, not a failure. The DB
  gather and the retrieval now run with no transaction open, and the proposal/verdict rounds plus
  every write happen inside `runKonzilium`, reached through the self-proxy so it gets its own
  transaction. Atomicity is unchanged — every write is still in one transaction; only reads moved
  out. The one-run guards (`CHARACTER_BOOTSTRAP_ALREADY_RUN`, the monthly's existing-conference
  return) now read outside that transaction, which is safe because they never protected anything
  by themselves: the real guarantees are the partial unique indexes
  `uq_character_conference_bootstrap` and `uq_character_conference_monthly`.

The query cap is not cosmetic. Uncapped, `narrativeQueryText` joined up to 60 FULL daily
narratives (20k–90k chars), which exceeds the embedding provider's input limit — the embed would
fail, `MemoryQueryEmbedder` fails open, `DenseMemoryRetriever` throws, and the konzílium would
silently get a lexical-only memory block forever. `CharacterBootstrapMemoryIT` asserts the
audited `raw_query` stays within the cap.


**Companion source access:** Chat can read owned character dimensions, claims, observations, portrait revisions and conference artifacts through the full-source reader, beyond the bounded character summary. See [companion source access](companion.md#complete-personal-source-access-mezo-rj21410) for ownership, pagination and continuation rules.

- **[Companion](companion.md)** — every LLM call rides `CompanionLlm` (cheap tier for
  per-expert proposals/observations, smart tier for Szkeptikus/Mezo/portrait writes), audited
  under the `character` feature tag. `CharacterPromptSource` (port defined in
  `feature/companion/CharacterPromptSource.java`, implemented by `CharacterPromptAssembler`) is
  consumed by `ChatService` (`feature/companion/service/ChatService.java`) to inject the
  `[Karakter]` block into the chat system prompt, right alongside the confirmed-facts block —
  facts are atomic data, claims are interpretation, both belong (spec §8).
- **[Proactive](proactive.md)** — `CharacterPromptSource` is also consumed by
  `MemoirGenerator`, `PredictionGenerator`, and `WeeklyReviewGenerator` (all three inject
  `[Karakter]` into their gather, right next to `WeeklyReviewGenerator`'s own "ÚJ TÉNYEK"
  section — the same `ObjectProvider<CharacterPromptSource>` + `""`-when-absent idiom at every
  site). All four narrative-facing surfaces (chat, memoir, prediction, weekly review) now speak
  from the one formatter.
- **Daily summaries, confirmed patterns, prompt-eligible knowledge facts, weekly reviews,
  journal entries, active `LIFE_EVENT` graph nodes** — read (not written) by
  `CharacterHistoryReads` as the bootstrap's evidence corpus (weekly reviews fan out to every
  expert; journal entries route to `pszichologus` only; life events route to `antropologus`
  only — each source individually capped, see §9); by the nightly detectors' domain reads
  (meals, weight, check-ins, journal via `CharacterSignalReads`); and by the monthly pass over
  the existing `character_claim` base. Karakter owns no meal/weight/check-in/journal/weekly-
  review data itself — those live in their respective feature packages
  (train/fuel/companion-journal/proactive), read cross-slice via direct repository injection
  (`CharacterHistoryReads` → `feature.proactive`/`feature.journal` are new one-directional
  edges, not the closing leg of a cycle — see the class javadoc for why that is safe here while
  the companion → proactive direction needed a port).
- **Daily intentions and the decision journal** (round 3, `mezo-1gim.15`) — read by
  `CharacterSignalReads` via direct repository injection into `feature.intention`, the same
  "safe because it's one-directional" reasoning as the `proactive`/`journal` edges above:
  `character → intention` and `character → needs` (for Életjel/`NeedsDayEntity` reads, also
  round 3) are two more new one-directional dependency edges — neither `intention` nor `needs`
  depends back on `character`, so `ArchitectureTest`'s cycle-freedom rule stays satisfied without
  a new port.
- **People mentions and daily quests** (round 4, `mezo-1gim.15`) — read by `CharacterSignalReads`
  via direct repository injection: `character → people` (`MentionRepository`, the mention
  context-label/timestamp series) and `character → quest` (`DailyQuestRepository`) are two more
  new one-directional dependency edges, same reasoning as `intention`/`needs` above. The
  existing `character → companion` and `character → proactive` edges also widen this round: the
  new `CharacterMetaReads` service adds `LearnedFactRepository`/`PatternEventRepository`
  (`feature.companion`) for Tudástár triage decisions, and `PredictionRepository`/
  `ExperimentRepository`/`ChallengeRepository` (`feature.proactive`) for the system's own
  prediction/experiment/challenge outcomes.
- **`feature/llmlog`** — every character LLM call is audited (feature tag `character`,
  call-kind per pipeline step), the same idiom every other AI-domain doc documents.

- **[Insights](insights.md)** — `TeamFeedPage` (`/mezo`) shares the `isDossierEmpty` predicate; the dossier lives at `/mezo/karakter`
  (moved from the Én hub's `EnHubPage` by the hub-tile-reorg, `mezo-o486`, 2026-09-01); the FE data
  layer (`frontend/src/data/character/`) is a plain OpenAPI-client consumer of the seven
  endpoints in §4, following the house dual-mode idiom (`@/data/_client/mode.ts`) shared with
  every other Design 2.0 feature — no new cross-domain FE seam beyond the generated client.

## 6. How to use it (consume)

- **Inside another backend generator that wants the `[Karakter]` block**: inject
  `ObjectProvider<CharacterPromptSource>` (the house pattern for an optional cross-feature
  dependency whose owning switch may be off), call `.getIfAvailable()` / `.render(userId)`, and
  treat an empty/null result as "nothing to add" (never fail the caller).
  See `MemoirGenerator`/`PredictionGenerator`/`WeeklyReviewGenerator` for the reference call
  sites.
- **Reading the dossier from a test or a script**: `GET /api/character` (owner-scoped via the
  JWT) always returns a 200 with the 7 CORE dimensions present, even pre-bootstrap — the
  "honest pre-bootstrap state" (empty portraits, maturity 0, no claims). There is no
  unauthenticated read.
- **From the FE**: `frontend/src/data/hooks.ts` re-exports every Karakter hook from
  `frontend/src/data/character/characterHooks.ts` — `useCharacterOverview()`,
  `useCharacterDimension(key)`, `useCharacterFeed(limit?)`, `useCharacterExperts()`,
  `useCharacterConferences()`/`useCharacterConference(id)`, `useClaimFeedback()`,
  `useCharacterBootstrap()`. Every read hook maps a 404 (character switch off) to `null`/`[]`,
  never throws — the same `useBiometricProfile` idiom every other dual-mode hook in this
  codebase follows. Confidence is never rendered as a raw number — always run it through
  `confidenceWord()` (`characterApi.ts`, the same 0.75/0.5 thresholds as
  `CharacterConfidenceWords` server-side) first.

## 7. How to extend it

- **Add a detector**: implement `CharacterDetector` (`detector/CharacterDetector.java`,
  `String key(); List<DetectorSignal> detect(DetectorInput)`) as a `@Component` gated
  `@ConditionalOnProperty(name = FeaturesConfiguration.CHARACTER_SWITCH, havingValue = "true")`
  (all 47 detectors follow this, S7 polish — with the switch off the beans don't exist,
  not merely no-op, so `DetectorRegistry`'s injected `List<CharacterDetector>` is legitimately
  empty rather than short-circuited) — it is auto-discovered by `DetectorRegistry.runAll` and
  gains a free per-key kill switch too (`mezo.character.detector.<key>.enabled`, defaults
  enabled when the key is absent from the map). Feed it from `CharacterSignalReads` if it needs
  a new domain read; keep it pure code — interpretation of a detector's output is strictly the
  expert LLM's job downstream, per the honest-state axiom (no number is ever invented by a
  model); render any Hungarian-locale number deterministically via a decimal-comma helper
  (`UnderLoggingDetector.huNumber`) rather than `BigDecimal.toString()`/a locale-dependent
  `NumberFormat`, and when a detector's window can't distinguish "streak = window size" from
  "streak = much longer", say so honestly (`LoggingGapDetector`'s 14-day cap) instead of
  asserting a precise count.
- **Add a system-side (AI-meta) read**: extend `CharacterMetaReads`, not `CharacterSignalReads`;
  the detector reading it is szkeptikus-owned and its summary's subject is the system.
- **Add/change a CORE dimension or expert persona**: `CharacterCoreCatalog` /
  `CharacterExpertCatalog` are static lists — adding a CORE dimension needs a migration to seed
  it for existing users (the S1 seed migration is the precedent) plus a catalog entry; CORE
  dimensions are spec-fixed at 7 and are not expected to grow casually.
- **Wire the prompt block into a new generator**: mirror `MemoirGenerator`'s
  `ObjectProvider<CharacterPromptSource>` injection — never a hard `@Autowired` (the character
  feature can be off while the caller's own feature stays on).
- **New Konzílium round behavior**: `KonziliumProposalRound`/`KonziliumVerdictRound` are the
  choreography; each step is one `CompanionLlm` call with a strict-JSON contract and a defensive
  parse — follow the existing marker-constant + `FakeCompanionLlm` sentinel idiom for testability
  (§8).
- **Add a Csapat card or a Konzílium transcript face for a new persona `kind`**: the FE derives
  every persona-specific styling choice (graphite Szkeptikus, coral Mezo, phase labels in
  `KonziliumPage.turnKindOf`/`phaseOf`) off `CharacterExpertDto.kind`
  (`EXPERT`/`SKEPTIC`/`CHAIR`) — never off a hardcoded persona key — so a new `kind` value needs
  a contract change (Task 1's shape) before the FE can special-case it; a new EXPERT persona
  needs no FE change at all beyond a new `s-orb-*` sprite (`ClaySpotName` union,
  `frontend/src/shared/ui/clay/`) and a `PersonaOrb.ORB_BY_EXPERT` entry — `PersonaOrb` already
  falls back to the coral `s-orb` for any key it doesn't recognize, so a missing sprite degrades
  rather than crashes.

Backend conventions generally: [`docs/references/*.md`](../references/) for the exact house
patterns (entities, migrations, tests); this doc only states what Karakter specifically does
with them. FE conventions generally: [`_platform-data-layer.md`](_platform-data-layer.md) (the
dual-mode hook idiom) and the Mozaik component set (`frontend/src/shared/ui/mozaik/`).

## 8. Testing

Backend: `backend/src/test/java/io/mrkuhne/mezo/feature/character/` (27 files, listed below by
shape). FE: `frontend/src/data/character/characterHooks.test.tsx` (dual-mode hook coverage) +
one `.test.tsx` per page/component under `frontend/src/features/character/` — every page test
uses the `DimensionsPage.test.tsx` hook-override idiom (stub `@/data/hooks` directly), which
makes the SAME test mode-agnostic rather than duplicating it per mode; `DimensionPage.realMode.test.tsx`
is the one true real-mode integration test (renders through the actual msw-backed data layer to
pin that a claim-feedback POST really invalidates and really refetches). `navigation.test.tsx`
covers every `/me/karakter/*` route's reachability and runs under both `pnpm test` and
`VITE_USE_MOCK=false pnpm test` (bd memory `vite-use-mock-unset-means-mock` — never trust a bare
`pnpm test` alone as dual-mode coverage). No Playwright visual goldens exist for any
`/me/karakter/*` page — `frontend/tests/visual/visual.spec.ts`'s `SCREENS` list is a hand-curated
subset of routes, not "every page," and none of the Karakter FE slice's ten pages (hub +
Dimenziók/dimenzió/Feed/Csapat/Konzílium + the Gépterem sub-hub's Gépterem/Futások/run-detail/
Adatforrások+kör/Detektorok) were added to it.

- **API/IT surface**: `CharacterApiIT` (overview lazy-seed, dimension 404, feed/conference
  merge, extended in S9 with the run-timeline range endpoint incl. its `400`s and the run-detail
  endpoint for both a NIGHTLY and a WEEKLY row), `CharacterApiCompanionOffIT` (reads OK with
  companion off incl. the run endpoints, bootstrap 404s), `CharacterApiSwitchOffIT`
  (`CHARACTER_SWITCH` off degrade).
- **Gépterem run-log**: `CharacterRunLogIT` (S9) — a quiet nightly day writes a zero row, a
  signal day writes counts+keys, re-running the same day stays one row (idempotency), a weekly
  conference writes its row with `conferenceId`, bootstrap writes its row, the partial unique
  index backstops a duplicate `saveAndFlush`, and a pre-inserted conflicting row still lets
  `generateForDay` complete (the writer never breaks its host pipeline).
- **Pipeline ITs**: `CharacterBootstrapIT`, `CharacterConferenceJobIT`,
  `CharacterConferenceServiceIT`, `CharacterHistoryReadsIT`, `CharacterMonthlyServiceIT`,
  `CharacterObservationJobIT`, `CharacterObservationServiceIT`, `CharacterFeedbackIT`,
  `CharacterPersistenceIT` (entity round-trip + jsonb envelopes + soft-delete unique-key
  behavior).
- **`CharacterMetaReadsIT`** (round 4, new) — all four `MetaWindow` lists (triage decisions,
  predictions, quests, proposal outcomes), the catch-up upper bound, and an owner with no rows; a
  `source='merge'` fact-merge decision is NOT a triage event (S9, `mezo-d6ivw.10` — housekeeping). Nor is a
  candidate the code accepted itself (`user_decision = 'auto'`, Atlas 2.3 `mezo-r36n9.485.7`, auto-learning /
  „jegyezd meg”): `CharacterMetaReads.gatherTriage` skips it — the owner decided nothing.
- **Konzílium choreography**: `KonziliumProposalRoundIT`, `KonziliumVerdictRoundIT`,
  `KonziliumUserFeedbackIT`, `ClaimLifecycleIT` — all via `FakeCompanionLlm` sentinels keyed on
  a marker constant per round step (`PROPOSAL_MARKER`, `SKEPTIC_MARKER`, `INTEGRATOR_MARKER`,
  `PORTRAIT_MARKER`, `BOOTSTRAP_MARKER`, `OBSERVATION_MARKER`) — the `[fake-memoir:…]` precedent
  from [proactive.md](proactive.md).
- **Prompt block**: `CharacterPromptAssemblerIT`, `CharacterPromptAssemblerOversizedDimensionIT`
  (whole-block-drop-on-overflow), `CharacterPromptWiringIT` (`@Nested`: `SwitchOn` covers all
  four wired surfaces — chat, memoir, prediction, weekly review; `SwitchOff` covers chat only).
- **Unit tests (pure code, no Spring context)**: `detector/DetectorTest` (fixture-day-in/
  signal-out for the original 40 detectors — the seven Check-in 2.0 ones and the three changed arms live in `detector/CheckinTwoDetectorTest` — incl. the HU decimal-comma formatting, the 14-day honest
  streak-cap case, the round-2 state-change gate fire/no-fire/quiet-when-no-new-data cases, the
  `hydration-consistency` band-change gate, the `comfort-eating`/`med-cycle-covariance`
  below-minimum-sample silence, the `stack-skip-pattern` rest-day-fallback exclusion, the
  `med-cycle-covariance` stale-cycle-day exclusion, round 3's twelve state-change-gate cases
  incl. the seven with no new-data pre-filter — see §9's round-3 gate rule — and round 4's eight
  state-change-gate cases incl. the `weekend-gap` midnight-crossing sleep-midpoint and `kevés`
  branches and the `chat-topic-shift` evidence-selection determinism and
  `prediction-calibration`'s `nincs-konfidencia` branch),
  `CharacterConferenceWeekDerivationTest`, `CharacterMonthlyScheduleTest` (`isDeepReadDay` date
  pinning), `CharacterExpertCatalogTest`, `service/PortraitWriterTest`.
- **`EditionCandidateCollectorTest`** (unit, `service/edition/`) covers the esti kiadás's
  jelöltgyűjtés sources against a Mockito `TeamEditionReads` double; **Emlékezet S5**
  (`mezo-d6ivw.5`) added the `effect` source's coverage (`effectCandidates` helper filtering
  `collect(...)` by `sourceKind == "effect"`): `personSubjectEffectBecomesMegfigyeles` (a
  person-subject gated effect becomes a `MEGFIGYELES` candidate), `eventSubjectEffectRoutesToNapMezo`
  (an event subject routes to `/nap/mezo`, a person subject to `/me/people/<id>`),
  `twoQualifyingEffectRowsYieldOnlyTheStrongestCandidate` (only `gatedEffects().getFirst()` becomes a
  candidate even with several qualifying rows), `noQualifyingEffectRowsYieldsNoCandidate` (an empty
  `gatedEffects()` list yields no candidate). The shared gate itself is pinned once, companion-side —
  see [`companion.md`](companion.md) §8.

Run focused locally: `./mvnw test -Dtest='*Character*,DetectorTest,Konzilium*,ClaimLifecycleIT,ArchitectureTest' -Dmezo.test.use-testcontainers=true`
(Testcontainers mode — the default fixed-DB mode races/fakes failures per house convention).
**`DetectorTest` must be named explicitly, not assumed to match `*Character*`**: surefire's
`-Dtest` matches the SIMPLE class name, and `DetectorTest` contains no "Character" substring — a
bare `-Dtest='*Character*'` sweep silently skips the entire detector unit-test file (140 tests
pass instead of 194 when it's included). Rounds 1 and 2 of `mezo-1gim.15` both ran that blind
gate locally without noticing; round 3 caught it. **Round 4 widened the gate again**: surefire's
`-Dtest` match is on the SIMPLE class name only, and `Konzilium*IT`/`ClaimLifecycleIT` carry no
"Character" substring either — the round-3 gate silently skipped all four of those files too,
which is why the command above now names `Konzilium*`, `ClaimLifecycleIT`, and
`ArchitectureTest` explicitly rather than trusting `*Character*` to reach them. Full suite is
CI-gated (self-PR). A `deadlock detected` `ResetDatabase` TRUNCATE failure between tests is known
cross-domain flakiness, not a character regression — bd `mezo-oou9`; rerun once before
investigating.

## 9. Decisions, gotchas & deferred

- **Web screens retired 2026-11-19 (#52, mezo-r36n9.97.3).** The web app was switched off; the frontend paths this doc used to list are in git history.
- **Team chat and evening edition switched off (2026-11-19, `mezo-r36n9.97.8`, spec 2026-11-19 §4.3).** `mezo.feature.team-chat.enabled=false` and `mezo.feature.team-edition.enabled=false` in `application.yml`: both were shown only on the web csapatfal, and their LLM-written lines are not read by the chat, the memory or the iPhone (team-chat facts are captured only from the user's own web replies). The test profile keeps `team-chat=true`; edition ITs opt back in per class. **Still on, noted for B8:** konzílium / observation / monthly / portrait (they write the claims and portrait digests of the [Karakter] chat block), reply evaluation (user replies are memory notes), maturity snapshot. Guard: `WebOnlyGeneratorsOffIT`.
- **Quiet window moved (2026-11-19, `mezo-r36n9.97.7`).** The team chat's do-not-disturb window is now `TeamChatProperties.quietHours` (`mezo.character.team-chat.quiet-hours`, default 22:00–07:00, unchanged behaviour); `NotificationProperties` left with the browser web push.
- **Back control = „vissza oda, ahonnan jöttél" (Folyadék F1, `mezo-n4wf5.1`, 2026-10-09).** This area's pure-navigation back handlers (`PageHead` / `FrameBack`) now pass `history` + a `fallback` route (the route the page used to hard-code): inside the app frame the shell title bar draws the back control and it pops history when there is in-app history, else goes to the fallback; the page draws its own button only where no title bar is mounted, so back-chip labels in this doc describe that fallback button. Stateful backs (wizards, replace/state navigations, inline closers) keep their own handler. See [`_platform-design-system.md`](_platform-design-system.md) §3 *The frame*.

- **Team chat quiet window is OFF in integration tests (`mezo-tielp`):** the open path's one
  wall-clock decision lives in its own bean, `TeamChatQuietHours` (`contains` gates `open` /
  `releaseOvernight`, `inEvening` gates the push). `AbstractIntegrationTest` imports the `@Primary`
  `TestTeamChatQuietHours`, which answers "not quiet" unless a test calls `enforce()` (reset before
  every test). Reason: `TeamChatEventListener` opens at `Instant.now()`, so with the real
  22:00–07:00 window 21 cases in five classes failed whenever CI ran at night. A test that is ABOUT
  the window enforces it and passes explicit clock times; the real arithmetic is pinned by
  `TeamChatQuietHoursTest`. New team-chat ITs need nothing — but must not assume the window blocks.
- **Team chat catch-up test clock:** `TeamChatServiceIT.catchUp_resolvesAnOpenThreadWhoseLatestTraceIsClear`
  opens its setup thread at a fixed daytime hour. Backdating from `Instant.now()` can land inside
  configured quiet hours (22:00–07:00), where `TeamChatService.open` correctly returns empty and
  makes the test depend on when CI runs.

- **Detector catalog is narrower than spec §5's v1 wishlist, but rounds 1–3 closed the
  physiological, Edzés-side, fuel/cycle, and psziché/viselkedés-meta cross-domain gaps** (S7
  closed the polish items — HU decimal-comma formatting, switch-gated beans, honest
  streak-capping; `mezo-1gim.15` round 1 then added eight new detectors, all Edzés & test domain;
  round 2 added seven more, all Fuel & ciklus domain; round 3 added twelve more, all Psziché &
  viselkedés-meta domain). Spec §5 names ~22 detector keys, several as variants noted under one
  bullet (the `logging-gap` bullet covers "N consecutive days without meal logs (also variants:
  weight, check-in, journal silence)"). 32 are implemented: `checkin-gap`, `journal-silence`,
  `logging-gap`, `under-logging` (the meta-behavior/single-domain group, owned by
  `drill`/`pszichologus`/`taplalkozo`), `journal-note` (a shipped detector that is NOT one of
  the spec's named keys — it surfaces raw journal text; treat it as an addition beyond §5, not a
  §5 key ticked off), the physiological group (`rir-calibration`, `niggle-map`,
  `hr-recovery-trend`), two of the cross-domain group (`sport-interference`,
  `sleep-performance-chain`), three more additions beyond §5 from the round-1 design spec
  (`docs/superpowers/specs/2026-08-31-character-round1-edzes-test-design.md`): `meso-adherence`,
  `progression-adherence`, `avoidance-pattern` (all `edzo`-owned except the last, `drill`-owned),
  and — from the round-2 design spec
  (`docs/superpowers/specs/2026-09-01-character-round2-fuel-ciklus-design.md`) — the remaining two
  cross-domain group keys (`comfort-eating`, `taplalkozo`-owned; `med-cycle-covariance`,
  `doki`-owned) plus three more additions beyond §5: `macro-adherence`, `hydration-consistency`,
  `protein-training-mismatch` (all `taplalkozo`-owned) and `late-eating-pattern`
  (`szomnologus`-owned), `stack-skip-pattern` (`drill`-owned) — and, from the round-3 design spec
  (`docs/superpowers/specs/2026-09-01-character-round3-psziche-viselkedes-design.md`), the
  character-traits group (`resilience`/`all-or-nothing` folded into `streak-break-response` and
  `restart-pattern`, `promise-vs-delivery`, `self-calibration`, `decision-profile` — all shipped)
  and the remaining meta-behavior detectors (`retro-logging-ratio`, `checkin-latency`,
  `night-activity`) plus three more additions beyond §5: `decision-review-backlog`,
  `checkin-slot-drift` (both `drill`-owned), `gratitude-focus` (`antropologus`-owned) and
  `needs-domain-imbalance` (`pszichologus`-owned) — and, from the round-4 design spec
  (`docs/superpowers/specs/2026-09-01-character-round4-kapcsolatok-ai-meta-design.md`), the last
  eight: the remaining cross-domain group (`people-mood-link`, `weekend-gap`, both
  `antropologus`), plus three more additions beyond §5 — `mention-context-shift`
  (`antropologus`), `chat-topic-shift` (`pszichologus`) — and, in the new META dimension
  (`self-audit`, `szkeptikus`-owned, see [ADR 0034](../decisions/0034-meta-dimension-companion-self-audit.md)),
  `knowledge-rejection-pattern` (ÉRZÉKENY — the fourth of the spec's named "cross-domain" keys,
  its subject reworked to the system per §4.1 below), `prediction-calibration`,
  `quest-completion-calibration`, `experiment-outcome-ledger` (three more additions beyond §5).
  Only the `logging-gap` bullet's `weight` variant (no `WeightGapDetector` exists) is **not
  implemented** — `mezo-1gim.15` is otherwise closed; `mezo-1gim.12` tracks the `weight-gap`
  remainder. Practically: every expert now receives a nightly-detector-sourced observation,
  **including the Szkeptikus** — `antropologus` via round 3's `gratitude-focus` (`edzo`, `doki`,
  `szomnologus`, `drill`, `taplalkozo`, and `pszichologus` already did, via rounds 1–3), and the
  Szkeptikus via round 4's four `self-audit` detectors, the first time an observer outside the
  7 `EXPERTS` catalog produces nightly-detector-sourced observations at all.
- **Round 3 widens the read layer with seven more sources and two more one-way dependency edges**
  (round-3 design spec, `mezo-1gim.15`). `CharacterSignalReads`/`TrendWindow` gained daily
  intentions (focus count + `reflection` enum), the decision journal (`writtenOn`/`reviewedOn`/
  `reviewDue`/`outcomeRating`/`textPreview`), gratitude entries (`occurredOn`/`lifeArea`),
  Életjel days (`NeedsDayEntity` — the six domain scores, `greenCount`, `allGreen`, and its own
  persisted `streakDays`), check-in slot rows (`slotTime`/`writtenAt`/`notePreview`, not just the
  scale values rounds 1–2 already read), the user's own chat timestamps, and a flat
  logging-latency series pairing each record's "about" date with the date it was actually
  written, gathered across eleven sources (gym, futás, sport, alvás, súly, étkezés, check-in,
  napló, hála, döntés, fókusz). `character →
  intention` and `character → needs` are two new one-directional dependency edges (§5) — safe the
  same way `character → proactive`/`character → journal` already are, because neither `intention`
  nor `needs` imports back from `character`. Three read choices are traps a future round could
  get wrong by "simplifying":
  - `CheckInEntity.savedAt` is overwritten on every upsert (`CheckInService.save()` sets it every
    time, edit or not) — `createdAt` (`@CreationTimestamp`, `updatable = false`) is the only
    column that actually preserves first-write time, which is why `checkin-latency` reads
    `createdAt`, never `savedAt`.
  - `notification_schedule` is deleted and reinserted wholesale, per category, on every save
    (`NotificationScheduleService`) — it keeps NO history, so it cannot answer "what slot was
    scheduled on day X" for a past day. A check-in row's own `slotTime` is the only historically
    faithful nominal time, which is why both `checkin-latency` and `checkin-slot-drift` read it
    off the check-in row itself rather than the schedule table.
  - `GamificationProfileEntity` holds one live row per user (current streak, coins, level) with no
    daily history — it cannot answer "was day X part of an all-green streak". `NeedsDayEntity`'s
    own `streakDays` column, persisted per day, is the only per-day streak history in the system,
    which is why `streak-break-response`/`restart-pattern` derive breaks from consecutive
    `NeedsDayEntity.allGreen` rows rather than from the gamification streak.
- **Round 3's overfiring protection adds a limit to the state-change-gate idiom: where absence
  IS the signal, a new-data pre-filter is wrong** (round-3 design spec §5, `DetectorGates`
  javadoc). A decision-review backlog grows because time passes, not because a row is written; a
  streak breaks, and a check-in slot dies out, precisely on a day when NOTHING is written for
  that source. Gating those detectors on "new data for this source today" would silence exactly
  the transition each one exists to catch. So `DetectorGates` gained only three new methods this
  round (`newIntentionData`, `newDecisionData`, `newGratitudeData`) — `self-calibration`,
  `checkin-latency` (both reuse round 2's `newCheckinData`), `promise-vs-delivery`,
  `decision-profile`, and `gratitude-focus` use one; the other **seven** of the twelve —
  `decision-review-backlog`, `streak-break-response`, `restart-pattern`, `retro-logging-ratio`,
  `night-activity`, `checkin-slot-drift`, `needs-domain-imbalance` — carry no new-data pre-filter
  at all and rely on their own state-change gate alone.
- **Round 4 introduces the META dimension kind and the claim-subject rule, and closes the
  pre-filter idiom entirely** (round-4 design spec §4.1–§4.3, `mezo-1gim.15`; [ADR
  0034](../decisions/0034-meta-dimension-companion-self-audit.md)).
  - **The subject rule**: the claim's SUBJECT decides which dimension it lands in, never the
    data's source. `knowledge-rejection-pattern` reads Daniel's own accept/reject decisions but
    is about the companion's suggestion quality, so it is `self-audit`/`szkeptikus`-owned;
    `chat-topic-shift` reads the companion's own tool-call log but is about Daniel's
    conversation habits, so it stays a CORE (`mental`) detector.
  - **Round 4 uses no new-data pre-filter at all** — the pre-filter and the state-change gate
    combined can swallow a transition that happened on a quiet day (state moved by window
    ageing, gate closed; next data day both sides already equal). The five round-3 detectors
    that still carry a pre-filter (`self-calibration`, `promise-vs-delivery`, `decision-profile`,
    `gratitude-focus`, `checkin-latency`) inherit this flaw — tracked in a follow-up bd, see the
    round-4 spec §9.
  - **Three honesty proxies**, all named in the detector's own summary text: a Tudástár fact
    decision's date is approximated by the candidate's `createdAt` (`learned_fact` has no
    `decidedAt`); a prediction's close date is `validTo + 1`; a prediction's/an
    experiment's/a challenge's status mutates in place with no timestamp, so a catch-up run sees
    today's status for a past day, never the day's own.
  - **`contextLabel` is the people classifier's output** — a structured, closed DB-CHECK set
    written by the mentions feature's own nightly LLM classifier — never the mention `excerpt`;
    `mention-context-shift`'s detector reads that field, not raw text. `tone`/`intensity` are
    deliberately unused: mood is the user's own check-in scale, not a machine estimate of it.
  - **Weekend = Saturday/Sunday in the server zone** (`weekend-gap`) — a named, accepted
    limitation (no obligation-schedule data exists to do better), not a Roenneberg-style
    workday/free-day split.
- **Detector beans are switch-gated, not just no-op** (S7). Each of the 47 detectors carries
  `@ConditionalOnProperty(CHARACTER_SWITCH)` directly, so with the switch off the beans don't
  exist at all — `CharacterApiSwitchOffIT.the_detector_beans_are_absent` asserts every detector
  bean and `DetectorRegistry` itself are absent from the context, not merely quiet.
- **Round 2 inverts which half of the overfiring protection does the work** (round-2 design spec
  §6). Round 1's sources are episodic (a gym session or a run happens a few times a week), so
  "new data for this source arrived today" was a genuinely selective gate. Round 2's sources —
  meals, water, check-ins, supplement intakes — arrive every single day, so that same gate is
  nearly always open; left alone it would re-announce an unchanged 14-day pattern nightly. So for
  round 2 **the state-change gate is primary, and every one of the seven detectors has one**: each
  exposes its finding as a `String` state computed as of a date (a band, a direction, a headline
  bucket, an offender key — null when it does not qualify), and `detect()` fires only when the
  state as of `day` is non-null and differs from the state as of `day − 1` — the round-1
  `hr-recovery-trend` gate, generalised from one detector to all seven. The renamed
  `DetectorGates` (was `RoundOneGates`) new-data check stays only as a cheap pre-filter
  (`newMealData`/`newWaterData`/`newStackData`/`newCheckinData`/`newDoseData` beside the existing
  five). `comfort-eating` additionally requires a minimum number of paired days AND a minimum
  number of days in BOTH mood groups (a covariance computed against an empty contrast group is
  not a covariance); `med-cycle-covariance` requires a minimum number of usable cycle DAYS — 14
  of them, not a number of complete cycles. Below those thresholds they are silent, not noisy. `stack-skip-pattern` carries one documented widening mirroring `meso-adherence`'s shape:
  it also fires when the observed day itself carries a miss for the offending item even though
  the state string is unchanged, so a second consecutive skipped day is not swallowed.
- **A round-2 state string must never carry a moving COUNT** — the rule that makes the gate above
  actually work. A count that shifts as the 14-day window slides (or as a normal user simply logs
  another day) differs between `day` and `day − 1` on almost every night, so a count-valued state
  re-announces an unchanged — or even an IMPROVING — pattern as news, which is exactly what the
  gate exists to prevent. So each of the seven states is purely qualitative: `macro-adherence` and
  `hydration-consistency` a band, `comfort-eating` and `protein-training-mismatch` a presence
  marker, `med-cycle-covariance` `metric:cycleDay:direction` with **no** magnitude (a continuous
  delta drifts nightly, and this is the sensitive medication signal), `stack-skip-pattern` the
  offending item key alone, `late-eating-pattern` its own qualitative finding. The exact counts
  still reach the user — in the SUMMARY, which is not the gate.
- **`med-cycle-covariance` drops `stale` cycle days rather than trusting the clamp.**
  `MedicationCycleService` deliberately CLAMPS a cycle day when the last dose is older than one
  full cycle (a product decision for the Fuel UI); left alone that clamp would pile weeks of
  no-dose days into the detector's last bucket. The read layer instead marks
  `MedCycleDayPoint.stale = daysSinceDose + 1 > cycleLengthDays` and the detector drops those days
  before bucketing — the one place the character read layer deliberately reads more precisely
  than the source service exposes. Crucially it recomputes that distance from the SAME day
  authority `MedicationCycleService.derive` uses — the dose's `administeredDate` column, exposed
  additively on the internal `MedicationCycle` DTO as `lastDoseDate` — and not from a local date
  re-derived from the dose INSTANT in the server zone. Those two disagree whenever the server zone
  differs from the offset the dose was logged in: a late-evening dose maps to a different local
  date, `stale` flips a day early, and `DetectorGates.newDoseData` (which requires
  `daysSinceDose == 0`) never sees the dose day at all.
- **`stack-skip-pattern`'s "kihagyás" is derived, never a stored row**, and the derivation
  respects the product's own rest-day rule (FE precedent `features/fuel/logic/projectStackDay.ts`):
  an item placed in a peri-workout zone (`pre_workout`/`post_workout`) on a day with no completed
  gym session is **not** a miss — it either displaces to its `restDayFallback` zone or is
  deliberately skipped, so it is simply not "expected" that day. Every other item is expected
  daily; "taken" means an intake row exists for that `pantryItemId` that day, slot-agnostic
  (matching the FE's legacy-intake tolerance). Expectation is additionally bounded BELOW by the
  item's own `startedOn` (its `createdAt` as a `LocalDate` in the JVM default zone, carried on
  `DetectorInput.StackItem`): an item added today was never expected last week, so the loop starts
  at `max(asOf − 13, startedOn)` and the denominator shrinks with it. Without that bound, adding
  Kreatin today and taking it would be announced the same night as "13 napon maradt ki a tervezett
  14 napból" — fabricated misses. This is §4.3's "a day with no active protocol contributes
  nothing (absent, not zero)" applied at the item-day level, where it had only ever been
  implemented as the whole-context null.
- **`TrendWindow.gymEightWeeks` now has real consumers.** Round 1 gathered this field but never
  read it (documented as a deliberate leftover); round 2's `protein-training-mismatch` and
  `stack-skip-pattern` are its first readers — both need gym days as of two different `asOf`
  dates (today and yesterday), which only the 8-week raw series makes possible without a second,
  duplicated read.
- **`LoggingGapDetector` caps its streak count honestly at the read window's boundary.** The
  domain read only looks back 14 days, so a streak that reaches 14 could actually be much
  longer; past that point the detector reports "legalább 14 napja nincs étkezés logolva"
  instead of asserting a precise day count (and drops the now-meaningless "utolsó:" clause).
- **Numbers embedded in detector prose render with a Hungarian decimal comma,
  deterministically.** `UnderLoggingDetector.huNumber` renders `BigDecimal.toPlainString()`
  with `.` replaced by `,` — never `BigDecimal.toString()` (whose exponent form can leak) or a
  locale-dependent `NumberFormat` (whose output would vary with the JVM default locale).
- **Bootstrap's evidence corpus now matches spec §6's full source list** (S7 widening,
  `CharacterHistoryReads`): daily-summary narratives (newest 60), CONFIRMED patterns
  (newest 60), prompt-eligible knowledge facts (top 40 by reinforcement, 300-char cap), weekly
  reviews (newest 60, fanned out to EVERY expert, 300-char summary cap), journal entries
  (newest 60, routed to `pszichologus` only, 300-char cap), and active `LIFE_EVENT` graph nodes
  (newest 40, routed to `antropologus` only, 300-char title cap). `character → proactive`
  (`WeeklyReviewRepository`) and `character → journal` (`JournalEntryRepository`) are new
  one-directional dependency edges — safe because neither `proactive` nor `journal` depends on
  `character`, unlike `companion → proactive`, which DOES close a cycle and is why the
  `WeekReviewSource` port exists instead of a direct repository import (see
  `CharacterHistoryReads`'s class javadoc for the full reasoning `ArchitectureTest` enforces).
- **`[Karakter]` prompt wiring now reaches all four narrative surfaces** (S7). `ChatService`,
  `MemoirGenerator`, `PredictionGenerator`, and `WeeklyReviewGenerator` all inject the block via
  the same `ObjectProvider<CharacterPromptSource>` + `""`-when-absent idiom —
  `WeeklyReviewGenerator`'s injection point sits next to its own "ÚJ TÉNYEK" section in
  `gather()`, the deliberate insertion point since that generator never called
  `KnowledgeFactService.renderPromptBlock` directly (unlike the other three).
- **Confidence ceilings differ by path, deliberately, and there are TWO different konzílium
  clamps, not one.** `KonziliumVerdictRound`'s own accepted-ruling clamp (Mezo's ruling
  confidence, and — mirrored defensively — a NEW claim's confidence in `ClaimLifecycle`) is
  `[0.30, 0.90]`. Separately, `ClaimLifecycle`'s UP/DOWN "MOVE" path — used when a ruling
  doesn't carry an explicit numeric confidence, applying the default `±0.10` step instead — is
  a wider `[0.05, 0.95]`; `CharacterFeedbackService`'s own javadoc calls this out explicitly as
  "the konzílium's own, higher 0.95 ceiling". User "talál" feedback only ever adds `+0.05`
  capped at a still-lower **0.85** — a self-confirmation from the user alone can never saturate
  a claim to near-certainty without independent evidence (`CharacterFeedbackService`). "nem
  igaz" is immediate `RETIRED`, no konzílium round-trip needed. The legacy `PONTOSITOM` feedback endpoint never moves
  confidence directly — the free text is logged as a top-salience `user` observation and left
  for the owning expert(s) to weigh at the
  next konzílium; an unaddressed correction is logged (WARN), not silently dropped
  (`CharacterConferenceService.warnUnaddressedUserFeedback`).
- **The chair's dossier block is capped, and says so when capped** (mezo-lghn).
  `KonziliumVerdictRound.loadDossier` shows at most `mezo.character.conference.max-dossier-claims`
  (80) ACTIVE claims to the chair — over that, the kept slice drops the oldest-`updated_at` claims
  first (a claim nobody has touched in a year is the least useful context for this week's
  decision), then the survivors are re-sorted by confidence for display. When capped, the
  `Dosszié:` block appends an explicit "A lista a legfrissebb N állításra van szűkítve — nem a
  teljes dosszié." line — a silently trimmed dossier would let the chair conclude "we hold nothing
  like this" from an absence the code created, not the user's actual history.
- **The sensitive-write guardrail is enforced in `KonziliumVerdictRound.toRuling`, in Java, not in
  the prompt — and it fails CLOSED.** Accepting a `sensitive` proposal requires an affirmative
  `KEEP` or `WEAKEN` from the Szkeptikus; a `KILL`, a **`null` verdict** (that round returned blank
  or unparseable JSON, or parsed fine but skipped this index — both leave that index with no
  verdict) and an unrecognised grade all block it
  (`lacksSensitiveClearance`). The rule is keyed as "every kind except `DOWN`/`RETIRE`" (those two
  demonstrably weaken the dossier and are always safe), **not** as "`NEW`/`UP`" — keyed the latter
  way, a null or misspelled `kind` would slip past the check unguarded, the same fail-open mistake
  as treating a missing verdict as clearance. A blocked accept becomes a rejection with a
  **system-authored** reason (`SENSITIVE_BLOCKED_REASON`, never the chair's own accept text),
  `note=NOT_FOR_DOSSIER`, and a `log.warn`.
- **The `DOWN` exemption is made true, not assumed.** The guardrail above lets a sensitive `DOWN`
  through without Szkeptikus clearance on the premise that the move only weakens the claim — true
  by construction for `RETIRE` (it removes the claim, so there is no number left to abuse) but only
  an assumption for `DOWN`, because `ClaimLifecycle`'s `±0.10` step applies only when a ruling
  carries no explicit confidence; `applyMove` otherwise writes the chair's own number AS-IS. So
  `toRuling` forces an **uncleared** sensitive `DOWN`'s confidence to `null`, handing the move to
  that deterministic step off the claim's real current value — guaranteed to weaken. Without this,
  the chair could accept a `DOWN` at a *higher* confidence than the claim currently holds and
  strengthen it through the very exemption that exists for weakening. With Szkeptikus clearance
  (KEEP/WEAKEN) the chair keeps its own number. A `RETIRE` needs no such treatment — it removes the
  claim, so there is no number to abuse.
- **Accepting a `RETIRE` does nothing until the chair names the effect** (`mezo-wh7df`, 2026-12-17). A bare
  `accept` could not say "keep it, but weaker": in a replay Opus accepted three retirements while its reason
  described a downgrade, and the claims would have been deactivated. The ruling now carries `effect`:
  `REMOVE` deactivates the claim; `LOWER` keeps it and runs as a `DOWN` (`asDown`), so every `DOWN` rule above
  applies, and a number that is not below the current confidence is dropped in favour of the lifecycle's
  step. A missing or unrecognised effect fails CLOSED: rejected with `RETIRE_UNCLEAR_REASON`, claim untouched. The
  deliberation still shows the proposal as a `RETIRE`, so a lowered one's reason starts with "Nem töröljük, csak
  gyengítjük." Every `RETIRE` gets its own transcript line, never the "nothing to add" aggregate, and a removal
  carries no confidence. `applyMove` never lets a `DOWN` raise the row, even when two proposals of one council
  target the same claim. The check reads the
  field, not the prose: a chair that writes `REMOVE` while arguing for a downgrade would still delete.
- **`skepticLine` renders an explicit "gave no answer" line** (`SKEPTIC_NO_ANSWER`, "nem adott
  választ erre a javaslatra") for a proposal index the Szkeptikus never answered — on the
  transcript turn and in the chair's `skepticVerdictsBlock` prompt section alike, from one shared
  helper, so the two surfaces can never disagree about what the Szkeptikus said. It used to
  synthesise `KEEP — nincs ellenérv` there, which told the chair the Szkeptikus had approved
  something it never saw.
- **The chair's turn carries a per-proposal line only where its ruling added something**
  (`addsSomething`); pure ratifications — no dissent, no note, a confidence word unchanged from the
  Szkeptikus's own suggested strength — collapse into one aggregate "P2, P4: a Szkeptikus érvét
  elfogadom, nem teszek hozzá." line instead of a per-proposal paraphrase. Confidence in that turn
  is rendered as a WORD (`CharacterConfidenceWords.word`) — it used to print a raw decimal into a
  user-facing surface, against the invariant `CharacterConfidenceWords`' own javadoc states.
- **The "adds something" rule exists twice on purpose** — `KonziliumVerdictRound.addsSomething`
  (Java, for the prose transcript at write time) and `ConferenceThreadCard.chairAddedSomething`
  (TypeScript, for the structured envelope at read time). Different surfaces, different languages,
  no shared runtime; both are covered by tests asserting the same cases. If you change one, change
  the other. Relatedly, `ConferenceDeliberationEnvelope`'s new `SkepticVerdict.suggestedConfidence`
  and `ChairRuling.dissent`/`note`/`suggestedDimensionKey` fields are nullable so a conference
  persisted before this change still deserializes (Jackson reads an absent field as `null`, no
  migration needed); `LegacyTranscriptParser` passes `null` for all of them explicitly when
  deriving a legacy thread, because those meetings genuinely recorded none of this.
- **`MONTHLY` conferences reuse the `week_start` column** to store the month's first day
  (`CharacterMonthlyService`) rather than adding a new column — a deliberate reuse, not a bug;
  don't be surprised reading raw rows.
- **Monthly cron checks every Sunday from the first Sunday onward.** A missed first-Sunday
  execution is recovered on a later tick; the owned month record prevents rerunning a completed
  synthesis. `mezo.character.monthly.cron = "0 0 20 * * SUN"`.
- **Chapter retirement is implemented** (monthly pass, `CharacterMonthlyService.retireStaleChapters`):
  a `CHAPTER` dimension with zero ACTIVE claims and `updated_at` older than
  `mezo.character.monthly.stale-chapter-days` (90d default) is soft-deleted, appending a
  `CHAPTER_RETIRED` outcome change. CORE dimensions are never eligible.
- **FE shipped, with deliberate deferrals** (§2, `mezo-1gim.13` Tasks 1–5): the hero renders
  WITHOUT a self-portrait bio line — the backend serves no such field, and inventing prose
  client-side would violate the honest-states axiom; the "Történet" portrait-revision timeline
  is spec-stated out of scope (never v1, see below); a konzílium "unread" signal is only the
  hub tile's "generated in the last 3 days" heuristic, not a real read/unseen flag (none
  exists on `CharacterConferenceSummary`). The conference list row's missing outcome count was
  the one deferral from that list that later shipped — see the `mezo-sp9w` redesign in §2 and
  the `ConferenceOutcomeCounts` contract addition in §4.
- **Out of scope, spec-stated (never / not v1)**: the "Történet" (portrait-revision-timeline)
  view, the identity-hero live self-portrait bio line, any expert direct-messaging to the user
  (IDENT-1, never), any outward action from Karakter (IDENT-2).
- **Gépterem shipped, S9-specific deferrals/rulings** (`mezo-1gim.14`): `inventory.ts`
  (Adatforrások' Tervezett content) is deliberately STATIC — it IS the `mezo-1gim.15` ("MINDENT
  be") working checklist, not a live catalog read, and most of its remaining `det` keys name
  detectors that don't exist yet (see the detector-catalog ledger above); its own header comment
  says rows are expected to move OUT of `inventory.ts` and (if fully wired) INTO
  `DetektorokPage`'s real detector list as `mezo-1gim.15` lands each round for real — all four
  rounds — round 1 ("Edzés & test"), round 2 ("Fuel & ciklus"), round 3 ("Psziché &
  viselkedés-meta"), and round 4 ("Kapcsolatok & AI-meta") — did this move: their twenty-five
  combined reads are now `INVENTORY_READS` rows, their thirty-five combined detectors are now
  `DetektorokPage`'s catalog rows, and `INVENTORY_ROUNDS` is now `[]` — don't treat this module as
  runtime truth for what's left (there is nothing left; `INVENTORY_LATER`'s Szezonalitás/Memoár
  tail is the honest exception, see §2). The
  Feed's ⚙ has no `runId` to key off (`CharacterFeedItem` never carried one — it's a merged
  observation+diff view, not run-scoped) — it resolves the matching run CLIENT-SIDE by the
  observation's own local calendar day against a `useCharacterRuns` window spanning the feed's
  visible items (clamped to the 62-day range cap), matching NIGHTLY rows only; when no such row
  exists the ⚙ is simply absent rather than a dead button. The kör mini-pages use a path param
  (`/kor/:n`, `DimensionsPage`'s discrete-item sibling idiom), not `?kor=` — the brief's own
  explicit fork, decided because the (originally four, now zero) rounds were discrete indexed
  items, not a continuous steppable range like FutasokPage's week window; the route and its
  not-found branch stay live even with an empty index. `DetektorokPage`'s
  "who" (owning expert) per detector is taken from the REAL `DetectorSignal` argument in each
  detector's source, not the design prototype's `DETECTOR_CATALOG.who` guess — two of the
  original five differ (`logging-gap` and `journal-silence` are both really `drill`-owned, not
  the prototype's
  `taplalkozo`/`pszichologus` guesses respectively); the eight round-1 additions, the seven
  round-2 additions, the twelve round-3 additions, and round 4's eight additions were all
  verified the same way and all matched their design spec's owner column with no drift.
- **Companion tone guardrail** for `sensitive` claims (self-calibration,
  knowledge-rejection-pattern classes per spec §3) is a persona-prompt instruction inside the
  Szkeptikus/proposal prompts, not a separately enforced code gate — there is no automated test
  asserting the mirror/question phrasing; it rides the same trust-the-persona-prompt model the
  rest of the companion stack uses.
- **The claim id lives on the observation's signal reference, never in its user-facing text**
  ([ADR 0037](../decisions/0037-konzilium-cross-talk-round.md), `mezo-xlvr`).
  `CharacterFeedbackService` used to prepend `"[<claimId>] "` directly onto the feedback
  observation's `text`; that prefix is gone — `text` now carries only the user's own words. The
  claim id instead lives where it already had a home, the observation's `signals` envelope
  (`refIds[0]` on the `user-feedback` signal). Two places rebuild the bracketed evidence marker
  from THAT reference rather than from text: `KonziliumProposalRound`'s per-observation
  evidence-line builder reads it back off `observation.getSignals()` to reconstruct the
  `[<claimId>] ` prefix for the proposal prompt, and `CharacterService` strips any leftover
  legacy prefix from OLD rows at read time via `ObservationText.stripClaimIdPrefix` (a
  read-time cleanup, not a migration — nothing is rewritten in the database).
- **A round whose answer failed to parse produces no verdict — never a fabricated default**
  ([ADR 0037](../decisions/0037-konzilium-cross-talk-round.md)). In the structured
  `ConferenceDeliberationEnvelope`, an item's `skeptic`/`chair` field is nullable on purpose,
  and the two sides of the round are deliberately split in two:
  - the **claim lifecycle** always gets an index-complete ruling list — `toRuling` returns a
    rejected `ClaimRuling` shell ("nem került döntésre") for an index the Integrátor never
    answered, because an unparsed round must accept nothing;
  - what is **shown** comes from `KonziliumVerdictRound.Result#shownRulings()`, which is EMPTY
    when the Integrátor's own answer never parsed, so every item's `chair` stays null and the UI
    says that round gave no answer. Those defaults are a lifecycle safety net, never something
    the chair said.

  The same rule holds on the Szkeptikus side: verdicts are emitted only for the proposal indexes
  it actually answered (an unparsed round emits none at all), so an unanswered index leaves
  `skeptic` null instead of carrying a fabricated KEEP / "nincs ellenérv". A legacy-derived
  thread (§3) can leave either null wherever `LegacyTranscriptParser` never matched a
  verdict/ruling line for that claim index. The FE's `ConferenceThreadCard` renders a plain
  "Ez a kör nem adott választ erre az állításra." for a null `skeptic`/`chair` instead of
  inventing a verdict, and the collapsed-thread summary shows "Nincs döntés" — in its own
  neutral badge, not the rejected one — rather than defaulting to accepted/rejected. An accepted
  item's badge names what actually happened to the dossier, by the proposal's `kind`
  (NEW → "Bekerült", UP → "Megerősítve", DOWN → "Gyengítve", RETIRE → "Nyugdíjazva", unknown →
  "Elfogadva"), and the thread header counts "N állítás · M elfogadva".
- **A derived legacy thread must be able to PROVE its index** (`mezo-xlvr`).
  `LegacyTranscriptParser` rebuilds the proposal index by numbering each expert turn's claim
  lines — but a proposal's text is appended verbatim and may contain a newline, which would
  shift every later index and hang the wrong verdict/ruling on a claim. Each expert turn's
  header states its own proposal count ("`<Név>: N javaslat …`"); when a turn's line count
  disagrees with that N (or the header states no N), `parse` returns `null` for the WHOLE
  conference and `CharacterService` serves `deliberation` as null — the FE then falls back to
  the prose view. Null means "no thread view for this meeting"; an empty array would claim the
  meeting had no threads, so the field is never served empty.
- **The `effect` source is code-authored text, not an LLM-rewritten one, and deliberately owns no
  state of its own (Emlékezet S5, `mezo-d6ivw.5`).** Unlike Falat/Derű, which each read several
  facts and assemble a sentence, `effectCandidate` takes the single strongest row off a shared
  companion read model (`EffectLinkService.gatedEffects`, same data the proactive apropó matcher
  reads — [`proactive.md`](proactive.md) §3) and bakes the hedge ("együttjárás, nem ok-okozat")
  straight into the body string; there is no dedicated cooldown table the way the apropó matcher's
  `proactive_memory_use` is one, because `EditionSelector`'s existing 7-day repeat-ban + per-source-
  key cap already does that job for every source, and adding a second cooldown mechanism for just
  this one would double-govern the same "don't repeat yourself" concern. `EditionCandidateCollector`
  reads `TeamEditionReads.gatedEffects`, never `EffectLinkService` directly — the facade owns every
  companion-read seam this collector uses, keeping the collector's own dependency list to one class.
- **Learning pause — batch gates (mezo-rrjxe, "Most ne tanulj").** A paused local day yields no character observation (`CharacterObservationService.generateForDay`), no council run (`CharacterCouncilService.run`) and no evening edition (`TeamEditionService.run`); a week paused end to end gets no weekly konzílium (`CharacterConferenceService.runWeekly`; a partly paused week keeps its other days), and the monthly deep read does not run while a pause is open. The detectors never see paused text: `CharacterSignalReads` filters journal, gratitude, decision and chat rows (and the log-latency points) created inside a pause. A reply or a feedback answer given during a pause is still stored and still moves its claim (an explicit act), but `CharacterReplyService` and `CharacterFeedbackService` derive no observation from it. `CharacterMaturityJob` is NEUTRAL (it only counts existing claims). Gate test: `LearningPauseCharacterIT`. An edit made during a pause to an older row is caught too: a Postgres trigger writes `learning_pause_taint(table, row)` whenever a prose column changes while a pause is on, and `LearningPauseService.isTainted` / `LearningPauseSql.notPaused(alias, table)` exclude tainted rows (`LearningPauseTaintIT`).
- **A finished day is looked at again when its signals change (`mezo-r36n9.585`).** The nightly pass used to ask each
  expert about a day once, so a workout logged two days late, or a corrected night, never reached them.
  `CharacterRunLog` now keeps the marks of the signals a day was judged on (`detector_keys.seen`: detector key + a digest
  of its wording). On the nights that follow, `CharacterObservationService.secondLook` runs the detectors again, asks
  **only the experts whose signal is new or changed**, and takes back an observation whose signal no longer holds,
  unless the council has already discussed it or he has answered it. An expert that gave no usable answer stays open
  for the next night; a day judged before this change only gets its marks written down, no new question.

## 10. Key files

Szakértők S1 (`mezo-r36n9.362`): `feature/character/service/szakertok/{SzakertokCatalog,SzakertokCardPicker,SzakertokFeedService}.java` · `entity/CharacterSzakertokDayEntity.java` · `repository/CharacterSzakertokDayRepository.java` (+ `CharacterClaimRepository.findAskable`) · `service/CharacterFeedbackService.java` (`NEM_TUDOM`, stamps).

Social additions: `service/CharacterReplyService.java` (owned save/list/retry), `CharacterReplySourceResolver.java` (source snapshots), `CharacterReplyProcessing.java` (leased atomic outcome), `CharacterReplyEvaluation.java` (audited targeted evaluation), `CharacterReplyWorker.java` (async/recovery), `CharacterReplyMemorySource.java` (memory source); `entity/CharacterReplyEntity.java`, `repository/CharacterReplyRepository.java`, `config/CharacterReplyProperties.java`. Frontend: `data/character/characterReplyHooks.ts`, `components/CharacterPostCard.tsx`, `CharacterReplyThread.tsx`, `CharacterHeader.tsx`, `sheets/CharacterEvidenceSheet.tsx`. Tests: `CharacterReplyApiIT.java`, `characterReplyHooks.test.tsx`, `CharacterReplyThread.test.tsx` and social feed/navigation tests.


**Backend — feature package** (`backend/src/main/java/io/mrkuhne/mezo/feature/character/`):
- `config/CharacterProperties.java` — every `mezo.character.*` tunable (§ below)
- `controller/CharacterController.java` — every `character.yml` operation (20 as of 2026-09-26;
  see §4 API), `CHARACTER_SWITCH`-gated at minimum (`GET /edition` needs no
  extra switch — `TEAM_EDITION_SWITCH` gates the writer, not this read)
- `entity/` — `CharacterDimensionEntity`, `CharacterClaimEntity`, `CharacterObservationEntity`,
  `CharacterConferenceEntity`, `CharacterPortraitRevisionEntity`, `CharacterRunEntity` (S9) +
  the typed-jsonb envelope records used by their jsonb columns (`ClaimEvidenceEnvelope`,
  `ClaimFeedbackEnvelope`, `ClaimConfidenceHistoryEnvelope`, `ObservationDimensionKeysEnvelope`,
  `ObservationSignalsEnvelope`, `ConferenceTranscriptEnvelope`, `ConferenceOutcomeEnvelope`,
  `ConferenceDeliberationEnvelope` (mezo-xlvr — nullable, chapter-grouped threads),
  `RunDetectorKeysEnvelope`, `RunExpertKeysEnvelope`)
- `repository/CharacterRunRepository.java` (S9) — `findByCreatedByAndKindAndDay` (the
  idempotency check), the day-range and single-run-by-owner reads the controller/service use
- `detector/` — `CharacterDetector`, `DetectorRegistry`, `DetectorInput`/`DetectorSignal`, the
  original 5 concrete detectors (`CheckinGapDetector`, `JournalNoteDetector`,
  `JournalSilenceDetector`, `LoggingGapDetector`, `UnderLoggingDetector`), round 1's
  (`mezo-1gim.15`) 8 more (`RirCalibrationDetector`, `NiggleMapDetector`,
  `SportInterferenceDetector`, `MesoAdherenceDetector`, `ProgressionAdherenceDetector`,
  `HrRecoveryTrendDetector`, `SleepPerformanceChainDetector`, `AvoidancePatternDetector`),
  round 2's 7 more (`ComfortEatingDetector`, `MacroAdherenceDetector`,
  `HydrationConsistencyDetector`, `ProteinTrainingMismatchDetector`,
  `LateEatingPatternDetector`, `StackSkipPatternDetector`, `MedCycleCovarianceDetector`), and
  round 3's 12 more (`SelfCalibrationDetector`, `PromiseVsDeliveryDetector`,
  `DecisionProfileDetector`, `DecisionReviewBacklogDetector`, `GratitudeFocusDetector`,
  `StreakBreakResponseDetector`, `RestartPatternDetector`, `RetroLoggingRatioDetector`,
  `NightActivityDetector`, `CheckinLatencyDetector`, `CheckinSlotDriftDetector`,
  `NeedsDomainImbalanceDetector`), and round 4's (`mezo-1gim.15`) 8 —
  `PeopleMoodLinkDetector`, `MentionContextShiftDetector`, `WeekendGapDetector`,
  `ChatTopicShiftDetector` (+ its own `ChatToolDomains` tool-name-to-domain map, the backend
  mirror of the FE's `toolDomains.ts`), and the four szkeptikus-owned, `self-audit`-dimension
  detectors `KnowledgeRejectionPatternDetector`, `PredictionCalibrationDetector`,
  `QuestCompletionCalibrationDetector`, `ExperimentOutcomeLedgerDetector` — and the Check-in 2.0
  (`mezo-ck2`) 7 — `PainMapDetector`, `SleepNeedDetector`, `CravingTriggerDetector`,
  `FoodDigestionDetector`, `MoodTextCalibrationDetector`, `MotivationFollowThroughDetector`,
  `SorenessRecoveryDetector` (tests `detector/CheckinTwoDetectorTest`) — + `DetectorGates`
  (renamed from `RoundOneGates` in round 2 — the shared "new domain data since last run" gate
  helpers, now covering rounds 1–3's sources; round 4 adds none, see §9's round-4 no-pre-filter
  rule) + `TrailingWindow` (renamed from `RoundTwoWindow` in round 3 — the shared
  14-day-as-of-a-date windowing + HU decimal formatting helper over the 8-week series, now also
  carrying round 3's longer windows for its episodic sources, e.g. 42 days for decisions, 28 for
  gratitude/restart, plus round 4's 28/42/49-day windows)
- `service/CharacterCoreCatalog.java` — the 7 CORE dimensions + the 1 META dimension
  (`self-audit`, round 4) / `CharacterExpertCatalog.java` — the 7 expert personas + the
  Szkeptikus's own `SKEPTIC` record, outside `EXPERTS` (round 4) (static catalogs)
- `service/CharacterMetaReads.java` (round 4) — the system-side (AI-meta) read composer:
  Tudástár triage decisions, predictions, quests, experiment/challenge outcomes → `MetaWindow`,
  nested into `TrendWindow.meta`; a separate `@Service` from `CharacterSignalReads` (already 28
  dependencies) because these sources describe THE SYSTEM, not the user
- `service/CharacterRunLog.java` (S9) — the run-log writer all four pipelines call; see §3
- `service/CharacterObservationJob.java` / `CharacterObservationService.java` — nightly pass
  (writes the NIGHTLY run row, S9)
- `service/CharacterConferenceJob.java` / `CharacterConferenceService.java` — weekly konzílium
  (writes the WEEKLY run row, S9)
- `service/KonziliumProposalRound.java` / `KonziliumCrossTalkRound.java` (mezo-xlvr —
  `MAX_CROSS_TALK_CALLS = 6`) / `KonziliumVerdictRound.java` / `ClaimLifecycle.java` /
  `ClaimProposal.java` / `ClaimRuling.java` / `ExpertEvidence.java` — the choreography
- `service/DeliberationAssembler.java` (mezo-xlvr) — assembles the three rounds' output into
  `ConferenceDeliberationEnvelope`; `service/KonziliumChapterResolver.java` +
  `KonziliumChapters.java` (mezo-xlvr) — the ONE proposal→chapter resolution the cross-talk
  round and all three konzílium entry points share; `service/LegacyTranscriptParser.java` (mezo-xlvr) — derives
  expert-grouped threads from a pre-`deliberation` conference's prose transcript at read time;
  `service/ObservationText.java` (mezo-xlvr) — strips a legacy `[<claimId>] ` prefix from an
  observation's text at read time
- `service/PortraitWriter.java` — per-dimension portrait rewrite + maturity roll-up
- `service/CharacterMonthlyJob.java` / `CharacterMonthlyService.java` — monthly deep read +
  stale-chapter retirement (writes the MONTHLY run row, S9)
- `service/CharacterBootstrapService.java` / `CharacterHistoryReads.java` — one-time bootstrap
  (writes the BOOTSTRAP run row, S9)
- `service/edition/` (csapatfal H1, `mezo-a9bo7.12`) — `TeamCharacter` (routing registry, the FE
  `logic/team.ts` mirror), `EditionGenre`, `EditionCandidate` + `PriorShowing`,
  `EditionCandidateCollector` (source→candidate, read-only; **Emlékezet S5**, `mezo-d6ivw.5`, added
  `effectCandidate`/`SOURCE_EFFECT`, the `effect`-sourced `MEGFIGYELES` candidate — §1), `EditionSelector`
  (pure scoring/pick function), `TeamEditionReads` (repository-only companion/proactive reads; H5:
  meals as `EditionMeal`, fuel targets, workout windows, check-in days; **Emlékezet S5** added
  `gatedEffects`, a thin `ObjectProvider<EffectLinkService>` pass-through — §1),
  `TeamEditionService` (run/publish, writes the EDITION run row), `EditionVoiceWriter` +
  `EditionVoiceGuard` + `VoicedText` (H3 voice), `GuestSeed` + `VoicedGuest` (H4 guest lines);
  `entity/TeamEditionEntity.java`,
  `TeamEditionPostEntity.java` + `EditionFactsEnvelope`/`EditionRefsEnvelope`/`EditionGuestsEnvelope`;
  `repository/TeamEditionRepository.java`, `TeamEditionPostRepository.java`
- `service/CharacterFeedbackService.java` — TALAL/NEM_IGAZ/PONTOSITOM
- `service/CharacterPromptAssembler.java` — the `[Karakter]` block renderer
- `service/CharacterService.java` / `CharacterSignalReads.java` /
  `CharacterConfidenceWords.java` — reads, detector-input gathering, human-words confidence
  (`CharacterService` also owns `runs()`/`run()`, S9). `CharacterSignalReads.kcalTarget`'s javadoc
  was reworded for the actual-movement budget (`mezo-tb3s2`, 2026-09-28): the SERVED target it
  projects through `DayTargetProjector` is now "base + logged planned + extra movement + balance"
  rather than a day-type pick on planned-training-done ([`fuel.md`](fuel.md) §5) — no detector
  behavior changed, since the method already delegated the whole projection.

**Cross-feature port**: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/CharacterPromptSource.java`
(interface) — consumed by `feature/companion/service/ChatService.java`,
`feature/proactive/service/MemoirGenerator.java`, `feature/proactive/service/PredictionGenerator.java`,
`feature/proactive/service/WeeklyReviewGenerator.java`.

**API contract**: `api/feature/character/character.yml`

**Frontend** (mezo-xlvr, extended `mezo-sp9w`): `frontend/src/features/character/components/ConferenceThreadCard.tsx`
— the thread-view card (collapsed by default; expands to proposal → peer stances →
Szkeptikus verdict → Mezo ruling, persona `PersonaOrb`s + `.kr-thchip` stance chips in the
expanded chain); rendered per thread from `KonziliumPage.tsx` when `conference.deliberation` is
non-empty, falling back to the existing prose-block rendering otherwise. See §2 and §10 for the
`mezo-sp9w` redesign's other new components (`KonziliumRoundMap.tsx`,
`ConferenceArchiveSheet.tsx`, `KonziliumConversationView.tsx`, `deliberationStats.ts`,
`deliberationLabels.ts`).

**Migrations**: `backend/src/main/resources/db/changelog/1.0.0/script/202608272000_mezo-1gim.1_create_character_tables.sql`,
`202608311000_mezo-1gim.6_character_conference_monthly_unique.sql`,
`202608311100_mezo-1gim.6_character_conference_bootstrap_unique.sql`,
`202608311600_mezo-1gim.14_create_character_run.sql` (S9 — `character_run` +
`uq_character_run_created_by_kind_day`),
`202609011600_mezo-1gim.15_character_dimension_meta_kind.sql` (round 4 — widens
`ck_character_dimension_kind` to `CORE|CHAPTER|META`),
`202609070900_mezo-xlvr_conference_deliberation.sql` (adds the nullable
`character_conference.deliberation jsonb` column, [ADR 0037](../decisions/0037-konzilium-cross-talk-round.md)),
`202609241200_mezo-a9bo7_team_edition.sql` (csapatfal H1 — `team_edition` + `team_edition_post`,
widens `ck_character_run_kind` to include `EDITION`, [ADR 0052](../decisions/0052-esti-kiadas.md))

**Daily council files:** `service/CharacterCouncilJob`, `CharacterCouncilService`,
`CharacterCouncilProcessing`, `CharacterCouncilEvidenceTools`, `CharacterCouncilPeriodTools`,
`CharacterClaimRevisionService`, `CharacterFollowupService`, `CharacterCouncilBudget`,
`CharacterCouncilQuotaLedger`, `CharacterMutationLock`; entities/repositories `CharacterCouncilEdition` and
`CharacterClaimRevision`, plus `CharacterFollowupsEnvelope`; frontend `CharacterMorningStory`, `CharacterExpertComment`,
`CharacterCouncilStatus`, `CharacterRevisionSheet`, and `data/character/characterCouncilHooks`.
The API fragment remains `api/feature/character/character.yml`.

**Switches/crons** (`backend/src/main/resources/application.yml`):
- `mezo.feature.character.enabled: true` — the feature switch (`CHARACTER_SWITCH`); LLM-calling
  beans additionally require `mezo.feature.companion.enabled`
- `mezo.techcore.cron.character-observation-job.enabled: true`,
  `character-conference-job.enabled: true`, `character-monthly-job.enabled: true` — per-job
  backstop switches
- `mezo.techcore.cron.character-council-job.enabled: true`; `mezo.character.council.cron:
  "0 */15 * * * *"`, `zone: Europe/Budapest`, `ready-at: "21:00"` (moved from the morning
  `"05:15"` by csapatfal H1/[ADR 0052](../decisions/0052-esti-kiadas.md) — the council and the
  esti kiadás now both fire in the evening), `catch-up-days: 2`,
  `max-topics: 6`, `lease-minutes: 60`, `max-attempts: 3`
- `mezo.feature.team-edition.enabled: true` — gates `TeamEditionService`/
  `EditionCandidateCollector` on top of the character + companion switches ([ADR 0052](../decisions/0052-esti-kiadas.md))
- `mezo.character.council-debate`: `max-rounds: 3`, `max-participants: 4`, `max-calls: 6`,
  `max-tool-calls: 8`, `max-refs: 24`, `max-comparison-days: 90`
- `mezo.character.observation.cron: "0 50 2 * * *"`, `observation.catch-up-days: 3`
- `mezo.character.conference.cron: "0 30 19 * * SUN"`, `conference.catch-up-weeks: 2`
- `mezo.character.monthly.cron: "0 0 20 * * SUN"` (due from the first Sunday; later ticks recover missed work),
  `monthly.stale-chapter-days: 90`
- `mezo.character.prompt.min-confidence: 0.45`, `prompt.max-claims-per-dimension: 3`,
  `prompt.max-total-chars: 1800`, `prompt.portrait-min-maturity: 30`
- `mezo.character.detector: {}` (per-key kill switches, all enabled by default/absence)

**Tests**: `backend/src/test/java/io/mrkuhne/mezo/feature/character/` (27 files incl. round 4's
`CharacterMetaReadsIT`, see §8)

**Frontend — data layer** (`frontend/src/data/character/`):
- `characterApi.ts` — the fetch client + `confidenceWord()` (the 0.75/0.5 word thresholds)
- `characterHooks.ts` — every `useCharacterX()` dual-mode hook (§6), re-exported through
  `frontend/src/data/hooks.ts`, incl. `useCharacterRuns(fromIso, toIso)` /
  `useCharacterRun(id | null)` (S9) and `useTeamEditions(fromIso, toIso)` (csapatfal H1,
  `mezo-a9bo7.12`) — the wall itself does not call it until H2
- `characterMock.ts` — the mock seeds (mirrors the approved prototype's `DIMS`/`CSAPAT`/`FEED`/
  `KONZ`/`TRANSCRIPT` content verbatim, mapped onto the real DTO shapes; S9 adds `MOCK_RUNS`/
  `MOCK_RUN_DETAIL` — 3 seeded weeks of NIGHTLY rows incl. quiet nights + one WEEKLY/MONTHLY/
  BOOTSTRAP row each; round 1, `mezo-1gim.15`, adds one `CHAIN_POOL` chain per new detector,
  spread across days 13/24/30; round 2 adds one more per new detector, spread across days
  13/20/24/27/30; round 3 adds one more per new detector, spread across days 13/20/24/27/30 too;
  round 4 adds one more per new detector, same day spread, plus `DIM_SEEDS`' one `META` dimension
  entry (`self-audit`, 2 Szkeptikus claims, one ÉRZÉKENY) — all derived counts, never a
  re-pinned literal; day 15 stays a pinned two-signal/one-expert dedup fixture for
  `characterHooks.test.tsx` untouched by any round); csapatfal H1 adds `MOCK_EDITIONS`
  (`TeamEdition[]`, derived from existing pattern/prediction/experiment mock records, never a
  fresh fabrication) + `EDITION_RUN` (a `CharacterRunSummary` whose `observationCount` is derived
  from `MOCK_EDITIONS[0].posts.length` so it cannot drift)

**Frontend — feature package** (`frontend/src/features/character/`):
- `pages/KarakterHubPage.tsx` — bootstrap ceremony or direct populated social feed
- `pages/DimensionsPage.tsx` / `DimensionPage.tsx` — current topic rows and one topic's fresh claims; removed claims remain locally archived while their reply outcome is visible
- `pages/CharacterFeedPage.tsx` — social post stream, filters and progressive display
- `pages/KonziliumPage.tsx` (`mezo-sp9w`) — the decision-first conference page: no separate
  list route, `?id=` optional (defaults to the most recent conference), header stepper +
  archive-sheet trigger, `Áttekintés`/`Beszélgetés` view toggle
- `pages/GeptermPage.tsx` (S9) — the Gépterem sub-hub (hero last-run line + the 4-tile mosaic
  into Futások/Adatforrások/AI-napló/Detektorok)
- `pages/FutasokPage.tsx` (S9) — the `?start=` week-stepped, day-grouped run timeline + Ritkább
  futások
- `pages/RunPage.tsx` (S9) — the generic run-detail page (narrative hero, flow strip, signal
  chains, called experts, transcript/AI-napló links)
- `pages/AdatforrasokPage.tsx` (S9) — Bekötve | Tervezett segmented control over
  `inventory.ts`'s static content
- `pages/KorPage.tsx` (S9) — one MINDENT-be round's item list (`/kor/:n`)
- `pages/DetektorokPage.tsx` (S9) — the 47 real detectors (Check-in 2.0 added 7), one line + owning expert each
- `inventory.ts` (S9) — the Adatforrások/Tervezett static corpus module (`INVENTORY_ROUNDS` now
  `[]` — round 4 was the last round); ALSO the `mezo-1gim.15` working checklist, now closed (see
  its own header comment and §9)
- `components/PersonaOrb.tsx` — the persona's csapatfal character figure in its accent well (`tf-av`, U9)
- `personaCharacter.ts` (U9) — persona key → csapatfal character (`personaCharacter`, `personaName`)
- `components/KarakterBackHead.tsx`, `components/GepteremHead.tsx` (U9) — the `tf-dhead` glass back heads
- `components/KonziliumRoundMap.tsx` (`mezo-sp9w`) — houses both `KonziliumWhatIs` (the fixed
  "Mi ez" card, three hand-written variants keyed by `WEEKLY`/`MONTHLY`/`BOOTSTRAP`) and
  `KonziliumRoundMap` (the "Hogyan zajlott" round map, reading `deliberationStats.ts`; shows
  "nem volt ilyen kör" instead of a zero when `crossTalkRan` is false)
- `components/ConferenceArchiveSheet.tsx` (`mezo-sp9w`) — the conference-picker bottom sheet
  (replaces the old list page), month-grouped with a year separator row
- `components/KonziliumConversationView.tsx` (`mezo-sp9w`) — the chronological "Beszélgetés"
  round-by-round replay; each cross-talk reaction quotes the claim it responds to
- `deliberationStats.ts` (`mezo-sp9w`) — `partitionDeliberation(threads)`, the single function
  splitting a conference's threads into the four lists both consumers need (every item; the
  ones carrying reactions; the ones the Szkeptikus answered; the ones Mezo ruled on);
  `deliberationStats(threads)` derives `{proposals, reactions, skepticVerdicts, accepted,
  rejected}` from those same lists. `KonziliumRoundMap` uses `deliberationStats`,
  `KonziliumConversationView` consumes `partitionDeliberation` directly for its own four
  sections — both from the one partition, so their counts literally cannot drift apart (I2,
  mezo-sp9w branch-review — this used to be a claim in a comment, not something either
  consumer's code actually enforced)
- `deliberationLabels.ts` (`mezo-sp9w`) — the shared `STANCE_LABEL`/`STANCE_TONE`/
  `ACCEPTED_LABEL` maps and `displayName()` helper, used by `ConferenceThreadCard` and
  `KonziliumConversationView` so stance wording/tone never drifts between the two views
- `components/MaturityRing.tsx` — the 7-arc SVG ring
- `components/ClaimTile.tsx` — one claim's confidence chip + feedback pills
- `components/TranscriptTurn.tsx` — one konzílium transcript turn (persona rail, szkeptikus/
  ruling faces, the "FELHASZNÁLÓ VÁLASZA — " gold-rail line detection — since S6, `mezo-qw37.6`;
  `USER_ANSWER_PREFIXES` also matches the legacy "DANIEL VÁLASZA — " literal in transcripts
  stored before S6, which are never rewritten)
- `components/RunFlowStrip.tsx` (S9) — the jel → hívás → megfigyelés connected-step strip
- `components/SignalChainCard.tsx` (S9) — the KÓD chip+summary → LLM persona+text two-tone chain
- `runLabels.ts` (S9) — pure copy helpers deriving every run sentence from real
  `CharacterRunSummary` counts only (`runHeroLede`, `runRowSubline`, `lastRunLine`, kind
  badges/labels)
- `expertColors.ts` — `expertColor(key)`: the persona's csapatfal character accent (ring arcs, name labels, orbs)
- `dossierState.ts` — `isDossierEmpty()`, the one shared pre-bootstrap predicate (`KarakterHubPage` and
  `TeamFeedPage` both call it, never re-derive it)
- Üveg dress (U9): the pages wear the csapatfal `tf-*` kit (`features/insights/boop-world.css`) plus their own blocks at the end of `styles/prototype.css` (`uveg mezo2 karakter|konzilium|gepterem`); the old `.kr-*` rules below are pending a dead-CSS sweep
- `character.css` — every `.kr-*` rule (source-cited per section against
  `docs/design_2.0/prototypes/src/karakter-head.html`/`karakter-body.html`)

**Router**: `frontend/src/app/router.tsx` — `me/karakter`, `me/karakter/dimenziok`,
`me/karakter/dimenzio/:key`, `me/karakter/feed`, `me/karakter/csapat` (→ `/mezo/csapat` since U9), `me/karakter/konzilium`
(the last carries its own `?id=` transcript state, not a child route); S9 adds
`me/karakter/gepterem`, `me/karakter/gepterem/futasok`, `me/karakter/gepterem/futas/:id`,
`me/karakter/gepterem/adatforrasok`, `me/karakter/gepterem/adatforrasok/kor/:n`,
`me/karakter/gepterem/detektorok`.

**Docs**: this file; driving spec
[`docs/superpowers/specs/2026-08-27-user-character-dossier-design.md`](../superpowers/specs/2026-08-27-user-character-dossier-design.md);
backend slice plans `docs/superpowers/plans/2026-08-2*-character-slice*.md`,
`docs/superpowers/plans/2026-08-3*-character-slice*.md`, the S7 consolidation slice
(`docs/superpowers/plans/2026-08-31-character-slice7-consolidation.md`); the FE slice plan
`docs/superpowers/plans/2026-09-01-character-slice8-fe.md` (`mezo-1gim.13`, Tasks 1–5); the
Gépterem slice plan `docs/superpowers/plans/2026-09-01-character-slice9-gepterem.md`
(`mezo-1gim.14`, Tasks 1–5); the round-1 design spec
[`docs/superpowers/specs/2026-08-31-character-round1-edzes-test-design.md`](../superpowers/specs/2026-08-31-character-round1-edzes-test-design.md)
and the round-2 design spec
[`docs/superpowers/specs/2026-09-01-character-round2-fuel-ciklus-design.md`](../superpowers/specs/2026-09-01-character-round2-fuel-ciklus-design.md)
(`mezo-1gim.15`, Task 6).

Szakértők S2 (`mezo-r36n9.362`): `feature/character/service/szakertok/{CouncilExperimentService,ExperimentResultRule,SzakertokProposer,SzakertokDailyJob}.java` · `config/SzakertokProperties.java` · `feature/proactive/{entity/ExperimentDayEntity,repository/ExperimentDayRepository,service/DailyMetricReader}.java` · `db/changelog/1.1.0/script/202612111000_mezo-r36n9.362_council_experiment.sql`.

Szakértők S3 (`mezo-r36n9.362`): `feature/character/service/szakertok/{ExpertPredictionJudge,SzakertokRecordService}.java` (+ prediction half of `SzakertokProposer`, `SzakertokFeedService`) · `db/changelog/1.1.0/script/202612111100_mezo-r36n9.362_expert_prediction.sql`.
