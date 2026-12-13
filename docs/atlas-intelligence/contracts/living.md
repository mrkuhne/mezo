# Living interface state — integration note (W2, mezo-r36n9.420)

Audience: the client developer. The server only names semantic states; how they look and move is the design system's
decision. No model call, nothing stored; the same data gives the same answer.

## Contract name
`AtlasLivingState` (tag `AtlasLiving`).

## Schema version
`schemaVersion: 1`. Additive changes only. A client that sees a higher number, or a state value it does not know,
treats the value as the neutral one (`unknown`, `steady`, `calm`, `gentle`, `none`).

## Where it is served
`GET /api/atlas/living-state?date=yyyy-MM-dd` (`date` optional, default today in the owner's zone). Both feature
switches: `mezo.feature.atlas-living.enabled` (the endpoint) — the dashboard needs `atlas-dashboard` too.

## Types
`AtlasLivingState`, `AtlasLivingProgress`, `AtlasLivingNextEvent`, plus the shared `AtlasUncertainty`,
`AtlasEvidenceRef` (atlas-common). Every state is a plain string; the known values are in the schema descriptions:

| field | values |
|---|---|
| timeOfDay | night, early_morning, morning, midday, afternoon, evening, late_evening |
| dayPhase | rise, day, wind_down (04-10, 10-18, 18-04 by default; configurable) |
| recoveryState | recovered, okay, strained, unknown, learning |
| loadState | light, balanced, heavy, overreaching, unknown |
| energyState | high, steady, low, unknown |
| activityPhase | idle, pre_workout, in_workout, post_workout, rest_day, recovery_mode |
| attentionLevel | none, low, medium, high |
| primaryContext | recovery_mode, workout_soon, workout_running, workout_done, checkin_due, data_missing, rest_day, wind_down, steady |
| visualMood | calm, focused, energised, restorative, alert |
| motionIntensity | still, gentle, lively |

`visualMood` (first match): recovery mode → restorative; attention high → alert; in or before a workout → focused;
after a workout → calm; night, late evening or wind-down → restorative; recovered and high energy → energised; strained
recovery or overreaching load → restorative; else calm. `motionIntensity`: still in recovery mode and at night; lively
while in a workout or when the mood is energised; else gentle.

## Example responses
`api/fixtures/atlas/living/`: `morning-recovered.json`, `pre-workout.json`, `rest-day-evening.json`,
`recovery-mode.json`, `data-missing-low-confidence.json`.

## Mock fixtures
The same files. Each is read strictly into the generated DTO and validated by `AtlasLivingFixturesTest`.

## Loading state
Show the last state you hold (re-read when `validUntil` passes, on app foreground and after a saved check-in or a
finished workout). With no state yet, render the neutral `calm`/`gentle` look.

## Error state
Non-2xx is a `SystemMessageList`. 400: the date is malformed or in the future. 401: no token. On any failure keep the
last state, and fall back to the client's own time-of-day rule.

## Empty state
There is no empty response: with no data every state is `unknown`, `progress.planned` may be 0 (`share` 0 then — there
is nothing to measure), `confidence` is low and `uncertainty.level` is `insufficient`. Do not read `unknown` as bad news.

## Permission state
The owner can switch a data domain off for Atlas (the data-use setting). The inputs of that domain are then not used and
not counted as missing: the dependent state is `unknown` (recovery off → `recoveryState`; training off → `loadState`,
windows and `activityPhase` idle; mood off → check-ins and `energyState` from recovery only).

## Offline / fallback state
Between reads, drive time-based changes from `validUntil`: nothing changes by time alone before it. Offline, keep the last
state until `validUntil`, then fall back to the client's own three-phase rule (`dayPhase` equivalent) and the neutral look.

## Compatibility rules
Additive only; unknown strings are neutral; ignore unknown fields; never rely on the order of `evidenceRefs`.
`date` in the past returns the state at the end of that day (`timeOfDay` night, `dayPhase` wind_down, `activityPhase`
idle, no `nextEvent`).

## Security requirements
The state is the signed-in owner's own; a token for another user never sees it. No identifiers of other users appear. The
state contains no free text from the owner; `nextEvent.title` is a workout label or the word Check-in.

## UX integration suggestion
Treat `visualMood` and `motionIntensity` as inputs to the design system's mood and motion tokens, `primaryContext` as the
reason to surface one contextual affordance, `attentionLevel` as how loudly. Use `confidence` to soften: below about 0.5
prefer the neutral look. `progress.share` can feed a quiet day-completion indicator. Never show a raw state word; the
design system owns every word and colour.

## Changed after the final review (2026-12-13)

- Readiness is derived from sleep and recovery data; with either domain switched off it is treated as missing
  (`recoveryState` unknown, no sleep or resting-pulse evidence).
