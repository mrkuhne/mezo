# Atlas memória — data model

> First version by slice 1.2 (`mezo-r36n9.485.2`, 2026-12-15); 2.1, 2.2, 2.4, 3.1, 3.2, 3.3 and 5.2 extend it (5.2a, 2026-12-27, made the read path single; 5.2b, the same day, the write path behind `single-store`). Describes the
> memory tables as the programme uses them. Column-level truth stays in the Liquibase changelog and
> [`docs/features/companion.md`](../features/companion.md).

## The fact lifecycle today (after 1.2)

```
chat turn ──extract──▶ learned_fact (candidate) ──accept/refine──▶ knowledge_fact (current)
                         │  replaces_fact_id ─────────────────────────┐   │
                         └──reject──▶ veto (never proposed again)     ▼   ▼
                                                     knowledge_fact (historical: superseded / validity ended)
```

| Table | Role | Temporal columns (who writes them) |
|---|---|---|
| `learned_fact` | the Tudás candidate inbox | `replaces_fact_id` (1.2, new, nullable): the current fact the candidate replaces — the extractor proposes a label, code validates it, only while `supersede-on-correction` is on |
| `knowledge_fact` | the confirmed facts every reader uses | `valid_from` — every writer stamps it from 1.2 on (chat: the day the candidate was minted; manual, team chat, „Rólam is”, a one-time question's fresh answer or flip, a pattern promotion: the owner's today). `valid_to` — written only by the supersession (the day before the successor became true). `superseded_by` — the supersession (drift, accepted correction) and the merge. |
| `memory_item` | the retrieval projection | `valid_from` / `valid_to` exist; still unwritten (read by `DenseMemoryQuery` / `LexicalMemoryQuery` only) |

**Existing rows are not touched.** The 92 production facts keep `valid_from = NULL`, which the rule reads as „since
unknown” = current. No backfill in phase 1.

## The two narrative stores (5.2a, `mezo-r36n9.485.17`, 2026-12-27)

| Table | Written | Read to answer a question |
|---|---|---|
| `memory_item` + `memory_vector` | projected from the legacy write (`MemoryProjectionEvent`) | yes, the only recall |
| `memory_embedding` (legacy) | yes: `MemoryEmbeddingWriter` is the only writer and the only publisher of the projection event; idempotency, edit detection, revive and delete key on its row | no, since 5.2a |

`memory_retrieval_run.serving_mode` keeps its column and check (`OLD` / `SHADOW` / `NEW`); the writer now always writes
`NEW`, old rows keep their value.

**With `single-store` on (5.2b, `mezo-r36n9.485.39`, 2026-12-27; on in production since the same day):**

| Table | Written | Read |
|---|---|---|
| `memory_item` + `memory_vector` | directly: `SingleStoreMemoryWriter` publishes the projection event, `MemoryProjectionWriter` stores | the only recall; also the self-heals (`findUnembeddedTurnIds`: no item in any state; the note sweep: first chunk of the active item) |
| `memory_embedding` (legacy) | **no new row, no refresh.** A row from before the switch is removed when its source is deleted, its day replaced or retired, or its source forgotten | by nothing |

The identity of a memory is `(created_by, source_kind, source_id, chunk_index)` (`uq_memory_item_owner_source`) and its
version is `content_hash`: unchanged text costs no embedding call, changed text is re-embedded in place, a suppressed
item is revived by its source's next write, an item the owner asked to forget (`provenance.suppressionReason = user`)
never is. While the switch is on the legacy rows of live sources go stale (they keep the text of the switch-on day);
switching back off refreshes a legacy row on its source's next write or nightly sweep, and nothing answers from that
table in either state. 5.2c drops `memory_embedding` after the soak.

## The current rule (`CurrentFactRule`)

A fact is **current** on the owner's today (`OwnerToday`, never the server date) when it is not deleted, not superseded,
`valid_from` is null or on or before today, and `valid_to` is null or on or after today. `include_in_prompt` is **not**
part of it: muting is the prompt's own filter, not history. One Java predicate (`isCurrent`) and one SQL fragment
(`sql(alias)`, named parameter `:currentAsOf`). Every reader applies it only while `mezo.companion.atlas.current-rule`
is on; off, the old query runs unchanged.

## Supersession (`FactSupersession`)

One writer for „this fact was replaced”: drift confirm (S6) and an accepted correction. The old fact is muted with the
visible reason `superseded`, linked by `superseded_by`, and `valid_to` = successor's `valid_from` − 1 day (clamped to
its own `valid_from`). A merge is not a supersession (duplicates are not history) — it keeps `merged` without a
validity end. Reversal: forgetting the successor or the owner's „Visszakapcsolom” clears the link **and** the
validity end the supersession wrote.

## Structured labels (2.1, `mezo-r36n9.485.5`, switch `structured-extraction`)

