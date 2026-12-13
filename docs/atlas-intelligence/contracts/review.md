# Review storyboard contract (W7)

## Contract name
`AtlasReview` — the period review (week, month, year or a custom range) told as a short sequence of scenes.

## Schema version
`1` (`AtlasReviewStoryboard.schemaVersion`). Changes are additive only (README §4).

## Where it is served
- `GET /api/atlas/reviews/storyboard?kind=week|month|year|custom&from=<date>&to=<date>` — `getAtlasReviewStoryboard`.
  `week`, `month` and `year` are the calendar period (week starts Monday) containing `from`; without `from` the last
  completed one. `custom` needs both `from` and `to`, 3 to 366 days. A period that starts after today is a 400.
- `POST /api/atlas/reviews/storyboard/refresh` — same query, recomputes and stores again.
- `GET /api/atlas/reviews/periods` — the weeks, months and last year that have enough days with data, newest first.
- Block request kind `review_summary` (`{ "kind": "week", "from": "2026-12-07" }`) for the chat block composer: returns the
  key-metrics block of that period.
- Event `review_ready` (atlas event log): recorded once when the storyboard of a completed week, month or year is built
  for the first time (dedupe key `review:<kind>:<from>..<to>`).

## Types
`AtlasReviewStoryboard`, `AtlasReviewScene`, `AtlasReviewDateRange`, `AtlasReviewPeriodList`, `AtlasReviewPeriodOption`;
scenes carry the standard `AtlasBlock` types (metric_group, comparison, time_series, timeline, data_table, insight,
recommendation, experiment_result, routine_progress, choice). Scene kinds, in this order, each present only when the
data gives it something to say: `opening_summary`, `key_metrics`, `significant_events`, `milestones`,
`trend_comparison`, `discoveries`, `experiment_results`, `routine_development`, `reflection`, `upcoming_focus`,
`next_actions`. Scene `emphasis` is `lead`, `normal` or `quiet`. `narrativeSource` is `computed` or `model`, per scene
and for the storyboard. Discriminators are plain strings; unknown values must be shown with their fallback text.

### Added during integration

The `experiment_results` scene also carries the owner's **personal experiments** (the Atlas experiment store) that
ended inside the period, next to the older experiment stores. Verdicts use the experiment vocabulary; `not_followed`
is worded as "followed on too few days, so there is no result". Each block's evidence includes `experiment:<uuid>`.

## Example responses
- [week-training-heavy](../../../api/fixtures/atlas/review/week-training-heavy.json)
- [week-rest-and-recovery](../../../api/fixtures/atlas/review/week-rest-and-recovery.json)
- [week-sparse-data](../../../api/fixtures/atlas/review/week-sparse-data.json)
- [month](../../../api/fixtures/atlas/review/month.json)
- [year](../../../api/fixtures/atlas/review/year.json)
- [custom-range](../../../api/fixtures/atlas/review/custom-range.json)

## Mock fixtures
The files above in `api/fixtures/atlas/review/`. They are real service output over synthetic data and are deserialised
strictly into the generated types by `AtlasReviewFixturesTest`. Scene sets differ on purpose: a sparse week has only the
opening and the next-steps scene, the year adds the moments scene.

## Loading state
Show the period title from the request and a placeholder per expected scene; a completed period is usually served from
the stored copy at once, a running period or a first build computes on the call.

## Error state
Every non-2xx response is a `SystemMessageList`. 400 `VALIDATION_INVALID_VALUE` (field `kind`, `from` or `to`) for an
unknown kind, a custom range outside 3-366 days, or a period starting in the future. 401 without a session.

## Empty state
A period without data is still a valid storyboard: `opening_summary` states that nothing is recorded and `next_actions`
suggests what to log. `uncertainty` is `high`. Never show an error for an empty period.

## Permission state
Everything is per owner. A data domain the owner switched off in the data-use settings (sleep, recovery, training,
nutrition, mood, habits, journal, memory) contributes nothing and `uncertainty.note` says which one was left out; days
under a learning pause are left out and counted in the note.

## Offline / fallback state
Cache the last storyboard per period. Every block has `fallbackText`; a client that cannot draw a block shows that text.
A running period changes through the day, so keep its cache short; a completed one only changes when logs are added
or edited.

## Compatibility rules
Additive only. New scene kinds, new block types and new `periodState` values can appear: skip a scene kind you do not
know (its `narrative` is still readable text), never fail. Numbers inside blocks are typed values with a formatted
string; show `formatted`. Do not rely on the position of a scene other than that `opening_summary` comes first and
`next_actions` last.

## Security requirements
No endpoint takes another owner's id: the owner comes from the session. Free text from the owner's own notes appears
only as a quoted `reflection` item. A model, when the narration switch is on, may only reword a scene's narrative, and
only a wording whose numbers and names all occur in that scene's own facts and that passes the text, causal, drama and
medical guards is accepted; everything else keeps the computed text. No diagnosis, no causal claim: a statistical
association is worded as an association.

## UX integration suggestion
Present the storyboard as a vertical sequence of scenes, one idea per scene, the lead scene first and quiet scenes
last. Offer the period picker from `/periods`. Let each scene open an interaction (see `interaction.md`, origin
`review_scene` with the scene kind and the period). Show `narrativeSource: model` as a quiet "reworded" marker if the
design wants to; never hide the fallback text.

## Changed after the final review (2026-12-13)

- Recovery periods are left out when the `recovery` domain is switched off.
- Journal and day-close prose is filtered by the learning pause's note rule (written during a pause → not quoted), not
  only by the day.
