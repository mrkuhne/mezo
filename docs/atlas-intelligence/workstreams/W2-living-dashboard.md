# W2 — Living interface state and adaptive dashboard

Read [`README.md`](README.md) first. Audit: `audit/E-data-dashboard-review.md` (§3 derived state, §4 time, §5 events,
§6 home payload, §8 seams), `audit/F-ios-client.md` §4 (the Ma screen). Architecture §4.2, §4.3. Branch
`feat/atlas-w2-living`. Switches `ATLAS_LIVING_SWITCH`, `ATLAS_DASHBOARD_SWITCH`.

## Goal
Two deterministic read models, no model call, no stored state except the opt-out preference:
a semantic **living state** the design system can express, and an explainable **dashboard decision** for the home
screen.

## You own
`feature/atlas/living/**`, `feature/atlas/dashboard/**` (+ tests), `api/feature/atlas/atlas-living.yml`,
`api/fixtures/atlas/living/`, `contracts/living.md` and `contracts/dashboard.md`.

## 1. Living state — `GET /api/atlas/living-state?date=` (tag `AtlasLiving`)
`AtlasLivingState { schemaVersion, date, timeOfDay, dayPhase, recoveryState, loadState, energyState, activityPhase,
attentionLevel, primaryContext, visualMood, motionIntensity, progress, nextEvent?, confidence, uncertainty,
evidenceRefs[], updatedAt, validUntil }` — every state a plain string with its known values in the description:

| field | known values | source (deterministic) |
|---|---|---|
| `timeOfDay` | `night, early_morning, morning, midday, afternoon, evening, late_evening` | owner-zone clock; boundaries in your properties |
| `dayPhase` | `rise, day, wind_down` | the client's existing three-phase rule (04–10, 10–18, 18–04) moved server-side, configurable |
| `recoveryState` | `recovered, okay, strained, unknown, learning` | `BoopScores` / `BoopRegeneracio` (their own state, mapped; `learning` while the baseline is not built) |
| `loadState` | `light, balanced, heavy, overreaching, unknown` | `BoopTerheles` / `CapacityDayService#day` verdict |
| `energyState` | `high, steady, low, unknown` | latest check-in energy against the owner's own baseline (`AtlasStats.baseline`), else derived from recovery with lower confidence |
| `activityPhase` | `idle, pre_workout, in_workout, post_workout, rest_day, recovery_mode` | `WorkoutWindowQueryService` windows, live session state if one exists, rest day = no planned window, recovery period from train |
| `attentionLevel` | `none, low, medium, high` | highest open need: recovery mode or a problem = high; check-in due or workout within the lead time = medium; data missing = low |
| `primaryContext` | `recovery_mode, workout_soon, workout_running, workout_done, checkin_due, data_missing, rest_day, wind_down, steady` | first matching rule in that order |
| `visualMood` | `calm, focused, energised, restorative, alert` | pure function of the fields above (documented table) |
| `motionIntensity` | `still, gentle, lively` | pure function; `still` in recovery mode and at night |
| `progress` | `{ done, planned, share }` | today's planned items done (workout, habits, check-ins, meals logged vs planned) |
| `nextEvent` | `{ kind, title, startsAt, minutesUntil }` | the next workout window or due check-in |
| `confidence` | 0..1 | share of the inputs that were present (regeneration contributors USED vs MISSING, calendar known, check-in present) |

No colours, no animation parameters, no copy for the screen. `validUntil` = the next boundary at which any field can
change by time alone (phase boundary, workout window edge, check-in due time). A past date returns the state as it
was at the end of that day with `activityPhase = idle`; a future date is 400. Missing inputs never fail the call:
they produce `unknown` and lower `confidence`. Evidence refs point at the inputs used.

## 2. Dashboard decision — `GET /api/atlas/dashboard-decision?date=` (tag `AtlasDashboard`)
`AtlasDashboardDecision { schemaVersion, decisionVersion, decisionId, date, personalised, modules[], sectionOrder[],
highlightedModules[], primaryCta?, suggestedContext, urgency, rationale[], evidenceRefs[], computedAt, expiresAt }`.

