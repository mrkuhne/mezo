# Atlas memória — Phase 2 „Intelligens tanulás” Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, house rule), one slice per fresh
> `/atlas-memoria` session (2.1 is built in the plan session). Slices are planned to task + interface level; each
> session re-verifies the anchors first (skill §2) and adds TDD steps as it goes. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Boop learns the way a careful friend does: it understands *who* a sentence is about, whether it was said or
guessed, for how long it holds and how sensitive it is; it decides in code whether a new sentence is new, a repeat, a
refinement, a change or a correction; it remembers plain, explicit, non-sensitive things by itself (visible, one tap
to undo) and „jegyezd meg” always works; and no learning is lost when the server restarts.

**Architecture:** The extractor's free JSON grows into a validated schema (subject, modality, explicitness, verbatim
quote, time, sensitivity, topic, confidence); code gates it (2.1). A pure-code decision engine compares each surviving
candidate with the owner's live facts, pending proposals and tombstones (exact key → lexical → vector, one cheap LLM
relation call only in the ambiguous band) and picks one action (2.2). A durable job table replaces fire-and-forget
after-commit hops for per-turn memory work (2.4). A coded risk policy auto-persists only the safest class of CREATE
decisions, shows them in the existing „Megjegyeztem” chip with „Visszavonom” (= forget + tombstone), and an explicit
„jegyezd meg” persists reliably (2.3). Every behaviour is a new `mezo.companion.atlas.*` switch, off in production.

**Tech Stack:** Spring Boot 3 / Java 21, Postgres + pgvector, Liquibase, JUnit 6 + AssertJ + Testcontainers, Spring AI
(OpenAI cheap tier for extraction in production), SwiftUI (BoopKit + Boop) for two small visible changes.

**Spec:** this document (phase spec + plan in one, `atlas-memoria` skill §1.3). Inputs: brief
`docs/atlas-memory/inputs/atlas-feladat.md` §6 (write intelligence), §7 (temporal), §11 (privacy), §14 phase 2;
audit ids C03, C04, C09, C10, C20, F09, F11; research rows R08, R09, R16, R19, R20
(`docs/atlas-memory/MEMORY_RESEARCH_SYNTHESIS.md`); what phase 1 taught (`MEMORY_IMPLEMENTATION_PROGRESS.md`).

## Intent, goals, non-goals

- **Why (owner, 2026-12-14, `d-2026-12-14-automatikus-tanulas`):** today every fact waits for a yes; he accepts
  almost all of them (production 2026-12-17: 17 of 18 decided chat proposals accepted), so the inbox is friction, not
  safety. He allowed auto-learning for explicit, non-sensitive, confident facts **if he sees them and can revoke
  them**; health, relationship and uncertain facts still wait for him.
- **Goals:** structured, validated extraction with third-party / hypothetical / quoted rejection in code (2.1); one
  decision per candidate, code-decided, duplicates and refinements no longer pile up as new proposals (2.2); durable
  per-turn memory work (2.4); risk-based auto-learning and a reliable „jegyezd meg” (2.3); paid run 2 proves the
  auto-learning precision before it may be switched on.
- **Non-goals (later phases):** one user model (3.1), background consolidation (3.2), the „korábban X, most Y” view
  (3.3), the sensitivity *read* gate and topic boost in retrieval (4.2), context budget (4.1). Project memory stays
  out (`d-2026-12-14-nincs-projekt-memoria`). No new memory settings screen: the existing learning pause is the
  off-switch for learning.
- **Anti-goals:** a health or relationship fact persisted without his yes (except his own explicit „jegyezd meg”);
  an auto-learned fact he cannot see or undo; a revoked fact coming back; the LLM deciding status; a switch on in
  production without his named OK; production rows in tests or docs.

## Approaches considered (phase level)

| Approach | What | Trade-off | Pick |
|---|---|---|---|
| A. LLM proposes structure, code decides (Mem0 vocabulary, Graphiti validity, code-mapped) | Extractor returns schema'd candidates; code validates fields, verifies the quote, maps relation labels to actions, a coded risk policy picks auto vs proposal | One more cheap call only in an ambiguous similarity band; every decision testable in the free suite | **Chosen** |
| B. Mem0-style LLM executes ADD/UPDATE/DELETE | Second LLM call returns the operation, code executes it | Simple, but the LLM decides status (house rule violation) and can silently drop data | Rejected |
| C. Keep text facts, add heuristics only | Regex/lexicon gates on today's free text | No schema work, but no time/sensitivity/explicitness signal for auto-learning; brittle in two languages | Rejected |

