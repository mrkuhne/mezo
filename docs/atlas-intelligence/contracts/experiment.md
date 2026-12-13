# Personal experiment life cycle — integration note

## Contract name
Atlas Experiment (`AtlasExperiment`, tag `AtlasExperiment`), workstream W4.

## Schema version
Contract fragment `api/feature/atlas/atlas-discovery.yml` (same file as discoveries), merged into `api/openapi.yml`. The
result view embeds an `AtlasResponse` (`schemaVersion` 1). New fields are optional and added at the end; ignore unknown ones.

## Where it is served
| Method and path | What |
| --- | --- |
| `POST /api/atlas/experiments/drafts` | Validate and screen a typed draft (`AtlasExperimentDraft`); stores nothing. |
| `POST /api/atlas/experiments/drafts/from-text` | The model turns a free text into a draft; same screen. Needs the model. |
| `POST /api/atlas/experiments` | Start (201, `AtlasExperiment`). |
| `GET /api/atlas/experiments?status=` | List, the owner's Atlas experiments and the read-only rows of other features. |
| `GET /api/atlas/experiments/{id}` | One experiment. |
| `PUT /api/atlas/experiments/{id}/observations/{date}` | Did the owner follow the protocol that day (`followed`, optional note). |
| `POST /api/atlas/experiments/{id}/abort` | Stop it early (optional `reason`). |
| `GET /api/atlas/experiments/{id}/result` | The verdict and the result view (`AtlasExperimentResultView`). |
| `POST /api/atlas/experiments/{id}/decision` | `keep`, `drop`, `extend` (+`extraDays`) or `repeat` (returns `nextDraft`). |

Behind `mezo.feature.atlas-experiment.enabled`. A block request `experiment_result` (`experimentId`) is also available through
`POST /api/atlas/views`.

## Types
`AtlasExperimentDraftRequest`, `AtlasExperimentTextRequest`, `AtlasExperimentMetricInput`, `AtlasExperimentDraft`,
`AtlasExperimentMetric`, `AtlasExperimentReason`, `AtlasExperimentSafety`, `AtlasExperimentOverlap`,
`AtlasExperimentBaselinePreview`, `AtlasExperiment`, `AtlasExperimentAdherence`, `AtlasExperimentList`,
`AtlasExperimentObservationRequest`, `AtlasExperimentAbortRequest`, `AtlasExperimentDecisionRequest`,
`AtlasExperimentDecisionResponse`, `AtlasExperimentResultView`, `AtlasExperimentResultPayload` (the `experiment_result` block payload).

Life cycle and rules:
- A draft names one hypothesis, a protocol, 1-4 metrics (exactly one primary) and the expected direction of the primary
  (`up` or `down`), `plannedDays` (3-90 in the contract; the safety screen refuses more than the configured maximum) and
  `baselineDays` (the days before the start used as the comparison).
- `status`: `running`, `completed` (derived: running and the window has passed), `aborted`. `verdict`: `running`,
  `supported`, `not_supported`, `no_change`, `inconclusive`, `insufficient_data`, `not_followed`, `aborted` — decided by code
  from the primary metric (Cliff's delta between the baseline and the experiment days, mean difference as a sign check,
  adherence, minimum days per side). A verdict is "what happened in your own days", never a proof of a cause.
- Adherence counts a day without an answer as not followed. Below 70 % followed the verdict is `not_followed`.
- Outliers are reported; when removing them would change the verdict `dataQuality.reasons` holds `outliers`.
- Confounders named in the result: days of an open or ended recovery period, overlapping experiments, a big change of the
  training load inside the window.
- The decision writes the result back to the discovery it tested through the pattern engine's own event path (a supported
  result counts as a confirmation, a not supported one as a doubt; other verdicts are recorded neutrally; nothing is written
  while learning is paused). Closing an experiment records the Atlas event `experiment_closed`; starting one `experiment_started`.
- `source` is `atlas` for experiments of this feature (editable); `season`, `council` and `proactive` rows belong to other
  features: they are listed with `editable: false`, and every write on them answers `409 ATLAS_EXPERIMENT_READ_ONLY`.

### Added during integration

A personal experiment is visible outside its own endpoints: in the twin as `experiment:<uuid>` (see `twin.md`), in the
period review's `experiment_results` scene once it has ended (see `review.md`), and on the dashboard through the
`experiment_closed` event. All three read through one class, `experiment/service/ExperimentPeriodReader`.

## Example responses
- `api/fixtures/atlas/experiment/draft-valid.json`, `draft-refused-unsafe.json` — `AtlasExperimentDraft`.
- `api/fixtures/atlas/experiment/result-supported.json`, `result-insufficient-data.json`, `result-not-followed.json`,
  `result-outliers.json`, `result-aborted.json` — `AtlasExperimentResultView`.
