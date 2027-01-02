# Atlas memória — migrations and rollout

> First version by slice 1.2 (`mezo-r36n9.485.2`, 2026-12-15); every slice that adds a switch or a migration appends a
> row. Rule: ship dark — every behaviour change merges behind a switch that is **off in production**; flipping one
> needs the owner's named OK (normally at the phase review); migrations are additive and backward compatible.

## Switches

| Switch (env) | Slice | Production | Off = | Rollback |
|---|---|---|---|---|
| `mezo.people.way-back` (`MEZO_PEOPLE_WAY_BACK`) | `.485.52` | **on** (2027-01-02, v3.187.0, decision #364) | a fact about a person that was replaced or withdrawn disappears without a word; why it was switched off is recorded all the same | set the env to false; facts he brought back stay |
| `mezo.companion.atlas.settle-conflicts` (`MEZO_ATLAS_SETTLE_CONFLICTS`, needs `decision-engine`; the ended shelf needs `change-history`) | `.485.25` | **on** since 2027-01-02 („Mehet minden”, decision #358) | accepting a sentence that contradicts a known fact leaves both current („Ehhez kapcsolódik: …”), an ended fact can only be corrected or forgotten | set the env to false; facts already replaced stay historical, reopened facts stay current |
| `mezo.companion.atlas.forget-complete` (`MEZO_ATLAS_FORGET_COMPLETE`, needs `forget-v2`) | `.485.24` | **on** since 2026-12-31 („Kapcsold be”, decision #351) | a forget hides only the turn a fact was learned from, „jegyezd meg" cannot bring a forgotten thing back, a failed rewrite is not resumed | set the env to false; turns already hidden stay hidden (`extraction_blocked`), refusals already lifted stay lifted |
| `mezo.companion.atlas.bounded-word-search` (`MEZO_ATLAS_BOUNDED_WORD_SEARCH`) | `.485.50` | **on** since 2026-12-30 („Kapcsold be”, decision #342) | every matching memory is scored, every memory is checked for similar words | set the env to false; no data to undo |
| `mezo.companion.atlas.single-store` (`MEZO_ATLAS_SINGLE_STORE`) | 5.2b | **on** since 2026-12-27 („Kapcsold be”, decision #330; dump taken first) | both stores are written, as before | set the env to false; the legacy rows of sources edited meanwhile are refreshed by their next write or the nightly sweep |
| `mezo.companion.atlas.current-rule` (`MEZO_ATLAS_CURRENT_RULE`) | 1.2 | **on** since 2026-12-17 | every reader runs its old query | set the env back to false; no data to undo |
| `mezo.companion.atlas.supersede-on-correction` (`MEZO_ATLAS_SUPERSEDE`) | 1.2 | **on** since 2026-12-17 | extraction prompt byte-identical, `replaces_fact_id` never written, accept supersedes nothing, `replacesText` null | set false; facts already superseded stay historical — the owner can re-enable any of them in the Tudás hub |
| `forget-v2`, `trust-fence`, `user-only-evidence`, `tool-parity` | 1.3–1.4 | **on** since 2026-12-17 | the behaviour before slices 1.3–1.4 | set the env back to false |
| `mezo.companion.atlas.durable-jobs` (`MEZO_ATLAS_DURABLE_JOBS`) | 2.4 | **on** since 2026-12-19 | no `memory_job` read or write; the after-commit listeners extract as before; the recovery sweep is a no-op | set false; rows already in `memory_job` are ignored (purged by hand if wanted: `delete from memory_job`) |
| `mezo.companion.atlas.user-model` (`MEZO_ATLAS_USER_MODEL`; budgets `MEZO_ATLAS_USER_MODEL_*`) | 3.1 | **on** since 2026-12-23 | `renderPromptBlock` returns the facts-always dump byte-identical, no detail block, `FactMemoryRetriever` skips chat as before, `promptFacts` = every ranked fact | set the env back to false; nothing is stored, no data to undo |
| `mezo.companion.atlas.background-synthesis` (`MEZO_ATLAS_SYNTHESIS`; budgets `MEZO_ATLAS_SYNTHESIS_*`) | 3.2 | **on** since 2026-12-23 | summaries are write-once, the weekly merge rescans every unmuted fact, no stamp checks, the ledger stays empty, observations rank by strength alone | set the env back to false; ledger rows and stored digests are inert (a later switch-on takes stock again only for rows without a digest) |
| `mezo.companion.atlas.change-history` (`MEZO_ATLAS_HISTORY`; budgets `MEZO_ATLAS_HISTORY_*`) | 3.3 | **on** since 2026-12-23 | no history in the fact API, no `read_fact_history` tool, no „recent changes” lines in the picture; revisions are recorded either way | set the env back to false; recorded revisions stay, unread |
| `mezo.companion.atlas.context-budget` (`MEZO_ATLAS_CONTEXT_BUDGET`; limits `MEZO_ATLAS_CONTEXT_*`) | 4.1 | **on** since 2026-12-25 („Kapcsold be”, decision #322) | the prompt is byte-identical to the one before 4.1, no manifest is written | set the env back to false; manifests already written stay, unread |
| `mezo.companion.atlas.query-intent` (`MEZO_ATLAS_QUERY_INTENT`) | 4.2 | **on** since 2026-12-25 („Kapcsold be”, decision #322) | today's search, byte-identical | set the env back to false; nothing is stored |
| `mezo.companion.atlas.sensitivity-gate` (`MEZO_ATLAS_SENSITIVITY_GATE`) | 4.2 | **on** since 2026-12-25 („Kapcsold be”, decision #322) | everything may come up as before, no label is written | set the env back to false; labels already written stay, unread by the search |
| `mezo.companion.atlas.fast-recall` (`MEZO_ATLAS_FAST_RECALL`) | 4.4 | **on** since 2026-12-25 („Kapcsold be”, decision #322) | the former search SQL, the embedding starts when the recall gets to it, no warm-up call, graph links in the chat recall | set the env back to false; nothing is stored |
| `mezo.companion.memory-health.enabled` (`MEZO_ATLAS_MEMORY_HEALTH`) | 5.1 | see the progress log (asked to go on at the end of the slice: it only watches) | no health check, no stored row, no gauge; the status endpoint answers 404 | unset the env **and** `gh workflow disable memory-watch.yml` (the watcher reads a closed endpoint as „the server does not answer”). While it is off, the morning report shows a red „az önellenőrzés egy napja nem futott” line every day: expected, not a fault. Its own settings block (`mezo.companion.memory-health`: `cron`, `token` = `MEZO_MEMORY_HEALTH_TOKEN` from the SealedSecret `mezo-memory-health`, `measured-embedding-version`, `retention`), not a field of the positional switch record |
| thresholds: `forget-veto-similarity` (`MEZO_ATLAS_FORGET_VETO_SIMILARITY`), `veto-near-similarity` (`MEZO_ATLAS_VETO_NEAR_SIMILARITY`), `veto-conflict-guard` (`MEZO_ATLAS_VETO_CONFLICT_GUARD`), `decision-ambiguous-similarity` (`MEZO_ATLAS_DECISION_AMBIGUOUS_SIMILARITY`) | 4.5 | **0.86 / 0.55 / true / 0.55** since 2026-12-25 („Kapcsold be”, decision #322); the defaults in code stay 0.88 / 0.65 / false / 0.80 | the behaviour before 4.5 | remove the four envs; nothing is stored |
| `mezo.companion.memory-labels.backfill` (`MEZO_ATLAS_LABEL_BACKFILL`; `MEZO_ATLAS_LABEL_LINES_PER_DAY`) | 4.2 | off — the one-off run was 2026-12-24 (321 memories, 84 facts, 0.03 USD) | no label is written while the gate is off | `scripts/atlas-memory/label_backfill_rollback.sql` with the ids the run labelled (compared with those noted before it) |

## Retiring the legacy memory store (slice 5.2)

| Step | State | What | Rollback |
|---|---|---|---|
| 5.2a | done 2026-12-27 (`mezo-r36n9.485.17`) | one read path: the legacy chat recall, `serving-mode` and `ambient-recall.*` are removed; no switch. Production had run the unified recall since 2026-09-17 with the sensitivity gate on, so the removed code could not run there. `memory_embedding` is still written | revert |
| 5.2b | merged 2026-12-27 (`mezo-r36n9.485.39`), **switched on the same day** (decision #330) | one write path behind `single-store`: no `memory_embedding` row is written or refreshed; removals and forgets still clear both stores | set the switch off: the two-store write resumes and nothing answers from the legacy table either way. What switching back costs: the turns of the last 7 days and the notes written meanwhile are embedded once more into the legacy table (the nightly self-heals, up to 200 notes a night); journal, gratitude, decision and reflection units written meanwhile get a legacy row only on their next edit (no nightly legacy sweep for them); and a source written meanwhile and deleted after the switch-off has no legacy row to delete, so its memory is suppressed by the nightly orphan sweep (hidden from recall by the visibility rule until then) |
| 5.2c | after the soak | `memory_embedding` is dropped | |

`MEZO_MEMORY_SERVING_MODE` is gone. It left `k8s/backend/deployment.yaml` in a second push, after the 5.2a image was
live: an env change lands on the old image first, and that would have fallen back to `SHADOW`.

With `single-store` on, the embedding cost rows of a memory write carry the operation `document_chunk` (the
projection's label) instead of `document` (the legacy writer's); the feature label `embed_memory` is the same.

## Migrations

| Changeset | Slice | What | Rollback |
|---|---|---|---|
| `202612151000_mezo-r36n9.485.2_learned_fact_replaces` | 1.2 | `learned_fact.replaces_fact_id uuid` nullable, FK to `knowledge_fact` on delete set null; empty for every existing row | `alter table learned_fact drop column replaces_fact_id` (in the changeset) |
| `202612181800_mezo-r36n9.485.8_memory_job` | 2.4 | new table `memory_job` (post-turn work ledger; no user text), empty until `durable-jobs` is on | `drop table memory_job` (in the changeset) |
| `202612191500_mezo-r36n9.485.10_synthesis_state` | 3.2 | new table `memory_synthesis_state` (digest ledger; no user text) and `daily_summary.input_digest varchar(64)` nullable; both empty until `background-synthesis` is on | `drop table memory_synthesis_state`, `alter table daily_summary drop column input_digest` (in the changeset) |
| `202612232000_mezo-r36n9.485.12_context_manifest` | 4.1 | `ai_message.context_manifest jsonb` nullable, no text in it; empty until `context-budget` is on | `alter table ai_message drop column context_manifest` (in the changeset) |
| `202612232300_mezo-r36n9.485.13_memory_item_sensitivity` | 4.2 | `memory_item.sensitivity varchar(16)` nullable, checked; empty until the labeller runs | `alter table memory_item drop column sensitivity` (in the changeset) |
| `202612252100_mezo-r36n9.485.16_memory_health_check` | 5.1 | new table `memory_health_check` (one row per hourly check: status, canary, fallbacks, signal keys and numbers; no owner column, no text); empty until `memory-health` is on; rows older than 90 days are deleted by the check | `drop table memory_health_check` (in the changeset) |

## Unswitched data changes (invisible until a reader uses them)

- 1.2: new knowledge facts get `valid_from`; drift supersession also writes `valid_to`. Visible with the switches off
  in two places only: the personal-record tool's raw JSON (which already lists those columns), and the date of a fact
  line the non-chat retrieval (`KnowledgeFactRetrievalQuery`, `coalesce(valid_from, created_at)`) renders — an accepted
  chat fact now shows the day it was said instead of the day it was accepted (and with it the `old` indicator).
  Accepted as more truthful (review 2026-12-15). Chat recall skipped the facts retriever at the time, so the chat prompt was
  unchanged.

## Before switching on in production (phase-1 review)

1. `current-rule` + `supersede-on-correction` together; the deterministic suite row `current-rule+supersede` is the
   evidence.
2. The iPhone candidate card should show „ezt váltja: …” before `supersede-on-correction` goes live, so accepting a
   correction never retires a fact silently (follow-up issue, see the progress log).
3. No production data change is needed: undated facts stay current.
