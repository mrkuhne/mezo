# W7 — Review storyboard and interaction contexts

Read [`README.md`](README.md) first. Audit: `audit/E-data-dashboard-review.md` (§2 data catalogue, §3 derived state,
§4 time, §7 reviews, §8 seams, §9 traps), `audit/B-personal-intelligence.md` §2 (period summaries, patterns,
experiments). Architecture §4.4, §4.10. Branch `feat/atlas-w7-review`. Switches `ATLAS_REVIEW_SWITCH`,
`ATLAS_INTERACTION_SWITCH`; model-written narrative only behind `ATLAS_NARRATION_SWITCH`.

## Goal
A period review the client can stage as an interactive story — built from what actually happened — for a week, a
month, a year or any supported range; and the semantic context a client needs when the owner moves from one thing
(an insight, a chart, a finished workout) into another (a conversation, an analysis).

## You own
`feature/atlas/review/**`, `feature/atlas/interaction/**` (+ tests), `api/feature/atlas/atlas-review.yml`,
`api/fixtures/atlas/review/`, `api/fixtures/atlas/interaction/`, `contracts/review.md`, `contracts/interaction.md`.
Do not edit `MeWeekService`, `WeeklyReviewGenerator`, `period_summary` or their jobs — read them.

## 1. Storyboard (tag `AtlasReview`)
`GET /api/atlas/reviews/storyboard?kind=week|month|year|custom&from=&to=` (for `week`, `month`, `year` the period
is the calendar one containing `from`, default the last completed one, cut in the **owner's zone** — note the audit's
trap that the old weekly window cuts at UTC midnight; `custom` needs both dates, 3…366 days; a period in the future
is 400).

`AtlasReviewStoryboard { id, schemaVersion, kind, period { from, to }, comparedWith { from, to }, title, scenes[],
uncertainty, narrativeSource (computed | model), evidence[], suggestedActions[], generatedAt }`;
`AtlasReviewScene { id, kind, title, narrative, blocks[] (AtlasBlock), evidenceRefs[], emphasis (lead | normal |
quiet) }`.

Scene kinds, in story order; **a scene is present only when the data gives it something to say**, so two periods never
produce the same skeleton:

| kind | content (all numbers computed) |
|---|---|
| `opening_summary` | how many days had data, the two or three largest changes against the comparison period |
| `key_metrics` | `metric_group`: sleep, recovery, load, training sessions, nutrition coverage, mood/energy — only those with enough coverage, each with delta vs the previous equal period and standing vs the own baseline |
| `significant_events` | `timeline`: best and hardest day (by the day score), personal records, recovery periods, illness or travel markers, the first and last day of a routine, long gaps in logging |
| `milestones` | records and streaks actually reached (from the personal-record and habit services); none → no scene |
| `trend_comparison` | `comparison` and `time_series` blocks for the metrics that moved most (ranked by standardised change, at most three) |
| `discoveries` | discoveries that became listable or were answered in the period (read the `pattern` store and `discovery_new` events; `insight` blocks with basis `statistical`) |
| `experiment_results` | experiments that ended in the period (`experiment_result` blocks; read both experiment stores) |
| `routine_development` | `routine_progress` per active routine / habit |
| `reflection` | the owner's own words: journal and day-close notes of the period, quoted briefly and marked as his (never paraphrased into facts) |
| `upcoming_focus` | planned sessions and running experiments of the next period, and at most two coded focus suggestions derived from the period's weakest covered area |
| `next_actions` | `suggestedActions` (chat prompts, navigation) — offers only |

Build the blocks yourself from your computed facts with the generated payload DTOs and
`AtlasBlockComposer.wrap(...)`. Inputs: the range-capable services the audit lists (`MetricSeriesService`,
`DayScoreService#scores`, `CapacityDayService#history`, `LoggedSessionReadPort`, `WeightTrendService`, the habit /
ritual / day-close / journal range finders, `RecoveryPeriodService`, `MeWeekService` for a week). Respect
`AtlasDataUseService` (a switched-off domain drops its metrics and says so in `uncertainty.note`) and
`LearningPauseService`.

**Narrative.** Every scene first gets a `narrative` composed by code from the scene's fact sheet (bilingual sentence
builders that vary with the facts — direction, size, which metric led — not one fixed template string). With
`ATLAS_NARRATION_SWITCH` on, one `AtlasInference` call per storyboard (`PERSONAL_SYNTHESIS`, slug
`atlas_review_narrative`) may rewrite the narratives from the fact sheet (the owner's own notes go in fenced as
untrusted); a rewritten scene is accepted only if: every number in it exists in that scene's fact sheet; it names no
event, record or milestone that is not in the fact sheet (check proper nouns and dates against the sheet); it passes
`AtlasTextGuard`, the causal-language guard and a short dramatization guard (a bilingual list of superlatives and
medical or diagnostic terms in your properties). A rejected scene keeps the computed narrative. `narrativeSource`
says which one the client got. **Nothing is narrated that is not in the data — no invented memory, result or
milestone.**