- `api/fixtures/atlas/view/experiment-result.json` — the `AtlasResponse` of the supported result (one `experiment_result` block).

## Mock fixtures
The files above. `AtlasW4FixturesIT` deserialises each strictly into the generated type and runs the block validator.

## Loading state
Draft and start are quick (no model call except `from-text`, which waits for the model: show progress and allow cancel). The
result is computed on read.

## Error state
- `400` invalid input (`VALIDATION_INVALID_VALUE` with the field), a date outside the experiment window or in the future;
  `from-text`: `ATLAS_EXPERIMENT_PARSE_INVALID` when the answer cannot become a valid draft.
- `401` no token. `404 ATLAS_EXPERIMENT_NOT_FOUND` (also another owner's); `404 ATLAS_DISCOVERY_NOT_FOUND` for a foreign `sourceDiscoveryId`.
- `409 ATLAS_EXPERIMENT_UNSAFE` (a refused draft cannot be started; the draft call itself answers 200 with `safety.allowed: false`),
  `ATLAS_EXPERIMENT_OVERLAP` (acknowledge with `acknowledgeOverlap: true`), `ATLAS_EXPERIMENT_NOT_RUNNING`,
  `ATLAS_EXPERIMENT_NOT_ENDED`, `ATLAS_EXPERIMENT_ALREADY_DECIDED`, `ATLAS_EXPERIMENT_READ_ONLY`.
- `503 ATLAS_EXPERIMENT_PARSE_UNAVAILABLE` — `from-text` needs the model and none answered; offer the typed form.

## Empty state
`experiments: []` before the first start. A draft with a thin or missing baseline answers 200 with `warnings`
(`no_baseline_data`, `thin_baseline`, `small_window`) and a `baselinePreview` per metric: let the owner start anyway, but say that
the result will likely be `insufficient_data`.

## Permission state
Metrics whose data domain the owner switched off for Atlas are refused (400). Days inside a learning-paused interval are left
out of the baseline and the result.

## Offline / fallback state
Cache the list and the last result. Daily observations are idempotent writes (same date overwrites): queue them offline and
replay; the window is enforced by the server on replay, so a queued answer for a day outside it is rejected. Render a result from
the `fallbackText` of its block when the payload type is unknown.

## Compatibility rules
- `source`, `status`, `verdict`, `decision` and `reasons[].code` may gain values: render the text fields and treat unknown codes
  as neutral.
- Start accepts exactly the draft request shape; do not modify a draft the server marked unsafe.
- `period.plannedDays` can change after an `extend` decision (never shrinks).

## Security requirements
- Bearer token on every call; owner scoping (404 for others). Read-only rows of other features are never writable here.
- Health rules are server code, not wording: medication changes, long fasting, very low intake, fast weight change, sleep
  restriction, big training jumps, substance use, training through pain, more load during a recovery period and plans longer
  than the maximum are refused in Hungarian and English. A client must never offer to bypass `safety.allowed: false`.
- `from-text` treats the owner's text as data (fenced, no tools); every field the model returns is validated and screened.
- No medical advice: the safe alternative text is a gentler experiment, not a treatment.

## UX integration suggestion
Show the draft as a plain plan (what changes, how long, what is measured, what is expected) with the safety verdict first: a
refused draft explains the reason and offers the safe alternative as the only way forward. During the run, one daily yes/no
question and the day count. The result leads with the verdict word and the honest data-quality note; the owner then picks
keep, drop, extend or repeat. Present a verdict as "in your own days this happened", never as a general truth. The design
system decides how it looks.

## Changed after the final review (2026-12-13)

- **Verdict needs a test, not only an effect size.** `supported` / `not_supported` require a two-sided Mann–Whitney
  p-value below `mezo.atlas.experiment.alpha` (0.05) on top of the earlier conditions; otherwise the verdict is
  `inconclusive`. Only `supported` / `not_supported` are written back to the source discovery as confirm / reject.
- **Data-use switch at read time.** `ExperimentSeriesReader.series` returns nothing for a metric whose domain is switched
  off, so a running or finished experiment on that metric shows `insufficient_data` and no values (result, block, review).
- **Extension cannot pass the safety limit:** `extend` is refused with `409 ATLAS_EXPERIMENT_EXTEND_TOO_LONG` when planned +
  extended + added days exceed `max-days` (28).
- **Row lock** on decide and abort (`findWithLockByIdAndCreatedByAndDeletedFalse`): a double tap cannot write two events.
- `ExperimentSeriesReader` no longer depends on the experiment switch (discovery statistics use it too).
