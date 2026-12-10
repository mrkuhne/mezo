# Súly: time-based trend + the trend/scale card — design

Date: 2026-12-10 · bd `mezo-r36n9.337` · owner-approved card: spike v3 (branch `spike/suly-kartya-trend`, commit e1d86c478)

## Intent and why

The owner's fresh weigh-in was about 2,5 kg above what the app showed everywhere. The trend (EWMA) steps once per *logged day* with a
10-day half-life, so at a weigh-in every 2–3 days it lags ~3 weeks. The owner wants (1) the trend to stay — it answers
his real question, "am I heading the right way against my goal?" — but to be **realistic for everyone regardless of
how often they weigh**, and (2) the card to show **both the trend and today's weigh-in**.

## Goals

- Trend decay follows **calendar time**: half-life **7 days** (owner pick, "gyors egyhetes tempó").
- Súly card (Test tab): goal on top big, trend tile + "Ma mérve" tile, "Még N kg a célig" line, buttons. No chart.
- Rutin hub: weight shown as trend *and* latest weigh-in, never an unlabelled trend ("most <trend> kg" was misleading).
- Forma room "testsúly" arrow fixed (it compared trend *kilograms* to ±0,05, so it always pointed up).

## Non-goals / anti-goals

- No new endpoint, no API shape change (the snapshot already carries the raw logs).
- Súly room, Évad terv and wizard keep reading the trend (they are about the plan); only their numbers move.
- Anti-goal: one stray weigh-in after a long break must not yank the trend (the plan would lurch).

## Approaches considered (trend)

| Approach | Today for the owner | Trade-off |
|---|---|---|
| **Time-based, 7-day half-life** (picked) | closest to the scale | Responsive, Hacker's Diet equivalent (0,1/day ≈ 6,6 d); a salty dinner shows a little |
| Time-based, 10-day | 87,9 kg | Calmer, ~half a week later on a turn |
| Time-based, 14-day | 87,5 kg | Still visibly late |
| Per-weigh-in auto-tuned to frequency | — | Rejected: indirect, the time-based form does this by construction |

## Design

**Backend** (`WeightTrendService`): after the daily collapse, `α_i = 1 − 0.5^(Δdays_i / halfLifeDays)`, capped at
`maxStepWeight` (0,5 = a single reading moves the trend at most halfway; only bites when a gap exceeds one half-life).
Seed = first observation (unchanged). Slope, last-4-week rate and data sufficiency unchanged. `GoalEngineProperties.Ewma`
becomes `halfLifeDays` 7 (validation band 5–14) + `maxStepWeight` (0 < x ≤ 1). Every consumer (projection, guards,
season pace, brief, proactive, lifegoal, companion tools) reads the same seam and shifts with it — intended.

**iOS card** (`TestWeightCard`), exactly spike v3: head · `Cél: 78 kg · fogyás` (title2 bold) · two tiles — *Trend*
(hue-lit, kg + arrow + kg/hét in verdict colour) and *Ma mérve / Tegnap mérve / N napja mérve* (latest day's mean kg +
`±x kg a trendhez`) · `Még 2,1 kg a célig` (headline, flag) · action row. No season → no goal line, no remaining line.
Tiles stack at accessibility sizes. VoiceOver reads trend, pace, latest, delta, goal. `WeightReading` gains `latestKg`.

**Rutin hub**: hero line `· trend X kg`; the *Súlyod* card shows `Trend X kg` and `Ma mérve Y kg` (from the shared
`SulyStore` snapshot, absent when not loaded).

**Forma room**: arrow = sign of `kg − trendKg` (±0,1 dead band): above the trend up, below down.

## Left to the builder

Exact spacing/typography follow spike v3; test names; doc wording.

## Prior art

- MacroFactor (https://help.macrofactorapp.com/dashboard/weight_trend/): scale reading and trend kept apart, trend is
  the strong colour — adopted (trend tile lit, scale tile quiet). Its interpolation — rejected (time decay is cleaner).
- Happy Scale (https://happyscale.com/support): one value per day — already our daily collapse.
- Hacker's Diet (https://fourmilab.ch/hackdiet/www/part1_4.html): 10 % daily smoothing ≈ 6,6-day half-life —
  justification for 7 days.
- Variable-interval exponential smoothing (https://ar5iv.labs.arxiv.org/html/1502.03465, pandas `ewm(times=, halflife=)`):
  `α = 1 − 0.5^(Δt/h)` — adopted; long-gap α cap adopted from the same pitfall list.
- Apple HIG widgets: one dominant figure + secondary — partly; the owner chose two equal tiles under a goal headline.

## Codebase terrain

- Shipping app is Boop (`ios/Boop`, `ios/BoopKit`); `ios/Rpg*` is a demo fork — untouched.
- Card: `ios/Boop/Test/TestPage.swift` (`TestWeightCard`), `TestState.swift`, `TestData.swift`;
  model `ios/BoopKit/Sources/BoopCore/Vitals/Body.swift` (`weightReading`) over `SulySnapshot.logs`.
- Rutin: `ios/Boop/Rutin/RutinHub.swift` hero + *Súlyod* card. Forma: `ios/Boop/Nap/AreaRoom.swift` `NKStat` testsúly.
- Backend: `feature/biometrics/weight/service/WeightTrendService.java`; props `feature/goal/engine/GoalEngineProperties.java`
  `Ewma` + `application.yml` `goal-engine.ewma`; tests `WeightTrendServiceIT`, `GoalEnginePropertiesIT`, `new Ewma(10)`
  in `GoalOverviewCourseServiceTest`, `ProteinTargetTest`, `TdeeBootstrapServiceTest`, `AdaptiveCorrectionServiceTest`.
- Traps: goal reads weights only through `WeightTrendQuery` (ArchUnit, frozen biometrics↔goal cycle); backend tests need
  `-Dmezo.test.use-testcontainers=true`; regenerate CODEMAP after every merge.