- **Module allowlist** (semantic ids; the client maps them to its sections — today's client names in brackets):
  `problem` [problem], `message` [boop], `learning` [tanulas], `day` [napCarousel], `habits` [szokasok],
  `routine` [rutinCard / rutinScene], `experts` [szakertok], `timeline` [timeline]. `modules[]` =
  `{ id, visible, core, reason? }`. **Core modules (`message`, `day`, `timeline`, `problem` when present) are never
  hidden.** A module the allowlist does not contain can never appear; the server sends no layout code.
- **Default order** = the client's current fixed order (see `ios/Boop/Ma/MaSections.swift`, read only). This is the
  stable fallback and the answer whenever `personalised` is false.
- **Rules** (each has a code, a bilingual rationale text and evidence; thresholds in your properties):
  `workout_soon` (a planned window starts within N minutes → highlight `day`, CTA `start_workout`),
  `checkin_due` (CTA `open_checkin`), `data_missing` (which signals are missing → CTA `log_missing`),
  `routine_milestone` (a routine reaches a configured share or streak → highlight `routine`),
  `new_discovery` (an unseen `discovery_new` event in `AtlasEventService` → highlight `learning`, CTA
  `open_discovery` with the object id), `experiment_closed`, `review_ready` (same pattern),
  `rest_day` (recovery-first order), `recovery_mode` (calm order, no performance CTA, highlight `problem` if present),
  `past_day` (only what belongs to that day; `personalised` false).
- **Stability:** `sectionOrder` may depend only on slot-stable inputs — the day type (training / rest / recovery
  mode), the `dayPhase`, and whether the date is today — so it changes at most at a phase boundary. Highlights and
  the CTA may change with events. At most one `primaryCta` and at most two highlights. `expiresAt` = the earlier of
  the next phase boundary and the moment a time-based rule would flip. `decisionId` = a hash of the inputs: same
  inputs, same id (the client can skip re-layout).
- **Explainable:** every deviation from the default order, every highlight and the CTA has a `rationale` entry
  `{ code, text, moduleId? }`.
- **Opt-out:** `GET | PUT /api/atlas/dashboard-preference` `{ personalised: boolean }` stored through
  `AtlasPreferenceService` (key `dashboard.personalised`, default true). When false: default order, no highlights, no
  CTA except a safety one (`recovery_mode`, `problem`), `personalised: false`, rationale `personalisation_off`.
- `urgency`: `none | low | medium | high`; `suggestedContext` = the living state's `primaryContext`.

## 3. Fixtures (`api/fixtures/atlas/living/`)
Living: `morning-recovered.json`, `pre-workout.json`, `rest-day-evening.json`, `recovery-mode.json`,
`data-missing-low-confidence.json`. Dashboard: `default.json`, `workout-soon.json`, `new-discovery.json`,
`rest-day.json`, `past-day.json`, `personalisation-off.json`.

## 4. Tests (prefixes `AtlasLiving`, `AtlasDashboard`; pin the clock with a `@TestConfiguration` `Clock` bean as
`CapacityDayServiceIT` does)
- Every rule on and off with populated synthetic days; boundary minutes of each phase; `validUntil` / `expiresAt`
  correctness; a day with no data at all (all `unknown`, confidence low, call succeeds).
- Stability: two calls inside one slot give the same `sectionOrder` and `decisionId`; an event changes highlights but
  not the order; crossing a phase boundary may change the order.
- Core modules never hidden under any rule combination (parameterised over all rule combinations).
- Opt-out round trip; past date; future date 400; 401; B-user isolation (his data never leaks into another's state).
- No model call: the `llm_log_history` table stays empty after the calls.
- Wider run: `-Dtest='Boop*IT,Capacity*IT'` (you read their services).
