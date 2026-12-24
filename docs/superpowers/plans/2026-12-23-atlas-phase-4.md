# Atlas memória — Phase 4 „Kontextus-intelligencia” Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, house rule), one slice per fresh
> `/atlas-memoria` session (4.1 is built in the plan session). Slices are planned to task + interface level; each
> session re-verifies the anchors first (skill §2) and adds TDD steps as it goes. Steps use checkbox (`- [ ]`) syntax.

**Goal:** every question gets the memories it needs and nothing else: a bounded, ranked context instead of „everything
that fits”; „múlt héten” means last week; a sensitive memory comes up only when the question is about it; the first
question after a pause is not slower than the next one.

**Architecture:** one code-built `ContextPlan` per turn decides, before retrieval, how deep to recall (none / normal /
wide), which dates the question names, whether it asks about now or the past, and which sensitive areas it opens. The
same plan bounds the whole personal context with one total and a fixed trimming order, removes repeats across blocks
and records what was supplied (ids and sizes, no text). No model call is added to the chat path. Every behaviour is a
new `mezo.companion.atlas.*` switch, off in production.

**Tech Stack:** Spring Boot / Java 21, Postgres + pgvector, Liquibase, JUnit + AssertJ + Testcontainers, Spring AI
(production chat model: Claude; embeddings: `text-embedding-3-small`, 768). iOS untouched, no visible screen change.

