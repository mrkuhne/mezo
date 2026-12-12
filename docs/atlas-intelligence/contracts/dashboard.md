# Adaptive dashboard decision — integration note (W2, mezo-r36n9.420)

Audience: the client developer. The server decides which modules of the home (Ma) screen show, their order, at most two
highlights and one call to action, and explains each choice. It never sends layout code. No model call.

## Contract name
`AtlasDashboardDecision`, `AtlasDashboardPreference` (tag `AtlasDashboard`).

## Schema version
`schemaVersion: 1`; `decisionVersion: 1` is the version of the rule set.

## Where it is served
- `GET /api/atlas/dashboard-decision?date=yyyy-MM-dd` (optional date, default today)
- `GET /api/atlas/dashboard-preference`, `PUT /api/atlas/dashboard-preference` `{ "personalised": true|false }`

Needs both `mezo.feature.atlas-living.enabled` and `mezo.feature.atlas-dashboard.enabled`.

## Types
`AtlasDashboardDecision`, `AtlasDashboardModule`, `AtlasDashboardCta`, `AtlasDashboardRationale`,
`AtlasDashboardPreference`, `AtlasEvidenceRef`.

Module ids (the allowlist) and today's client sections: `problem` [problem], `message` [boop], `learning` [tanulas],
`day` [napCarousel], `habits` [szokasok], `routine` [rutinCard / rutinScene], `experts` [szakertok], `timeline`
[timeline]. The core modules `problem`, `message`, `day`, `timeline` are never hidden. `problem` is always listed: the
client skips a module it has nothing to show for (its own failed-fetch note). The server raises it itself only when the
recovery score carries a warning (rationale code `problem`), then the rationale text is the sentence to show.

Rule codes (`rationale[].code`): `workout_soon`, `checkin_due`, `data_missing`, `routine_milestone`, `new_discovery`,
`experiment_closed`, `review_ready`, `rest_day`, `wind_down`, `recovery_mode`, `problem`, `past_day`, `personalisation_off`,
`default_order`. CTA kinds: `start_workout`, `open_checkin`, `log_missing` (with `signals`: sleep, meals),
`open_discovery`, `open_experiment`, `open_review` (these three carry `objectId`), `open_recovery`.

Order: default `problem, message, learning, day, habits, routine, experts, timeline`. Recovery mode (calm, `learning` and
`experts` hidden) → evening wind-down (routine first) → rest day (recovery first) → default. A past date shows only
`problem, message, day, timeline`. The order depends only on the day type, the phase and whether the date is today, so it
changes at most at a phase boundary; highlights and the CTA can change with events. CTA priority: safety, workout soon,
check-in due, discovery, experiment, review, missing data. `routine_milestone` highlights only.

## Example responses
`api/fixtures/atlas/living/`: `default.json`, `workout-soon.json`, `new-discovery.json`, `rest-day.json`, `past-day.json`,
`personalisation-off.json`.

## Mock fixtures
The same files, validated against the generated DTO by `AtlasLivingFixturesTest`.

## Loading state
Render the fixed default order (the stable fallback) until the first decision arrives, and keep the last decision while a
new one loads. Re-read at `expiresAt`, on foreground, and after a saved check-in or a seen event.

## Error state
Non-2xx is a `SystemMessageList` (400 future or malformed date, 401 no token). On failure keep the last decision, else the
default order.

## Empty state
A day with nothing to adapt answers the default order, no highlights, no CTA, rationale `default_order`.

## Permission state
`personalised: false` (the owner's opt-out, or a past date) means the default order, no highlights and no CTA except the
safety one (`open_recovery`). `PUT` stores the choice; default true.

## Offline / fallback state
Use the last decision until `expiresAt`, then the default order. `decisionId` is a hash of what the decision says: the same
id means the same layout, skip the re-layout.

## Compatibility rules
Additive only. Unknown module ids, CTA kinds and rule codes are ignored (never rendered); the order of known modules is the
server's. Never reorder because of a highlight.

## Security requirements
Per owner only. Evidence refs point at the owner's own data (`event:`, `metric:`). The CTA offers an action; it never
performs one, and `objectId` is opened through the normal, owner-checked screens.

## UX integration suggestion
Animate order changes only at a phase boundary and only when `decisionId` changed. Show a highlight as a quiet emphasis of
the named module, the CTA as one prominent affordance, the `rationale` texts behind an "Why am I seeing this?" disclosure.
Offer the opt-out next to it (Settings). The design system owns every look.
