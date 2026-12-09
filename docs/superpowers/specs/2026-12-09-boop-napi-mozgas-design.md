# Boop — Aznapi mozgás: the day's workouts page (design)

bd: `mezo-r36n9.326` · owner approval of the direction: 2026-12-09 („Mehet így”, after the simulator spike) ·
spike: branch `spike/boop-napi-mozgas`, `ios/Boop/Edzes/NapiMozgasSpike.swift`, launch `-previewNapiMozgas YES`
(throwaway; its look is the approved look).

## Intent and why

The owner wants to look back at a closed workout „bármikor”: pick a past day with the Edzés page's existing day
picker (week strip + calendar sheet) and see everything we know about that day's training — as rich and as pleasant
as Bevel's workout page, plus what our own log knows and Bevel does not. The same content is the second page of the
workout-close ceremony for the workout just finished. His words: „amit csak tudunk és hasznos és fun, nekem azok
tetszenek amiket Bevel tud + amiket Huawei küld + amiket Apple Watchból lehet”; „közös oldal, minden edzésnek megvan a
saját domainje és egy közös összesítő”, where „kereszthatásokat” can be seen.

Today a past workout cannot be re-opened at all: the Edzés „Előzmények” tab is a placeholder and the phone keeps only
today's finished session. His watch data comes from Huawei Health through Apple Health: workout start/end and energy
only, no heart samples, no day active energy.

## Goals

1. **One day page, „Aznapi mozgás”**, for any day with at least one done workout (gym or sport, or a Health-only
   workout), opened from the Edzés page when a day is selected in its day picker (and from today after a close).
2. **Shared summary on top**: total movement time, total burned kcal (the same number the Kaja page uses —
   `BurnedEnergy`, mezo-r36n9.325), muscular load and cardio load as two bars with a one-line „how it is counted”,
   one combined body map with per-muscle sets (sport muscles marked as such).
