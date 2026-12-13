# W4 — Discoveries 2.0 and the experiment life cycle

Read [`README.md`](README.md) first. Audit: `audit/B-personal-intelligence.md` (§1–§2 pattern engine, hypotheses,
experiments; §5.3, §5.4 seams; §6 traps) and `audit/E-data-dashboard-review.md` §3 (statistics that exist).
Architecture §4.6, §4.7. Branch `feat/atlas-w4-discovery`. Switches `ATLAS_DISCOVERY_SWITCH`,
`ATLAS_EXPERIMENT_SWITCH`; model-written wording only behind `ATLAS_NARRATION_SWITCH`.

## Goal
Turn the existing pattern engine's output into evidence-backed discoveries with honest statistics, and give personal
experiments a full, safe life cycle — on the stores that exist. **No second pattern engine and no fourth experiment
system.**

## You own
`feature/atlas/discovery/**`, `feature/atlas/experiment/**` (+ tests), `api/feature/atlas/atlas-discovery.yml`,
`api/fixtures/atlas/discovery/`, `api/fixtures/atlas/experiment/` (and `api/fixtures/atlas/view/experiment-result.json`),
`contracts/discovery.md`, `contracts/experiment.md`.

## 1. Discoveries (tag `AtlasDiscovery`)
A discovery is a read model over a `pattern` row (statistical pairs and hypotheses). Statistics are **recomputed in
Java at read time** from `MetricSeriesService#series` over the pattern's window, so they are reproducible and
testable; nothing a model wrote is a number.

`AtlasDiscovery { id, patternId, status, title, statement, variables[] { metric, label, role (x | y) }, period
{ from, to }, sampleSize, coverage, direction (positive | negative | none), effect { measure (pearson_r |
cliffs_delta), value, intervalLow?, intervalHigh?, intervalLevel?, magnitude (negligible | small | medium | large) },
significance { pValue?, testedTogether, survivesCorrection }, uncertainty (AtlasUncertainty), confounders[] { metric,
label, partialValue, weakens (boolean), note }, alternativeExplanations[] { code, text }, feedback { state, reasons[] },
evidenceRefs[], links { twinNodeId, experimentId? }, updatedAt }`.

