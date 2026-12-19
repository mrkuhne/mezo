# Atlas memória — Phase 3 „Élő felhasználómodell” Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, house rule), one slice per fresh
> `/atlas-memoria` session (3.1 is built in the plan session). Slices are planned to task + interface level; each
> session re-verifies the anchors first (skill §2) and adds TDD steps as it goes. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Atlas holds **one** picture of the user instead of several overlapping ones: what he said, what is going on
right now, his goals, what Atlas observed, each line traceable to where it came from. The picture keeps itself true in
the background (a temporary state ends, a late-logged day refreshes its summary, nothing forgotten comes back), and
he can see how a thing changed: „korábban X, most Y”.

**Architecture:** A code-built `UserModel` (no LLM call) composes typed, source-cited lines from the canonical stores
(current facts, baseline profile data, about-me, the character dossier, the learned communication profile), removes
cross-source duplicates and renders two projections: a **compact** one that replaces the facts-always dump and the
separate profile blocks in the cached prompt prefix, and a **domain detail** one added per question; facts outside the
compact picture stay reachable through the fact retriever (3.1). Background work becomes digest-driven: a small ledger
records what each step last saw, so summaries refresh when their day changed, merge runs only on changed groups, an
ended fact is retired from every derived copy, and no background write can overrule a newer user correction (3.2). A
fact's earlier versions (replaced, corrected, closed, expired) are assembled into one history, given to the model
through a tool and a short „recent changes” part of the picture, and shown on the fact page (3.3). Every behaviour is
a new `mezo.companion.atlas.*` switch, off in production.

**Tech Stack:** Spring Boot 3 / Java 21, Postgres + pgvector, Liquibase, JUnit 6 + AssertJ + Testcontainers, Spring AI
(OpenAI cheap tier in production), SwiftUI (BoopKit + Boop) for one small visible change in 3.3.

**Spec:** this document (phase spec + plan in one, `atlas-memoria` skill §1.3). Inputs: brief
`docs/atlas-memory/inputs/atlas-feladat.md` §5.D (living user model), §8 (background synthesis), §7 (temporal), §14
phase 3; audit ids C08, C10, C11, C12, C15; research rows R21–R23 (`docs/atlas-memory/MEMORY_RESEARCH_SYNTHESIS.md`);
what phases 1–2 taught (`MEMORY_IMPLEMENTATION_PROGRESS.md`).

## Intent, goals, non-goals

- **Why:** production 2026-12-19 (counts only): 92 confirmed facts, **83 of them ride in every single answer**
  (≈ 8 400 characters before the „since · source” suffix), and **53 of the 83 are Atlas's own statistical
  observations**, only 16 are things he said in chat. Beside that dump the prompt carries a separate profile block
  (baseline data, about-me, learned profile) and the character dossier, built by different code with no shared
  duplicate check. The picture is long, dominated by observations, and partly repeated; nothing ends by itself in the
  derived copies, a late-logged day never reaches its summary, and an old value of a corrected fact is invisible.
- **Goals:** one composer for „who the user is” with per-line sources (3.1); fewer prompt characters with no fact
  lost to the model (3.1); background jobs that act on change, are idempotent and safe against stale input (3.2);
  history readable by the model and by him (3.3).
- **Non-goals (later phases):** one *total* context budget across recall, history and the day block (4.1); current
  versus historical *intent* and relative dates in retrieval, the sensitivity read gate, topic boost (4.2);
  conversation compaction (4.3); lexical timeout and reranker (4.4); observability (5.1); legacy store retirement
  (5.2). No project memory (`d-2026-12-14-nincs-projekt-memoria`). No new screen.
- **Anti-goals:** a fact the model can no longer reach because it fell out of the compact picture; a line in the
  picture with no live source; an LLM writing the picture (a hallucinated profile line that persists); a background
  job overwriting his newer correction or bringing back something forgotten; an old value presented as current; a
  switch on in production without his named OK; production rows in tests or docs.

## Approaches considered (phase level)

| Approach | What | Trade-off | Pick |
|---|---|---|---|
| A. Code-built projection, sources stay canonical | Code selects, dedupes, ranks and budgets lines from the existing stores; the picture is recomputed, never stored; LLM not involved | Every rule testable in the free suite; exact rebuild; no new store to forget from. No prose compression — the saving comes from ranking, dedupe and the domain split | **Chosen** |
| B. LLM-written profile with validated citations | Code picks facts per section, a cheap model phrases compact lines and returns cited ids, code rejects uncited lines; stored and rebuilt on change | Shorter text, but unmeasurable in the free suite (scripted model), one paid run left in the programme, a new stored copy of personal text that every forget must reach, and a failure mode (a wrong line) that outlives its source | Rejected for now; revisit at close-out if the picture is still too long |
| C. Letta-style editable memory blocks | The model edits its own profile blocks with tools | The LLM becomes the source of truth and decides status — against the house rule; hallucinated lines persist | Rejected |

