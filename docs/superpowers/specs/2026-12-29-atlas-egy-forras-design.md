# Atlas: one source of the day for every AI feature — architecture design

Date: 2026-12-29 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.585` · Decision: #TBD · Size: large (two OKs: this document,
then the plan) · Status: **OK 1 given 2026-12-29** (approach B, page texts rewritten for 14 days)

## 1. Intent

A logged ski session turned out to be invisible to most AI features. `mezo-r36n9.581` fixed that one kind of data. The
owner asked for the general answer:

> „minden AI feature ami az appban van dinamikusan kapja-e folyamatosan a logolt adatokat eseményeket ételeket mindent
> lényegében … ezek egymásról nem tudnak és a context engine nem frissít mindig mindent. lehet kéne kódbázis ügyileg egy
> megoldás arra, hogy minden mindig egy helyre fusson be és onnan tápláljuk az adatokat? … csináljunk egy olyan
> architecture designt ami ha bővül az app nem fog elavulni ebben a kérdésben megint. és persze most amit kell
> korrigáljunk, teszteljük és javítsuk.”

**Goals**
1. Every logged fact reaches every personal AI feature through one path, in one wording.
2. A new, edited, deleted or moved log refreshes what was built on it, by one rule.
3. The engines and texts know what the others found and said.
4. A new kind of data or a new AI feature **cannot be merged** without joining this path.
5. The gaps found in §3 are fixed, each with a test that failed first.

**Non-goals:** no new screen and no changed look; no data migration; no event sourcing, message broker or new
infrastructure; no new correlation method; no model change.

**Anti-goals** (it would work, and still be a failure): a seventh parallel context builder beside the six old ones; a
registry people can forget to use; a prompt that grew until the answers got worse; a save that fails because the
change signal failed.

## 2. Prior art

| Source | What we take |
|---|---|
| [Anthropic, context engineering](https://anthropic.com/engineering/effective-context-engineering-for-ai-agents) | The context is a budget: the smallest set of high-signal facts, assembled on purpose. So: one assembler with per-feature profiles, not „everything into every prompt” |
| [FHIR Observation](https://hl7.org/fhir/R5/observation.html) | A common envelope around different facts: what, when it applies, when it was recorded, status. We take the envelope, not the standard |
| [Fowler, CQRS](https://martinfowler.com/bliki/CQRS.html) | Separate read model where it pays; warns against spreading it over the system. We assemble at query time |
| [Salsa](https://salsa-rs.github.io/salsa/reference/algorithm.html) (incremental compilers) | A change makes a result *suspect*; it is recomputed only if its inputs really differ (early cutoff). This keeps AI cost flat |
| [Spring Modulith events](https://docs.spring.io/spring-modulith/reference/events.html) | The outbox idea. Not the library: events published by application code are what our silent writes already forget |
| [ArchUnit](https://archunit.org/userguide/html/000_Index.html) frozen rules | The old violations are listed and may only shrink; already used in this repo |

Known ways this fails elsewhere: the single place can be bypassed; invalidation misses edits, deletes, backdating and
rolling windows; over-building. §6 and §9 answer each. Not researched: Oura, Whoop, dbt, feature stores.

## 3. Codebase terrain — the map

Paths are under `backend/src/main/java/io/mrkuhne/mezo/feature/`. Mark: **✓** verified by hand in the code or in
production, **○** reported by a code-reading agent with file and line, to be confirmed by its failing test.

### 3.1 Inventory

About 90 files name an AI call (`LlmCallContext`); 59 feature/operation pairs ran in production in the last 30 days ✓.
All AI together cost about 16 USD in that time ✓. 221 tables carry an owner ✓.

| Group | Members | Personal context |
|---|---|---|
| Live answers | chat (answer, plan, follow-ups, opening), character reply | everything, at every call |
| Day texts | Ma brief, day review, morning / midday / evening message, check-in and day-close line, people and sleep / weight cards | the day + recent days |
| Period texts | daily / weekly / monthly summary, weekly review, memoir, weekly suggestion, prediction, experiment, challenge, diagnosis, meso review, quarterly | the period |
| Engines | patterns, hypotheses, effects, flags, detectors → konzilium, crosstalk, portrait, team chat, capacity, life goals | series + facts |
| Domain advice | meal coach, meso plan, technique refiner, supplement placement, slot plan, habit and life-goal suggestions, recipe workshop, event score | a targeted slice |
| Extraction | pantry, recipe import, cooked match, sleep shot, bank SMS, mail, transcription, labels | none needed |

### 3.2 Five structural causes

1. **At least six builders of „what happened”,** each with its own list of domains: `ContextSnapshotAssembler`,
   `BoopDayContext`, `BoopDayAssembler` + `BoopPrompts`, `WeekContextRenderer`, the chat read tools,
   `CharacterSignalReads`; besides them `DailySummaryService.digest` and `MetricSeriesService`.
2. **Most writes are silent.** No event for water, supplement, medication, run, habit, intention, skip, recovery, needs,
   watch workout, day marker, set edits; none for `MealService.delete` ✓ and `SportService` update / delete / restore ✓.
3. **Five unrelated staleness rules:** input hash, stored digest, `createdAt` probe, „row exists”, manual.
4. **Engines are islands.** No series for supplement, run, gym occurrence, watch workout, calendar event, skip, needs ○;
   detectors do not see patterns, hypotheses do not see observations or claims ○.
5. **The phone refreshes by hand-wired ticks** (`RitmusEnvironment`), and three routes (save queue, direct, chat) tick
   differently ○.

### 3.3 What each builder misses

| Data | Chat day block | Ma brief | Snapshot (messages, predictions, …) | Daily summary | Series | Detectors |
|---|---|---|---|---|---|---|
| Meals, macros | carbs, fat, items missing | in | items missing | in | in | in |
| Water | **missing ✓** | **missing** | in | **missing ✓** | in | in |
| Supplement intake | **missing ✓** | **missing** | in | **missing ✓** | **missing** | in |
| Medication | background | **missing** | in | in | in | in |
| Sport | in (.581) | in (.581) | in (.581) | in; effort edits missed ✓ | in | duration missing |
| Run | **past days missing ✓** | **missing** | in | in | effort only ✓ | in |
| One-off sport event | in | in | **missing** | **missing** | — | **missing** |
| Watch workout, steps, HRV | workouts missing | in | **missing** | **missing** | workouts missing | **missing** |
| Check-in note, pain | **missing** | values only | in | in | in | in |
| Calendar | in | in | **missing** | **missing** | capacity only | **missing** |
| Journal, gratitude, decisions | **missing** | **missing** | **missing** | **missing ✓** | mood only | in |
| Habits, ritual, day close | background | **missing** | in | **missing ✓** | in | in |
| Skip, recovery, day marker | partly | partly | partly | **missing** | **missing** | **missing** |

Unmarked cells are ○.

### 3.4 Concrete defects to fix

| # | Defect | Mark |
|---|---|---|
| D1 | The app's recipe workshop does not get the owner's forbidden ingredients; the chat recipe card does (`RecipeWorkshopService.turn` / `preview`) | ✓ |
| D2 | A run never counts in combined load, ACWR or monotony; a bodyweight-only gym session adds zero (`MetricSeriesService.dailyLoad`, `gymVolume`) | ✓ |
| D3 | A walk is no training for effort, but counts as load minutes (`trainingRpe` / `sportLoad`) | ✓ |
| D4 | „Effect of training” knows gym days only (`EffectLinkService`) | ✓ |
| D5 | A pattern whose data fell below the gate keeps its old result (`PatternDetectionService.detectPair`) | ✓ |
| D6 | Meal coach takes the latest *created* weight as the current one, so an imported old weight wins (`MealCoachContextReader`) | ✓ |
| D7 | Editing a meal while its verdict is written can put the old verdict on the new plate (`MealCoachService`, `MealCoachStore.writeProse`). That the verdict ignores later logs of the day is **not** a defect: the owner chose it on 2026-12-14 (`mezo-r36n9.486`) | ○ |
| D8 | The weekly „stale” mark looks at four tables and new rows only (`LogFreshnessProbe`) | ✓ |
| D9 | Editing a session's time, effort or kcal does not rewrite the daily summary (`sportStamp`) | ✓ |
| D10 | `BoopDayContext`: a run-only day reads as a rest day ○; yesterday's run reads as „nem volt” ✓ | ✓/○ |
| D11 | A deleted meal or edited sport does not replan the day's capacity; flags wait up to an hour for a meal, weight or sport | ✓/○ |
| D12 | Memoir runs on Sunday evening without Sunday; character observations are never redone for a finished day; life goals re-score three days back only | ○ |
| D13 | Phone: „as planned” re-reads before the server has it (`mezo-r36n9.582`); chat-logged sport, meal and water, and sport edits, leave open pages old | ○ |

Production check of late logging (counts only, 60 days): 2 of 51 meals and 2 of 5 sport sessions were entered on a
later day. Old sleep, weight and watch rows arrived in a few bulk imports ✓. So late data is rare per day, but it comes
in bursts over many days: the refresh needs a debounce and a cap.

## 4. Approaches

| | A · Patch the gaps | **B · One read path + change signal + enforced completeness** | C · One event store |
|---|---|---|---|
| What | Add the missing domains to each builder, add the missing events | Tables stay the truth. One registry of fact types, one assembler, one database-level change signal, one freshness rule, tests that refuse the unregistered | Every write becomes an event in one log; all tables and texts are derived from it |
| Cost | About a day | Several days' worth of slices, each shippable | A rewrite of every write path and a data migration |
| Risk | The same bug returns with the next feature: 8 readers × every new domain, by memory | A wide change under the AI texts; needs a quality check | Highest; a year of data at stake, no user benefit over B |

**Recommended: B.** A is what `.581` did for sport, and this audit shows why it does not hold. C buys replay and history
that one user with a few thousand rows does not need. **The owner picked B on 2026-12-29** („Közös forrás, frissül”).

## 5. Architecture

```
 phone · chat · watch · imports · SQL
              │ write
              ▼
      domain tables (truth) ──trigger──► fact_change (what changed, for which day)
              │                                   │
   FactReader (one per type)                      ├─► phone: „day X changed” → pages re-read
              ▼                                   ├─► engines: flags, capacity, life goals
   FactCatalog → LifeContext(profile, window)     └─► FreshnessGate: suspect → compare → rewrite
              │            ▲
              │            └── FindingReader (patterns, effects, claims, texts already said)
              ▼
      every AI feature  →  prompt
