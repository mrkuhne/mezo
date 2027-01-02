---
title: Life log (the one source every AI feature reads)
type: feature-domain
status: done
updated: 2027-01-02
tags: [lifelog, ai, context, companion, backend, architecture, freshness]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/lifelog
  - backend/src/main/java/io/mrkuhne/mezo/feature/lifelog/ai/AiFeature.java
  - backend/src/main/java/io/mrkuhne/mezo/feature/lifelog/service/LifeContext.java
  - backend/src/main/resources/db/changelog/1.1.0/script/202612301400_mezo-r36n9.585_fact_change.sql
  - backend/src/main/resources/db/changelog/1.1.0/script/202612301410_mezo-r36n9.585_fact_change_triggers.sql
  - backend/src/test/java/io/mrkuhne/mezo/feature/lifelog/TableRegistryTest.java
related: [companion, proactive, boop-ios, capacity, character, insights, _platform-api-backend, _platform-data-layer]
---

# Life log — the one source every AI feature reads

> **2026-12-31 — the base is in (slice 2 of `mezo-r36n9.585`).** Every kind of logged fact and every longer-lived state
> has one reader, one assembler turns them into a prompt text, the database notes which day changed, and every AI call
> has a name with a freshness rule.
>
> **Slice 3:** the chat, Ma's words, the messages, the advice, predictions, challenges, experiments and the decision
> snapshot read from it.
>
> **Slice 4 (2027-01-01):** the texts about a closed day or week (day review, daily summary, memoir, weekly review, weekly
> suggestion, the evening line) read from it and are written again when a fact behind them changed.
>
> **Slice 6:** the engines. Flags, the capacity loop and the life goals listen to the one change signal instead of their own
> lists of events, and the experts look again at a finished day whose signals changed. Every number series is added up from
> the facts, and what one feature found or wrote reaches the others through one shelf (§3 „The findings shelf”).
>
> **Slice 7 (2027-01-02):** the planning helpers, the night's text, the cause finder, the experts, the team chat and the
> seekers of hypotheses, people and life events. Nothing is left to move: a feature that is not given his days, and a class
> that still reads rows itself, stands by name with its reason in `PromptCaptureIT` and `FactBypassReasonsTest`.

## 1. Summary

Before this slice each of the ~80 AI calls gathered the owner's day by itself: a skiing logged at noon reached the page
but not the evening text, because the evening text had its own list of sources. `feature/lifelog` inverts that. A domain
**offers** its facts once (`FactReader`, `StandingReader`); an AI feature **states what it leaves out and why**
(`ContextProfile`); everything else reaches it by itself. Design:
[`2026-12-29-atlas-egy-forras-design.md`](../superpowers/specs/2026-12-29-atlas-egy-forras-design.md).

## 2. User-facing behavior

None of its own, no route and no screen. What the owner sees is the effect in the features that use it: a text knows
everything he logged, and follows a late log.

## 3. Architecture & data flow

```
domain tables ──trigger──► fact_change ──► FactChangeDispatcher ──► FactChangeListener (engines, texts)
      │
FactReader / StandingReader (in the owning domain)
      ▼
LifeContext.assemble(user, ContextProfile, day) ──► RenderedContext(text, fingerprint, included, omitted) ──► prompt
```

- **The slice imports no other feature.** Domains implement its ports, AI features call it; ArchUnit's cycle rule holds
  the direction.
- **`LifeFact`** is one logged thing: type, own id, day, time, status (done / planned / skipped), a headline and a detail
  written once by its domain, the numbers (`Measure`), his own words (`note`). **`StandingFact`** is what holds for longer
  than a day (goal, targets, season, block, creed, weight trend, recovery…).
- **`ContextProfile`** says the days and the detail (`HEADLINE` / `FULL`) and may only *exclude* a type, with a reason.
  Everything not excluded is included, also a type that does not exist yet.
- **The days after the day a text is about are told as plans only** (`LifeContext.intended`): planned facts and skipped
  plans. Opening yesterday's page does not tell what he did today, and today's logs do not rewrite yesterday's words.
- **`FactFingerprint`** is a hash of the facts a profile watches, not of the clock or of the wording. A null fingerprint
  means a source failed: never a reason to rewrite. Call `assemble` / `fingerprint` **outside a transaction**, or one
  failing reader marks the caller's transaction for rollback.