Outbox options: **hand-rolled `memory_job` table + recovery job** (house pattern `CharacterReplyRecoveryJob`, no new
dependency) — chosen; Spring Modulith event publication registry (good fit, but a new framework dependency and
app-wide event semantics for one feature) — rejected for now; Kafka/queues — rejected (single replica).

Slice order changed from the 2026-12-14 draft: **2.1 → 2.2 → 2.4 → 2.3** (the outbox before auto-learning), because
brief §6 wants „jegyezd meg” to take effect *reliably*, which needs durable processing first; auto-learning is the
last slice so paid run 2 measures the finished pipeline.

## Prior art (researcher, 2026-12-17 — filtered)

- **Mem0** (arXiv 2504.19413, https://arxiv.org/pdf/2504.19413): extract → retrieve similar → ADD/UPDATE/DELETE/NOOP.
  **Adopted** the closed operation vocabulary and "retrieve neighbours before deciding"; **rejected** the LLM executing
  the operation and LLM-only DELETE (silent data loss) — a delete is only the owner's forget.
- **Graphiti / Zep** (https://blog.getzep.com/beyond-static-knowledge-graphs/): facts as subject–predicate–object
  edges with `valid_at`/`invalid_at`; contradiction invalidates, never overwrites; embedding + full-text narrowing
  before an LLM comparison. **Adopted** the narrowing order and the invalidate-not-overwrite rule (already ours since
  1.2); **rejected** a graph store and LLM-extracted validity without code bounds.
- No published schema for explicit/inferred, sensitivity, confidence or third-party rejection: **designed here**. The
  researcher's best idea, **adopted**: the model copies a verbatim quote of the user's words, code checks it is really
  in the message (cheap hallucination guard); a modality field (asserted / hypothetical / quoted / question /
  instruction) that code turns into a drop.
- **ChatGPT „Memory updated”** (https://help.openai.com/en/articles/8590148-memory-faq), **Claude memory**
  (https://support.claude.com/en/articles/12123587-understanding-claude-s-memory): inline notice in the chat, a
  manage list, delete per entry. **Adopted**: our existing „Megjegyeztem” chip is that notice; **added** what they do
  not document: undo is a tombstone (no relearn). **Apple HIG undo**
  (https://developer.apple.com/design/human-interface-guidelines/undo-and-redo): name the action, never a
  self-dismissing toast as the only undo — the chip stays with the answer.
- **Spring Modulith events** (https://docs.spring.io/spring-modulith/reference/events.html): publication row in the
  business transaction, completion after commit, resubmit of incomplete ones. **Adopted the shape** (row in the
  turn's transaction, at-least-once, idempotent consumer keyed on message id + kind, attempt cap → abandoned) in a
  hand-rolled table.

## Codebase terrain (investigator, 2026-12-17 — filtered; re-verify anchors per slice)

`B` = `backend/src/main/java/io/mrkuhne/mezo/feature/companion`.

- **Trigger:** `ChatService` publishes `ChatTurnCompleted` (sync `:409`, stream `:612`); `FactExtractionListener` and
  `PersonFactExtractionListener` are `@Async @TransactionalEventListener(AFTER_COMMIT)`, skip on `learningPaused` /
  `extractionBlocked`, swallow-and-log.
- **Extraction:** `FactExtractionService.extractFromTurn` (`:129-250`), prompt `EXTRACTION_PROMPT` (`:64`) + 1.2/1.4
  addenda appended only when their switch is on (off prompt byte-identical). Output parsed defensively (`parse`
  `:321`) into `ExtractedFact(fact, category, owner, replaces)`. No confidence / explicitness / time / sensitivity /
  topic. **The whole method is `@Transactional` with the LLM call inside** — 2.2's extra call must move the LLM work
  out (pattern: `PersonFactExtractionService` + `TransactionTemplate`).
- **Gates and dedupe:** `MemoryEvidence.refusesTurn/refusesCandidate`, `extractionGate.isBlocked`, exact normalised
  text against confirmed, pending and batch; exact hit on a confirmed fact = reinforcement (`:199-208`,
  `liveSuccessor`); veto exact key (`vetoedFactTextKeys`) + `ForgetVetoVectors.relearns` (0.88, fail-open,
  `forget-v2`); `namesAKnownPerson` drops facts naming a known person; `replaces` validated in `validReplacement`.
- **Rows:** `learned_fact` (candidate_text, category, source, evidence, derived_from_message_id, user_decision
  accept|reject|refine|snooze, promoted_fact_id, replaces_fact_id, owner, …); `knowledge_fact` (valid_from/valid_to,
  superseded_by, provenance jsonb, muted_reason, owner_confirmed_at, …). **No** sensitivity / topic / explicitness /
  confidence / canonical-key column anywhere → 2.1 migration. Inbox listing and the dedupe `known` set read
  `user_decision IS NULL` → an auto-persisted row needs its own decision value.
- **Accept:** `FactCandidateService.decide` (`:58`) → `promote` → `FactSupersession.supersede` →
  `KnowledgeFactPromotedEvent`. Reject → `forgetService.vetoFactText`. Undo on a „Megjegyeztem” chip =
  `DELETE /fact/{id}` → `ForgetService.forgetFact` → `deleteAndVeto` (already a tombstone).
- **Similarity to reuse:** `ForgetVetoVectors` (embedding + cosine, fail-open), `FactExtractionService.stems`
  (lexical), `FactMergeJudge` (weekly LLM merge judge) + pure `FactMergePlanner`, `TextFold.fold`. No write-time vector
  duplicate lookup exists. A pgvector read inside a turn transaction needs a JDBC savepoint (bd memory).
- **Async work:** no outbox, no idempotency key, no ShedLock (single replica, `SchedulingConfiguration`). Memory
  `@Async` AFTER_COMMIT listeners: fact + person extraction, `ChatMentionListener`, `ForgetPropagationListener`,
  `TurnEmbeddingListener` (+ journal/decision/gratitude/reflection), `GraphPromotionListener`,
  `MemoryProjectionListener` (non-async). House recovery precedent: `character/service/CharacterReplyRecoveryJob`
  (`fixedDelay` sweep over a state column).
- **iOS:** `TurnMemory` (`BoopKit/Sources/BoopCore/Chat/ChatAPI.swift:~94`) — learned / proposed / forgotten; proposed
  decodes only `{id, candidateText}`. View `ios/Boop/BoopChat/ChatAnswerView.swift:220` `TurnMemoryChips`
  (dashed-border chip, title + text + pills). `ChatStore2.undo` (`:~781`) optimistic undo. `FactCandidate`
  (`BoopCore/Tudas/TudasWire.swift:75`) ignores `replacesText` (= `mezo-r36n9.485.20`); `AHetedLogic.aHetedCandidateAsks`
  (`:145`) maps candidates to A heted asks. Tudás views `ios/Boop/Tudas/*`.
- **Eval:** scripted extractor (`AtlasScriptedLlm`) returns the facts named in each event's `extract` — it exercises
  code gates, not the real prompt; real extraction quality only in `AtlasMemoryLiveEvalIT` (paid). New family = new
  scenario JSONs + metric in `AtlasEvalMetrics.compute` + `AtlasEvalMetricsTest` + baseline row.
- **Traps:** contract-drift gate on `api/feature/companion/companion.yml` (regenerate OpenAPI + iOS wire);
  `ArchitectureTest` + CODEMAP after every change and merge; Testcontainers for suites; fixed `Clock` for dates;
  `AtlasMemoryProperties` constructors in tests change with every new component; `LearningPauseSql` and
  `extractionGate` must also gate replayed jobs; bd memory `hindsight-curation-notes` (the extractor over-produces in
  predictable ways — read it in 2.1).

## Global Constraints (unchanged from phase 1, plus two)

- Every behaviour change ships behind a switch in `AtlasMemoryProperties`, default `false` in `application.yml`,
  `k8s/backend/deployment.yaml` untouched. Named exception: the `replacesText` line on iOS (2.1 Task 1) — it only
  shows information the live `supersede-on-correction` already acts on.
- Code decides status; the LLM only proposes. Liquibase only, additive, backward compatible. No production data
  change in this phase (existing 92 facts: new columns stay NULL = "unknown"; topic falls back to the owner→topic map).
- Off prompt byte-identical: every new prompt part is appended only when its switch is on.
- Eval ratchet: a slice that makes any committed baseline metric worse is not done. Phase-1 rows must not move.
- Invented examples only; no health values anywhere (examples say „például”).
- **New:** an auto-persisted fact is always visible (chat chip + Tudás) and its undo is a tombstone.
- **New:** the LLM call never runs inside a database transaction in the write path touched by this phase.

## Review Focus

1. **Health / relationship never auto-persisted** without an explicit „jegyezd meg”, whatever the model labels.
   Pinned in 2.3 Task 2 (`testAutoLearnPolicy_shouldRefuseHealthEvenWhenModelSaysNone`).
2. **A third-party sentence** („a feleségem vegetáriánus”, "my brother runs marathons") never becomes the owner's fact.
   Pinned in 2.1 Task 3.
3. **A revoked auto-learned fact is never relearned**, paraphrased or verbatim. Pinned in 2.3 Task 4.
4. **A replayed job after a restart does not duplicate** proposals or facts, and respects a forget / pause that
   happened in between. Pinned in 2.4 Task 3.
5. **Switch off = byte-identical old behaviour** (prompt, rows, wire). Off-case test per behaviour task + all-off eval.

---

## Switch catalogue (phase 2, all default `false`)

| Property | Env | Slice | Turns on |
|---|---|---|---|
| `mezo.companion.atlas.structured-extraction` | `MEZO_ATLAS_STRUCTURED` | 2.1 | schema'd extraction, code gates on subject / modality / quote, new columns written, time + source per fact line in the prompt (with `trust-fence`) |
| `mezo.companion.atlas.decision-engine` | `MEZO_ATLAS_DECISION_ENGINE` | 2.2 | one coded decision per candidate (needs `structured-extraction`) |
| `mezo.companion.atlas.durable-jobs` | `MEZO_ATLAS_DURABLE_JOBS` | 2.4 | per-turn memory work through `memory_job` + recovery sweep |
| `mezo.companion.atlas.auto-learn` | `MEZO_ATLAS_AUTO_LEARN` | 2.3 | risk-policy auto-persist (needs `decision-engine`) |
| `mezo.companion.atlas.explicit-remember` | `MEZO_ATLAS_REMEMBER` | 2.3 | „jegyezd meg” / "remember that" persists the turn's facts |

A switch whose prerequisite is off behaves as off (checked in code, logged once at start-up).

---

## Slice 2.1 — Strukturált kinyerés (`mezo-r36n9.485.5`)

### Design

- **Schema** (prompt asks for it, Jackson record validates it; unknown enum value → field dropped to "unknown", not
  the fact): `fact` (first-person sentence, as today), `category`, `owner`, `replaces?`, plus
  `subject` self|other|unclear · `modality` asserted|hypothetical|quoted|question|instruction ·
  `explicitness` explicit|inferred · `quote` (the user's own words, copied) · `duration` durable|temporary|event ·
  `validFrom?` / `validTo?` (ISO date; the prompt carries „Ma: <owner's today>”) · `sensitivity`
  none|health|relationship|special · `topic` (closed list: edzes, etkezes, alvas, egeszseg, kapcsolatok, munka,
  szabadido, egyeb) · `confidence` high|medium|low.
- **Code gates** (`StructuredFactGate`, pure): `subject ≠ self` → drop; `modality ≠ asserted` → drop; `duration=event`
  → drop (an event is episodic memory, not a fact); `temporary` without `validTo` → drop (stays episodic); quote not
  found in the user's text (fold + whitespace-normalised substring, ≥ 60 % token overlap allowed for inflection) →
  `explicitness` forced to inferred; dates outside [today − 20 years, today + 2 years] → dropped field; `validFrom` in
  the future → kept (planned change, current rule already honours it). Sensitivity is **raised, never lowered** by
  code: category health or owner deru → health; a relation-word lexicon (HU/EN: feleségem, férjem, párom, anyám,
  apám, gyerekem, barátom, kollégám, my wife, husband, partner, mother, father, kid, friend, colleague …) in the quote
  → relationship *and* a subject re-check: if the relation word is the grammatical subject of the quote („a feleségem
  vegetáriánus”), the fact is dropped as third-party even if the model said self. Topic missing → owner→topic map
  (szunya→alvas, mocor→edzes, falat→etkezes, deru→egeszseg, mezo→egyeb).
- **Storage:** migration adds nullable columns to `learned_fact` and `knowledge_fact`:
  `explicitness`, `sensitivity`, `topic`, `confidence`, `duration`; `learned_fact` also `valid_from`, `valid_to`
  (proposed window), `evidence_quote`. `promote` copies them; `valid_from` = proposed or stated-on day (as today).
  `CHECK` constraints with the closed vocabularies. NULL everywhere for old rows.
- **Prompt facts block** (with `trust-fence` on): each fact line ends with its time and source in the fence —
  „(2026-11 óta · te mondtad)”, „(feltételezés)” for inferred, „(… -ig)” for a closed window. (Moved here from 1.4.)
- **Person facts:** `PersonFactExtractionService` gets the same `modality` / `quote` fields and gate (no new columns:
  `person_fact` already has `confidence`; modality/quote only gate).
- **iOS (unswitched, Task 1):** decode `replacesText` on proposals (turn-memory `proposed` item + `FactCandidate`),
  render one line under the text on the „Megjegyezném” chip and on the A heted ask; server adds `replacesText` to the
  turn-memory proposed item. Closes `mezo-r36n9.485.20`.

### Kész, ha… (2.1)

- [ ] iOS: a correction proposal shows „Ezt váltja: <régi tény>” on the chat chip and on A heted (simulator
      screenshot, Dynamic Type XXXL, VoiceOver reads the line); `xcodebuild test` BoopKit + Boop green;
      `mezo-r36n9.485.20` closed.
- [ ] With `structured-extraction` on (row `structured`): `thirdPartyAsSelf` 21 → **≤ 2**, hypothetical / quoted /
      instruction facts persisted 0, genuine-fact false drops ≤ 5 % of the suite's genuine facts; all phase-1
      metrics unchanged; all-off row unchanged.
- [ ] New scenario families (HU + EN each): `temporary` (a cold this week, a trip next month), `hypothetical`
      („ha vegán lennék…”), `relation` (spouse / friend sentences mixed with the owner's own), `inferred`.
- [ ] Off prompt byte-identical (snapshot test); schema parse rejects malformed fields without losing the fact.
- [ ] Prompt facts block shows time + source per line with `trust-fence` on (snapshot).
- [ ] Docs: `MEMORY_DATA_MODEL.md` (new columns), `MEMORY_LIFECYCLE_SPEC.md` (drops), `docs/features/companion.md`,
      `MEMORY_EVALUATION_BASELINE.md` row; bd memory `hindsight-curation-notes` read and its three over-production
      patterns pinned as scenarios.
- [ ] `mezo-r36n9.485.18` (HU anchors for EN scenarios) done in the same slice (cheap, needed before paid run 2).
- [ ] Gates: focused ITs + `ArchitectureTest` + full backend suite (touches extraction and migrations), codemap,
      lint-docs; merged, deploy green, switch off in production; app installed on the phone.

### Tasks (2.1)

1. iOS `replacesText` line (server turn-memory field + BoopKit decode + two views + tests); contract + OpenAPI.
2. `AtlasMemoryProperties.structuredExtraction`; schema record + defensive parse + `StructuredFactGate` (TDD, HU/EN
   table tests); prompt addendum only when on.
3. Relation-word lexicon + subject re-check; false-drop measurement against every genuine fact in the suite.
4. Migration + entity fields + `promote` copy; person-fact modality/quote gate.
5. Prompt facts block time + source (with `trust-fence`).
6. Scripted extractor emits the structured fields from scenario facts (defaults self/asserted/explicit/durable);
   new families; `structured` eval IT + baseline row; `.485.18` anchors.
7. Docs, gates, merge, deploy, phone install, tracker (skill §5).

---

## Slice 2.2 — Döntésmotor (`mezo-r36n9.485.6`)

### Design

- **Pipeline** (`MemoryWritePipeline`, replaces the body of `extractFromTurn` when on): (1) LLM extraction outside any
  transaction; (2) 2.1 gate; (3) neighbour lookup per candidate — exact normalised key, tombstones (text key + vector
  ≥ `forget-veto-similarity`), lexical stems over live facts + pending proposals, vector top-3 over live facts (savepoint,
  fail-open: on embedding failure only exact + lexical); (4) **one cheap LLM relation call per turn, only for
  candidates with a neighbour in the ambiguous band** (cosine 0.80–0.93 or lexical overlap ≥ 0.5): label per pair
  SAME | REFINEMENT | TEMPORAL_CHANGE | CORRECTION | COEXISTS | AMBIGUOUS; (5) pure `MemoryDecisionEngine` maps to
  one action; (6) short write transaction.
- **Actions (code-decided):**
  - IGNORE — tombstoned (exact or vector), event/temporary-without-end (from 2.1), or SAME as a pending proposal
    (its evidence is appended instead: MERGE into the pending row).
  - REINFORCE (the brief's UPDATE of support) — SAME as a live fact (cosine ≥ 0.93 same category, or label SAME):
    existing reinforcement path, no new row.
  - CREATE — no neighbour, or COEXISTS.
  - SUPERSEDE — TEMPORAL_CHANGE against a live fact of the same category: proposal with `replaces_fact_id`
    (the 1.2 path; acceptance supersedes).
  - CORRECT — CORRECTION: proposal that, on acceptance, rewrites the old fact's text in place (the Tudás edit path,
    history kept in provenance) instead of superseding (the old one was never true).
  - REFINE — REFINEMENT: same as CORRECT on acceptance (text enriched in place), proposal wording „pontosítás”.
  - ARCHIVE — an explicit end without a successor („már nem futok”, "I stopped drinking coffee"): proposal that sets
    `valid_to` = yesterday on acceptance.
  - REQUEST_CONFIRMATION — AMBIGUOUS, or the relation call failed: a normal proposal (never auto-learned).
  - (DELETE stays the owner's forget only.)
- **Storage:** `learned_fact.decision` (closed vocabulary) + `decision_reason` (short code string, e.g.
  `vector:0.91+label:REFINEMENT`), `target_fact_id` (generalises `replaces_fact_id` for CORRECT/REFINE/ARCHIVE;
  `replaces_fact_id` kept for SUPERSEDE compatibility). iOS: proposal line reads „Ezt váltja: …” (SUPERSEDE),
  „Ezt pontosítja: …” (CORRECT/REFINE), „Ezt zárja le: …” (ARCHIVE) — same element as 2.1 Task 1, text from the server.

### Kész, ha… (2.2)

- [ ] Row `decision` (structured + decision-engine + phase-1): `duplicateCandidateRate` (new metric: proposals whose
      fact is already live or pending) baseline → **0** on the `repeat` family; correct action on ≥ 95 % of the new
      `decision` family probes (HU/EN: repeat, paraphrase, refinement, change, correction, end, coexist);
      `currentFactAccuracy` ≥ phase-1 value; every other metric unchanged.
- [ ] The extraction LLM call and the relation call run outside the DB transaction (test asserts no active
      transaction in the fake LLM).
- [ ] Embedding outage → exact + lexical only, no error, no lost candidate (IT with a failing embedder).
- [ ] At most one extra cheap call per turn (counted in the eval); zero when no candidate is in the ambiguous band.
- [ ] Docs: `MEMORY_LIFECYCLE_SPEC.md` (decision table), `MEMORY_DATA_MODEL.md`, companion feature doc; gates; merged,
      deploy green, switch off in production.

### Tasks (2.2)

1. Move the LLM call out of the transaction (behaviour-neutral refactor, all-off eval equal).
2. Neighbour lookup (exact, tombstone, lexical, vector with savepoint + fail-open).
3. Relation call (prompt, schema, fake-LLM script hook) — ambiguous band only.
4. Pure `MemoryDecisionEngine` (table-driven TDD over every action).
5. Writers: MERGE into pending, CORRECT / REFINE / ARCHIVE acceptance paths; migration; contract + iOS line text.
6. `decision` family + metric + eval IT + baseline row; docs; gates; merge; tracker.

---

## Slice 2.4 — Megbízható háttér (`mezo-r36n9.485.8`) — built third

### Design

- **`memory_job`** table: id, created_by, kind (FACT_EXTRACTION | PERSON_FACT_EXTRACTION | TURN_EMBEDDING |
  FORGET_PROPAGATION), message_id (or the forget's id), status pending|running|done|failed|abandoned, attempts,
  next_attempt_at, last_error (truncated, no user text), created_at, updated_at; `UNIQUE (kind, message_id)`.
- Written **in the chat turn's transaction** (a `BEFORE_COMMIT` listener on `ChatTurnCompleted` and on the forget
  event) — so a committed turn always has its jobs. The existing after-commit listeners become the fast path: claim
  the row (`UPDATE … SET status='running' WHERE id=? AND status IN ('pending','failed')`), run, mark done. The turn
  text is re-read from `ai_message` by id (no copy in the job row — privacy and forget-safety).
- **`MemoryJobRecovery`** `@Scheduled(fixedDelay 60 s)`: pending older than 2 min, running older than 10 min (crash),
  failed whose `next_attempt_at` passed; backoff 1, 5, 30 min, 2 h; after 5 attempts → abandoned + one warn log.
- **Idempotency:** each consumer checks its own output before writing (learned_fact by `derived_from_message_id` +
  extractor version; embeddings by source id); a replay re-checks `learningPaused`, `extractionBlocked`, forgotten
  source and owner lock. Done rows are deleted after 14 days (retention job).

### Kész, ha… (2.4)

- [ ] Kill-test IT: a turn committed, the after-commit hop dropped (simulated restart) → recovery produces the same
      proposals exactly once; a replay twice → no duplicate rows.
- [ ] A forget or a learning pause between turn and replay → the replay learns nothing.
- [ ] A permanently failing extraction ends `abandoned` after 5 attempts, no retry storm (clock-driven test).
- [ ] Switch off → no `memory_job` writes, old listeners unchanged; eval rows unchanged.
- [ ] Docs: `MEMORY_TARGET_ARCHITECTURE.md` data flow, companion doc, runbook line (how to see stuck jobs);
      gates incl. full suite; merged, deploy green, switch off in production.

### Tasks (2.4)

1. Migration + entity + repository (claim with `FOR UPDATE SKIP LOCKED` — harmless at one replica, ready for two).
2. In-transaction job writer; listeners claim/complete; consumers idempotent.
3. Recovery job + backoff + abandon + retention.
4. Kill-test / replay / forget-between ITs; docs; gates; merge; tracker.

---

## Slice 2.3 — Auto-tanulás + „Jegyezd meg!” (`mezo-r36n9.485.7`) — built last

### Design

- **`AutoLearnPolicy`** (pure): auto-persist only when **all** hold — decision CREATE; subject self; modality
  asserted; explicitness explicit with a verified quote; confidence high; sensitivity none (after code raising);
  topic not kapcsolatok / egeszseg; category not health; duration durable or temporary *with* an end; at most 3 per turn (the rest become proposals). Changes to existing knowledge
  (SUPERSEDE, CORRECT, REFINE, ARCHIVE) always wait for a yes.
- **Persist:** `learned_fact.user_decision = 'auto'` (new value; the inbox and the dedupe set exclude it) + promoted
  `knowledge_fact` with `auto_learned_at`. The existing learned-fact notification is reused (no new kind). Undo = the existing
  `DELETE /fact/{id}` (forget + tombstone, both text and vector).
- **„Jegyezd meg”** (`RememberIntent`, HU/EN, quote-aware like `ForgetIntent`, must open a clause): every fact the
  turn yields that passes the 2.1 gate (subject self, asserted) is persisted — **including health and relationship**,
  because the request itself is his consent; inferred / low confidence also persisted, marked „(te kérted)”. Nothing
  extractable → the reply says it could not find what to remember (one short line, no fact).
- **Visible (spike 2026-12-17, branch `spike/atlas-phase-2`, never merged):** auto-learned and remembered facts appear
  in the existing „Megjegyeztem” chip under the answer with „Visszavonom” (no new element). The list he asked for
  already exists: the Tudás page's „Frissen tanultam” row (last two weeks) shows them. On the fact's own page the
  existing source chip reads „magától tanultam” (remembered: „te kérted”), and the existing „Felejtsd el” revokes it.
  No new screen, section or filter.
- **Gate to switch on:** paid run 2 (≤ 3 USD cap, narrowed set) measures auto-learning precision on the real
  extractor: **≥ 95 %** of auto-persisted facts genuine, **0** sensitive auto-persisted, 0 third-party. Below → stays
  off, the policy is tightened, no second paid run without asking.

### Kész, ha… (2.3)

- [ ] Row `phase-2` (all phase-1 + phase-2 switches): new metrics `autoLearnedWrong` = 0, `sensitiveAutoLearned` = 0,
      `autoLearnedRecall` reported; revoked facts relearned 0 (exact + paraphrase); every earlier metric unchanged.
- [ ] Paid run 2 done (cost recorded, ≤ 3 USD): precision ≥ 95 %, sensitive 0, plus the 1.4 real-model
      user-only-evidence check and the 1.3 paraphrase threshold check deferred to this run.
- [ ] iOS per the approved spike: chip with „Visszavonom” on auto-learned facts, source chip „magától tanultam” /
      „te kérted” on the fact page, auto-learned facts in „Frissen tanultam”;
      Dynamic Type XXXL, VoiceOver („Visszavonom” as an action), smallest width, reduced motion; `xcodebuild test`
      green; installed on the phone and walked through.
- [ ] Docs: `MEMORY_LIFECYCLE_SPEC.md` (auto + remember), `MEMORY_SECURITY_AND_PRIVACY.md` (consent model),
      companion + boop-ios feature docs, Boop handbook page, `_kiadasok.json`.
- [ ] Gates incl. full suite; merged, deploy green, switches off in production.
- [ ] **Phase review** (skill §6): before/after table, paid-run numbers, the exact switch-on request.

### Tasks (2.3)

1. Migration (`user_decision` value `auto`, `auto_learned_at`), inbox/dedupe exclusions (TDD).
2. `AutoLearnPolicy` table tests (Review Focus 1).
3. `RememberIntent` (HU/EN, quote-aware) + remember path through the pipeline.
4. Turn-memory `learned` lists auto/remembered facts; undo tombstone incl. vector (Review Focus 3).
5. iOS per spike; tests; simulator walk.
6. Eval families `autoLearn`, `remember`; `phase-2` row; paid run 2; phase review; Notion sync (phase end).

---

## Amire most adsz engedélyt (2. szakasz)

1. **Beolvasztás a fő ágba és kikapcsolt kód élesítése** — mind a négy szelet után, kérdés nélkül; a kapcsolók
   élesben kikapcsolva maradnak, Boop ettől nem változik.
2. **Egy azonnal látható javítás kapcsoló nélkül (2.1):** a javaslaton megjelenik, melyik régi tényt váltaná le
   („Ezt váltja: …”). Ez a mostani, már bekapcsolt működést teszi láthatóvá; a telefonra is felteszem.
3. **Adatbázis-bővítés (additív):** új, üres oszlopok a tényeken (kifejezett / kikövetkeztetett, érzékenység, téma,
   bizonyosság, időtartam, döntés) és egy új munkasor-tábla (2.4). Meglévő adat nem változik; visszaállítás: az
   oszlopok és a tábla eldobása.
4. **Pénz:** a 2. fizetős mérés (a három közül a második) a szakasz végén, 3 dolláros kemény plafonnal, a meglévő
   OpenAI-kulccsal. Működés közben: a tények kinyerése kicsit hosszabb választ kér az olcsó modelltől, és kétes
   esetben fordulónként legfeljebb egy plusz olcsó hívás — havonta centekben mérhető.
5. **iPhone (a mellékelt szimulátoros minta szerint, új képernyő nélkül):** egy szürke sor a javaslaton („Ezt váltja: …”,
   később „Ezt pontosítja / lezárja: …”) a beszélgetésben és az „A heted” kártyán; a magától tanult tény a meglévő
   „Megjegyeztem” csempén jelenik meg a meglévő „Visszavonom” gombbal, a Tudás oldal meglévő „Frissen tanultam”
   sorában, és a tény lapján a forrás „magától tanultam” (a meglévő „Felejtsd el” gombbal).
6. **Nem kérek most:** éles adat módosítását és a kapcsolók élesítését — azt a szakasz végén, a fizetős mérés
   eredményével és pontos listával kérem. Az automatikus tanulás csak akkor kerülhet a kérésbe, ha a mérés legalább
   95 %-os pontosságot és nulla érzékeny tévedést mutat.