```

New backend slice `feature/lifelog`. It **depends on no other feature**; domains implement its ports, AI features call
it. That keeps `feature_slices_are_cycle_free` intact.

### 5.1 Fact types and readers

`FactType` is an enum: one constant per kind of logged fact, each with its owning tables, its privacy class
(`NORMAL` · `INTIMATE` for journal, gratitude, check-in note, needs · `PRIVATE` for money and mail) and its Hungarian
label. First set: meal, water, supplement, medication, weight, sleep, check-in, sport, gym session, run, watch workout,
daily metric, calendar event, one-off sport event, planned session, skip, recovery, journal, gratitude, decision,
intention, habit, ritual, day close, day marker, needs, mention, experiment day, day adjustment.

```java
interface FactReader {              // implemented in the owning domain, one per type
    FactType type();
    List<LifeFact> read(UUID user, LocalDate from, LocalDate to);
}
record LifeFact(FactType type, UUID sourceId, LocalDate day, LocalTime at, Status status,   // DONE · PLANNED · SKIPPED
                String headline, String detail, Map<Measure, Double> measures, Instant recordedAt) {}
```

- **One wording per fact.** `headline` and `detail` are written once, by the domain that knows it (as
  `LoggedMovements.line` does today). No consumer formats a fact again.
- **Measures feed the engines.** `MetricSeriesService` builds its series from `measures`; a new type with a number gets a
  series without new code there.
- **No projection table.** Facts are read at query time: volumes are tiny (largest log table: a few thousand rows), and
  a copy would be a second truth. Revisit only if a profile takes more than 200 ms.
- **Standing context is the second reader family.** Profile, goal, targets, season, mesocycle, protocol, sleep goal,
  life goals and capacity are not events of a day, so a `StandingReader` (same registry, same default-in rule) returns
  them as of a date. Without it the old snapshot could never be deleted.
- `sourceId` keeps the origin, so forgetting, the learning pause (`learning_pause_taint`) and citations keep working.

### 5.2 The assembler and profiles

`LifeContext.assemble(user, profile, anchorDay)` returns `RenderedContext(text, fingerprint, included, omitted)`. A
profile declares its windows and detail (for example today = detail, last 7 days = headline), and its exclusions:

- **Everything is included by default.** A profile may only *exclude* a type, with a written reason
  (`exclude(CALENDAR, "placement depends on the item only")`). Forgetting something is no longer possible; leaving it
  out is a visible decision.
- `PRIVATE` types are out of every profile unless it names them. No profile does today, and that stays (money and mail
  are read by their own features only).
- `INTIMATE` types are in reflective texts and chat; planning helpers (supplement placement, meso plan, recipe, slot
  plan) exclude them with a reason.
- A budget per profile. Over budget, older days drop to headline first, then to a count („+3 étkezés”). Never silent:
  `omitted` is logged.
- Text from outside (calendar names, organisers) is rendered as quoted data, as today.
- During a learning pause, profiles that learn skip the paused days and tainted rows; the assembler does it, not the
  caller.

### 5.3 The findings shelf

`FindingReader` is the same idea for what Atlas concluded: patterns, effects, hypotheses, observations, claims, flags,
experiments, predictions, weekly review, day review, messages already sent (`AlreadySaid` generalised). They are
rendered in their own block, with source, period and certainty. Three rules:

1. **A finding is never evidence.** Engines count `LifeFact`s only, so two AI features cannot confirm each other.
2. **A finding never makes another text stale.** Only facts enter the fingerprint. The one exception is the declared
   ladder daily → weekly → monthly summary, where a level may depend only on lower ones. No loops, no cost cascade.
3. Forgotten, muted and rejected findings never appear.

### 5.4 The change signal

A table `fact_change(id, created_by, day_from, day_to, fact_type, changed_at, processed_at)`, **append-only**, filled by
database triggers on every fact and standing table. A normal log has one day; a recovery period is a range, open-ended
while it lasts; a standing change (a new goal) has no day.

- **Why a trigger, not an application event:** application events are exactly what the silent writes forgot, and the
  tables are also written by imports and repairs. `learning_pause_taint` already works this way for the same reason.
- Statement-level triggers with transition tables: one row per distinct (user, day, type), so a health sync of hundreds
  of samples writes a few rows (PostgreSQL needs one trigger each for insert, update and delete; one SQL function
  creates all three). An update whose data did not change writes nothing.
- **AI text stored on a fact row is not a fact change.** The meal coach writes its verdict into the meal
  (`MealCoachStore.writeProse`). Each trigger gets the list of generated columns to ignore, and G2 checks it.
- An update that moves a record writes **both days**. Deleting is a change, soft or hard. Tables without their own day
  (`meal_item`, `exercise_set`, `exercise_feedback`) take it from the parent.
- **Append-only, so saves never wait for each other or deadlock.** Consumers pick unprocessed rows (not „id greater
  than last seen”, which would miss rows committed out of order). After 30 days, processed rows are compacted to the
  latest one per day and type.
- Nearly every fact table already carries its local date. Where only a timestamp exists (`mention`), one SQL function
  holds the zone; a trigger cannot see the Spring setting, so a test checks that it equals `mezo.wearable.zone`.

A dispatcher reads the rows shortly after commit and publishes one in-app event,
`FactsChanged(user, day, types)`. Flags, capacity and life goals listen to this one instead of their own partial
lists. The old per-domain events go when their last listener has moved.

### 5.5 The freshness contract

One enum, `AiFeature`, names every AI call and replaces the free-text labels in `LlmCallContext`. A constant is a
**feature + operation pair**, because one feature can hold different kinds of text (`proactive_feed` covers the morning
message and the sleep card). Where the operation is a runtime value (`proactive_advice`, team chat, mail), the constant
declares the closed set it may take. The stored strings stay the same: cost history remains comparable, and the model,
effort and throttle settings keyed by them keep working. A test also checks the reverse, that every key in those
settings matches a constant; today a mistyped key silently does nothing. Each constant carries a profile and **one**
policy:

| Policy | Meaning | Members (proposal) |
|---|---|---|
| `LIVE` | assembled at every call | chat, character reply |
| `REWRITE(days, watches)` | stored; rewritten when a fact it **watches** changed | Ma brief, day review, day-close and check-in line, meal verdict (watches its own meal only), daily / weekly / monthly summary, weekly review, memoir, weekly suggestion |
| `SNAPSHOT(reason)` | frozen on purpose | sent morning / midday / evening messages, open predictions, experiments and challenges the owner accepted, quarterly |
| `RECOMPUTED` | full window every night | patterns, effects, hypotheses, detectors |
| `ON_DEMAND` | fresh when asked, not stored as truth | recipe, meso, habit, life-goal and placement suggestions |
| `EXTRACTION(reason)` | reads one photo or text, no personal context | pantry, import, SMS, mail, labels |

`FreshnessGate` serves every `REWRITE` text. It stores, in one table `ai_output_state`, the fingerprint of the facts the
text was built from, plus the prompt version. When facts of its window change:

1. The text is *suspect*. Its facts are assembled again and compared; same fingerprint → nothing happens, no AI call.
2. Different → rewritten in the background. The page shows the old text at once and the new one when it is ready.
3. Debounce of 10 minutes after the last change, so logging three things in a row costs one call. A daily cap on
   rewrites, inside the existing cost guard; the rest continues the next night.
4. The rewrite window is **14 days** (proposal, the same as the daily summary today). Older periods stay as they are.
5. The new text is saved only if the facts did not change while the model was writing (fixes the race in D7); the old
   text is replaced only after the new one exists.

**What a rewrite touches: the text, nothing else.** It uses the feature's existing regenerate path and the same credit
gate and tier rules as the first writing; it never spends credits the owner bought, sends no notification, and keeps
their rating of the period. The memory entry of that text is replaced, not added a second time, and nothing is learned
from it again. A changed goal or other standing setting does not rewrite closed days.

The fingerprint covers facts, not the clock, so time passing alone rewrites nothing.

**Reading and watching are two different things.** A feature reads everything its profile includes, but watches by
default everything too, and may narrow that with a reason. Three narrowings are settled today and stay: the meal verdict
watches only its own foods and amounts (owner, 2026-12-14); the Ma brief does not watch steps and other values that move
with every sync; the day review does not watch the exact sleep length. They get the new values at their next rewrite.

### 5.6 The phone

One `DayChanges` hub in BoopCore replaces the hand-wired ticks.

- Every route (save queue delivered, direct call, chat action, Health sync) reports `changed(day, kinds)`. The mapping
  from `OutboxKind` is an exhaustive `switch` without `default`: **a new kind does not compile** until it is mapped.
- A page says which day it shows and re-reads on any change of that day; it may name kinds it ignores.
- For changes that did not start on the phone (nightly rewrite, watch): a light `GET /api/lifelog/versions?from&to`
  returns a version per day, checked when the app comes to the front and after a chat answer. The version combines the
  day's `fact_change` rows **and** the last write in `ai_output_state`, so a rewritten text also counts. Cached content stays
  visible while it loads.
- Nothing visible changes except that numbers and texts are current.

## 6. What makes it stay true

Six guards. Each fails the build, none is a guideline.

| # | Guard | Stops |
|---|---|---|
| G1 | **Table registry:** every table with an owner is classified: fact (type) · finding · AI output · setting · technical · private, with a reason for the last three (model: `LearningPauseRegistryTest`) | a new kind of data nobody connected |
| G2 | **Signal test:** for every fact table, insert, edit, delete and move produce the right `fact_change` rows, read from the real schema | a silent write |
| G3 | **`AiFeature` enum:** an AI call cannot be written without a constant, and a constant needs a profile and a policy; the free-text constructor is gone | a new AI feature nobody connected; the `unknown` calls |
| G4 | **The „ski test”:** every fact and standing type × every personal profile: a seeded sample must be in the assembled context, or excluded with a reason; every type with a number must arrive in the series. A type without a sample fails | a type that is registered but does not arrive |
| G5 | **Prompt capture:** each personal feature runs with a fake model; its whole assembled context must be in the prompt really sent | a feature that assembles and then does not use it |
| G6 | **Bypass rule** (ArchUnit, frozen list that only shrinks): classes that call the model may not read fact tables directly | an eighth builder |
| G7 | **Column test** (added at the final review, 2027-01-02): every column of every fact table is changed in turn; the fact changes with it, or the column stands on a list with its reason | a field nobody tells, like a note to an exercise |

**Which features are „personal”:** every `AiFeature` whose policy is not `EXTRACTION`. The AI steps of the engines
(hypothesis proposal, observation, konzilium, team chat) belong here: the facts in their prompts come from
`LifeContext`, their statistics stay their own. The purely numeric engines and the 47 detector classes keep their code;
only the input they are fed from moves to the readers, covered by the number half of G4.

G4 and G5 together prove the chain from the log to the model. `docs/features/` gets a short „Új adat vagy új AI-funkció”
guide, but correctness does not depend on anyone reading it.

## 7. Behaviour details

- **Errors.** A reader that fails does not take the whole context down: its section says the data is unavailable, it is
  logged, and the fingerprint is not saved, so the text is retried. If the dispatcher is down, saves work; rows wait.
- **Bulk import.** Many days change at once: rewrites are capped per day, newest first.
- **Cost.** Estimate for rewriting: 1–2 USD a month at today's prices (weekly review about 0.06, memoir about 0.04, day
  review about 0.005 a piece ✓). Measured before and after. Prompt size: at most +25 % input per feature, otherwise the
  profile is tightened; this limit is a proposal.
- **Privacy.** No new provider and no new recipient; the same data already goes to the same models in some feature.
  Private types stay out. No personal value in tests, docs or tickets.

## 8. Slices

Each is mergeable, deployed and verified by itself. Old and new run side by side only inside a slice, never as a
lasting switch.

1. **Concrete defects** that need no new base: D1, D2, D3, D4, D5, D6, D9, D10 and the events of D11.
2. **The base:** `feature/lifelog`, all fact and standing readers, `AiFeature` with every profile and policy declared,
   `fact_change` + triggers, dispatcher; G1, G2, G3, G4. G5 and G6 start with the full list of features still to move.
3. **Chat and Ma:** `BoopDayContext`, `BoopDayAssembler` and the chat read tools move and are deleted.
   `ContextSnapshotAssembler` becomes a **thin caller** of `LifeContext`, so messages, predictions, challenges,
   experiments, weekly suggestion and decisions get the full picture at once.
4. **Day and period texts:** their own profiles, `ai_output_state` and `FreshnessGate`, all `REWRITE` texts; D7, D8, the
   memoir part of D12. Closes `mezo-r36n9.583`, `mezo-hszs`.
5. **Phone:** `DayChanges`, versions; D13. Closes `mezo-r36n9.582`.
6. **Engines:** series from measures, the missing kinds, findings shelf, one event for flags / capacity / life goals; the
   rest of D11 and D12.
7. **Domain advice** (covers `mezo-eq85.12`), the last snapshot callers, old builders deleted, the lists of G5 and G6
   down to named exceptions.

**How a consumer moves:** a test proves that every fact in the old prompt is in the new one; the AI quality check
(`scripts/eval`) runs before and after; the old builder is deleted as soon as its last caller has moved.

**Data and rollback.** Only additive schema changes through Liquibase: two technical tables and triggers. No owner data
is changed. Rollback of a slice is the previous release; the triggers can be dropped without loss.

**Adding fact series does not add fixed correlation pairs**, so there is no flood of chance findings; new pairs come
only through the hypothesis engine with its existing gates.

## 9. Risks

| Risk | Answer |
|---|---|
| Longer prompts make answers worse | budgets, quality check before and after each slice, exclusions with a reason |
| The trigger slows or breaks a save | append-only insert, statement level, measured on a full health sync |
| Rewriting runs away | early cutoff, debounce, daily cap, existing cost guard, findings never trigger |
| Changed load numbers (D2, D3) shift flags and advice | the change is listed for the owner with a before / after count |
| Another session edits the same files | short slices, fetch before merge; `BoopDayContext`, `CompanionMessageGenerator`, `RitmusEnvironment` are the hot ones |
| Half-finished migration | the lists in G5 and G6 are visible debts that only shrink |

## 10. Decisions

| | Question | State |
|---|---|---|
| O1 | Which approach (§4) | **B** (owner, 2026-12-29: „Közös forrás, frissül”) |
| O2 | What happens to a text already written when a log arrives late | **Rewritten for 14 days** (owner, 2026-12-29: „a napi és heti szövegek két hétig újraíródnak”); sent messages stay, the next one knows the new data |
| C1 | Money and mail stay outside the shared context | my call, named to the owner |
| C2 | Everything included by default, exclusion needs a reason | my call |
| C3 | A finding is never evidence and never triggers a rewrite | my call |
| C5 | A rewrite changes the text only: no notification, no bought credits, no second learning | my call |
| C4 | A walk counts neither as training effort nor as training load; it stays movement and energy | my call, follows `mezo-r36n9.547` |

An independent reader checked this document before the owner saw it (2026-12-29) and found the missing standing context,
the circular slice order, the versions blind to rewrites, the AI text on fact rows, the zone and the date ranges. All are
resolved above.

**Left to the builder:** package names inside `feature/lifelog`, the exact measure list, the debounce mechanism, the
grouping of tests, how a bodyweight set becomes load (D2), as long as the guards hold.

## 11. Kész, ha…

- [ ] Every fact type has a reader; the old builders of §3.2 are deleted or are thin callers of `LifeContext`
- [ ] G1–G6 green; a deliberately unregistered table, AI call and outbox kind each shown to fail
- [ ] D1–D13 each fixed with a test that failed first, or shown not to be a defect
- [ ] Insert, edit, delete and move signal on every fact table, in the test and once in production after a real log
- [ ] Unchanged facts cause no AI call; a late log rewrites the page texts as decided in O2
- [ ] Chat, card, page and watch entries all refresh the open Ma, Étel, Edzés and Napló without a manual reload
- [ ] AI quality before / after recorded, not worse; prompt size and monthly cost before / after recorded
- [ ] Full health sync not measurably slower for the owner; Ma and chat open as fast as before
- [ ] Backend and iOS suites, `ArchitectureTest`, `gen-codemap`, `lint-docs` green; feature docs, ADR and decision log done
- [ ] Merged, deployed, live check on production, installed on the phone and walked through