- **`fact_change`** is filled by statement-level triggers, so imports, repairs and direct SQL count too. Append-only; the
  dispatcher takes the unprocessed rows, `FactChangeJob` compacts rows older than 30 days to the newest per day and type.
  Columns an AI text is written into (`meal.breakdown`, `meal.score`…) are ignored by name.
- **`FactSeries`** gives the pattern seekers, the flags and the effect links their numbers: `series(user, DailySeries, from, to)`
  adds one measure of some fact types up by day (sum, mean, highest, last, yes/no; a day without one is missing, or a real 0
  where the recipe says so) and `facts(user, types, from, to)` returns the facts themselves.
- **`AiFeature`** names every model call (feature + operation) with its profile and one `FreshnessPolicy`: `Live`,
  `Rewrite(days, trigger)`, `Snapshot`, `Recomputed`, `OnDemand` or `Extraction`. `LlmCallContext` can only be built from
  a constant. A text with its own rewriting listener is `Rewrite(…, OWN_JOB)`, such as the sleep page's `NIGHT_REVIEW`.
- **`SLEEP` is a night, `DAYTIME_SLEEP` is not** (`mezo-r36n9.618`): two types and two tables, so nothing that reads the
  nights can take an afternoon sleep for one. Both reach every profile that does not exclude them.

### The findings shelf

What the AI features conclude or write is a **finding**, not a fact. `FindingType` names the kinds (pattern, hypothesis,
effect, claim, observation, signal, experiment, prediction; and what was already said to him: the day's words, the day review,
the weekly review, a message), a `FindingReader` in the owning domain offers them, `FindingShelf.render(user, profile, day)`
prints two blocks for a prompt:

- `[AMIT ATLAS EDDIG MEGÁLLAPÍTOTT …]`: at most five lines of each kind, each with its source, period and certainty
  (`- <label> (<source> · <period> · <certainty>): <headline>`).
- `[MÁR OLVASTA AZ APPBAN …]`: what he has read today and yesterday, so no feature says it a second time.

The rules, each held by a test (`FindingShelfTest`, `FindingShelfIT`, `ArchitectureTest`):

- **A finding is never evidence.** An engine may not use `FindingReader` or `FindingShelf`
  (`findings_are_told_and_never_counted`), so two features cannot confirm each other.
- **A finding makes no text stale:** the shelf is appended after the fingerprint is taken (`RenderedContext.followedBy`).
- **Muted, forgotten, rejected and sleeping findings never appear;** the reader leaves them out.
- **Missing entries are never held against him:** the `logging_gap` flag and the experts' observations about what he did
  not log, or logged late, stay off. An observation read from his own words counts as being about somebody
  (`aboutSomebody()`), so only profiles that may talk about people show it (`ObservationFindingReader`).
- A profile leaves a kind out with a reason (`exclude(FindingType, …)`, `withoutFindings`, `withoutSaid`): the chat gets
  patterns and claims as facts of its own, a planner needs no list of what he has read.
- **The three daily messages get no conclusions, only what he has read** (`AiFeature.MESSAGE`, `withoutFound`): measured in
  two rounds on the same 60 held messages, the judged truthfulness was 3.07 with the conclusions and 3.30–3.40 without,
  and the messages were not more useful. A pattern he confirmed reaches them as a confirmed fact of the memory.

## 4. Data model & API

`ai_output_state(created_by, ai_feature, period_start, fingerprint, form, written_at, changed_at, tried_on, tries, failures)`: one
row per stored text, the signature of the facts it was written from and how often a rewrite was tried today. `mezo.lifelog.freshness.{debounce,rewrites-per-day}` (10 minutes, 20).

`fact_change(id, created_by, fact_type, day_from, day_to, changed_at, changed_in, processed_at)`: `fact_type` is a
`FactType` or `standing.<StandingType>`; `day_to` null with a `day_from` = still open; no day at all = a standing change.
One row per (transaction, owner, type, days). `fact_change_attach(table, type, days, ignored)` creates the three triggers
of a table and notes the existing days as already processed. `owner_day(timestamptz)` holds the zone; a test compares it
with `mezo.wearable.zone`. 