3. **Cross effects** („Kereszthatások”): eaten vs burned (Kaja's numbers), a protein note when the day trained
   muscle, tonight's bedtime hint and what should rest tomorrow — taken from the load / regeneration engines, never
   invented on this page.
4. **One block per workout**, each in its own domain look:
   - **Gym** (logged session): kind + time range, stars + verdict, active / total time, kcal with its source
     („Huawei mérte”, „Apple Watch mérte”, or „becslés”), moved weight (volume), new records, comparison with the
     previous session of the same plan day (weight %, reps, time), „Mennyire volt kemény” 1–10 (derived, below),
     exercises with every working set.
   - **Sport / run** (logged sport session or Health workout): distance, pace, kcal + source, average / max heart
     rate.
   - **Heart section, inside a block, only when heart samples exist for that workout's window**: heart-rate curve
     with zone lines, time per zone, heart-rate recovery (1 min) when Health has it.
   - When a block has no heart data, one quiet line says the source does not send it („A Huawei ehhez az edzéshez
     nem küld pulzust.”). No empty „nincs adat” cards anywhere.
5. **Ceremony page 2** shows the just-closed workout's block (same component) and under it a short form of the day
   summary.

## Non-goals

- No new data capture in this work: no new RPE question at close, no HealthKit write-back of an effort score.
- No sharing image, no comparison across weeks/months (Hevy-style trends) — later.
- The Napló day sheet does not get the page now (a link may come later).
- No change to how load or regeneration is calculated (two other sessions own that: `terheles-szamitas`,
  `regeneracio-szamitas`); this page reads their results.

## Anti-goals

- A wall of empty boxes for a Huawei workout (the reason the Bevel page feels broken).
- A number made up from energy alone (Bevel's users call its blended strain inaccurate) or any value the page cannot
  trace to data. Unknown stays hidden.
- Numbers that differ from the Kaja / Ma pages for the same day.
- Emoji or „Mezo” in visible text; health values in docs, commits or Notion.

## Constraints

- Server and iPhone app only. Napkelte / Kaja-minta look: `VKGlassCard`, `VKHeroPanel(.terheles)`, drawn icons
  (`edzesIcon`, `burnedEnergyArt`, `DayMacro.*.art`), gold only for stars and records.
- Dynamic Type at the largest sizes, VoiceOver label per card, Reduce Motion respected, smallest iPhone width.
- Cached content shows instantly, fresh data loads behind it; no heavy work at launch.
- Backend layering + ArchUnit: train reads wearable through ports (`WatchWorkoutEnergyPort` pattern).
- Contract-first: new operation in `api/feature/train/*.yml`, added to the BoopAPI generator filter.

## Approaches

| Approach | Trade-off |
|---|---|
| **A — the server assembles the day (chosen)** | One read returns the day's workouts with log data, matched Health workout (kcal, distance, HR summary), heart buckets for each window, records, previous-session comparison, loads and cross effects. More server work; any past day works on any device, numbers match Kaja/Ma, the AI can read the same answer. |
| B — the phone assembles | Server sends only the log; the phone reads HealthKit for energy and heart. Faster to build, but works only on this phone, old Health data may be gone, numbers can drift from the Kaja page. |
| C — ceremony first, history later | Delivers something sooner, but the owner's main ask (looking back) slips. |

Owner handed the how; A chosen as the session's call (2026-12-09), built in slices:

1. **S1** — server `GET /api/train/day/{date}/movement` (name is the builder's) + the Aznapi mozgás page reached from
   the Edzés day picker; gym and sport blocks without the heart section; summary without cross effects except
   eaten vs burned.
2. **S2** — ceremony page 2 uses the gym block + short summary.
3. **S3** — heart section (from `health_sample` heart-rate buckets in the workout window), heart-rate recovery, and the
   cross effects wired to the load / regeneration results once those sessions land.

## Decided parts of the how

- **Matching a Health workout to a logged session** uses the existing `WorkoutReconciler.match`; an unmatched Health
  workout is its own block (kind from `activity_type`).
- **Burned kcal**: per workout = matched Health kcal, else the existing estimate (`WorkoutEnergyService`), labelled by
  source; day total = `BurnedEnergy.of(dayTotal, workouts)`.
- **Muscular load** = Σ working sets × reps × weight (bodyweight exercises use the logged added load + a body-weight
  share the builder documents); shown as a level against the owner's own recent days, with the formula in one line.
  **Cardio load** only from heart data; without it the bar is hidden and the line says why.
- **„Mennyire volt kemény” 1–10** = `10 − mean RIR` of working sets clamped 5–10 (the rule already used by Boop),
  nudged by the per-exercise feedback (workload); hidden when no RIR was logged.
- **Stars** are stored at finish from now on (they need the planned sets, which a past re-read cannot rebuild);
  older workouts without stored stars show no stars rather than a guess.
- **Records** = the existing per-exercise records logic, limited to sets of that workout.
- **Comparison** = the previous done session of the same plan day (or same template), weight %, total reps, duration.
- **Heart zones** use the profile's max heart rate (age formula when none) with the five zones shown in the spike.

## Calls made after the builder check (session's calls, owner may override)

1. **Stars stored on the server.** `workout_session` gains `stars numeric(2,1)` and `verdict varchar` (Liquibase);
   the phone already computes `WorkoutResult` at close and sends it as optional fields on the finish call (contract
   change in S1, old app versions send nothing). Older sessions: no stars shown. The ceremony and the day page read
   the same stored value.
2. **Cardio bar** shows only for a workout with heart data (samples, or at least an average heart rate) — so for
   Huawei workouts it is hidden from S1 on, with the explaining line. Cardio from average heart rate × duration is
   allowed (S1); from samples (time in zones) in S3. **Muscular load level** = the day's volume against the median of
   the owner's training days in the last 28 days; with fewer than 4 such days the bar is replaced by the plain volume
   number. When the load session's engine lands, the page switches to its numbers (S3) — one source, no drift.
3. **The day** = the start time's date in the owner's profile time zone (Budapest), the same cut as
   `wearable_workout.date` and the Kaja page; a workout crossing midnight belongs to its start day.
4. **Health-only days are reachable.** The new read also answers a range (`from`/`to`) with the days that have any
   done workout (logged or Health); the Edzés calendar marks use it, so a Health-only day can be picked. In S1.
5. **One Health workout, one block.** Each Health workout is matched to at most one logged session (the largest
   overlap wins; a second overlapping Health workout becomes its own block only if it does not overlap a logged
   session, otherwise it is ignored as a duplicate, like the energy adapter). The source label comes from
   `wearable_workout.source_name` (Huawei → „Huawei mérte”, Apple Watch → „Apple Watch mérte”, other → „az órád
   mérte”), estimate → „becslés”. The day total stays `BurnedEnergy`, so it equals the Kaja page.
6. **Freshness:** a past day is never treated as final — the cached answer shows first and every open refetches
   behind it (late Health uploads and edits appear).
7. **Offline:** a day seen before shows from cache with the usual offline note; a never-opened day shows the offline
   state.
8. **Cross effects not ready by S3** ship hidden; S3 is done with eaten vs burned plus the protein note (both from
   Kaja data) and the rest appears when those engines exist.
9. **Bodyweight exercises:** the latest body weight on or before that day × a per-exercise share (documented in
   code); no weight known → only the added load counts and the formula line says so.
10. **Effort nudge:** per-exercise workload feedback, majority „túl nehéz” +1, „túl könnyű” −1, clamped 1–10.

## Left to the builder

Endpoint and DTO names; the exact body-weight share rule; caching key and invalidation of the day answer; how the
Edzés page surfaces the entry (a card on a selected past day vs a button) as long as it is one tap from the picked
day; preview fixtures and DEBUG launch args; whether the ceremony short summary is a separate view or a mode.

## Prior art

Researcher report (thin: 3 searches, no full-page reads):
- **Bevel** splits strain into cardio (heart rate) and muscular (logged sets/reps/weight); its users call the blended
  score inaccurate → adopted the split, rejected a blended score, formula shown in one line.
  https://help.bevel.health/en/articles/10577601 · https://bevel.canny.io/feature-requests/p/strength-training-strain
- **Hevy**: volume = sets × reps × weight, muscle distribution as sets per muscle on a body diagram, per-exercise
  records highlighted → adopted (body map + per-muscle sets, record chips). Shareable cards → not now.
  https://www.hevyapp.com/features/muscle-group-workout-chart/
- **HealthKit effort score** (`workoutEffortScore`, 0–10, iOS 18+; the system estimate does not cover strength) →
  rejected for now; effort is derived from RIR. https://developer.apple.com/documentation/updates/healthkit.md
- Missing heart data: no source found; hiding the sections with one explaining line is the session's design call.
- Not researched: iOS 26 Fitness summary, HIG for summaries, Swift Charts performance (the app draws its own charts).

## Codebase terrain

Investigator report, filtered:
- **No past-workout re-open exists**: `EdzesRoom.swift` „Előzmények” tab = `NKNotLiveYet`; only today's result via
  `WorkoutCeremony(review: true)` from the local `workout-finished.json` (`EdzesStore.finished`).
- **Edzés day picker** already exists: `fulDay` / `fulPick` and `VKCalendarSheet` with done-day marks
  (`EdzesRoom.swift` ~496–540).
- **Server pieces**: `GET /api/train/workouts/{id}` → `WorkoutDetailResponse` (title, times, activeSeconds,
  exercises + sets; `train.yml` ~5761–5830) — no energy, no Health data, unused by the app.
  `WorkoutEnergyService` + `WatchWorkoutEnergyAdapter` (largest matched `wearable_workout.kcal`).
  `wearable_workout` (kcal, avg/max HR, distance, source) and `health_sample` heart-rate 5-min buckets are uploaded
  but no read serves them. `getExerciseRecords` exists in `train.yml`.
- **Ceremony**: `WorkoutCeremonyDetails.swift` (recap + stars, kcal card, muscle card with `NKBodyMap`, note),
  facts in `WorkoutCeremony.swift` (`WorkoutCeremonyFacts`, records, heat, muscleRows); stars from
  `BoopCore/Train/WorkoutResult.swift`, computed, not stored.
- **Effort inputs**: per-set RIR, per-exercise feedback (pump, joint pain, workload), closing note.
- **Reusable UI**: `NKBodyMap`, `VKWLevelBar`, `EdzesMuscleBars`, `VKGlowLine` / `VKTrendCard` / `VKTickBar`,
  `VKGlass(Card)`, `VKHeroPanel`, `StarRow`, `WorkoutRecordCard`, `edzesIcon`.
- **Traps**: ArchUnit layer + port rules; contract drift and the BoopAPI generator filter; regenerate CODEMAP after
  every merge; `ios/Rpg*` duplicate trees (edit `Boop/` and `BoopKit/` only); `WorkoutReconciler` is heuristic
  (duplicates possible — take the largest, as the energy adapter does).
