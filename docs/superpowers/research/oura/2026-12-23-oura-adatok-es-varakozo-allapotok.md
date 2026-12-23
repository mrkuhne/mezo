# Oura ring data in Atlas + the "data in N days" waiting state — research note

Date: 2026-12-23 · Issue: `mezo-r36n9.526` · Status: research only, nothing built or connected.

Owner (verbatim): „Vettem egy oura ringet, nézzük meg mivel tudjuk bővíteni az appot így már adatok szempontból.
Illetve tetszik hogy megjeleníti az oura app hogy mennyi idő múlva lesz adata miről - olyan mint egy kis achievement".

Privacy: this repository is public. No personal value appears here („[személyes adat]” where one would), the owner's
Oura screenshots are not in the repo, and no secret is written anywhere. Production was read with `SELECT` only, and
only presence and counts were looked at.

## 1. What the ring gives, by route

### 1.1 Through Apple Health (the route the app already has)

Source: Oura support, *Apple Health Integration*, updated 2026-12-02
(<https://support.ouraring.com/hc/en-us/articles/360025438734-Apple-Health-Integration>), fetched 2026-12-23.

| Oura writes to Health | Form | Atlas reads it today? | Where it lands |
|---|---|---|---|
| Sleep | duration, start, end, stages | yes | `sleep_log` (one winning source per wake day) |
| Heart rate | one-minute samples (night-only or all-day not stated) | yes | `daily_metric` avg/min/max, 5-minute buckets in `health_sample`, `sleep_log.sleeping_hr` |
| Respiratory rate | nightly average | yes | `daily_metric.resp_rate`, `health_sample` |
| Active energy, steps | energy without basal | yes | `daily_metric` |
| Workouts, workout routes | per workout | yes (routes no) | `wearable_workout` |
| Mindful minutes | sessions | yes | `daily_metric.mindful_min`, `health_sample` |
| Height, weight | profile values | weight yes | `weight_log` via `HealthSampleService` |

**Not in Oura's write list:** resting heart rate, heart rate variability, any temperature, blood oxygen, cardio
fitness. Atlas requests all of these (`HealthKitReader.swift:21-33`) but the ring will most likely not fill them. The
wrist temperature type the app reads is Apple Watch only. To confirm on the first morning with ring data: one
read-only look at which `health_sample.metric` rows carry the ring's bundle.

Conditions (same article): iOS only; an **active Oura Membership is required on Gen3 and later**; the sync can be
skipped when Background App Refresh is off or Low Power Mode is on; Oura advises opening both apps once a day. Turned on
in the Oura app: menu → Settings → Data sharing → Apple Health.

Oura also **reads** from Health: active and resting energy, blood pressure, body fat, cardio fitness, heart rate,
lean mass, respiratory rate, sleep, weight, workouts. So a workout or night written by another app can show up in
Oura; whether Oura writes such imports back is unconfirmed.

### 1.2 Only in Oura's cloud (API v2)

Endpoint list from a third-party client on spec 1.43 (<https://docs.rs/ouraring/latest/ouraring/>); Oura's own
reference page did not render for the scout.

| Insight | API |
|---|---|
| Readiness, sleep and activity scores with contributors | `daily_readiness`, `daily_sleep`, `daily_activity` |
| Detailed sleep (hypnogram, 5-minute heart rate and HRV) | `sleep` |
| Daytime stress, resilience | `daily_stress`, `daily_resilience` |
| Cardiovascular age, cardio capacity | `daily_cardiovascular_age`, `vO2_max` |
| Optimal bedtime, blood oxygen | `sleep_time`, `daily_spo2` |
| Temperature deviation, sleep regularity, breathing disturbance | fields inside other documents (unconfirmed this run) |
| Cumulative stress, sleep debt, body clock / chronotype, symptom radar | no endpoint found: app-only |

### 1.3 What connecting to the cloud would take

| Topic | Finding (source) |
|---|---|
| Personal access tokens | deprecated (<https://cloud.ouraring.com/docs/authentication>; third parties date it to December 2025) |
| What is needed instead | the owner registers an OAuth2 application under his own Oura account and signs in once to grant it (<https://support.ouraring.com/hc/en-us/articles/4415266939155-The-Oura-API>, 2026-10-01); no review up to 10 users |
| Where the secret would live | client secret + refresh token on the server, encrypted like the mailbox credential (`feature/mail`, AES-GCM); the refresh token is single-use, so each renewal must be saved atomically |
| Membership | required for the API on Gen3 and later; EU price seen as €5.99 a month or €69.99 a year (search snippet; the same membership the Health route needs) |
| Push | webhooks exist, need a public HTTPS endpoint and renewal; polling is enough for one user (limit 5000 requests per 5 minutes) |

**The terms are the real cost.** *Oura API and MCP Agreement*, effective 2026-06-08
(<https://cloud.ouraring.com/legal/api-agreement>, sections 1–9(a) read on 2026-12-23):

- §4(d), §4(a)(iii), §6(g): API data may not be used to train, fine-tune, prompt or otherwise feed any AI model. The
  only allowed route to a language model is Oura's own MCP server, and data obtained through it may not be stored
  without written authorisation (§3(m)).
- §3(m), §4(c): API data may not be kept longer than strictly necessary.
- No exemption for a personal, single-user application was found.

For Atlas this means: cloud scores could be **shown**, but Atlas's own reasoning (morning brief, chat, experts,
memory, experiments over history) could not legally use them, and a history of them should not be kept. That removes
most of what an AI coach would want them for. The agreement is written around the API and the MCP server; data the
owner's phone reads from Apple Health is not obtained through either. This is a reading of the text, not legal advice.

### 1.4 How long Oura itself waits (its own support pages, 2026-12)

| Insight | Requirement |
|---|---|
| Sleep debt | 5 nights within the past 14 |
| Symptom radar | 7 nights within 14 |
| Resilience | about 10 days for a new member, then 5 of the past 14 |
| Cardiovascular age | 14 nights within 30; the first value is preliminary |
| Sleep regularity | about 2 weeks |
| Cumulative stress | 21 days within 31 |
| Body clock / chronotype | 30 long sleeps within 90 days; typically 40–90 days |
| Cardio capacity | profile estimate first, then a 6-minute walk test |

Every rule is "N within the last M", never a streak.

## 2. What Atlas does with Health data today

Short names: Reader / Sync / Night = `ios/BoopKit/Sources/BoopCore/Health/{HealthKitReader,HealthSync,SleepNightBuilder}.swift`;
BE = `backend/src/main/java/io/mrkuhne/mezo/feature/`.

### 2.1 Production, read-only, 2026-12-23 evening (presence only)

- No row from the ring yet in `health_sample`, `sleep_log` or `wearable_workout`.
- Sleep nights so far came from a phone sleep app, with stages; `sleep_log.sleeping_hr` has never been filled.
- In the last 60 days: resting heart rate on a minority of days, HRV on a handful, blood oxygen on a few, and
  **no** respiratory rate, wrist temperature, cardio fitness or mindful minutes at all.
- Heart-rate buckets in `health_sample` carry no source (name, bundle and device are all null), by design
  (Reader:166-182 aggregates before upload).

### 2.2 Sources: who wins

| Data | Rule today | With the ring |
|---|---|---|
| Sleep | one session wins per wake day by rank: Apple Watch 0, ring apps 1, Sleep Cycle 2, other 3 (`SleepNightBuilder.swift:43-50`) | the ring replaces the phone sleep app with no work; a worn Apple Watch would still beat it; split sleep with more than 90 minutes awake keeps one part (Night:137) |
| Steps, distance, energy | HealthKit statistics sums, deduplicated by the Health app's source order (Reader:97-102) | safe |
| Resting HR, HRV, respiratory, blood oxygen, heart rate | daily statistics without per-source separation: sources are averaged together (Reader:103-112) | harmless while the ring is the only writer of a type; wrong as soon as two devices write the same type |
| `sleeping_hr` | mean of every source's heart rate over the winning night's asleep intervals (Sync:183) | **will be filled for the first time**, and nothing reads it (no server consumer, no screen) |
| Mindful minutes | raw durations summed (Reader:136-146) | double counts overlapping writers |
| Workouts | one row per Health workout; read-time matching keeps one per logged session (BE `wearable/service/DayMovementHealthAdapter.java:47-63`) | a ring auto-detected workout and a watch workout for the same session are two rows |
| Burned energy | sums every workout row, max against the day total (BE `wearable/service/BurnedEnergy.java`, `boop/service/BoopDayAssembler.java:179-181`, `meal/service/kaja/KajaDayService.java:284-285`) | **duplicate workouts inflate the day's burned energy and so the food budget** |

Other traps: daily rows are re-read only from the last mark minus two days (Sync:211, 329), so late-arriving ring
data older than that never reaches `daily_metric`; unmapped activity types become `other`, which can match a gym
session (`WorkoutReconciler.java`); `docs/features/boop-ios.md:1765` names `POST /api/wearable/health-samples`, the
contract says `/api/wearable/samples`.

### 2.3 Who consumes it

| Consumer | Reads | Missing value |
|---|---|---|
| Regeneráció (BE `boop/service/BoopRegeneracio.java`) | sleep, resting heart rate (own baseline after 7 readings), no HRV | reweights; no data if both are missing |
| Terhelés (BE `boop/service/BoopTerheles.java:100-113`) | steps, else active energy | null |
| Day capacity (BE `capacity/service/CapacityCalculator.java:50-87`) | sleep, resting heart rate, HRV below 0.8 × baseline | factor dropped |
| Experiments (BE `season/service/SeasonMetricsAdapter.java:97-125`) | `sleep_min`, `deep_min`, `hrv_ms`, `resting_hr`, `energy`, `mood`, `morning_feel` | day absent |
| Patterns (BE `companion/service/MetricSeriesService.java:113-175`) | sleep, steps, resting HR, energy, exercise, HRV | skipped |
| Chat context, day tools | latest night, resting HR, steps, HRV, energy | omitted |
| Experts | `sleep_log` only | filtered out |
| Rutin sleep need (`SleepNeedRule`) | no wearable data at all (goal + session count; 450 min default) | — |
| Test page vitals (phone-side, `Vitals/VitalsStore.swift:38-48`) | resting HR, HRV, respiratory, blood oxygen, wrist temperature, cardio fitness from Health directly | "Ma nincs mérés" / "Még tanulom · n/7 nap" |

Respiratory rate, blood oxygen, wrist temperature, cardio fitness and mindful minutes have **no server consumer**.
The energy curve uses no wearable input directly (`EnergyCurveModel.java:30-46`).

### 2.4 Where ring data would earn its place (candidates, not decisions)

1. **Night pulse as the resting-pulse signal.** The ring writes no resting heart rate, but its one-minute night heart
   rate fills `sleeping_hr`. Regeneráció and day capacity could fall back to it (own baseline, same 7-reading rule),
   and the Alvás night sheet could show it. Without this the ring's best signal is stored and unused.
2. **Respiratory rate.** Already on the Test page with its own usual range after 7 days. A night clearly above the
   usual range is the classic early sign of illness: a candidate input for a kímélő-mód proposal (always his tap).
3. **Sleep stages from a worn sensor** instead of a phone on the mattress: better `deep_min` for experiments and
   patterns, with no work.
4. **Correctness first:** one workout per overlapping time window in burned energy; mindful minutes without overlap.

Deliberately not proposed: a page of tiles (IZLES #292 rules 1, 3, 9), Oura's scores next to Atlas's own Regeneráció
and Terhelés (two scores for one thing), cardiovascular age, body clock, cumulative stress (cloud-only or app-only,
and §1.3).

## 3. The waiting state as a pattern of our own

### 3.1 Prior art (scouted 2026-12-23)

- **Oura:** rolling windows ("5 of the last 14"), named states (not enough data → calibrating → preliminary).
- **WHOOP:** counts real observations, not calendar days (recovery after 4 recoveries, weekly report after 14).
- **Apple** (<https://support.apple.com/en-us/120142>, 2026-09-14): one sentence = action + count + payoff.
- **Garmin** "No status": says neither what to do nor how far along. Rejected.
- **Broken streaks lower later engagement** (Silverman & Barasch, JCR 2023): no consecutive-day counters.
- No source showed that a countdown to an insight improves retention in health apps; that benefit is a hypothesis.
- Not found: what any of these apps do at the moment of unlock.

Rules drawn from it: an exact count when the rule is a count ("4 / 7 éjszaka"), "about" only when it is not; never a
promised date; never mention a miss and never reset; three distinct states (collecting · blocked, needs an action ·
ready but preliminary); a quiet in-place swap at unlock with one "new" hint, no confetti, badge or push; one combined
VoiceOver element; the tile grows at large text sizes; a drawn count only for short waits.

### 3.2 Real thresholds in the code (spot-checked lines marked ✓)

| # | What waits | Rule | Counts | Phone knows the count? | Shown today |
|---|---|---|---|---|---|
| 1 | First correlation on the start page | 14 nights, phone-only (`BoopCore/NapEmptyState.swift:9` ✓); the server's pattern gate is 8 paired days (`application.yml:2188` ✓) | nights seen by sync | yes | "n / 14 éjszaka … A 14. éjszaka után mutatom az első összefüggést" (`Porcelan/Indulas/PElsoLepesek.swift:169-180` ✓). **The promise has no rule behind it at 14.** |
| 2 | Usual range of a vital | 7 earlier days with a value, 30-day window (`Vitals/Vitals.swift:84,115` ✓) | days per vital | yes | "Még tanulom · n/7 nap" (Test), "n/7 nap — egy hét után látom, mi a szokásos." (Ma) |
| 3 | Body-composition range | 5 measurements in 90 days (`Vitals/Body.swift:43,93`) | measurements | yes | old look shows the count; the Porcelán sheet only "nincs friss mérés" |
| 4 | Food score of the day | 40 % of the day's energy target (`KajaContributorEngine.java:54`) | energy logged today | yes (`kcalToUnlock`) | "Rögzíts még N kcal-t, és megnyílik a mai értékelés." Already a countdown |
| 5 | Regeneráció pulse baseline | 7 resting-pulse readings (`BoopRegeneracio.java:41` ✓) | readings | in the text | "Még tanulom a szokásosat (n/7 nap)" |
| 6 | Learned energy base | first: 10 usable days of 28; then 4 usable + 2 weigh-in days a week (`application.yml:200-204` ✓) | well-logged food days, weigh-in days | yes | 10 dots, "még gyűjtöm a napokat: n / 10" |
| 7 | Weight pace verdict | 4 weigh-in days in 21 (`SeasonOverviewService.java:57-58` ✓) | weigh-in days | **no** (status only) | "Még kevés a mérés a tempóhoz" |
| 8 | Weight trend | 2 days for a line; "full" at a 21-day span and 4 logs a week (`WeightTrendService.java:55-81`) | weigh-in days | partly | "Heti tempó: kevés még a mérés" |
| 9 | Load dials (Edzés) | 3 earlier weeks with load of the last 4 (`EdzesFul/EdzesFulBuilder.swift:209`) | weeks | yes | "még tanulom a szokásod" |
| 10 | Terhelés own scale + week comparison | 6 training days in 28 (`BoopTerheles.java:40` ✓) | training days | **no** | silent: common scale, comparison hidden |
| 11 | Day capacity "learning" | 14 full days **and** 5 own ratings (`application.yml:532-534` ✓, `LearningState.java:13` ✓) | days with sleep + metric; rated days | **only the rated days**, no targets | "Még tanulom, mennyit bírsz: N napnyi adatom van." |
| 12 | Capacity patterns | 3 matching cases, 2 consistent, contrast 0.25 (`CapacityPatterns.java:39-41`) | matching days | **no** | section hidden |
| 13 | Check-in "Atlas tanul rólad" | 8 paired days, 3 per side, 60-day window (`application.yml:2186-2190` ✓) | paired days | yes | bar, "n / N nap · Még X nap, és megmondom." (`Porcelan/Ritmus/PCheckinInfo.swift:66-80` ✓) |
| 14 | Experiment verdict | 70 % of the days marked, 5 per side, effect 0.33 (`ExperimentEvaluator.java:23-25` ✓) | hand-marked days | yes | "Eddig X napot pipáltál ki, az eredményhez legalább N kell." |
| 15 | Expert experiment data | a metric on 4 of the last 14 days (`application.yml:2934`) | covered days | yes (`dataStatus`) | bar "n nap a 4-ből" |
| 16 | Prediction hit rate | 10 resolved predictions (`SzakertokRecordService.java:26`) | predictions | yes | "Százalékot csak 10 jóslat után mutatok" |
| 17 | Habit formation estimate | 5 repetitions (`application.yml:3333`) | repetitions | yes | "Még gyűlik az adat: N ismétlés a becslésig." |
| 18 | Short-night food insight | 5 short + 10 other nights in 60 days, plus an effect (`SeasonInsights.java:43-44`) | judged days | **no** | card hidden |

No numeric threshold (shows whatever exists): records, first-time weight, usual meals. Not traced: energy curve,
sleep debt or regularity on the Alvás page (only an engine guard of 4 nights in 7, `application.yml:173-174`).

### 3.3 What this says

- The pattern already exists **four times, drawn four ways** (Ma learning line, experts' bar, check-in bar, 10 dots),
  plus several one-line texts without a count and four silent places (7, 10, 11, 12, 18).
- Best existing contract to copy: `dataStatus { needed, covered }` (15) and `reps / minReps` (17).
- Every window slides, so a count can go **down**. Word it as "n / N", never as a countdown that only falls.
- Two-part gates (6, 11, 18) and gates that also need a real difference (12, 14, 18) must not promise "one more day
  and you get it": the honest line is what is being collected and how much is in, not a guaranteed result.
- Row 1 is an honesty gap today, independent of the ring.
- Server-side counts are missing for rows 7, 10, 11, 12, 18 (contract change + `node scripts/gen-codemap.mjs`).
- With the ring, rows 2 and 5 start counting for the newly arriving measurements (respiratory rate, night pulse if
  wired in): the first "n / 7" tiles he will see come from the ring.

## 4. Directions for the first build (owner decides)

| Direction | What is built | Cost |
|---|---|---|
| A. Ring correctness + one shared waiting tile | night pulse feeds Regeneráció and capacity; duplicate-workout and mindful guards; one Porcelán waiting tile replacing the four drawings, counts added where a real rule exists, the 14-night promise made true or reworded | two to three days of build; no money; he turns on Health sharing in the Oura app and wears the ring at night |
| B. Waiting tile only | the shared tile and counts; ring data used only where it already flows | one to two days; the ring's night pulse stays unused and duplicate workouts can inflate burned energy |
| C. Oura cloud connection | scores, HRV, temperature on screen | he registers a developer application and signs in; membership; Atlas may not reason over the data and history may not be kept (§1.3) |

Recommendation: A, in two mergeable steps (invisible correctness first, then the tile with its look OK). C is not
recommended while the terms stand.

## 5. Open questions for the owner

1. Which direction.
2. Does he keep wearing another watch and using the phone sleep app next to the ring (decides source priority for
   sleep and workouts).
3. Whether a waiting tile may sit where a card is hidden today (rows 10, 12, 18), or only where something is already
   shown.