- Correlation from the existing `PearsonCorrelation`; interval by `AtlasStats.correlationInterval` (Fisher z, 95 %);
  group effects from the existing `EffectLinkCalculator` (Cliff's delta) — reuse, do not copy.
- **Multiple comparisons:** `survivesCorrection` = Benjamini–Hochberg (`AtlasStats.benjaminiHochberg`, q from your
  properties, default 0.10) across all pairs the engine tested for this owner in the same window (`testedTogether` =
  that count). A discovery that does not survive is still listed but labelled exploratory (uncertainty reason
  `small_sample` or `noisy_signal`, level at least `high`).
- **Confounders:** for each candidate from a configured catalogue per metric domain (training load, weekday vs
  weekend as a 0/1 series, alcohol and caffeine day markers, recovery-period days, sleep duration when it is not one of
  the pair) compute `AtlasStats.partialCorrelation`; `weakens` when the association shrinks by more than the configured
  share or changes sign → uncertainty reason `confounded`.
- **Alternative explanations:** a rule-based catalogue (codes with bilingual texts): `reverse_direction`,
  `shared_cause_workload`, `weekday_effect`, `self_report_bias`, `measurement_gap`, `small_sample`, `recent_change`;
  chosen by the metric domains, the coverage and the confounder result. Always at least one.
- **Wording:** `statement` is built by code from a bilingual template that names both variables, the direction and the
  strength in words — associative wording only ("együtt jár" / "goes with"; never "okozza" / "causes"). With
  `ATLAS_NARRATION_SWITCH` on, `AtlasInference` (`SUMMARIZATION`, slug `atlas_discovery_wording`) may reword it from
  the computed fact sheet; the result is accepted only if it passes a causal-language guard (term list in your
  properties), contains no number that is not in the fact sheet, and passes `AtlasTextGuard`; otherwise the template
  stays. Thin data is said out loud (`uncertainty.note`).
- **Low value is filtered:** not listed when the pair is in the same narrow domain by definition (a configured
  trivial-pair list), when a near-identical discovery (same variable pair, either order, overlapping window) is
  already listed, or when the owner already rejected it. Respect `LearningPauseService` (paused days are excluded
  from the series) and `AtlasDataUseService`.

Endpoints:
- `GET /api/atlas/discoveries?status=&limit=` → list, strongest and most certain first.
- `GET /api/atlas/discoveries/{id}` → `{ discovery, view (AtlasResponse) }`: an `evidence` block with the paired day
  points, a `time_series` block of both variables, an `insight` block (basis `statistical`), built with the generated
  payload DTOs and `AtlasBlockComposer.wrap`.
- `POST /api/atlas/discoveries/{id}/feedback` `{ verdict: useful | obvious | wrong | not_now, note? }` → routed to the
  existing pattern reply / decision path (audit §5.3 point 6), so the engine's own belief update keeps working.
- `POST /api/atlas/discoveries/{id}/experiment-draft` → an `AtlasExperimentDraft` (below) that tests this discovery
  with a safe protocol template for the pair's domain; nothing is created until the owner starts it.
- A resolver for request kind `discovery` (`{ id }` → the `insight` + `evidence` blocks) so chat, the dashboard and
  reviews can show one.
- When a discovery first becomes listable, record `discovery_new` in `AtlasEventService` (dedupe key
  `discovery:<patternId>`); do it in a small idempotent scan the list call runs (no new cron).

## 2. Experiments (tag `AtlasExperiment`)
Use the existing free-standing experiment store (`experiment` + `experiment_day`, with `source_pattern_id` /
`source_claim_id`) for experiments created here, and **read** season experiments into the same view. What that store
lacks goes into one extension table owned by you, `atlas_experiment_spec(experiment_id unique FK, hypothesis, goal,
protocol, metrics jsonb, baseline_from, baseline_to, planned_days, safety jsonb, decision, decision_at, follow_up
jsonb, …)` — if, after reading the entities, a different least-invasive shape is clearly better, choose it and say
why in the report. Do not change the existing tables' meaning or their services' behaviour; reuse the existing
evaluator maths (`ExperimentEvaluator`, `EffectLinkCalculator`).

`AtlasExperiment { id, source (atlas | season | council), title, hypothesis, goal, protocol, metrics[] { metric,
label, primary }, status (draft | running | completed | aborted), baseline { from, to }, period { from, to,
plannedDays }, adherence?, dataQuality (AtlasUncertainty), overlapsWith[], verdict?, decision?, followUp?,
sourceDiscoveryId?, evidenceRefs[] }`.

Life cycle and endpoints:
1. `POST /api/atlas/experiments/drafts` `{ hypothesis, goal?, protocol, metrics[], plannedDays, baselineDays?,
   sourceDiscoveryId? }` → `AtlasExperimentDraft { draft…, safety { allowed, reasons[] }, overlapsWith[], baseline
   preview (n, coverage per metric), warnings[] }` — validates, **creates nothing**.
   `POST /api/atlas/experiments/drafts/from-text` `{ text }` → the same draft parsed from natural language through
   `AtlasInference` (`STRUCTURED_PARSING`, slug `atlas_experiment_parse`; the user's text is fenced as untrusted; the
   parsed metrics must be known `MetricKey`s, days within bounds); without a model → 503 with a message code.
2. `POST /api/atlas/experiments` (the validated draft) → created and started; baseline = the same number of days
   before the start (as the season evaluator does); event `experiment_started`.
3. `PUT /api/atlas/experiments/{id}/observations/{date}` `{ followed: boolean, note? }` — daily observation
   (adherence); the metric values themselves come from the owner's normal logs.
4. `POST /api/atlas/experiments/{id}/abort` `{ reason? }`.
5. `GET /api/atlas/experiments/{id}/result` → `AtlasExperimentResultPayload` data + `view (AtlasResponse)` with an
   `experiment_result` block: per metric baseline vs during (mean, n, coverage), difference, Cliff's delta and
   magnitude, outliers counted by `AtlasStats.outliers` (reported, and the comparison is also computed without them —
   if the verdict flips, uncertainty reason `outliers`), adherence, confounders (recovery-period days, overlapping
   experiments, big load changes inside the window).
   **Verdict rules (code):** `running` before the end; `aborted`; `not_followed` when adherence is under the
   configured share; `insufficient_data` when either side has fewer than the configured days; `supported` /
   `not_supported` when the primary metric moved in / against the hypothesised direction with at least a small effect
   and sufficient data; `no_change` for a negligible effect with sufficient data; `inconclusive` otherwise.
6. `POST /api/atlas/experiments/{id}/decision` `{ decision: keep | drop | extend | repeat, note? }` → stored;
   `extend` prolongs, `repeat` returns a new draft; the result is written back to the source discovery through the
   existing pattern event path (so the engine sees it) and `experiment_closed` is recorded.
7. `GET /api/atlas/experiments?status=` → all experiments (atlas + season + council) in the one view, read-only for
   the ones other features own.
8. Resolver for request kind `experiment_result` (`{ experimentId }`).

**Safety screen (code, bilingual reasons, tested):** a draft is refused when its text or parameters fall into a
forbidden class — medication or supplement dosing changes; fasting longer than the configured hours or energy intake
below the configured floor; rapid weight change targets; sleep restriction; training volume or intensity jumps beyond
the configured share; alcohol, nicotine or drug use as the intervention; ignoring pain or injury; anything during an
active recovery period that raises load. Term lists and limits live in your properties. Longer than the configured
maximum duration is refused. A refused draft explains why and suggests the safe neighbour (for example a bedtime
shift instead of sleep restriction). **Overlap:** another running experiment (any source) sharing a metric is
reported in `overlapsWith` and adds uncertainty reason `overlapping` to both results; starting is allowed only with
`acknowledgeOverlap: true`.

## 3. Fixtures
Discovery: `sleep-vs-next-day-energy.json` (survives correction), `exploratory-weak.json` (does not survive, small
sample), `confounded-by-load.json`. Experiment: `draft-valid.json`, `draft-refused-unsafe.json`,
`result-supported.json`, `result-insufficient-data.json`, `result-not-followed.json`, `result-outliers.json`,
`result-aborted.json`; and `view/experiment-result.json` (an `AtlasResponse`).

## 4. Tests (prefixes `AtlasDiscovery`, `AtlasExperiment`)
- Statistics on synthetic series with known answers (a constructed r, a constructed confounder that explains the
  pair, a pair that only exists by chance among many → fails the correction).
- Listing filters (trivial, duplicate, rejected, paused days, data-use off); feedback reaches the pattern store;
  `discovery_new` recorded once.
- Wording guard with the fake model: a causal rewording is rejected, a number not in the fact sheet is rejected, a
  clean rewording is accepted; with the narration switch off no model call happens.
- Experiment life cycle end to end; every verdict rule with a constructed data set; outlier flip; overlap; abort;
  decision write-back; season experiments appear read-only.
- Safety screen: one refused draft per forbidden class (hu and en wording), each safe neighbour accepted.
- `from-text` with the fake: valid parse, unknown metric rejected, an instruction inside the text is treated as text.
- 401 and B-user 404 everywhere.
- Wider run: `-Dtest='*Pattern*IT,*Hypothesis*IT,*Experiment*IT,Season*IT'`.