Migration `202612171700_mezo-r36n9.485.5_structured_fact_labels.sql` adds nullable columns, each with a check
constraint; existing rows stay `NULL` (= unknown, read as before). Written only while the switch is on.

| Column | `learned_fact` | `knowledge_fact` | Values (who decides) |
|---|---|---|---|
| `explicitness` | ✓ | ✓ (copied on accept) | `explicit` / `inferred` — the model labels, **code** demotes to `inferred` when the quote is not in the user's words |
| `sensitivity` | ✓ | ✓ | `none` < `relationship` < `health` < `special` — the model labels, code only **raises** (category, relation words, special-category stems) |
| `topic` | ✓ | ✓ | `alvas`, `edzes`, `etkezes`, `egeszseg`, `munka`, `kapcsolatok`, `egyeb`… — code falls back from the owner |
| `confidence` | ✓ | ✓ | `low` / `medium` / `high` |
| `duration` | ✓ | ✓ | `durable` / `temporary` (an `event` never gets a row) |
| `valid_from`, `valid_to` | ✓ (new) | existing | the dates the user named; code keeps only today −100 years … +2 years. On accept `valid_from` falls back to the day the candidate was minted and is clamped to `valid_to`; a replacement starts on the day it was said at the latest, and the replaced fact ends the day before (no gap, no overlap) |
| `evidence_quote` | ✓ | — | the user's own words the fact rests on |

`person_fact` gets no column: its modality and quote only gate (a non-asserted person fact is dropped, an unverified
quote caps `confidence` at `medium`).

## Decision columns (2.2, `mezo-r36n9.485.6`, switch `decision-engine`)

Migration `202612181200_mezo-r36n9.485.6_learned_fact_decision.sql`, additive; existing rows keep `NULL` / `1`
(= decided by the pre-2.2 path). Written only while the switch is on (and `structured-extraction`, its prerequisite).

| Column (`learned_fact`) | Values (who decides) |
|---|---|
| `decision` | `CREATE`, `SUPERSEDE`, `CORRECT`, `REFINE`, `ARCHIVE`, `REQUEST_CONFIRMATION` — **code** (`MemoryDecisionEngine`); the actions that write no row (IGNORE, REINFORCE, MERGE) are logged by action and reason only |
| `decision_reason` | short code string, e.g. `vector:0.91+label:REFINEMENT`, `extractor:replaces`, `relation:failed`, `new` — never user text |
| `target_fact_id` | the live fact a CORRECT / REFINE / ARCHIVE acts on (loose FK, `on delete set null`); SUPERSEDE keeps using `replaces_fact_id` |
| `support_count` | `≥ 1`; a MERGE (the same thing said again while pending) adds one instead of a duplicate proposal |
| `previous_text` | set on accepting CORRECT / REFINE: the target's text before the in-place rewrite (its history; 3.3 shows it); cleared when the target is forgotten, whatever `forget-v2` says |

The engine reads no vector from the database: knowledge facts have no stored embedding, so the candidates and their
pool are embedded in one batch per turn and compared in memory (no savepoint needed, nothing inside a transaction).

## Memory jobs (2.4, `mezo-r36n9.485.8`, switch `durable-jobs`)

Migration `202612181800_mezo-r36n9.485.8_memory_job.sql`: table `memory_job`, written only while the switch is on.
One row per (kind, source) — `UNIQUE (kind, source_id)`.

| Column | Meaning |
|---|---|
| `kind` | `FACT_EXTRACTION`, `PERSON_FACT_EXTRACTION` (source = the user message), `FORGET_PROPAGATION` (source = a per-forget id) |
| `ref_id` | the turn's assistant message (turn kinds); re-read by id when the job runs |
| `payload` | a forget's days and its own veto ids (`{"days":[…],"vetoIds":[…]}`) — never any user text |
| `status` | `pending` → `running` → `done`, or `failed` (retried at `next_attempt_at`: 1, 5, 30, 120 min) → `abandoned` after 5 attempts — **code** decides |
| `last_error` | exception class names only |

The consumer's write transaction sets `done` together with the rows it writes (`MemoryJobs.firstWrite`), so a replay
finds the job finished and writes nothing. Done rows are hard-deleted after 14 days, abandoned ones after 90.

## Synthesis ledger (3.2, `mezo-r36n9.485.10`, switch `background-synthesis`)

Migration `202612191500_mezo-r36n9.485.10_synthesis_state.sql`. Written only while the switch is on.

| Where | Meaning |
|---|---|
| `daily_summary.input_digest` | SHA-256 of what was logged for the day when the summary was written (`DailySummaryService.inputDigest`; targets and other as-of-now readings are left out); null on rows written before the switch — the first night stores it without rewriting |
| `memory_synthesis_state (created_by, step, scope_key)` | primary key; one row per owner, step and scope, cascade-deleted with the user |
| `step` / `scope_key` | `week_summary`, `month_summary` (scope = period start) · `fact_merge` (scope = `category#chunk`) · `ended_facts` (scope = one fixed key; the value is the last swept owner-day) |
| `input_digest`, `done_at` | what the step last saw and when — never any user text |

