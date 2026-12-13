# Atlas view contract (typed answers in chat) - mezo-r36n9.420

## Contract name

`AtlasView` - typed answers. The model says WHAT to show; the server reads the numbers and returns native blocks (an `AtlasResponse`, schema version 1) that the app draws. Flag: `mezo.feature.atlas-view.enabled`.

## Schema version

`AtlasResponse.schemaVersion = 1` (the core contract). Block payloads are the standard 19 types of the Atlas core; this contract adds no new type.

## Where it is served

- Chat: `MessageResponse.atlas` (optional) on the send-message answer and on the message list (`GET` conversation messages). Stored per answer in `atlas_message_view` (one row per message).
- Stand-alone (tag `AtlasView`, owner JWT):
  - `POST /api/atlas/views` - body `AtlasViewRequest { blocks: 1..12 x { kind, params } }`, data kinds only.
  - `GET /api/atlas/views/kinds` - the kinds, their block type, whether they read data, their params.
    The list also carries the kinds other capabilities serve through the same block SPI (`discovery`,
    `experiment_result`, `review_summary`, `twin_node`, `import_preview`), each only while its capability is switched on.
  - `GET /api/atlas/views/metrics` - the askable metrics (key, label, unit, domain, `allowed` = the data-use switch).

## Types

Kind -> block: `metric` -> metric; `metric_group` -> metric_group (max 6 metrics); `time_series` -> time_series (max 2 series, 180 days); `comparison` -> comparison; `distribution` -> distribution; `relationship` -> `evidence` (an association, never a cause); `timeline` -> timeline; `daily_summary` -> daily_summary; `routine_progress` -> routine_progress; `workout_summary` -> workout_summary; `data_table` -> data_table; `sources` -> source_list; `action_preview` / `action_confirmation` -> action_preview / action_confirmation (reads an owner's `chat_action` card); text kinds `insight`, `recommendation`, `question`, `choice` -> text blocks (chat only, `basis = model_text`).

Gaps stay gaps: a day without data is a point without `value`; a missing value is `formatted: "-"`. Uncertainty comes from sample size and coverage (`insufficient` when empty).

## Example responses

See the fixtures below. `sleep-trend-comparison.json` shows metric + time_series + comparison + a text insight (its numbers appear in the data blocks) + source_list.

## Mock fixtures

`api/fixtures/atlas/view/`: `sleep-trend-comparison`, `load-vs-recovery`, `two-training-weeks`, `daily-summary`, `habit-progress`, `action-approval`, `uncertain-incomplete`. All synthetic. `AtlasViewFixturesTest` parses each strictly and runs it through `AtlasBlockValidator`.

## Loading state

Chat: the answer streams as usual; the blocks arrive with the final message (no partial blocks). Stand-alone: show the block skeletons until the POST returns (reads only the owner's data, no model call).

## Error state

400 `ATLAS_VIEW_TEXT_KIND` (a text kind on the stand-alone endpoint) or bean validation (0 or more than 12 blocks, bad kind pattern); 409 `ATLAS_VIEW_UNAVAILABLE` (the companion data source is switched off); 404 `RESOURCE_NOT_FOUND` (an action card that is not the caller's). Any other refusal (unknown metric, bad period, text with an unsourced number, causal, dose or diagnosis wording, markup) removes that block and is explained in `narrative`; the other blocks are kept. In chat the refusal text goes back to the model as the tool result.

## Empty state

No data in the period: the block is still returned with `uncertainty.level = insufficient`, `sampleSize 0`, and `-` as the value. The client shows the block's `fallbackText`.

## Permission state

A metric whose data-use domain (sleep, recovery, training, nutrition, body, mood, habits, ...) the owner switched off for Atlas is refused ("ki van kapcsolva"); `GET /metrics` marks it `allowed: false`. Every read is owner-scoped; a second user never sees the first one's rows.

## Offline / fallback state

Every block carries `fallbackText` (plain text). A stored view is returned with the message, so a cached message list renders offline. An unknown block `type` or a newer `schemaVersion` falls back to `fallbackText`.

## Compatibility rules

Additive only: new kinds and params may appear; the client ignores unknown payload fields and renders unknown types from `fallbackText`. `MessageResponse.atlas` is optional and absent when the turn showed nothing or the switch is off. The stored view is read leniently.

## Security requirements

The model supplies only kind and params, never numbers: values are read server-side. A text block may contain a number only if it appears in a data block of the same view (tolerant of 7,2 = 7.2, thousands separators and rounding). Text passes `AtlasTextGuard` (markup, script and data URLs, code fences), medication/dose/diagnosis term lists (`mezo.atlas.view.terms`), and statistical or causal wording is refused. Action cards are checked against the owner. Nothing here writes data; the marker `[NÉZET KÉSZ]` never reaches the stored answer.

## UX integration suggestion

Draw the blocks under the answer text in order, each with its title; show the uncertainty chip when the level is not `high`; show `evidence` blocks with the "association, not a cause" statement; hide the source list behind a "Forrasok" disclosure. Stand-alone: a "Mutasd" sheet that posts a few data kinds (e.g. today's summary).

## Changed after the final review (2026-12-13)

- `daily_summary`, `timeline` and `routine_progress` no longer need the habit feature: with `mezo.feature.habit.enabled=false`
  the day is built without habits and `routine_progress` is refused as "nothing to show" (`AtlasViewHabitOffIT`).