**`GET /api/lifelog/versions?from&to`** (at most 62 days) answers `[{date, kinds: {<FactType | standing.X | TEXT>: version}}]`:
which kind of thing of which day moved last, from `fact_change` and, as `TEXT`, from the texts of `ai_output_state`. No
content, one query each; the phone compares it with the answer before (`DayVersions`, `LifelogController`).

## 5. Integrations

- **Who follows a late log:** `RewritableText` beans: `DayReviewText` (companion), `MemoirText`, `WeeklyReviewText`,
  `WeeklySuggestionText` (proactive). The daily, weekly and monthly summaries keep `SummaryRefreshService` (forget lock, the
  ladder); only their stamp comes from here. The evening line and Ma's words refresh at the next read.
- **Which engines listen** (`FactChangeListener`, called one after the other after the write; a failing one is logged and
  does not stop the rest): `FlagEvaluationListener` (any change), `LiveReplanListener` ([`capacity.md`](capacity.md)),
  `LifeGoalTriggerListener` and `LifeGoalRescoreListener` ([`lifegoal.md`](lifegoal.md)), `FreshnessGate`. An engine never
  wakes itself: capacity ignores `DAY_ADJUSTMENT`. The domain events left (`MealSavedEvent`, `WorkoutFinishedEvent`,
  `SleepLogSavedEvent`, `CalendarDaysReplacedEvent`) say that one *action* happened, not that a day changed.
- **Who reads it:** the chat (`ChatDay`, `WeekContextRenderer`, `get_days`), the words of Ma (`BoopVerdictWriter`)
  and, through `ContextSnapshotAssembler` ([`companion.md`](companion.md)), the messages, advice, weekly suggestion
  (standing states only), predictions, challenges, experiments and the decision snapshot. Through the same class: the night's
  text, the cause finder, the experts, their replies and the team chat; through `HelperContext` the planning helpers;
  through `ObservationContextService` the hypotheses and the recheck; through `OwnWords` the people and life-event finders.
- **Readers live in their domain:** [`fuel`](fuel.md) (meal, water, supplement, targets, protocol),
  [`goal-engine`](goal-engine.md) (goal, intake mark, weight and its trend), [`me`](me.md) (sleep, check-in, profile,
  medication, mentions), [`train`](train.md) (gym, sport, run, one-off event, skip, recovery, blocks),
  [`boop-ios`](boop-ios.md) (watch workouts, daily metrics, calendar, planned sessions), [`journal`](journal.md),
  [`intention`](intention.md), [`habit`](habit.md), [`ritual`](ritual.md), [`dayclose`](dayclose.md),
  [`day-markers`](day-markers.md), [`needs`](needs.md), [`capacity`](capacity.md), [`season`](season.md),
  [`lifegoal`](lifegoal.md), [`proactive`](proactive.md) (experiment days).
- **Labels:** [`companion.md`](companion.md) (`LlmCallContextHolder`, `llm_log_history`).

**The phone** has its own half of the same rule: `DayChanges` in BoopCore, one place that says „this day changed”
(boop-ios.md §3).

## 6. How to use it (consume)

```java
RenderedContext ctx = lifeContext.assemble(user, AiFeature.WEEKLY_REVIEW.profile().orElseThrow(), day);
String prompt = RULES + ctx.text();          // ctx.omitted() lists what was cut or could not be read
```

Name the call: `callContext.runWith(LlmCallContext.of(AiFeature.X, "operation"), () -> llm.complete(…))`. The stored label
strings are the keys of cost history and of the model settings; never rename one.

## 7. How to extend it

- **A new thing he can log:** a `FactType` constant that names its tables, a `FactReader` in the owning domain, a
  `fact_change_attach` call in a new changeset and an example in `FactSamples`. Each missing step fails a test that says
  which one.
- **A new column in a table of a fact:** tell it in the reader, or put it on the list of `FactColumnsToldIT` with the reason.
  The test changes every column of every fact table and looks whether the fact changes with it.
- **A longer-lived state:** the same with `StandingType` / `StandingReader`.
- **A new AI feature:** an `AiFeature` constant with a policy and, if it writes about him, a profile and a scenario in
  `PromptCaptureIT`. Leave a type out only with `exclude(type, "reason")`. Keep a type but not the owner's own words with
  `withoutWords(type, "reason")`: the chat tells that a person was mentioned, the sentence itself is in the conversation,
  its recall or the people block.