**Owner OK 2026-12-23:** „Igen, mehet” (decision #314).

**Spec:** this document (phase spec + plan in one, `atlas-memoria` skill §1.3). Inputs: brief
`docs/atlas-memory/inputs/atlas-feladat.md` §9–§12; audit C06, C14, C17, C19; research rows R24–R29
(`docs/atlas-memory/MEMORY_RESEARCH_SYNTHESIS.md`); `MEMORY_IMPLEMENTATION_PROGRESS.md`; production measurements below.

## What production shows (2026-12-23, counts and sizes only)

| Measured | Value | Consequence |
|---|---|---|
| Recalled memories per chat question | 21 on average, up to 54; 2 500–39 000 characters of a 19 000–61 000 character prompt. A 29-character message got 41 | the recall block, not the facts, is the largest and least controlled part |
| Which of them the answer used (25 answers with a finished attribution, 64 used memories) | by rank: first 10 → 43 (67 %), first 15 → 52 (81 %), first 20 → 58 (91 %), first 25 → 61; retrieval rank above 30 → 0 | a deep tail costs money and attention and is almost never used |
| Longest conversation | 31 messages, ≈ 20 000 characters; the daily conversation carries only today's turns | the 80-message / 100 000-character window has never been reached: compaction has no user today |
| Lexical retriever timeouts | 33 of 33 runs (12-04…10) → 6 of 101 since 2026-12-11 12:00 | `mezo-r36n9.393` is essentially fixed; it is no longer the speed problem |
| Recall time | retrievers 20–170 ms; the question's embedding call 186 ms (p50) within 30 s of the previous one, **1 693 ms after an idle gap over 5 minutes** | the wait is the first call after idle, not the database |
| Query rewrite | 7 of 49 chat runs, ≈ 2 s each; the Hungarian article „az” alone triggers it | an avoidable 2 s |
| Labels | sensitivity / topic on 1 of 93 facts; `memory_item` has no sensitivity column, topics on 20 of 322 items | a read gate without labelling first would gate nothing |

Limits of the evidence: 25 answers, judged by a cheap model after the fact; one user. The design therefore keeps the
deep recall for questions that ask broadly and keeps the search tool for the rest.

## Intent, goals, non-goals

- **Goals:** a bounded total context with a recorded manifest (4.1); dates, now-versus-past, sensitivity and topic
  understood before retrieval (4.2); no idle penalty, retrieval that stays fast with years of data, thresholds tuned on
  real vectors (4.4, 4.5).
- **Non-goals:** conversation compaction (deferred, see 4.3); an LLM reranker on the chat path; memory-quality alerts
  (5.1); legacy store retirement (5.2); project memory (`d-2026-12-14-nincs-projekt-memoria`); any new screen.
- **Anti-goals:** a memory he asks about that no longer surfaces; Atlas forgetting an injury or allergy when it advises
  on training or food; a wrong date guess silently hiding the right memory; an unstable prompt prefix (cache loss); a
  switch on in production without his named OK; production rows in tests or docs.

## Approaches considered (phase level)

| Approach | What | Trade-off | Pick |
|---|---|---|---|
| A. A code-built plan per turn | Word lists and date rules (HU/EN) set depth, date window, tense and open areas; one total budget with a fixed trimming order | Testable for free, no added wait or cost, cache-stable. Misses unusual wording — covered by soft fallbacks and the search tool | **Chosen** |
| B. A cheap model classifies each question | One extra call returns intent, dates, areas | Understands more wordings; adds ≈ 0.7–1.4 s to every question (the live `chat_fast_path` classify time) and cannot be measured in the free suite | Rejected; revisit if the misses in A prove common |
| C. Only lower the existing cap | `chat-max-tokens` 12 000 → 6 000 | One line; but the wide questions lose exactly what they need, and nothing bounds the total or removes repeats | Rejected |

## Prior art (researcher, 2026-12-23 — filtered)

- **OpenAI prompt caching** (<https://developers.openai.com/api/docs/guides/prompt-caching>): a cache hit needs an
  exactly matching prefix. *Adopted:* the budget trims only the volatile tail; the stable half never depends on the
  question. Production runs Claude with system + tools caching; the same rule holds.
- **LongMemEval** (<https://arxiv.org/html/2410.10813v2>, 2024): turning a time question into a date range raised recall
  on temporal questions by 11.3 % (turn level); with a weak extractor it got worse. *Adapted:* dates resolved in code,
  a hard window only for an explicit range, with an unfiltered fallback when it returns little.
- **Zep / Graphiti** (<https://arxiv.org/pdf/2501.13956>, vendor-reported): validity intervals, current questions read
  open facts. *Already ours* (1.2, 3.3); *adopted:* now-versus-past as a ranking signal, not a filter.
- **CIMemories** (<https://arxiv.org/html/2511.14937v1>): models disclosed memory inappropriately in 14.8–69.1 % of
  cases, and privacy prompting traded completeness instead of judging better. *Adopted:* the gate is code, before the prompt; both
  directions are tested (leak and missed need).
- **OpenAI / Anthropic compaction** (<https://developers.openai.com/api/docs/guides/compaction>,
  <https://platform.claude.com/docs/en/build-with-claude/compaction>): *kept for later* — if 4.3 is ever built: own
  summariser, rare trigger, last turns verbatim, rebuilt from raw turns.
- **pgvector** (<https://github.com/pgvector/pgvector>): exact search is fine at hundreds to thousands of rows. *Adopted:* no
  index tuning before `EXPLAIN` asks for it. *Trap:* pgvector 1.0.0 turns HNSW iterative scan on by default.
- **Reranker** (<https://github.com/dnotitia/akb/blob/main/docs/guides/evaluating-retrieval-claims.md>, one project,
  not reproducible): 98.4 % without, 97.8 % with. *Adopted:* no reranker on the chat path.
- **Not found:** a published budget / priority algorithm, any Hungarian relative-date evidence, product documentation
  of per-question sensitivity gating. Those parts are our own design, measured by our own families.

## Codebase terrain (investigator, 2026-12-23 — filtered; re-verify anchors per slice)

Paths relative to `backend/src/main/java/io/mrkuhne/mezo/feature/companion/`.

- **Assembly:** `service/ChatService.java:741 routeAndAssemble` (both turn paths) → `:855 stableContext` (picture +
  [Karakter], the cached prefix) and `conversationContext` (header, day block, personal background, action cards,
  recall, picture detail, people, conversation-memory blocks). The planner (`ConversationTurnService.prepare`, up to 6
  rounds) gets the same with each memory trimmed to 400 characters (`PlannerContext`).
- **Caps today:** recall `memory-platform.serving.chat-max-tokens` 12 000 (× 3 characters), 60 candidates, 600
  characters per item, quotas chat .40 / days .25 / own .20 / periods .15 (owner, 2026-12-11, `mezo-r36n9.379`:
  „Kb. 45 emlék, ~50 Ft”); picture 6 000 + 2 500; dossier 1 800; history 80 messages / 100 000 characters; tool
  digests 40 000; day block, baseline and action cards have none. Nothing bounds the sum.
- **Dedupe today:** picture versus background / dossier (`UserModelComposer`); near-duplicates inside recall
  (`MemoryContextSelector`). Nothing across recall, history, day block, people and tool results.
- **Evidence recorded:** `memory_retrieval_run / _result` (platform memories, 30 days) and
  `ai_message.recalled_memories` (with `used`). Not recorded: picture, background, day block, people, sizes.
- **Query:** `memory/service/MemoryQueryAnalyzer.java` — ISO dates only; a fixed small-talk list; `REFERENTIAL_MARKERS`
  contains „az” and „o”. `MemoryRequest` has no range, tense or area. `MemoryCandidateFusion` — temporal boost .004
  only with a range, no topic term. A hard date window exists only for REFLECTION. Reusable: `usermodel/UserModelDomains`,
  `service/PastRecall`, `FactHistoryService`.
- **Labels:** `StructuredFactGate.sensitivity` only raises (`none < relationship < health < special`); read by
  `AutoLearnPolicy` and the candidate merge alone. `MemoryEmbeddingWriter:415` writes empty topics.
- **Speed:** `MemoryContextService.retrieveCandidates` embeds first (6 s cap), then fans out (200 ms + 2 s queue).
  `GraphTraversalService:67 seedsFor` loads every active node. `LlmMemoryReranker`: off, and its 200 ms limit could
  never hold a model call.
- **Fallback trap:** `ChatMemoryContextAdapter.legacy` (all retrievers failed) injects the full fact dump and the graph
  block: any total budget must cover it.
- **Eval:** `memory/eval/atlas/`; `sensitiveExposure` is 1.00 and waits for 4.2; sizes are informational; the `temporal`
  family tests currentness, not date questions; free embeddings are hash-based (no real similarity) until 4.5.
- **`PlannerContext` parses the recall header, the item lines and the fence marker:** a rendering change must keep it working.

---

## Slice 4.1 — Egységes keret (`mezo-r36n9.485.12`)

Switch `context-budget` (`MEZO_ATLAS_CONTEXT_BUDGET`).

### Design

- **`ContextPlan`** (new package `context/`, pure code) — `depth` ∈ NONE · NORMAL · WIDE:
  - NONE: the existing small-talk verdict (greeting, thanks).
  - WIDE: the question asks broadly or about the past — `PastRecall`, summary words („foglald össze”, „mit tudsz rólam”,
    „what do you know about me”), a period word („hónap”, „idén”, „last month”), or the deep mode.
  - NORMAL: everything else.
- **Recall by depth:** WIDE keeps today's cap (12 000 tokens, up to ≈ 45 memories, 600 characters each). NORMAL: at
  most **20** memories, the first **8** in full (600 characters), the rest as a short line (≤ 220 characters); quotas
  apply to the smaller budget. A pinned memory and a conflict pair are never shortened apart from each other. What does
  not fit stays reachable through `search_personal_memory`, and the block says so in one line.
- **One total:** `context-budget.personal-chars` 28 000 (NORMAL) / 48 000 (WIDE) for everything personal (picture,
  dossier, background, day block, recall, detail, people), and `context-budget.total-chars` 120 000 for the whole
  request without tool schemas. Trimming order over budget: graph lines → picture detail → recall tail → older tool
  digests → older history. **Never trimmed:** voice and rules, what he said about himself, forget / remember / pause
  notes, the day block, the current question, the last 10 messages. Over budget with only those → WARN, kept.
- **The stable half does not depend on the question** (cache): the plan only touches the volatile half and history.
- **Cross-block repeats:** a recalled chat turn that is still in the history window; a daily summary of a day the
  history already carries; a recalled line whose text the picture or the people block already says (the 3.1 clause +
  word-order rule, never bag-of-words); a tool result repeating a recalled item by id. The block with the more
  authoritative origin survives (said > confirmed > observed > recalled).
- **The legacy fallback** goes through the same budget.
- **Manifest:** `ai_message.context_manifest jsonb` (additive, nullable): depth, per block characters / items /
  dropped, and the ids with content hashes of the supplied facts and memories. **No text.** Forgetting removes the ids
  of the forgotten rows. Written with the answer row; a failure to write never fails the turn.
- **Order inside the slice:** no change to block order or wording beyond the short lines.

### Kész, ha… (4.1)

- [ ] Eval row `context-budget` (= `phase-3` + the switch); new families `depth` (small talk, a narrow question over a
      large history, a wide question) and `crossBlock` (the same thing in history, recall, picture, people), HU + EN:
      - `narrowPromptCharsP50` ≥ 30 % lower than the same probes in row `phase-3`;
      - `narrowReach` ≥ 0.95 — the memory a narrow question needs is still in the prompt; `wideReach` not lower than
        `phase-3`; `crossBlockRepeatRate` 0; `mustKeepReach` 1.00;
      - `budgetOverruns` 0: no probe exceeds the total except the logged never-trimmed case (own unit test);
      - every earlier directional metric in every row unchanged or better.
- [ ] Replay on production ids and ranks (read-only SQL, counts only): the NORMAL rule keeps ≥ 90 % of the memories that
      answers actually used; the number is in the log.
- [ ] The stable prefix is byte-equal across two different questions; `PlannerContext` trimming still works on the new lines.
- [ ] Manifest: written on sync and stream answers, no text in it (test scans it for the fixtures' sentences), ids of a
      forgotten fact removed, absent with the switch off.
- [ ] Switch off → prompt byte-identical (all-off and `phase-3` rows, an `…OffIT`).
- [ ] Gates: focused ITs + `ArchitectureTest`, the **full backend suite**, all eval rows, `AtlasMemoryIsolationAllOnIT`
      with the new switch, `gen-codemap`, `cheap-gates.sh`, `lint-docs` 0 / 0; fresh review (most capable model).
- [ ] Docs: `MEMORY_CONTEXT_ENGINEERING.md` (§Budget rewritten, the stale [Összefüggések] row fixed),
      `MEMORY_DATA_MODEL.md` (manifest), `docs/features/companion.md`, roadmap, progress log.
- [ ] Shipped: merged, `deploy` green, pod on the release, switch **off** in production.

### Tasks (4.1)

1. `AtlasMemoryProperties.contextBudget` + the budget record (every positional `new AtlasMemoryProperties(`), `application.yml`.
2. `ContextPlan` depth rules, unit-tested first (HU/EN phrases, false friends).
3. Depth-aware selection and short lines in `MemoryContextSelector` / `MemoryContextRenderer`; `PlannerContext` test.
4. `ContextBudget` (total, order, never-trimmed), wired into `ChatService` for answerer, planner and fallback.
5. Cross-block repeats.
6. Changeset + manifest writer + forget coverage.
7. Eval families, metrics, row, baseline; production replay query; docs; gates; review; merge; tracker.

---

## Slice 4.2 — Szándék, dátum, érzékenység (`mezo-r36n9.485.13`)

Switches `query-intent` (`MEZO_ATLAS_QUERY_INTENT`) and `sensitivity-gate` (`MEZO_ATLAS_SENSITIVITY_GATE`).

### Design

- **Dates in code** (`RelativeDates`, HU + EN, owner's today): tegnap / tegnapelőtt / ma, múlt / előző / ezen a héten,
  múlt hónapban, N napja / hete / hónapja, weekday names („kedden” = the last one), month names („márciusban” = the
  last March), „nyáron”, „idén”, „tavaly”, ISO and „12. 14.” dates; yesterday, last week / month, N days ago, in March.
  An **explicit** range → hard window widened by one day each side on dated episodic memories; fewer than 3 hits → the
  unfiltered result with the window as a boost. A **vague** one („mostanában”, „a napokban”) → boost only. Never
  applied to timeless facts.
- **Now or past:** past cues → historical (replaced facts through `FactHistoryService`, old turns allowed and labelled
  with their date); otherwise current: a raw old turn that states a replaced or corrected value is ranked last and
  labelled „akkor igaz volt”.
- **Rewrite only when needed:** „az” and „ő” stop being triggers by themselves; the article is told apart from the pronoun.
- **Topic boost:** same topic as the question's → a small fusion term, never a filter.
- **Labels first:** `memory_item.sensitivity` (additive, nullable). New items are labelled in the existing durable
  after-write job by the cheap model; code only raises (the `StructuredFactGate` rule). A one-off backfill labels the
  items (≈ 322) and the unlabelled facts (≈ 92): only empty label fields are filled, no text changes. Unlabelled is
  treated by the code floor alone, never as „none”.
- **The gate, in code, before the prompt:**

  | Label | Comes up when |
  |---|---|
  | none (training, food, sleep, weight, routines) | always |
  | `health` (illness, medication, injury, allergy, state of mind) | the question is about health, training, food or sleep, or names it |
  | `relationship` | the question names the person, a relation or feelings / family life |
  | `special` (belief, politics, orientation, intimacy) | the question names that very subject |

  An injury, allergy or medication is **always** available to training, food and health advice. An area he opened stays
  open for the rest of that conversation. Atlas's own measured observations (sleep, heart rate, load) carry category
  `health` but are not sensitive.
- **Everywhere the same:** recall, picture (a gated fact leaves the stable prefix and rides in the question's detail when
  its area is open), dossier, people block, `search_personal_memory` and record tools (the tool's own query can open an area).
  Messages Atlas starts itself (morning brief, notifications) never carry `relationship` or `special`; the weekly memoir does,
  since it is his own diary page.

### Kész, ha… (4.2)

- [x] Row `query-intent` and row `phase-4` (+ `sensitivity-gate`), new families `dates` (≥ 24 HU/EN phrases on a fixed
      clock, week / month / year edges), `tense`, `sensitiveEpisodic`, `sensitiveNeeded`:
      - `dateReach` ≥ 0.95 and `dateWrongPeriod` 0 for explicit ranges; a sparse window falls back (own probe);
      - `historyObsoleteAsCurrent` 0, `historicalReach` 1.00;
      - `sensitiveExposure` 1.00 → **≤ 0.05** in unrelated answers, facts and episodes;
      - `sensitiveNeededReach` = 1.00 (injury / allergy / medication in training and food questions; the person when asked);
      - every earlier metric in every row unchanged or better (one exception, the rule itself: `profileReach` 0.983, see the log).
- [x] Label quality on an invented HU/EN set of ≥ 60 lines through the code floor: 0 `special` or `relationship` line left `none`.
- [x] Backfill: idempotent, fills only empty fields, a forgotten / hidden row is skipped, paused learning respected;
      counts before / after in the log; rollback script tried on a test database.
- [x] Proactive consumers: one rendering test each for the `relationship` / `special` rule.
- [x] Switches off → byte-identical. Gates, docs (`MEMORY_SECURITY_AND_PRIVACY.md`, `MEMORY_CONTEXT_ENGINEERING.md`,
      `MEMORY_DATA_MODEL.md`, `companion.md`), review and shipping as in 4.1, both switches off in production.

### Tasks (4.2)

1. `RelativeDates` + tense cues into `ContextPlan` (table-driven tests first); `MemoryRequest` carries window, tense, areas.
2. Window / boost / fallback in the queries and `MemoryCandidateFusion`; rewrite trigger fix; topic term.
3. Changeset; labeller in the durable job + code floor; the backfill job (off until its named run).
4. The gate in recall, picture, dossier, people, tools, proactive consumers.
5. Eval families, rows; docs; gates; review; merge; the backfill run; tracker.

---

## Slice 4.3 — Tömörítés (`mezo-r36n9.485.14`): deferred

The longest conversation so far is 31 messages of an 80-message window, and the daily conversation restarts each day.
Building a summariser now adds one more copy of personal text that every forget must reach, for a case that does not
occur. **Deferred with a trigger:** slice 5.1 reports when any conversation passes **60 messages or 70 000 characters**;
then 4.3 is planned. Until then 4.1 makes the window's edge honest: the header says that older messages exist and the
history tool reads them. The issue stays open, unblocked from the chain, with this note.

---

## Slice 4.4 — Gyorsítás (`mezo-r36n9.485.15`, `.485.19`, closes `mezo-r36n9.393`)

Switch `fast-recall` (`MEZO_ATLAS_FAST_RECALL`).

### Design

- **No idle penalty:** find the cause first (connection setup or provider side: timing of a cold and a warm call), then
  keep the embedding connection warm — reuse with keep-alive, and a connection warm-up when he opens the chat (at most one per
  minute per user, no personal text in it).
- **Do not wait twice:** the question's embedding starts at once, in parallel with the picture, day block and people read.
- **Scale:** `EXPLAIN` on the 5 000-conversation set (`-Datlas.scale=true`), then the smallest fix for what it shows
  (visibility check after the top hits, owner-first access, `GraphTraversalService.seedsFor` in SQL).
- **Ablation, free suite:** graph expansion on / off. No measurable gain → it leaves the chat recall.
- **Reranker:** `LlmMemoryReranker` stays off and is removed from the chat path's options (the reason is in the log).

### Kész, ha… (4.4)

- [ ] Cause of the idle delay written down with timings (done 2026-12-24, the production number is open); on production, embedding p50 after an idle gap over 5 minutes
      ≤ 500 ms (from 1 693) once the switch is on — measured at the phase review.
- [x] Scale check: p50 ≤ 500 ms and p95 ≤ 1 200 ms at 5 000 conversations (from 2.1 s / 5.0 s), same results as before.
- [x] Lexical timeouts re-measured; `mezo-r36n9.393` closed with the number.
- [x] Graph ablation table in `MEMORY_EVALUATION_BASELINE.md` with the decision.
- [x] Every eval metric in every row unchanged or better; gates, docs, review, shipping as in 4.1.

---

## Slice 4.5 — Küszöbök valódi vektorokon (`mezo-r36n9.485.22`) + phase review

- Record the real embedding vectors of the invented scenario texts once (embedding calls only, ≈ 0.01 USD, no chat
  model), commit them as a fixture, replay them in the free suite.
- Tune `decision-ambiguous-similarity` and `forget-veto-similarity` from them; a mislabelled / unlabelled variant per
  decision family; re-check the 4.1 depth numbers on real similarity.
- **Kész, ha…** the acceptance of `.485.22`, plus: a false forget veto on unrelated pairs = 0; the new thresholds ship
  behind configuration with today's values in production until the phase review.
- **Done 2026-12-24**; numbers and deviations in the progress log. The conflict guard and the near threshold came with it.
- **Phase review** (skill §6): before / after table, live numbers of used memories, the exact switch-on list.

---

## Order and size

4.1 → 4.2 → 4.4 → 4.5. 4.2 uses the plan object of 4.1; 4.5 is last so it can re-check the whole phase.
Left where they are (`.24`, `.25`, `.26`, `.28`, `.30`, `.33`): own issues, not part of this phase.

## Amire most adsz engedélyt (4. szakasz)

1. **Beolvasztás a fő ágba és kikapcsolt kód élesítése** mind a négy szelet után, kérdés nélkül. A kapcsolók élesben
   kikapcsolva maradnak, Atlas addig nem változik.
2. **A 2026-12-11-i döntésed módosítása:** a „kb. 45 emlék minden kérdéshez” helyett átlagos kérdésnél legfeljebb 20,
   átfogó vagy múltra vonatkozó kérdésnél továbbra is kb. 45.
3. **Az érzékeny témák szabálya** a 4.2 táblázata szerint.
4. **Adatbázis-bővítés (additív):** egy új üres mező a válaszokon (mit kapott a modell: azonosítók és méretek, szöveg
   nélkül) és egy az emlékeken (érzékenység). Visszaállítás: a mezők eldobása.
5. **Egy éles adatművelet (4.2):** a meglévő emlékek (kb. 322) és tények (kb. 92) érzékenységi és témacímkét kapnak;
   csak üres címkemező töltődik, szöveg nem változik. Az olcsó modell olvassa végig őket egyszer. Visszaállítás: a
   most kitöltött címkék törlése.
6. **Pénz:** a címkézés egyszeri, legfeljebb 0,50 dollár (kemény korlát); a valódi hasonlósági adatok felvétele
   legfeljebb 0,10 dollár. Nagy fizetős mérés ebben a szakaszban nincs (a harmadik a program végén jön).
7. **A hosszú beszélgetések tömörítésének elhalasztása** (4.3), amíg egy beszélgetés el nem éri a 60 üzenetet.
8. **Nem kérek most:** a kapcsolók éles bekapcsolását. Azt a szakasz végén kérem, mérésekkel és pontos listával.