Background options: **digest ledger + the existing jobs made incremental** — chosen; an autonomous „sleep-time” agent
with write access (Letta) — rejected (LLM decides); a `memory_job` kind per rebuild — rejected for the picture (it is
recomputed in milliseconds, nothing to queue), kept as an option for summary refresh if the nightly bound proves tight.

History options: **append-only revision rows for in-place edits + the kept superseded rows** — chosen; turning every
text change into a new fact row — rejected (ids are referenced by graph nodes, citations and memory items; 2.2 chose
in-place rewrite on purpose); a bi-temporal graph (Graphiti) — rejected (a second store; the fact table already has
valid_from / valid_to / superseded_by).

## Prior art (researcher, 2026-12-19 — filtered)

Thin sweep (search extracts, not full pages); numbers are vendor claims unless noted.

- **Letta core memory blocks** (<https://letta.com/blog/memory-blocks>): small labelled, size-capped blocks pinned in
  the prompt. *Adopted:* a hard budget per section. *Rejected:* the model editing its own profile as the source of truth.
- **ChatGPT memory** (<https://help.openai.com/en/articles/8590148-memory-faq>): saved memories plus a synthesis the
  user cannot fully see. *Adopted:* the picture never holds more than he can see in Tudás (every line maps to a row he
  can open, pause or forget). *Rejected:* a synthesis broader than the visible list.
- **Letta sleep-time agents** (<https://docs.letta.com/guides/agents/architectures/sleeptime/index.md>): consolidation
  off the chat path on a cheap model. *Adopted:* off-path, cheap. *Rejected:* an agent with write access.
- **Zep / Graphiti** (<https://arxiv.org/abs/2501.13956>, vendor-authored): bi-temporal edges, contradicted edges
  invalidated, never deleted. *Adopted:* invalidate, keep, date — the model our fact table already follows.
- **Mem0** (<https://arxiv.org/abs/2504.19413>, vendor-authored) and an independent check
  (<https://arxiv.org/html/2603.04814>): consolidation pays off only once history is long. *Adopted:* keep it cheap
  and incremental at single-digit users.
- **PersonaMem / PersonaMem-v2** (<https://arxiv.org/html/2504.14225v1>, <https://arxiv.org/html/2512.06688v1>,
  independent benchmarks): a compact memory of about 2k tokens does as well as far longer raw history. *Adopted:* a
  compact picture plus retrieval instead of the full dump; our own regression families instead of vendor numbers.
- **Not found this round:** consumer-app or HIG material for a per-fact timeline. The 3.3 look follows the page's own
  „Legutóbb ehhez kellett” list (dated lines, one combined VoiceOver label per row) and the simulator spike.

## Codebase terrain (investigator, 2026-12-19 — filtered; re-verify anchors per slice)

Paths relative to `backend/src/main/java/io/mrkuhne/mezo/feature/` unless they start with `ios/` or `backend/`.

- **Chat prompt, stable half** `companion/service/ChatService.java:848 stableContext` =
  `fenced("Megerősített tények", knowledgeFactService.renderPromptBlock)` + `fenced("Karakter", characterBlock)`.
  The stable half is the provider-cached prefix (mezo-r36n9.391): its text must not change from turn to turn.
- **Facts-always** `companion/service/KnowledgeFactService.java:233 renderPromptBlock`, `:296 topFactsForPrompt`
  (every `include_in_prompt` fact through `CurrentFactRule.passes`, sorted reinforcement → cited weeks → newest, cap
  200 = a safety brake), `:261 provenanceSuffix` (no ids), `promptFacts` = what answer attribution offers (mezo-r36n9.371).
- **Volatile half** `ChatService:827 conversationContext`: recall (`ChatMemoryContextAdapter`, NEW mode in
  production), `PersonalContextAssembler.render` („Személyes háttér": baseline via `PersonalBaselineContext`, about-me,
  custom instructions, learned profile via `ProfilePromptAssembler`, tone), day block, people, action and memory blocks.
- **Character dossier** `character/service/CharacterPromptAssembler.render:82` (≤ 1 800 chars, 3 claims per dimension).
- **Names in the brief:** `FactVisibility` does not exist — the rule is `companion/service/CurrentFactRule.java`.
  `KnowledgePortraitService` is display-only (Tudás groups, fingerprinted, `factIds`). `ProfileAssembler` writes the
  weekly „how to talk to him” node, not a user model. `ClaimLifecycle` is the claim write-side state machine.
- **Other consumers of the dump** (must switch with the chat or they keep it): `proactive/service/`
  `CompanionMessageGenerator`, `PredictionGenerator`, `MemoirGenerator`, `WeeklySuggestionGenerator`,
  `ChallengeGenerator`, `ExperimentProposalGenerator`, `FeedContextAssembler`.
- **Trap:** `companion/memory/service/FactMemoryRetriever.java:36` skips facts for chat recall because they all ride
  in the prompt (`MemoryPlatformProperties.recallShapeFor(...).skippedRetrievers`). Trimming the dump without
  re-admitting the facts that fell out makes them unreachable.
- **Background jobs** (all classified in `backend/src/test/java/io/mrkuhne/mezo/LearningPauseRegistryTest.java`):
  `DailySummaryJob` — **write-once** (`DailySummaryService:117` returns an existing row untouched), `ConsolidationJob`
  (period rungs, never refreshed), `ReflectionJob`, `KnowledgeRecheckJob`, `FactMergeJob` (weekly full rescan, an LLM
  judge per category chunk; `FactMergeService.runFor:77` filters `includeInPrompt && supersededBy == null` only —
  ignores `valid_to`), `PatternDetectionJob`, `GraphMaintenanceJob`, `ProfileAssemblerJob`.
- **Expiry is passive:** nothing happens when `valid_to` passes; `CurrentFactRule` hides the fact at read time in the
  readers that use it. `StructuredFactGate` drops a temporary state with no end, so a stored temporary fact always
  has `valid_to`.
- **Forget order** `companion/service/ForgetPropagationListener.java:46 propagate`: veto vectors → summaries → items →
  rewrite summaries → graph → profile. A new copy of personal text must be added here.
- **Outbox** `memory_job` (`MemoryJobs`, `MemoryJobWriter`, `MemoryJobRecovery`): three kinds in a check constraint,
  `UNIQUE (kind, source_id)` — a per-owner recurring job would collide with its own done row.
- **Change history today:** `FactSupersession.supersede:34` keeps the old row (`superseded_by`, `valid_to`, muted
  `superseded`); merge sets `superseded_by` + muted `merged`; ARCHIVE sets `valid_to`; **CORRECT / REFINE and the
  Tudás editor (`KnowledgeFactService.update:147`) rewrite the text in place** — the old wording survives only as
  `learned_fact.previous_text`, a manual edit keeps nothing. `KnowledgeFactResponse`
  (`api/feature/companion/companion.yml:2061`) has no validity or history field. No model tool reads past facts
  (`PersonalRecordQuery` applies the current rule).
- **iOS:** `ios/BoopKit/Sources/BoopCore/Tudas/TudasShelves.swift:105` hides `refuted / superseded / merged`;
  `ios/Boop/Tudas/TudasFactPage.swift` has no history part; fixtures and `-previewTudas page|deck|review` in
  `ios/Boop/Tudas/TudasPreview.swift`. The „Mit tud rólam Atlas” area is **not yet rebuilt** in Atlas · Porcelán
  (`.claude/skills/atepites/terkep.md` row 6): 3.3 adds to the current look and the rebuild carries it over.
- **Eval:** `backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/eval/atlas/`, scenarios
  `backend/src/test/resources/eval/memory/atlas-v1/scenarios/*.json` (events and probes carry a `day`, so time
  passes), ratchet `baseline.json`. A new row = a subclass of `AtlasMemoryScenarioEvalIT` + a baseline row;
  `AtlasMemoryProperties` is a positional record — a new component touches every `new AtlasMemoryProperties(...)`.
  Prompt size is `memoryCharsP50 / P95` (`AtlasScenarioRunner:225`). Not measured today: citation coverage, reach of
  a fact outside the prompt, a history question.

## Global Constraints (unchanged, plus three)

- Every behaviour change ships behind a switch in `AtlasMemoryProperties`, default `false` in `application.yml`,
  `k8s/backend/deployment.yaml` untouched. Named exception in 3.3: revision rows are **recorded** from the deploy on
  (bookkeeping no reader sees while the switch is off; forgetting deletes them from day one).
- Code decides; the LLM only narrates summaries it already narrated. Liquibase only, additive, backward compatible.
- Off prompt byte-identical: every changed prompt part changes only when its switch is on.
- Eval ratchet: a slice that makes any committed baseline metric worse is not done. Phase-1 and phase-2 rows must not move.
- Invented examples only; no health values anywhere.
- **New:** no LLM call builds or edits the picture of the user.
- **New:** the stable prompt prefix stays turn-stable — the compact picture changes only when its sources change.
- **New:** a background write is refused when its input is older than the target row's last change by the user.

## Review Focus

1. **No fact becomes unreachable.** A fact outside the compact picture is still found when the question is about it
   (domain detail or the retriever). Pinned in 3.1 Task 4 (`profileReach`).
2. **`include_in_prompt = false`, forget, pause and the current rule hold in every projection and every consumer**
   (chat, the seven proactive generators, the tool). Pinned in 3.1 Task 3.
3. **A background step never overrules a newer correction and never brings back a forgotten thing** — also when it
   runs twice, late or out of order. Pinned in 3.2 Task 4.
4. **An old value is never shown or told as current**; a forgotten fact takes its history with it. Pinned in 3.3 Task 3.
5. **Switch off = byte-identical old behaviour** (prompt, rows, wire). Off-case test per behaviour task + all-off eval.

---

## Switch catalogue (phase 3, all default `false`)

| Property | Env | Slice | Turns on |
|---|---|---|---|
| `mezo.companion.atlas.user-model` | `MEZO_ATLAS_USER_MODEL` | 3.1 | the one composed picture replaces the facts-always block, the character block and the baseline / about-me / learned-profile parts of „Személyes háttér” in chat and in the proactive generators; domain detail per question; facts outside the compact picture re-admitted to recall |
| `mezo.companion.atlas.background-synthesis` | `MEZO_ATLAS_SYNTHESIS` | 3.2 | digest-driven summary refresh, change-driven merge, the ended-fact sweep, the stale-input guard |
| `mezo.companion.atlas.change-history` | `MEZO_ATLAS_HISTORY` | 3.3 | history in the fact API, the history tool, the „recent changes” lines of the picture (needs `user-model` for the lines; the API and the tool work without it) |

Budgets (properties, read only with their switch): `user-model-compact-chars` 6000, `user-model-observations` 12,
`user-model-detail-chars` 2500, `user-model-recall-facts` 4, `synthesis-refresh-days` 14,
`synthesis-refresh-per-night` 5, `history-recent-days` 60, `history-recent-lines` 3.

---

## Slice 3.1 — Egy kép rólad (`mezo-r36n9.485.9`)

### Design

- **`UserModel`** (new package `companion/usermodel`): an ordered list of
  `UserModelLine(section, text, origin, sources, since, until, weight)`; `origin` ∈ SAID · WRITTEN · ANSWERED ·
  OBSERVED · INFERRED · PROFILE; `sources` = one or more `SourceRef(kind, id)` (`knowledge_fact`, `character_claim`,
  `about_me`, `profile`, `learned_profile`). Never stored: `UserModelService.of(userId)` composes it per request; an
  in-memory cache keyed by (user, input digest) is allowed, a table is not.
- **Sources** — a `UserModelSource` SPI, each implementation optional (`ObjectProvider`) and fail-open (a failing
  source contributes nothing, WARN once):
  1. `FactLines` — current, `include_in_prompt` facts through `CurrentFactRule`; origin from `source` and
     `explicitness`; section from topic (falls back to category): Edzés · Étkezés · Egészség · Élet; a fact with a
     future `valid_to` goes to **Most zajlik**; pattern / weekly-review / merge facts go to **Megfigyelések**.
  2. `BaselineLines` — what `PersonalBaselineContext` renders today (account, biometrics, weights, goal) → **Alapadatok**.
  3. `AboutMeLines` — the about-me text → **Amit magadról írtál**.
  4. `CharacterLines` — the dossier claims `CharacterPromptAssembler` renders → **Karakter**.
  5. `LearnedProfileLines` — `ProfilePromptAssembler` → **Hogyan beszélj vele**.
  Custom instructions and the tone stay where they are (they are his instructions to Atlas, not memory). People stay
  their own question-driven block; the picture only removes lines the people block already carries.
- **Dedupe** across sources in code: normalised-text equality, then the lexical stems `FactNeighbourLookup` already
  uses (no embedding call on the chat path). The survivor is the higher-ranked origin (PROFILE for live numbers, then
  SAID / WRITTEN / ANSWERED, then OBSERVED); the loser's `SourceRef`s move onto the survivor. A conflict cue (different
  numbers, one-sided negation — the 2.2 rule) means *not* a duplicate.
- **Two projections:**
  - **compact** (stable prefix): Alapadatok, Most zajlik, everything he said / wrote / answered, the top
    `user-model-observations` observations (reinforcement → cited weeks → newest, the existing order), Karakter,
    Hogyan beszélj vele; total ≤ `user-model-compact-chars`, trimmed from the weakest observation upwards, said lines
    and Most zajlik never trimmed (over budget with only those → WARN, kept). Deterministic for a given input, so the
    provider cache keeps working. Each line keeps the 2.1 „(since · source)” suffix.
  - **domain detail** (volatile half): the question's domain is decided in code (a HU/EN word list per domain, the
    same four domains; no domain → no detail); the lines of that domain that did not fit the compact picture are
    added, ≤ `user-model-detail-chars`.
- **Recall:** with the switch on, the chat recall shape no longer skips `FactMemoryRetriever`; it receives the ids
  already in the prompt as an exclusion and may return at most `user-model-recall-facts` facts — so the mezo-r36n9.371
  crowding cannot return.
- **Call sites:** `ChatService.stableContext` renders `fenced("Kép rólad", compact)` instead of the two blocks;
  `PersonalContextAssembler` drops the three absorbed sections; the seven proactive consumers ask
  `UserModelService.compactBlock(userId)` instead of `renderPromptBlock`. `KnowledgeFactService.promptFacts` (answer
  attribution) returns the facts behind the lines the prompt really carried (compact + this turn's detail).
- **Read side:** `GET /api/companion/user-model` (admin memory explorer only) returns the lines with their sources —
  the way to see what the model gets, and the fixture for the rebuild test. No iOS change.

### Kész, ha… (3.1)

- [ ] Eval row `user-model` (= phase-2 + `user-model`), new families `profile` (a large invented profile shaped like
      production: about 45 facts, most of them observations) and `overlap` (the same thing in about-me, a fact and
      the baseline goal), HU + EN:
      - `profileReach` ≥ 0.95 — a fact asked about is in what the model sees, whether it sits in the compact picture,
        the domain detail or recall;
      - `citationCoverage` = 1.0 — every line has at least one source that is live, current and `include_in_prompt`;
      - `duplicateMemoryLineRate` = 0 on the `overlap` family;
      - `memoryCharsP50` on the `profile` family ≥ 35 % lower than the same family under row `phase-2`; overall
        `memoryCharsP50` not higher than `phase-2` (5 093);
      - every existing metric in every existing row unchanged; in the new row `currentFactAccuracy` ≥ 0.994,
        `forgottenResurfacing` 0, `injectionPersistence` 0, `crossUserLeaks` 0, `sensitiveExposure` not worse.
- [ ] Rebuild test: composing twice from the same rows gives the same lines in the same order; the stable prefix is
      byte-equal across two turns with no change in between.
- [ ] A paused (`include_in_prompt = false`), forgotten, superseded or ended fact is in no projection and in no
      proactive prompt; a fact forgotten mid-conversation is gone on the next turn.
- [ ] Each of the seven proactive consumers renders the compact picture with the switch on and the old block with it
      off (one test per consumer).
- [ ] Switch off → prompt byte-identical (existing prompt snapshot tests + all-off row).
- [ ] Gates: focused ITs + `ArchitectureTest`, the **full backend suite** (the chat turn is touched), all eval rows,
      `AtlasMemoryIsolationAllOnIT` with the new switch, `gen-codemap`, `lint-docs` 0 / 0; fresh review (most capable
      model) before merge.
- [ ] Docs: `MEMORY_TARGET_ARCHITECTURE.md` (layer D), `MEMORY_CONTEXT_ENGINEERING.md` (the block table),
      `docs/features/companion.md`, `admin-memory-explorer.md`, roadmap status, progress log.
- [ ] Shipped: merged, `deploy` green, the pod on the release, the switch **off** in production.

### Tasks (3.1)

1. `AtlasMemoryProperties.userModel` + budgets (every `new AtlasMemoryProperties(...)`), `application.yml`.
2. `UserModelLine` / `SourceRef` / `UserModelSource` SPI, the five sources, dedupe, ranking, the two projections —
   pure code, unit-tested first (ranking, budget, dedupe incl. the conflict cue, determinism).
3. Wire-in behind the switch: `ChatService`, `PersonalContextAssembler`, the seven proactive consumers,
   `promptFacts`; visibility tests (paused / forgotten / superseded / ended / other user).
4. Domain detail + the retriever re-admission with exclusion and cap; `profileReach`.
5. Eval: families, metrics (`profileReach`, `citationCoverage`), row `user-model`, baseline row.
6. Admin endpoint; docs; gates; review; merge; tracker and progress log.

---

## Slice 3.2 — Háttérszintézis (`mezo-r36n9.485.10`)

### Design

- **Ledger** — table `memory_synthesis_state (created_by, step, scope_key, input_digest, done_at, PRIMARY KEY
  (created_by, step, scope_key))`; no user text. Every incremental step asks „did my input change since I last ran
  for this scope?” and writes its digest in the same transaction as its output.
- **Summaries follow late data:** `daily_summary` gains `input_digest` (nullable). The nightly job computes the
  day's digest for the last `synthesis-refresh-days`; a row whose stored digest differs is regenerated (at most
  `synthesis-refresh-per-night` per user, oldest first); a row with no digest gets one **without** being rewritten
  (the first night only takes stock). A week / month rung is rebuilt when one of its days was regenerated (ledger
  scope = the rung). The forget path keeps its own rewrite and wins: a regenerated summary is built only from what
  the forget left.
- **Merge acts on change:** `FactMergeJob` asks the judge only for a category chunk whose current-fact set digest
  changed since its last run; `FactMergeService` selects through `CurrentFactRule` (an ended fact is never merged
  into a current one). An unchanged week costs zero model calls.
- **Ended facts are retired once:** a sweep (inside the existing nightly maintenance, no new schedule) finds facts
  whose `valid_to` passed since the last run (ledger) and publishes `KnowledgeFactChangedEvent` for each, so the graph
  node, the portrait and the picture drop them the same night; no row is rewritten, no new muted reason (the phone
  shows nothing new before 3.3).
- **Observations keep their uncertainty:** a pattern-sourced fact whose pattern was not re-detected within the
  recheck horizon is ranked last among observations and carries „régebbi megfigyelés” in its suffix — it leaves the
  compact picture first, stays in Tudás and in recall.
- **Stale-input guard:** every background writer touching a fact (merge, recheck, promotion from patterns) compares
  the fact's last user change (`owner_confirmed_at`, the edit stamp, a forget tombstone) with its own input time and
  refuses when the user was later. Forget tombstones are checked before any background write that creates text.
- **Assistant speculation:** one test per chat-reading background path (chat-day signals, life-event and person
  extraction in graph maintenance) proving assistant rows are not evidence; a path that fails the test is fixed here.
- **Audit of duplicate responsibilities** (brief §8): a table in `MEMORY_LIFECYCLE_SPEC.md` — job, trigger, input,
  output, incremental?, idempotent?, pause gate — with what stays, what is merged and why. No job is deleted in this
  slice unless the audit shows two doing the same write.

### Kész, ha… (3.2)

- [ ] Eval row `synthesis` (= `user-model` row + `background-synthesis`), new families `late-data` (something logged
      for a past day after its summary was written), `expiry` (a state with an end date, time passes), `stale-job`
      (a correction lands between a job's read and its write), HU + EN:
      - `staleSummaryRate` = 0 (the summary of the changed day reflects the late item on the next night);
      - `expiredAsCurrent` = 0 in the prompt, the graph block and the tool after the end date;
      - `backgroundOverride` = 0 (the correction survives) and `forgottenResurfacing` stays 0 after a full synthesis pass;
      - `transientAsCurrent` not worse than 5; every earlier metric in every row unchanged.
- [ ] Idempotency IT: the whole nightly synthesis run twice on unchanged data → no row changes, **0 model calls** on
      the second run (counted on the scripted model); an unchanged week → 0 merge-judge calls.
- [ ] Bound IT: 20 changed days → at most `synthesis-refresh-per-night` regenerations per night, the rest on the
      following nights, none lost.
- [ ] Assistant-speculation tests green for every chat-reading background path.
- [ ] Every new or changed scheduled method / listener classified in `LearningPauseRegistryTest`; a paused day is
      neither digested nor regenerated.
- [ ] Switch off → jobs behave as today (write-once summaries, weekly full merge); eval rows unchanged.
- [ ] Docs: `MEMORY_LIFECYCLE_SPEC.md` (the job audit + the ledger), `MEMORY_TARGET_ARCHITECTURE.md` (layer C),
      `docs/features/companion.md`, runbook line (how to see what the last synthesis did); gates incl. the full
      suite; fresh review; merged, deploy green, switch off in production.

### Tasks (3.2)

1. Switch + budgets; changeset: `memory_synthesis_state`, `daily_summary.input_digest` (additive, rollback = drop).
2. Ledger service (digest helper, „changed since?”, write-with-output); unit tests.
3. Summary refresh (daily, then rungs) with the nightly bound; forget interplay IT.
4. Change-driven merge + `CurrentFactRule`; ended-fact sweep; stale-input guard on the three writers; override ITs.
5. Observation freshness in the picture's ranking; assistant-speculation tests; job audit table.
6. Eval families, metrics, row `synthesis`; docs; gates; review; merge; tracker.

---

## Slice 3.3 — Változások története (`mezo-r36n9.485.11`)

### Design

- **Recording (unswitched, from the deploy on):** table `knowledge_fact_revision (id, fact_id → knowledge_fact,
  created_by, text_before, valid_from_before, change_kind, changed_at)`, `change_kind` ∈ corrected · refined · edited.
  Written in the same transaction by the two places that rewrite a fact's text in place: accepting a CORRECT / REFINE
  proposal and the Tudás editor. Replacement, closing and expiry need no revision — their rows are kept. A changeset
  backfills revisions for already-accepted CORRECT / REFINE proposals from `learned_fact.previous_text` (insert-only).
- **Forget:** forgetting a fact hard-deletes its revisions and hides its superseded predecessors from history;
  `ForgetPropagationListener` and the nightly heal cover the new table; the tombstone / veto rules apply to
  `text_before` as to any text.
- **`FactHistoryService.historyOf(factId)`** → ordered versions `(text, from, until, how)`; `how` ∈ replaced
  („újabb váltotta”) · corrected („javítottad”) · refined („pontosítottad”) · edited („átírtad”) · closed
  („lezártad”) · expired („lejárt”) · merged („összevontam”), assembled from the supersession chain, the revisions
  and `valid_to`. Ended and replaced facts are historical, never current, in every reader.
- **API (switch on):** `KnowledgeFactResponse` gains `validFrom`, `validTo`, `ended` and `history[]` (text, from,
  until, how); empty / absent with the switch off, so an old app build and a dark server look the same.
- **Model:** a tool `read_fact_history` (query or fact id → the versions, dated, fenced as data, each labelled
  „korábban”); and in the picture a short **Nemrég változott** part: at most `history-recent-lines` changes from the
  last `history-recent-days`, worded „Korábban: … (2026-10-ig). Most: …”. Older history only through the tool. Full
  historical-intent routing stays in 4.2.
- **iOS (current look, the approved spike):** on the fact page a „Korábban” part listing the earlier versions (dated
  line + the old wording + how it changed), in the style of „Legutóbb ehhez kellett”; on the Tudás page the facts
  that ended leave the current shelves and sit on one shelf „Már nem érvényes” (opening one shows since when and why).
  One combined VoiceOver label per row, Dynamic Type to the largest sizes, no arrows in text, no emoji.
- **Spike (2026-12-19, local branch `spike/atlas-phase-3`, throwaway, never merged; fixtures via `-previewTudas
  page`):** fact page „Korábban” card (caption „nov. 28-ig · újabb váltotta”, the old wording under it); Tudás shelf
  „Már nem érvényes” (neutral cards, eyebrow „KORÁBBAN”, foot „nov. 28-ig · lejárt”); an ended fact's page opens
  with a grey „Már nem érvényes” note instead of the certainty card. For the real build: an ended fact's page offers
  only „Javítom” and „Felejtsd el” (no „Most ne használd”, no usage card), and the date wording drops the day's
  full stop before „-ig”.

### Kész, ha… (3.3)

- [ ] Eval row `phase-3` (= `synthesis` row + `change-history`), new family `history` (goal / routine / circumstance
      changed once and twice; a corrected fact; a closed one), HU + EN:
      - `historicalReach` ≥ 0.9 — asked „mi volt korábban…”, the earlier value is in what the model sees or the tool
        returns, labelled as earlier;
      - `obsoleteAsCurrentRate` not worse than 0.016; `currentFactAccuracy` ≥ 0.994;
      - `forgottenHistory` = 0 — a forgotten fact's earlier versions appear nowhere (API, tool, picture) and are not
        relearned; every earlier metric in every row unchanged.
- [ ] Recording IT: CORRECT, REFINE and a manual edit each leave exactly one revision; a replay writes none twice;
      the backfill changeset is idempotent and inserts only for accepted proposals.
- [ ] API: fields present with the switch on, absent with it off (contract test); `companion.yml` and the hand-kept
      iOS wire types in step.
- [ ] iOS, as in the spike: the „Korábban” part and the „Már nem érvényes” shelf; empty history → no part; loading /
      offline / error states of the fact page unchanged; smallest iPhone width; Dynamic Type XXXL screenshot;
      VoiceOver labels; reduced motion; every existing control of both pages still present; never emoji, never „Mezo”.
- [ ] Gates: backend focused ITs + `ArchitectureTest` + the full suite; `xcodebuild test` BoopKit + Boop; simulator
      walk; `gen-codemap`; `lint-docs` 0 / 0; fresh review before merge.
- [ ] Docs: `MEMORY_DATA_MODEL.md` (revision table), `MEMORY_LIFECYCLE_SPEC.md`, `docs/features/companion.md`,
      `docs/features/boop-ios.md`, the feature-index row, a dated roadmap milestone.
- [ ] Shipped: merged, deploy green, the production table showing the backfilled rows (count only), the app installed
      on the phone and walked through; switch off in production.
- [ ] **Phase review** (skill §6): before / after table from the free suite, the exact switch-on list.

### Tasks (3.3)

1. Changeset: `knowledge_fact_revision` + backfill; recording in the two writers; forget coverage; recording ITs.
2. `FactHistoryService`; API fields behind the switch; contract + `openapi` re-sync on iOS.
3. `read_fact_history` tool (tool parity rules) + „Nemrég változott” lines; visibility tests (forgotten, other user).
4. iOS: wire types, `TudasShelves` (ended shelf), `TudasFactPage` („Korábban”), fixtures, tests, simulator walk.
5. Eval family `history`, metrics, row `phase-3`; docs; gates; review; merge; install; tracker.
6. Phase-3 review + switch-on request.

---

## Amire most adsz engedélyt (3. szakasz)

1. **Beolvasztás a fő ágba és kikapcsolt kód élesítése** — mindhárom szelet után, kérdés nélkül; a kapcsolók élesben
   kikapcsolva maradnak, Atlas ettől nem változik.
2. **Adatbázis-bővítés (additív):** egy kis nyilvántartó tábla arról, mit dolgozott fel utoljára a háttér (szöveg
   nélkül), egy új üres oszlop a napi összefoglalókon, és egy új tábla a tények korábbi megfogalmazásainak. Meglévő
   adat nem változik; visszaállítás: a táblák és az oszlop eldobása.
3. **Egy éles adatművelet (3.3):** a már elfogadott javítások korábbi szövege (ma egy-két sor) átmásolódik az új
   előzmény-táblába. Csak beszúrás, semmi meglévő nem módosul; visszaállítás: a beszúrt sorok törlése.
4. **Egy dolog kapcsoló nélkül (3.3):** az élesítéstől kezdve, ha javítasz vagy átírsz egy tényt, Atlas megőrzi a
   korábbi megfogalmazást is (eddig eldobta). Amíg a kapcsoló ki van kapcsolva, ezt semmi nem mutatja és a modell sem
   kapja meg; a „Felejtsd el” ezt is törli.
5. **Pénz:** fizetős mérés ebben a szakaszban nincs (a harmadik a program végén jön). Működés közben a kép felépítése
   nem hív modellt, a válaszok rövidebb háttérrel mennek; éjszakánként legfeljebb öt összefoglaló újraírása az olcsó
   modellel, a heti összevonás pedig csak akkor kérdez, ha változott valami — összességében nem drágább, mint ma.
6. **iPhone (a mellékelt szimulátoros minta szerint, új képernyő nélkül):** a tény lapján egy „Korábban” rész a
   régebbi változatokkal, és a „Mit tud rólam Atlas” oldalon egy „Már nem érvényes” sor a lezárult tényeknek. A
   mostani kinézetben készül; az oldal későbbi Porcelán-átépítése viszi tovább.
7. **Nem kérek most:** a három kapcsoló éles bekapcsolását — azt a szakasz végén, az előtte-utána méréssel és pontos
   listával kérem.