- **A new kind of finding:** a `FindingType` constant that names its tables, a `FindingReader` in the owning domain and an
  example in `FindingSamples`. Every personal feature is told it, unless its profile says why not.
- **A new number to look for connections in:** a `MetricKey` with its `MetricReading` (which facts, which measure, how a day
  adds up); no query. A new fixed pair is a separate decision, each costs the whole catalog some certainty.
- **A new table that is not a fact:** one line in `TableRegistryTest`, with its kind and reason.

## 8. Testing

`TableRegistryTest` (every table has a kind) · `FactChangeSignalIT` (each fact table × insert, update, delete signals its
day) · `AiFeatureRegistryTest` (labels, settings keys, profiles) · `AbstractIntegrationTest.everyAiCallWasNamed` ·
`SkiTest` (a sample of every fact and state reaches every personal feature) · `PromptCaptureIT` (the prompt really holds
the whole context) · `ArchitectureTest.ai_features_read_facts_from_the_common_source` and `FactBypassReasonsTest` (who reads
rows itself, and why) · `FactColumnsToldIT` (every column of a fact's tables is told, or stands there with its reason) ·
`FactEvidenceIT`, `OwnWordsReachTheFindersIT` (evidence with ids, his own words) ·
`HelpersAskBeforeTheySaveIT` · `FactReadersIT`,
`StandingReadersIT` (wording and numbers of each reader) · `FreshnessGateIT` (when a text is written again, and when not) ·
`RewriteSideEffectsIT` (every rewritable text: a late log changes the words and nothing else) · `DailySeriesTest`,
`MetricSeriesFromFactsIT`, `MetricSeriesParityIT` (how a day adds up; 60 seeded days against a golden file) · `FindingShelfTest`,
`FindingShelfIT` (the shelf and its readers) · `LifeContextTest` / `LifeContextIT`. A test that calls the
model directly binds `CallLabels.direct()`.

## 9. Decisions, gotchas & deferred

- **Facts are read at query time**, there is no copy: volumes are small and a copy would be a second truth.
- **A finding is never evidence** and never makes a text stale; only facts enter the fingerprint.
- `INTIMATE` types (journal, gratitude, needs, decisions, notes) are left out of the planning helpers only.
- `wearable_workout`, `daily_metric` and `calendar_event` have no soft-delete filter on the entity: keep `DeletedFalse`
  in their queries.
- **A reader reads its own repositories**, never a service that itself asks `LifeContext`: `LifeContext` holds every reader,
  so that is a bean cycle and the server does not start (the planned workout reads the moved times from
  `WorkoutTimeOverrideRepository`, not from `SessionTimeService`).
- **A prompt may still hold worked-out lines** (score, target against eaten, the usual value, Ütközés): comparisons, not
  facts. A fact goes through the context only, or it would stand there twice.
- **What Atlas writes unasked** (the words of Ma, a message, the first words of an anchored conversation) leaves people
  out of its profile and passes the facts through `SensitivityGate.shown(…, gate.proactive(), …)`; the fingerprint is
  still taken over everything the feature watches, so the closed words can make a text stale without being told.
- **The context is read before a transaction opens** where something of his is saved in it (a chat turn, a decision): a
  failed query ends the transaction it runs in, and the save with it. `FailedReadKeepsTheWriteIT` pins it. The opening
  turn and „Mélyebben” still read inside theirs: nothing he typed is lost there and both can be repeated.
- **A sick day has no food target** (`TargetsStandingReader`, `ChatDay`), on the road it is only for orientation.
- **Who is not given the days, by name** (`PromptCaptureIT.WITHOUT_THE_DAYS`, each with its reason): the meal verdict (owner,
  2026-12-14: its own foods only), the quarterly summary, the three council calls, the reflection of one sentence, the
  profile of how he decides. `CHECKED_ELSEWHERE` names the tests of those that get the facts in another form (one by one
  with ids, only his own words, or condensed from the summaries of the days).
- **Who still reads rows itself, by name** (`FactBypassReasonsTest`): rules, calculations, lookups the model asked for, one row
  followed through, pages, the one thing a text is about in more detail. ArchUnit freezes the list class by class and table
  by table, so it can only get shorter; the test wants a reason for each class and drops none silently.
- **The evidence of an engine is numbered, the picture beside it is not:** an observation, a diagnosis or a hypothesis may cite only
  what has an id. The background explains it.
- **One record is cited under one name,** also when it gives several facts (a decision and what came of it, a period and its
  days): the label holds the newest words, then the first ones with their day. The card keeps the label, because a fact has
  no text of its own to read again; once the row is gone, the card shows it no more.
- **A reader that runs once for a day must not read half of it:** `LifeContext.everyFact` fails when one kind cannot be read
  (the seekers of people and life events), `assemble` leaves the kind out and says so (a text is written again anyway).
- **The title of a calendar event is told** (owner decision #69, „menjenek címek egész nyugodtan”), on one line, in quotation
  marks it cannot close, and through the sensitivity gate. Attendees, place and notes of the event are not told.
- **His notes to an exercise stay with the plan**, so they are a standing fact of the block; a note to a set belongs to the
  workout of that day.
- **A helper's picture is background** (`HelperContext.HOW_TO_USE`): the rules and numbers of its own task are always stronger.
- **Ask the model outside a transaction** also in the engines (observation, diagnosis, workshop, supplement placement).
- **The rewrite gate (`FreshnessGate`):** a change of a fact wakes it, ten minutes after the last one; it compares fingerprints
  and lets the feature write its own text. Two weeks back, at most 20 rewrites a day for one person, three failures and
  the text stays as it is for that day, the same credit right as the first writing. Only the text changes: no notification, no lesson,
  no new memory entry, his rating stays. A text that changed facts under it while it was being written is not stored,
  and neither is one whose owner asked for a new one himself meanwhile. The right to write is asked before the facts
  are read: a refused text is looked at every minute.
- **What the app settles by itself rewrites nothing** (`LifeFact.settled`): a habit closed as missed by the night or
  ticked from another log is told in the texts, but it is not in the fingerprint. Only what he ticks himself is. A
  reader whose rows change without him marks them so; otherwise every closed text would be written again each night.
- **A text about an hour of the day** (the sentence after a check-in) neither tells nor signs what came later: the
  `about` filter of `LifeContext.assemble`. The day's water is one sum without an hour, so it is left out of that one.
  Its prompt tells no goals or targets, and the diary is background: measured, both drew the sentence away from the hour.
- **An entry without an hour says so.** When a shown fact has none (most gym sets, a late meal), the text ends with one
  line that forbids a part of the day or an order for it (`ContextRenderer.NO_HOUR`). Without it the models invented
  „délelőtt” and „utána”.
- **The suggestion of a week that is over stays:** it would speak of the goals of today.
- **A text notes itself in `AiOutputStates`,** never through `FreshnessGate`: the gate holds every `RewritableText`, so that would
  be a bean cycle.
- **No new measure on an existing fact without thought:** every measure is signed, so a new one makes each text of the last
  two weeks look stale and has them written again.
- **Not watched, only told:** the plan and the watch's day totals in texts about a closed day (the watch corrects eight days
  at every sync), what holds for longer, and findings.
- **The morning message is the one message written again** ([`proactive.md`](proactive.md), decision #353): when the night it spoke
  of turns out wrong. Every other message is a snapshot of its hour.
- **Deferred:** the council turns could quote a fact no expert brought up only if they were given the days; the 47 detectors and
  the other numeric engines keep their own reads (named above).

## 10. Key files

- `feature/lifelog/ai/AiFeature.java` — every AI call, its profile and freshness rule
- `feature/lifelog/service/{LifeContext,ContextRenderer,FactFingerprint,FactChangeDispatcher,FactChangeJob}.java`
- `feature/lifelog/service/{FreshnessGate,FreshnessJob,AiOutputStates}.java`, `feature/lifelog/port/RewritableText.java`
- `feature/lifelog/{fact,context,port}` — the vocabulary and the ports
- `feature/lifelog/service/{FactSeries,FindingShelf}.java` — the numbers for the engines, the findings for the texts
- `api/feature/lifelog/lifelog.yml`, `feature/lifelog/controller/LifelogController.java`, `service/DayVersions.java`
- `db/changelog/1.1.0/script/202612301400…fact_change.sql`, `202612301410…fact_change_triggers.sql`
- `src/test/java/…/feature/lifelog`, `src/test/resources/lifelog/ai-labels.txt`
