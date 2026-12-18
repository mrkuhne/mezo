# Atlas memória — target architecture

> Brief §5. First version by the phase-1 plan session (2026-12-14); each phase plan updates it. Describes where the
> programme is heading and which existing component becomes which part. Code-facing truth stays in
> `docs/features/companion.md`.

## Four layers (brief §5 A–D) mapped to today

| Layer | Target | Today | Changes by |
|---|---|---|---|
| **A. Source evidence** | Immutable user messages, journal, decisions, imports; each with owner, time, provenance (user / assistant / tool) | `ai_message`, journal tables, `chat_turn` episodes (embed Q+A) | 1.3 (forgotten sources hidden everywhere), 1.4 (assistant text never evidence, provenance labels) |
| **B. Canonical atomic memory** | One fact store with lifecycle `candidate → current → historical / forgotten`, `valid_from`/`valid_to`/`superseded_by`, explicit vs inferred, sensitivity, topic | `learned_fact` → `knowledge_fact`, `person_fact`, `memory_item` projection | 1.2 (temporal + current rule), 2.1 (structure), 2.2 (decision engine), 2.3 (auto-learning), 5.2 (one store) |
| **C. Episodic memory** | Dated episodes and summaries derived from A, regenerable, forget-aware | `daily_summary`, `period_summary`, chat-turn items | 1.3 (stale + regenerate on forget), 3.2 (change-driven synthesis), 4.3 (compaction) |
| **D. Living user model** | One derived, rebuildable picture of the user; replaces the facts-always dump | Profile node, learned profile, portraits, character claims, preferences (~10 assemblers) | 3.1, 3.3 |

## Cross-cutting rules (fixed from phase 1)

1. **Code decides status.** The LLM extracts and proposes (`replaces F3`, later slots and confidence); code validates,
   the user's decision or a coded risk rule (2.3) commits.
2. **One current rule** (`CurrentFactRule`, 1.2): not deleted, not superseded, `valid_from ≤ asOf ≤ valid_to` with
   `NULL` as open; `asOf` = the owner's local today. Every reader — prompt, tools, graph, portraits, proactive — uses it.
3. **Forget is a tombstone, not a delete.** A forget hides every source and derived copy immediately, regenerates
   summaries without it, and a veto (text key + embedding) blocks relearning. Physical deletion follows the existing
   retention jobs.
4. **Memory is data.** Every memory-derived block reaches the model inside one fence with source and date per line;
   Boop's own earlier words carry a „Boop mondta” label and are never evidence about the user.
5. **Isolation by owner on every read path**, proven by a permanent two-user test per path.
6. **Ship dark.** Each behaviour is a `mezo.companion.atlas.*` switch, off in production until the owner's named OK.
7. **Measured.** The Atlas eval suite (1.1) runs per switch set; a committed baseline ratchets every metric.

## Data flow (target after phase 1)

```text
user message ──► chat turn ──► reply
     │                  │
     │ after commit     │ (assistant text: provenance "Boop mondta", not evidence)
     ▼
extraction (user words only, current facts F1..Fn as fenced data)
     │  proposes: fact, category, owner, replaces?
     ▼
code validation ──► veto check (text key + embedding) ──► learned_fact (candidate, replaces_fact_id)
     │
     ▼ owner accepts (2.3: low-risk auto-accept)
knowledge_fact (valid_from) ──► supersede old (valid_to, superseded_by) ──► events → memory_item, graph, profile
     │
     ▼
readers: CurrentFactRule(asOf) ──► MemoryFence ──► prompt / tools / portraits

forget (phrase / drawer) ──► tombstone + veto ──► propagation: items, summaries (stale → regenerate), graph, profile,
                                                   history window, tool history
```

### Durable post-turn work (Atlas 2.4, switch `durable-jobs`)

```text
chat turn transaction ──► ai_message rows + ChatTurnCompleted
     │  BEFORE_COMMIT: MemoryJobWriter ──► memory_job (FACT_EXTRACTION, PERSON_FACT_EXTRACTION; pending)
     │                 (none for a paused turn or a forget request; a forget writes FORGET_PROPAGATION + its days)
     ▼ commit
AFTER_COMMIT fast path: claim pending → running ──► extractor (strict: a model failure throws)
     │                                                   │ write transaction: S8 gate + MemoryJobs.firstWrite
     │                                                   │ (marks the job done WITH the rows it writes)
     ▼                                                   ▼
MemoryJobRecovery (every 60 s): pending > 2 min, running > 10 min, failed past backoff (1, 5, 30, 120 min)
     │  re-reads the turn by id; skips a forgotten / deleted turn or a paused owner; 5th failure → abandoned
     ▼
retention: done after 14 days, abandoned after 90 days (hard delete; the rows hold no user text)
```

## Switches

See the catalogue in `docs/superpowers/plans/2026-12-14-atlas-phase-1.md` §Switch catalogue; rollout state per switch
in `MEMORY_MIGRATION_AND_ROLLOUT.md` (from 1.2).

## Out of scope by decision

Project / scope memory (owner, `d-2026-12-14-nincs-projekt-memoria`); external memory vendors; horizontal scaling
work before there are users to need it.
