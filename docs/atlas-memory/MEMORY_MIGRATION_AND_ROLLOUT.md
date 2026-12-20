# Atlas memória — migrations and rollout

> First version by slice 1.2 (`mezo-r36n9.485.2`, 2026-12-15); every slice that adds a switch or a migration appends a
> row. Rule: ship dark — every behaviour change merges behind a switch that is **off in production**; flipping one
> needs the owner's named OK (normally at the phase review); migrations are additive and backward compatible.

## Switches

| Switch (env) | Slice | Production | Off = | Rollback |
|---|---|---|---|---|
| `mezo.companion.atlas.current-rule` (`MEZO_ATLAS_CURRENT_RULE`) | 1.2 | **off** | every reader runs its old query | set the env back to false; no data to undo |
| `mezo.companion.atlas.supersede-on-correction` (`MEZO_ATLAS_SUPERSEDE`) | 1.2 | **off** | extraction prompt byte-identical, `replaces_fact_id` never written, accept supersedes nothing, `replacesText` null | set false; facts already superseded stay historical — the owner can re-enable any of them in the Tudás hub |
| `forget-v2`, `trust-fence`, `user-only-evidence`, `tool-parity` | 1.3–1.4 | off | not read yet | — |
| `mezo.companion.atlas.durable-jobs` (`MEZO_ATLAS_DURABLE_JOBS`) | 2.4 | **off** | no `memory_job` read or write; the after-commit listeners extract as before; the recovery sweep is a no-op | set false; rows already in `memory_job` are ignored (purged by hand if wanted: `delete from memory_job`) |
| `mezo.companion.atlas.user-model` (`MEZO_ATLAS_USER_MODEL`; budgets `MEZO_ATLAS_USER_MODEL_*`) | 3.1 | **off** | `renderPromptBlock` returns the facts-always dump byte-identical, no detail block, `FactMemoryRetriever` skips chat as before, `promptFacts` = every ranked fact | set the env back to false; nothing is stored, no data to undo |
| `mezo.companion.atlas.background-synthesis` (`MEZO_ATLAS_SYNTHESIS`; budgets `MEZO_ATLAS_SYNTHESIS_*`) | 3.2 | **off** | summaries are write-once, the weekly merge rescans every unmuted fact, no stamp checks, the ledger stays empty, observations rank by strength alone | set the env back to false; ledger rows and stored digests are inert (a later switch-on takes stock again only for rows without a digest) |

## Migrations

| Changeset | Slice | What | Rollback |
|---|---|---|---|
| `202612151000_mezo-r36n9.485.2_learned_fact_replaces` | 1.2 | `learned_fact.replaces_fact_id uuid` nullable, FK to `knowledge_fact` on delete set null; empty for every existing row | `alter table learned_fact drop column replaces_fact_id` (in the changeset) |
| `202612181800_mezo-r36n9.485.8_memory_job` | 2.4 | new table `memory_job` (post-turn work ledger; no user text), empty until `durable-jobs` is on | `drop table memory_job` (in the changeset) |
| `202612191500_mezo-r36n9.485.10_synthesis_state` | 3.2 | new table `memory_synthesis_state` (digest ledger; no user text) and `daily_summary.input_digest varchar(64)` nullable; both empty until `background-synthesis` is on | `drop table memory_synthesis_state`, `alter table daily_summary drop column input_digest` (in the changeset) |

## Unswitched data changes (invisible until a reader uses them)

- 1.2: new knowledge facts get `valid_from`; drift supersession also writes `valid_to`. Visible with the switches off
  in two places only: the personal-record tool's raw JSON (which already lists those columns), and the date of a fact
  line the non-chat retrieval (`KnowledgeFactRetrievalQuery`, `coalesce(valid_from, created_at)`) renders — an accepted
  chat fact now shows the day it was said instead of the day it was accepted (and with it the `old` indicator).
  Accepted as more truthful (review 2026-12-15). Chat ambient recall skips the facts retriever, so the chat prompt is
  unchanged.

## Before switching on in production (phase-1 review)

1. `current-rule` + `supersede-on-correction` together; the deterministic suite row `current-rule+supersede` is the
   evidence.
2. The iPhone candidate card should show „ezt váltja: …” before `supersede-on-correction` goes live, so accepting a
   correction never retires a fact silently (follow-up issue, see the progress log).
3. No production data change is needed: undated facts stay current.
