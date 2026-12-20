# Atlas memória — target architecture

> Brief §5. First version by the phase-1 plan session (2026-12-14); each phase plan updates it. Describes where the
> programme is heading and which existing component becomes which part. Code-facing truth stays in
> `docs/features/companion.md`.

## Four layers (brief §5 A–D) mapped to today

| Layer | Target | Today | Changes by |
|---|---|---|---|
| **A. Source evidence** | Immutable user messages, journal, decisions, imports; each with owner, time, provenance (user / assistant / tool) | `ai_message`, journal tables, `chat_turn` episodes (embed Q+A) | 1.3 (forgotten sources hidden everywhere), 1.4 (assistant text never evidence, provenance labels) |
| **B. Canonical atomic memory** | One fact store with lifecycle `candidate → current → historical / forgotten`, `valid_from`/`valid_to`/`superseded_by`, explicit vs inferred, sensitivity, topic | `learned_fact` → `knowledge_fact`, `person_fact`, `memory_item` projection | 1.2 (temporal + current rule), 2.1 (structure), 2.2 (decision engine), 2.3 (auto-learning), 5.2 (one store) |
| **C. Episodic memory** | Dated episodes and summaries derived from A, regenerable, forget-aware | `daily_summary`, `period_summary`, chat-turn items. **3.2 built (switch `background-synthesis`, off in production):** a summary follows data logged later (digest per day, bounded rewrites a night), week / month rungs follow their days, the weekly fact merge judges only changed groups, and no background step writes over a fact the owner changed meanwhile — see `MEMORY_LIFECYCLE_SPEC.md` §Background work | 1.3 (stale + regenerate on forget), 3.2 ✔ (change-driven synthesis), 4.3 (compaction) |
| **D. Living user model** | One derived, rebuildable picture of the user; replaces the facts-always dump | **3.1 built (switch `user-model`, off in production):** `UserModelService` composes the picture on every call from the current facts, the personal background and the experts' dossier — see „Layer D as built” below. Still separate: portraits, the learned profile's own writer | 3.1 ✔, 3.2, 3.3 |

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

## Layer D as built (slice 3.1, `mezo-r36n9.485.9`)

**One picture, composed on the call — never stored, never written by a model.** `UserModelService.of(userId)`
(`feature/companion/usermodel/`) reads the canonical stores and hands them to the pure `UserModelComposer`:

| Input | Read through | Becomes |
|---|---|---|
| current, prompt-enabled facts, strongest first | `KnowledgeFactService.rankedPromptFacts` (the facts-always ranking; `CurrentFactRule`) | `NOW` (a state with a future end), `SAID` (chat, manual, answered, team chat, person fact, merge), `OBSERVED` (pattern, weekly review, inferred) |
| personal background: baseline, „Rólam”, learned profile | `PersonalContextAssembler.assemble` (sections `core`, `about`, `learned`) | `PROFILE` lines, placement `OWN_BLOCK` |
| the experts' dossier | `CharacterPromptSource.claims` | `CHARACTER` lines, placement `OWN_BLOCK` |

Rules (all in code, all unit-tested in `UserModelComposerTest`):

- **Duplicates out.** A fact repeated word for word is kept once (both records cited; what he said survives over
  an observation). In the **chat** prompt — the only one that carries the personal background next to the facts — a
  fact a background line already says is dropped and its record is cited on that line. „Already says” is strict:
  the line is read clause by clause (the fact may span up to three neighbouring clauses); every word of the fact is
  there in the fact's order — content words in the same or another form (`eszem` / `eszik`, `eat` / `eats`), short
  words exactly; the fact says back ≥ 70 % of those clauses' content words; no number or negation differs
  (`FactNeighbourLookup.conflictCue`). So „…otthonról dolgozom, a többi napon az irodában” does not swallow
  „csütörtökön az irodában dolgozik”. A fact with fewer than three content words is never judged; a pinned or
  owner-confirmed fact is never dropped; something he said is dropped only for his own text („Rólam”, the baseline),
  an observation also for the learned profile; nothing is dropped for the dossier (interpretations).
  **Every other prompt** (the proactive generators, the gear path) gets every fact — only stored twins are merged.
- **Compact** (in every prompt, the stable cached prefix): everything under `NOW`, everything he said, and the
  strongest `observations` (12) observations; trimmed from the weakest observation while over `compact-chars`
  (6 000). What he said is never trimmed; a pinned or owner-confirmed observation is never trimmed or counted out.
- **Reserve**: the observations that did not fit. A question of their domain (`UserModelDomains`: word lists for
  train / fuel / health / life, HU + EN; a tie names every tied domain) brings them into the volatile half, up to
  `detail-chars` (2 500). The rest can come back through recall: `FactMemoryRetriever` applies to chat again while
  the switch is on, but only to facts outside this question's prompt, at most `recall-facts` (4).
- **Every line names its source records** (`UserModel.SourceRef`: `knowledge_fact`, `character_claim`,
  `personal_context:<section>`) — eval `citationCoverage` 1.0.
- **Deterministic**: same rows → same lines in the same order (the stable prefix stays byte-equal between turns).

**What the picture does not absorb** (a deliberate narrowing of the phase-3 plan, 2026-12-19): the personal
background and the dossier keep rendering as their own blocks. The background depends on today's date and is what the
settings preview shows word for word; the picture reads both only to avoid saying a thing twice and to cite them.
One total budget across all blocks is 4.1.

**One switch point.** `KnowledgeFactService.renderPromptBlock` returns the compact picture while `user-model` is on —
the chat and the seven proactive generators (`CompanionMessageGenerator`, `PredictionGenerator`, `MemoirGenerator`,
`WeeklySuggestionGenerator`, `ChallengeGenerator`, `ExperimentProposalGenerator`, `FeedContextAssembler`) switch
together (`UserModelConsumersTest` guards that none builds its own fact block). The chat's stable prefix asks
`renderChatPromptBlock` (the same picture, minus what the background already says). `promptFacts(userId, question,
recalled)` (answer attribution) returns what the answer was given: the compact picture, the question's detail and
the recalled facts. Off = the dump, byte-identical — including `FactMemoryRetriever` when called directly.

**Inspection.** `GET /api/companion/user-model` returns the caller's picture — section, origin, placement, domain,
text and source records per line, plus the compact text — whether or not the switch is on.