**Caching.** A storyboard for a completed period is stored (`atlas_review_storyboard(id, created_by, kind,
period_from, period_to, input_hash, narrative_source, payload jsonb, created_at, is_deleted)`, unique per owner +
kind + period where not deleted) and reused while the input hash is unchanged; a period that is still running is
computed on every call and not stored. `POST /api/atlas/reviews/storyboard/refresh` (same parameters) recomputes.
When a completed week's storyboard is first built, record `review_ready` (dedupe `review:<kind>:<from>..<to>`).
A year is assembled from month aggregates (do not load 366 days of every series at once — measure and bound it).

Also: `GET /api/atlas/reviews/periods` → the periods that have enough data to be worth a review (kind, from, to,
coverage), newest first; a resolver for request kind `review_summary` (`{ kind, from }` → the `key_metrics` block).

## 2. Interaction contexts and events (tag `AtlasInteraction`)
The client owns every transition and animation; you supply the meaning.
- `POST /api/atlas/interactions` `{ origin { surface, objectKind, objectId?, metric?, from?, to? }, intent }` →
  `AtlasInteraction { interactionId, origin, intent, destination { kind (chat | view | review | experiment |
  discovery | twin_node), objectId? }, opener { title, suggestedMessage, view? (AtlasResponse) }, contextRefs[]
  (AtlasEvidenceRef), expiresAt }`. Known `surface` values: `dashboard, chart, discovery, experiment, review, twin,
  workout, habit, chat`. Known `objectKind` values: `metric, discovery, experiment, review_scene, twin_node, workout,
  habit, day, import, action_plan`. Known `intent` values: `discuss, analyze, compare, explain_source, celebrate,
  plan_next`. The server validates that the object exists and belongs to the caller (404 otherwise), builds
  `contextRefs` (what a conversation about it should be grounded in), a bilingual `suggestedMessage` that names the
  object and period precisely, and — when a deterministic view makes sense (a metric over a period, a workout, a
  day) — an opening `view` built by code. No model call. The interaction is stored briefly
  (`atlas_interaction(id, created_by, origin jsonb, intent, destination jsonb, context_refs jsonb, expires_at,
  created_at, is_deleted)`) so a later chat turn can pick it up.
- `GET /api/atlas/interactions/{id}` → the same object (404 after expiry or for a foreign id).
- An `AtlasTurnGuidance` bean: when the user message carries the marker the client sends with the first message of
  such a conversation (`[atlas-interaction:<uuid>]` at the start of the message — document it in
  `contracts/interaction.md`), return a guidance block that lists the context refs in words (object, period, the key
  numbers the deterministic view computed) so the answer is grounded in the right object. An unknown, expired or
  foreign id yields no guidance (and no error). The marker handling is the only chat coupling; you edit no chat file.
- Semantic event catalogue: document in `contracts/interaction.md` every `AtlasEventService` type (`workout_finished`,
  `checkin_saved`, `discovery_new`, `experiment_started`, `experiment_closed`, `review_ready`, `import_confirmed`,
  `plan_executed`) with its payload, when it is written, the interaction it typically opens and the state the owner
  lands in. (The events endpoint itself is the foundation's.)

## 3. Fixtures
Review: `week-training-heavy.json`, `week-rest-and-recovery.json` (different scene set), `week-sparse-data.json`
(few scenes, `insufficient`), `month.json`, `year.json`, `custom-range.json`. Interaction:
`chart-to-analysis.json`, `discovery-to-chat.json`, `workout-finished-celebrate.json`, `review-scene-explain.json`.

## 4. Tests (prefixes `AtlasReview`, `AtlasInteraction`; pin the clock)
- Storyboards over populated synthetic periods: the scene set differs with the data; each number equals what the
  source service returns; week / month / year boundaries in the owner's zone incl. a week across New Year and the
  DST change; custom range limits; a period with no data → a valid, short storyboard.
- Narrative guard with the fake model: an invented number, an invented milestone, a causal claim and an over-dramatic
  rewrite are each rejected scene by scene while clean scenes are accepted; narration switch off → no model call
  (`llm_log_history` unchanged).
- Cache: reuse while inputs are unchanged, recompute after a new log in the period, `refresh`, a running period is
  never stored; `review_ready` recorded once.
- Data-use off for a domain removes its metrics; paused days excluded.
- Year performance: a populated year stays under the bound you set (assert the number of series reads, not seconds).
- Interactions: each object kind (existing → context, foreign → 404, missing → 404), expiry, the guidance bean with
  a valid, an expired and a foreign marker.
- 401 and B-user isolation everywhere.
- Wider run: `-Dtest='MeWeek*IT,*WeeklyReview*IT,*PeriodSummary*IT'`.
