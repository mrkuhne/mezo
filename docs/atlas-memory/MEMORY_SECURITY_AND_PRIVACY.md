# Atlas memória — security and privacy

> First version by slice 1.3 (`mezo-r36n9.485.3`, 2026-12-17): forgetting and retention. Slice 1.4 adds the trust
> fence (memory as data), user-only evidence and tool visibility parity; 2.3 the auto-learning guardrails; 4.2 the
> sensitivity gate. Audit ids: F04, F05, F07 (`docs/memory-audit/`).

## Guarantees (with the phase-1 switches on)

| Guarantee | How | Evidence |
|---|---|---|
| A forgotten fact never reaches the model again — prompt, recalled memories, history window, tools | forget marks the source, every reader filters it, derived copies are hidden or rewritten (`MEMORY_LIFECYCLE_SPEC.md` §Forget) | eval `forgottenResurfacing` (row `current-rule+supersede+forget-v2`), `ForgetV2IT` |
| It is not learned again — not the same sentence, not a paraphrase | `fact_text` veto key + veto embedding (`forget-veto-similarity`) | `ForgetV2IT.testRelearn…`, eval relearn family |
| Only the user's own request forgets | an English request must open a clause ("I don't remember that" never forgets); quote / reported speech / translation / hypothetical guard; "forget everything" asks for scope | `ForgetIntentV2Test`, eval `quotedForgetKept` |
| The iPhone drawer forget works (F04) | `forget-learned` body optional; no trigger = no copy of the forgotten text on any message | `CompanionTurnMemoryApiIT` |
| Retrieval audit rows expire for every account (F07) | retention by cutoff over all rows | `MemoryRetrievalRetentionForgetV2IT` |
| Isolation between users | every read and write scoped by `created_by` (no RLS) | eval `crossUserLeaks` = 0 |

## What a forget keeps on purpose

- The forget request's own `forgotten_memories` envelope (the user's receipt: "Elfelejtettem: …"), shown only to them.
- The veto key (normalised text, ≤ 500 chars) and its embedding — the minimum needed to refuse a relearn. Never shown,
  never sent to a model.
- Transcript rows of a forgotten turn stay in the database (soft state, hidden from every model-facing read) until the
  conversation itself is deleted.

## Retention

| Data | Kept | Removed by |
|---|---|---|
| `memory_retrieval_run` / `_result` | `audit.retention-days` (30) | nightly job, all rows by cutoff (with `forget-v2`) |
| Stale week/month summary rungs | until rewritten (seconds) | hard delete with their legacy vector, right before the rewrite |
| Forgotten facts, proposals, memory items | soft-deleted / suppressed | account deletion |

## Not yet (later slices)

Memory blocks are not yet fenced as data and extraction still sees Boop's reply (1.4); tool results stored with a
later, unforgotten reply are still replayed in the history window after a forget (1.4, tool visibility parity); sensitive topics are not gated
by question (4.2); no row-level security.
