# Discoveries 2.0 — integration note

## Contract name
Atlas Discovery (`AtlasDiscovery`, tag `AtlasDiscovery`), workstream W4.

## Schema version
Contract fragment `api/feature/atlas/atlas-discovery.yml`, merged into `api/openapi.yml`. The typed view inside a
detail response carries the Atlas response `schemaVersion` (currently 1). New fields are added at the end of a schema and
are optional; a client must ignore fields it does not know.

## Where it is served
| Method and path | What |
| --- | --- |
| `GET /api/atlas/discoveries?status=new\|watching\|confirmed&limit=1..50` | The listable discoveries, strongest and most certain first (`AtlasDiscoveryList`). |
| `GET /api/atlas/discoveries/{id}` | One discovery and a typed view (`AtlasDiscoveryDetail`): blocks `insight`, `evidence`, `time_series`. |
| `POST /api/atlas/discoveries/{id}/feedback` | The owner's verdict `useful`, `obvious`, `wrong`, `not_now` (+ optional note). Answers the discovery. |
| `POST /api/atlas/discoveries/{id}/experiment-draft` | A safe experiment draft built from the discovery (`AtlasExperimentDraft`, see `experiment.md`). |

A discovery id is the id of the pattern row it reads (`id == patternId`). The feature is behind
`mezo.feature.atlas-discovery.enabled`; with it off the endpoints do not exist. The optional model wording of a statement is
behind `mezo.feature.atlas-narration.enabled` as well.

## Types
`AtlasDiscovery`, `AtlasDiscoveryVariable`, `AtlasDiscoveryEffect`, `AtlasDiscoverySignificance`,
`AtlasDiscoveryConfounder`, `AtlasDiscoveryAlternative`, `AtlasDiscoveryFeedback`, `AtlasDiscoveryLinks`,
`AtlasDiscoveryList`, `AtlasDiscoveryDetail`, `AtlasDiscoveryFeedbackRequest`, `AtlasPeriod`; shared `AtlasUncertainty`,
`AtlasResponse`, `AtlasEvidenceRef`.

Reading a discovery:
- `variables[]` has the first variable (`role x`) and the second (`role y`); the second is read `lagDays` days after the first.
- `effect` is Pearson r for two numeric series (`measure pearson_r`, with `intervalLow/High` at `intervalLevel`) or Cliff's
  delta when the first variable is a yes/no day marker (`measure cliffs_delta`, no interval). `magnitude` is
  negligible, small, medium or large.
- `significance.survivesCorrection` is false when the pair does not survive the correction over the `testedTogether` pairs
  tested at once: show it as exploratory, never as a finding. `pValue` is the raw value.
- `uncertainty` (level low, moderate, high, insufficient, with `reasons` and a plain `note`) is computed by code. A
  discovery that does not survive the correction is at least `high`; a confounded one at least `moderate`.
- `confounders[]` are third variables checked by partial correlation; `weakens` is true when holding it constant shrinks the
  association or flips its sign. `alternativeExplanations[]` always holds at least one entry.
- `statement` is associative by construction ("goes with", "együtt jár"). A statistical association is never worded as a cause;
  when a model rewords it (narration switch on) the text is accepted only if it holds no causal term and no number that is not
  in the computed fact sheet; otherwise the computed template is shown.
- `feedback.state` is `none` or the latest verdict; `links.experimentId` points to the newest Atlas experiment that tests it.
- `status`: `new` (proposed), `watching` (monitoring), `confirmed`.

## Example responses
- `api/fixtures/atlas/discovery/sleep-vs-next-day-energy.json` — a medium association with a one-day lag that survives the correction.
- `api/fixtures/atlas/discovery/exploratory-weak.json` — a small association that does not survive the correction (high uncertainty).
- `api/fixtures/atlas/discovery/confounded-by-load.json` — an association a third variable weakens.

Each file is an `AtlasDiscoveryDetail`; the list is `{ "discoveries": [ <discovery>, ... ] }`.

## Mock fixtures
The three files above, plus `api/fixtures/atlas/experiment/draft-valid.json` for the experiment-draft call. A test
(`AtlasW4FixturesIT`) deserialises each strictly into the generated type and validates every block, so a mock never drifts
from the contract.

## Loading state
The list is computed on read from the owner's day series (one read, no model call): show a skeleton list. The detail call may
ask the model for wording once (cached afterwards) and can be slower; render the computed `statement` first when you have the
list item, and replace it only if the detail answer differs.

## Error state
- `400` invalid `status`, `limit` or `verdict` (code `VALIDATION_INVALID_VALUE`).
- `401` no or expired token.
- `404 ATLAS_DISCOVERY_NOT_FOUND` — unknown, another owner's, forgotten, hidden by the owner's verdict, or no longer computable.
- `409 ATLAS_DISCOVERY_NO_TEMPLATE` — the experiment-draft call has no safe template for this pair.
The error body is the platform's standard error with a translated message (hu or en by the account language).

## Empty state
`discoveries: []` is normal: not enough days, every pair trivial or below the minimum effect, data use switched off, or the
owner waved everything away. Show an explanation of what makes discoveries appear (more logged days), not an error.

## Permission state
Only series whose data domain the owner allows Atlas to read are used (sleep, recovery, training, nutrition, body, mood,
habits, journal, people). Switching a domain off hides every discovery that reads it on the next call. Days inside a
"learning paused" interval are left out of every number.

## Offline / fallback state
Cache the last list and detail and mark them with `updatedAt`. Feedback is a write: queue it and send it when back online; it
is safe to repeat (the latest verdict wins). A client with no cached view can render `fallbackText` of each block.

## Compatibility rules
- Ignore unknown fields and unknown `alternativeExplanations[].code` / `uncertainty.reasons[]` values (render `text` / `note`).
- Never derive wording from numbers on the client; show `statement`, `note` and `text` as given.
- `measure` may gain values; treat anything but `pearson_r` as "effect size without interval".
- The feedback verdict set is closed (`useful`, `obvious`, `wrong`, `not_now`); a new verdict means a new contract version.

## Security requirements
- Bearer token required on every call; data is scoped to the token's owner, another owner's id answers 404, never 403.
- The detail view carries paired day values of the owner's own health series; do not log or cache them outside the app sandbox.
- The model never sees raw rows in a discovery call; it only rewords a computed fact sheet and its answer is guarded in code.
- A discovery is an observation, not medical advice: do not add causal or treatment wording around it.

## UX integration suggestion
Present a discovery as a statement with its strength and its honest limits: the effect strength as a word, the uncertainty
level and note next to it, the number of days behind it, and the alternative explanations one tap away. Offer the four verdicts
as plain choices ("useful", "obvious", "not true", "not now") and the experiment draft as the natural next step for a
watched discovery. Mark exploratory discoveries distinctly from corrected ones. The design system decides how.

## Changed after the final review (2026-12-13)

- **Correction over the whole family.** Benjamini–Hochberg runs over every pair with a computable p-value; the
  minimum-effect filter is applied afterwards. `testedTogether` is the full examined count.
- The feedback path corrects over the same family as the list; the y-window for lag ≥ 1 ends yesterday.
- **Confounders respect the data-use switches:** `recovery_days` needs `recovery`, `alcohol_days` / `caffeine_days` need `nutrition`.
- **Experiments switched off:** `POST /discoveries/{id}/experiment-draft` answers `409 ATLAS_DISCOVERY_NO_TEMPLATE`; the
  application starts with `mezo.feature.atlas-experiment.enabled=false` alone (`AtlasDiscoveryExperimentOffIT`).