How the steps use it: `MEMORY_LIFECYCLE_SPEC.md` §Background work.

## Fact revisions (3.3, `mezo-r36n9.485.11`, switch `change-history` for reading only)

Migrations `202612211500_mezo-r36n9.485.11_fact_revision.sql` (the table) and
`202612211510_mezo-r36n9.485.11_fact_revision_backfill.sql` (insert-only, idempotent: the earlier wording of every
accepted CORRECT / REFINE proposal that still has a live target fact). **Written regardless of the switch** from the
deploy on; the switch only decides whether anything reads it.

`knowledge_fact_revision` — what a fact's text said before an in-place rewrite. One writer: `FactRevisions.record`.

| Column | Meaning |
|---|---|
| `fact_id` | the fact that was rewritten; `on delete cascade` |
| `created_by` | owner; `on delete cascade` with the user |
| `text_before` | the wording before the rewrite |
| `valid_from_before` | the fact's start date before the rewrite (null on backfilled rows) |
| `change_kind` | `corrected` (CORRECT proposal accepted) · `refined` (REFINE proposal accepted) · `edited` (the owner rewrote it in the editor) |
| `source_candidate_id` | the proposal that caused it, when one did — the replay key: unique per `(fact_id, source_candidate_id)`, so a redelivered accept writes nothing twice. No foreign key (a proposal may be purged) |
| `changed_at` | when the rewrite happened (backfill: the proposal's creation time) |

A row is never written when the new text equals the old one after normalisation, when the old text is blank, or when
the old text is on the owner's forget list (`memory_forget_veto`, domain `fact_text`).

What is **not** in this table: a replaced fact. A change („munkahelyet váltottam”) keeps the old fact as its own
`knowledge_fact` row (`superseded_by`, `muted_reason = superseded | merged`, `valid_to`); `FactHistoryService` reads the
two sources together into one list of earlier versions. Rows the owner muted himself or that were refuted are not
history.

Forget: `ForgetService.deleteAndVeto` deletes the fact's revisions with the fact; a forgotten text deletes every
revision carrying it; the forget propagation and the nightly job heal the rest (orphans, vetoed texts, paraphrases of a
vetoed text). Details: `MEMORY_LIFECYCLE_SPEC.md` §Change history.

## Context manifest (4.1, `mezo-r36n9.485.12`, switch `context-budget`)

Migration `202612232000_mezo-r36n9.485.12_context_manifest.sql`: `ai_message.context_manifest jsonb`, nullable, no
backfill. Written on the assistant row of a chat turn (sync and streamed) while the switch is on; null otherwise, and
null when building it failed (that never fails the turn). Not in any API.

| Field | Meaning |
|---|---|
| `depth` | `NONE` · `NORMAL` · `WIDE` |
| `totalChars` | the request's characters without tool schemas |
| `blocks[]` | `name`, `chars`, `items`, `dropped`. Names: voice, picture, dossier, context, recall, graph, detail, people_notes, history, question, tools. The recall's `dropped` counts only what the total cut, not what the depth left out |
| `items[]` | `kind`, `id`, `memoryItemId`, `hash` (first 16 hex digits of the text's SHA-256), `form` `full` / `short`. A person carries no hash |

**No text, ever.** Forget: `ForgetService.deleteAndVeto` removes the fact's id from every manifest in the same
transaction; the forget propagation and its sweep remove the ids of suppressed memories, deleted facts and deleted
people (`ContextManifestRepository.removeGone`), and the nightly source repair does the same: an answer that was being
written during a forget can store the id after it. The block sizes stay. Reader: `AnswerAttribution` offers only the
facts the manifest lists.

## Sensitivity label (4.2, `mezo-r36n9.485.13`)

Migration `202612232300_mezo-r36n9.485.13_memory_item_sensitivity.sql`: `memory_item.sensitivity varchar(16)`, nullable,
checked: `none` · `relationship` · `health` · `special`. Facts have had the same column since 2.1. `NULL` means „not
labelled yet” and is judged by the words alone.

Writer: `MemoryLabeller`, on the tick of the durable-job recovery, while `sensitivity-gate` or
`mezo.companion.memory-labels.backfill` is on. The empty field is the ledger: a new or rewritten memory has none, so a
restart loses nothing. It also fills an empty `topics` / `topic`. Limits: 20 lines a call, 600 lines a day, 3 tries a
line. Rollback of a one-off run: `scripts/atlas-memory/label_backfill_rollback.sql`, by the ids the run labelled.
