# Recon: codebase terrain — tiers + credits (2026-12-14, mezo-r36n9.458)

Investigator sub-agent report, condensed. `B/` = backend/src/main/java/io/mrkuhne/mezo/, `R/` = backend/src/main/resources/.

## Premium flag (#231)
- `R/db/changelog/1.1.0/script/202612101700_mezo-r36n9.344_premium_and_claim_review.sql:1-3` — `app_user.premium boolean default false`, true for OWNER. Entity `B/feature/auth/entity/AppUserEntity.java:69-72`. No API sets it.
- Only gate: `B/feature/auth/service/UserFanOut.java:36-40` `forEachPremiumUser` — used by CharacterCouncilJob, CharacterConferenceJob, CharacterObservationJob, CharacterMonthlyJob, SzakertokDailyJob.
- Read side: `SzakertokFeedService.java:245-248` `available = premium && active claim`; iOS hides the row (`SzakertokStore.swift:44`). No tier/entitlement field on iOS; non-premium gets silence, no explanation.

## The 30 USD cap
- `R/application.yml:769-830` `mezo.llm-log.budget`: hard-cap 30, rolling 30 days (not calendar), 70 % degrade / 90 % throttle list / 100 % stop; `throttled-features` slug list (companion_hypothesis, day_review, proactive_*; NOT boop_brief, NOT chat).
- `LlmBudgetService` sums `llm_log_history` cost per actor (async writer → may overshoot); `LlmCallContextHolder.runWith` is the pre-flight gate; `LlmModelRouter` routes DEGRADED to the cheap model. Inert when the LLM audit log is off.
- `LlmUsageController` admin endpoints only; iOS shows nothing about spend.

## Expensive features — triggers
| Feature | Trigger | Gate today |
|---|---|---|
| Nightly insight search | `ReflectionJob` 03:40 → `HypothesisPipelineService` | all active users; Reflexió switch wider than the feature |
| Expert council (+conference, observation, monthly, Szakértők daily) | Character*Job, SzakertokDailyJob 05:40 | premium |
| Ma daily evaluation | lazy GET/regenerate `/api/boop/brief` (`BoopBriefService`) | none |
| Day review | `DayReviewService` + 02:30 warm-up | all; throttled at 90 % |
| Weekly review / memoir / quarterly | WeeklyReviewJob, MemoirJob, QuarterlyReviewJob | all; throttled |
| Weekly fact merge | FactMergeJob Mon 07:30 | all |
| Weekly forecasts | PredictionJob | all; audit says switch off |

## Points / XP
- No ledger/points/credits code anywhere. XP world (gamification, quest, progression, activity) removed by `mezo-r36n9.97.5` because of #52 (web retired; the economy was web-only; Boop standalone spec: "Not ported: XP / level-up ceremony, medals"). Tables kept in prod. Guard `RetiredAreasGoneIT` blocks re-adding those packages.
- #236 (Szokások, 2026-12-11): non-goal "Points, levels, badges (removed in #52; Boop stays calm)"; owner chose „telő kör és sorozat számláló”.

## Log events a credit listener can hang on
MealSavedEvent (save AND edit → dedupe), WorkoutFinishedEvent, SportSessionLoggedEvent, SleepLogSavedEvent, CheckInSavedEvent, WeightLogSavedEvent, Journal/Gratitude events; habits: no event class; HealthKit sync also emits events (exclude automatic data).

## StoreKit
None on iOS, no receipt validation, no tier column, no entitlement endpoint — greenfield.

## Patterns / traps
- New feature package `feature/<x>/{controller,service,entity,repository,config}` + `api/feature/<x>/<x>.yml`; `@Validated` properties; no `@Value`.
- Credit package must LISTEN to events (no cycles; ArchUnit `feature_slices_are_cycle_free`).
- Exact spending needs its own transactional ledger, not `llm_log_history` (async, overshoots).
- Monthly allowance ≠ rolling 30-day cap.
- Tier migration touches real `app_user` rows → owner OK for prod writes.
