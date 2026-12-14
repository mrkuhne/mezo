# Recon B — Memory WRITE pipeline, knowledge building, consolidation, temporal handling

Revision b13456981, worktree `mystifying-wilson-1bddbd`. Paths are repo-relative to `backend/src/main/java/io/mrkuhne/mezo/` ("J/") unless they start with `backend/` or `k8s/`. READ-ONLY audit; nothing was run.

Classification vocabulary: IMPLEMENTED / PARTIAL / IMPLICIT / IMPLEMENTED-BUT-UNUSED / PLANNED / NOT IMPLEMENTED / UNVERIFIED.

## 0. Config reality: yml default vs production

Production overrides live in `k8s/backend/deployment.yaml` (env). Anything not listed there runs on its `application.yml` default.

| Switch | application.yml default | Prod (deployment.yaml) | Effect on write pipeline |
|---|---|---|---|
| `mezo.feature.companion.enabled` | `true` (yml ~l.391) | `true` (`MEZO_FEATURE_COMPANION_ENABLED`, deployment.yaml:148) | all beans below exist |
| `mezo.companion.extraction.enabled` | `true`, `max-candidates-per-turn: 3` (yml:1167-1172) | not overridden | post-turn fact + person-fact listeners exist |
| `mezo.feature.people.enabled` | `true` (yml:478) | not overridden | person facts, mention listener, nightly person extraction |
| `mezo.feature.knowledge-graph.enabled` | `true` (yml:470) | not overridden | graph promotion/maintenance/profile/quarterly |
| `mezo.companion.reflection.enabled` | `true` (yml:~1222) | not overridden | text signals, nightly reflection, hypotheses, knowledge re-check |
| `mezo.companion.embedding.embed-chat-turns` | `true` (yml:1186) | not overridden | chat-turn vectors |
| `mezo.companion.llm.provider` | `gemini` (yml:942) | `openai` (`MEZO_COMPANION_LLM_PROVIDER`, deployment.yaml:123) | chat tier `gpt-6-luna`, smart tier `gpt-6.1-terra` (yml:~962-963) |
| `mezo.companion.memory-platform.serving-mode` | `SHADOW` (yml:1284) | `NEW` (deployment.yaml:146-147) | read-side only; see section 8 |
| `...memory-platform.reembedding.enabled` | `false` (yml:1304) | `true`, hourly, batch 150 (deployment.yaml:178-183) | vector self-heal job exists in prod only |
| embedding provider/model | Gemini `gemini-embedding-001` | OpenAI `text-embedding-3-small`, version `openai-text-embedding-3-small-768-v1` (deployment.yaml:170-177) | 768-dim vectors |
| `mezo.companion.actions.enabled` (chat action cards) | `false` (yml ~1055) | `MEZO_COMPANION_ACTIONS_ENABLED` set (deployment.yaml:204; value not read here) | UNVERIFIED value; action types list contains no "save fact" card (yml `types:`) |
| feature-model overrides | none for `companion_fact_extract`, `companion_person_fact_extract`, `companion_daily_summary`, `companion_consolidation`, `companion_graph`, `companion_reflection`, `people_extraction` | `companion_fact_merge` -> gpt-6-luna (yml, `feature-models`); `companion_profile` -> gpt-6.1-terra; `companion_hypothesis` -> gpt-6.2-sol | extraction/summaries run on the plain chat tier (gpt-6-luna) with `reasoning-effort.chat: high` (yml ~1040) unless a feature-level override exists (only `meal_draft`, `chat_fast_path`, `companion_fact_merge` have one) |

Model routing code: `J/feature/companion/llm/LlmModelRouter.java:60-99` (call-kind > budget degrade > FAST mode > feature-models > tier default; effort: feature override > tier).

Cron table (yml, owner zone): daily-summary 02:20 (`mezo.companion.summary.cron`), patterns 02:40, graph maintenance 03:20, feedback learning 03:10, reflection 03:40, weekly consolidation Mon 03:30, profile Mon 03:45, monthly consolidation 1st 03:50, quarterly 04:00 on 1 Jan/Apr/Jul/Oct, fact merge Mon 07:30 (`mezo.companion.fact-merge.cron`), knowledge re-check 09:20 on 1 Jan/Apr/Jul/Oct (`reflection.recheck-cron`). `feed-job`, `setup-check-job`, `weekly-suggestion-job`, `experiment-job`, `challenge-job` are `enabled: false` (yml techcore.cron block) and are not part of the learning path.

## 1. Headline findings (for the audit)

1. The only chat-time LLM extractor of facts about the user is `FactExtractionService`. It is **candidate-only**: it never writes `knowledge_fact`. A human accept/refine in the inbox is required (`FactCandidateService.decide`). This is the main protection against storing hallucinated or assistant-originated "facts" (plus a prompt instruction). IMPLEMENTED.
2. Facts about **third parties** follow a different, **no-confirmation** path: `PersonFactExtractionService` writes directly active `person_fact` rows, grounded by code to exactly one known person, with undo. IMPLEMENTED.
3. There is **no temporal model for user facts in practice**. `knowledge_fact.valid_from/valid_to/conflicts_with` and `memory_item.valid_*/state=superseded/superseded_by` exist and are consulted by SQL, but no Java writer ever sets `valid_from`, `valid_to`, or `conflicts_with` for `knowledge_fact` (grep: only `character` claims and `proactive` predictions set validFrom/To on their own tables). IMPLEMENTED BUT UNUSED. Supersession of a user fact happens in exactly two places: drift-confirm (`PatternService:198-209`) and merge (`FactMergeService`, `FactCandidateService:128-137`).
4. **No contradiction detection between two stored facts.** The merge judge is explicitly told not to group facts that "say something different" (`FactMergeJudge.java:44`). Only a quarterly, pattern-owned re-check can propose a replacement (`KnowledgeRecheckService`).
5. **No "remember this" intent detection.** Only the negative intent (`ForgetIntent`, deterministic Hungarian regex) exists. An explicit "jegyezd meg X" flows through the same extractor as everything else.
6. Memory duality: in production (`serving-mode=NEW`) the chat read path uses the new `memory_item`/`memory_vector` platform, but the conversation path *also* injects the full legacy facts-always block (`ChatService.stableContext` at `J/feature/companion/service/ChatService.java:834`) — the facts are never retrieved by embedding, only by lexical/trigram SQL (`KnowledgeFactRetrievalQuery`) and in bulk (cap 200). Writes still go to BOTH `memory_embedding` (legacy) and, via an event, `memory_item`/`memory_vector` (new).
7. The "profile" (`ProfileAssembler`, singleton INSIGHT graph node "Rólad tanultam") is a **communication-style profile built from feedback rollups, reviewed decisions and graph titles** — NOT a biographical/identity profile. Biographical state is only the flat list of `knowledge_fact` rows (+ an on-read generated "portrait" view).
8. Chat-turn vectors embed the **assistant text too** (`"Felhasználó: ..." + "\nMezo: " + assistant`), so assistant statements become recallable "past conversation" memory (`J/feature/companion/embedding/MemoryEmbeddingWriter.java:126`). Fact extraction, mention detection, chat-day text signals and the nightly person extractor use the user role only (or instruct the model to).

## 2. Mermaid: the actual write pipeline

```mermaid
sequenceDiagram
    autonumber
    participant U as User
    participant CS as ChatService (sync tx)
    participant EV as Spring event ChatTurnCompleted
    participant FX as FactExtractionListener (@Async, AFTER_COMMIT)
    participant PX as PersonFactExtractionListener (@Async, AFTER_COMMIT)
    participant TE as TurnEmbeddingListener (@Async, AFTER_COMMIT)
    participant MN as ChatMentionListener (@Async, AFTER_COMMIT)
    participant LLM as CompanionLlm (chat tier gpt-6-luna)
    participant DB as Postgres
    participant PR as MemoryProjectionListener (AFTER_COMMIT, sync in publisher thread)
    participant GP as GraphPromotionListener (@Async, AFTER_COMMIT)
    participant UI as Inbox (user, later)

    U->>CS: message
    CS->>CS: answer (sync, tools, advisors)  %% answer is persisted BEFORE any learning
    CS->>DB: persist assistant row + commit
    CS-->>EV: publishEvent(ChatTurnCompleted(userContent, assistantContent, extractionBlocked, learningPaused))
    CS-->>U: response returned (learning has NOT run yet)
    EV-->>FX: skip if learningPaused / extractionBlocked
    FX->>LLM: EXTRACTION_PROMPT + "Felhasználó: u\nBoop: a"  (async, after response)
    LLM-->>FX: JSON [{fact,category,owner}]
    FX->>DB: MessageExtractionGate FOR SHARE + dedupe + veto + person-name filter, then learned_fact (undecided, max 3)
    Note over FX,DB: exact-text hit on a confirmed fact => reinforcement_count++ (no new row)
    EV-->>PX: same gates
    PX->>LLM: SZEMÉLYTÉNY prompt (+ known-person list)
    PX->>DB: PersonFactService.capture -> person_fact ACTIVE (no confirmation; volatile kind supersedes)
    EV-->>TE: same gates
    TE->>LLM: embeddings API (OpenAI text-embedding-3-small, 768d)
    TE->>DB: memory_embedding (legacy) ; publish MemoryProjectionEvent.Upsert
    DB-->>PR: after commit
    PR->>DB: memory_item (+chunks) + memory_vector (REQUIRES_NEW; salience const 0.5)
    EV-->>MN: deterministic name/alias match on USER text only -> mention row (no LLM)
    UI->>DB: accept / refine / reject / snooze(14d)
    DB-->>GP: KnowledgeFactPromotedEvent after accept
    GP->>LLM: [graph-edge-structurer] (cheap) -> PREFERENCE node + typed edges
    Note over DB: NIGHTLY (@Scheduled): daily summary 02:20 -> patterns 02:40 -> graph 03:20 (decay, reconcile, life events, person extraction) -> reflection 03:40 (signals, evaluate, hypotheses) -> weekly rung Mon 03:30 -> profile Mon 03:45 -> monthly rung 1st 03:50 -> quarterly 04:00 -> fact merge Mon 07:30 -> re-check quarterly 09:20
```

Sync/async summary: the user-visible answer is fully produced and committed before any learning starts. Every learner is `@Async` + `@TransactionalEventListener(AFTER_COMMIT)` and swallows exceptions (`FactExtractionListener.java:29-44`). In tests/rolled-back transactions the event never fires (`ChatTurnCompleted.java:6-10`). `MemoryProjectionListener` is AFTER_COMMIT but NOT `@Async` (`J/feature/companion/memory/service/MemoryProjectionListener.java:18-37`); it runs on whatever thread committed (usually already an async/nightly thread).

## 3. Stage-by-stage matrix (chat turn path unless noted)

| Stage | Exists? | Where (file:line) | Sync/async | LLM vs rules | Notes |
|---|---|---|---|---|---|
| Input ingestion | IMPLEMENTED | `ChatService.java:404` (streamed), `:606` (sync) publish `ChatTurnCompleted` | event after persist | rules | payload carries both user and assistant text (`ChatTurnCompleted.java:17-19`) |
| Gating: learning pause | IMPLEMENTED | `turnPaused` `ChatService.java:203`; checked in every listener (`FactExtractionListener.java:32`) | decided once at publish | rules | "Most ne tanulj", mezo-rrjxe; a paused turn is never learned later (nightly sweeps re-check, e.g. `MemoryEmbeddingWriter.java:105-113`) |
| Gating: forget intent | IMPLEMENTED | `ForgetIntent.java:19-47`; flag `extractionBlocked` | pre-LLM | rules (Hungarian regex only) | only negative intent ("ne jegyezd meg", "felejtsd el ezt", "ne tárold"); race closed by `MessageExtractionGate` FOR SHARE (`MessageExtractionGate.java:27-30`) |
| Gating: "is this worth extracting?" | NOT IMPLEMENTED | — | — | — | every non-blocked turn triggers an LLM call; no length/novelty/heuristic pre-filter |
| Validation of LLM output | IMPLEMENTED | `FactExtractionService.parse` `:186-198`; category whitelist `:104`; blank filter `:103` | after LLM | rules | first `[`..last `]` substring; broken JSON => zero candidates |
| LLM invocation (fact) | IMPLEMENTED | `FactExtractionService.java:94-96` `companionLlm.complete(...)` ctx `companion_fact_extract` | async, after response | LLM, chat tier | prod: gpt-6-luna, effort `high` |
| Fact extraction | IMPLEMENTED | `FactExtractionService.java:58-67` | async | LLM | schema `{fact,category(train/fuel/health/life),owner(szunya/mocor/falat/deru/mezo)}` |
| Entity extraction (people) | IMPLEMENTED | `PersonFactExtractionService.java:44-58`; deterministic mentions `ChatMentionListener.java:48-66` | async | LLM for facts; rules for mentions | person must match exactly ONE active person (`PersonFactExtractionService.java:137`) |
| Candidate identification | IMPLEMENTED | `learned_fact` row, `FactExtractionService.java:156-164` | async | rules | `derived_from_message_id` kept on the candidate only |
| Importance assessment | NOT IMPLEMENTED (extraction time) | — | — | — | extraction schema has no importance/confidence field. Weight is later inferred only from `reinforcement_count` (`KnowledgeFactEntity.java:90`). `memory_item.salience` is a constant 0.5 (`MemoryEmbeddingWriter.java:401`). Person facts have `confidence low/med/high` (`PersonFactService.java:127`, LLM-given). Text signals have `sure/unsure` (`TextSignalExtractor.java:84-91`) |
| Creation decision | IMPLEMENTED | candidate: code (`FactExtractionService.java:126-170`); promotion: **human** (`FactCandidateService.decide` `:54-101`) | async / user later | rules + human | per-turn cap 3 (`properties.extraction().maxCandidatesPerTurn()` `:127`) |
| Dedup | PARTIAL | `FactExtractionService.normalize` `:221-223`; `known` set `:115-125,131` | async | rules only (lowercase+whitespace string equality) | no semantic/embedding dedup at write time. Paraphrases create parallel candidates; folded later by weekly merge judge (LLM) |
| Reinforcement on re-statement | IMPLEMENTED (exact-text only) | `FactExtractionService.java:131-148` | async | rules | confirmed fact whose normalized text equals new extraction => `reinforcementCount+1`, `lastReinforcedAt`, notification FACT_REINFORCED |
| Veto / user "never again" | IMPLEMENTED | `vetoFactTextKeys` `:180-183`, check `:150`; `ForgetService.vetoFactText` `ForgetService.java:78`; reject path `FactCandidateService.java:86-90` | — | rules | forgotten text is never proposed again from chat/weekly review |
| Contradiction detection | NOT IMPLEMENTED | — | — | — | see section 5 |
| Embedding generation | IMPLEMENTED | `MemoryEmbeddingWriter.embedTurnByMessageId` `:99-135`, `write` `:359-376`; new platform `MemoryProjectionWriter.upsertChunk` | async (`TurnEmbeddingListener`) + nightly catch-up | embedding API | knowledge facts are NOT embedded (only chat turns, summaries, journal, gratitude, decisions, reflections, weekly/monthly rungs, notes) |
| Persistence | IMPLEMENTED | `learned_fact`, `knowledge_fact`, `person_fact`, `memory_embedding`, `memory_item`, `memory_vector`, `text_signal`, `daily_summary`, `period_summary`, `knowledge_node/edge` | mixed | — | |
| Profile updates | PARTIAL | weekly `ProfileAssembler.rebuild` | scheduled | LLM smart + code | style profile only |
| Background processing | IMPLEMENTED | jobs in cron table above | scheduled | mixed | per-user fan-out with per-user/per-step isolation |
| Explicit "remember this" | NOT IMPLEMENTED | system prompt only: `ChatService.java:112-118`, `ConversationTurnService.java:95` tell the model "the app remembers durable things in the background; about yourself it asks as a suggestion first" | — | — | no tool, no regex, no card type; model "must not claim it remembered unless it appears in the [Ebben a beszélgetésben] block" |
| Temporary vs permanent | PARTIAL (prompt only) | extraction prompt "ÚJ, tartós tényeket… Ne vegyél fel egyszeri eseményt" `FactExtractionService.java:59-61` | — | LLM | no data field `is_temporary`/`expires_at` on `knowledge_fact`; person facts have `kind=relationship_state` as the only volatile concept (`PersonFactEntity.java:40`) |
| User vs third party | IMPLEMENTED | prompt: "kizárólag azt, amit {{NÉV}} maga állított" and "Ne vegyél fel olyan tényt, ami egy néven nevezett másik emberről szól" (`:59-62`); code backstop `namesAKnownPerson` `FactExtractionService.java:153,176-178` | — | LLM + rules | an unknown (not-yet-registered) person's fact can still leak into the user's candidates |
| Quoted / hypothetical | PARTIAL | prompt "Ne vegyél fel … kérdést, feltételezést" `:60-61` | — | LLM only | no code check |
| AI-hallucination guard | PARTIAL | (1) prompt: only what the user stated/confirmed, "sem a Boop saját javaslatait" `:59-61`; (2) human confirmation before promotion; (3) person facts: code-grounded to exactly one known person; (4) nightly person extractor reads `ROLE_USER` rows only (`PersonExtractionService.java:520`) | — | — | the extractor DOES receive the assistant text in the transcript (`FactExtractionService.java:91`) so it can see "Boop: ..." and mis-attribute; no deterministic check that the fact text appears in the user message |

## 4. Writers inventory (who writes memory, trigger, sync/async)

| Writer | Trigger / phase | Gate flags | Writes | LLM | Evidence |
|---|---|---|---|---|---|
| `FactExtractionListener` -> `FactExtractionService.extractFromTurn` | `ChatTurnCompleted`, `@Async` AFTER_COMMIT | companion, `mezo.companion.extraction.enabled` | `learned_fact` (undecided), reinforcement on confirmed `knowledge_fact` | yes (chat tier) | `FactExtractionListener.java:22-44`, `FactExtractionService.java:89-172` |
| `PersonFactExtractionListener` -> `PersonFactExtractionService` | same | + people | `person_fact` ACTIVE via `PersonFactService.capture` | yes | `PersonFactExtractionListener.java:29-44`; `PersonFactExtractionService.java:70-107` |
| `PersonExtractionService.extractFor` (nightly, called from `GraphMaintenanceJob`) | scheduled 03:20 | companion, people | `mention` tone enrichment, person CANDIDATES, `person_fact`, person graph edges | yes (chat tier) | `PersonExtractionService.java:151-248`; `GraphMaintenanceJob.java:49` |
| `ChatMentionListener` | `ChatTurnCompleted` async | companion, people | `mention` rows | no | `ChatMentionListener.java:47-66` |
| `TurnEmbeddingListener` -> `MemoryEmbeddingWriter.embedTurnByMessageId` | `ChatTurnCompleted` async | companion, `embed-chat-turns` | `memory_embedding`, then `MemoryProjectionEvent.Upsert` | embedding only | `TurnEmbeddingListener.java:33-48` |
| `Journal/Gratitude/Decision/ReflectionEmbeddingListener` | domain events, `@Async` AFTER_COMMIT | companion + feature switch | `memory_embedding` (+ projection) in place on edit; delete = soft delete + `Suppress` | embedding | `J/feature/companion/embedding/*Listener.java` |
| `NoteEmbeddingCatchUp`, `NoteMentionCatchUp`, `TrainingNoteMentionSweep` | nightly from `DailySummaryJob` (02:20) | companion (+people) | embeddings/mentions for activity-log and check-in notes (no event listener exists for those) | embedding | `DailySummaryJob.java:23-33,86-124` |
| `TextSignalListener` | journal/gratitude saved/deleted events, `@Async` | companion, journal, reflection | `text_signal` (mood/energy/stress/topics/people/keywords) | yes | `TextSignalListener.java:40-120`; `TextSignalExtractor.java:51-97` |
| `ChatDaySignalService.extractDay` | nightly `ReflectionJob` step "chat-day" | reflection | one `text_signal(chat_day)` per day from USER chat rows | yes | `ChatDaySignalService.java:44-62` |
| `DailySummaryJob` -> `DailySummaryService.generate` | 02:20 | companion, `daily-summary-job` | `daily_summary` (+ embedding) | yes (chat tier) | `DailySummaryService.java:104-130`; `DailySummaryJob.java:56` |
| `ConsolidationJob` -> `PeriodSummaryService` | Mon 03:30 weekly, 1st 03:50 monthly | companion, `consolidation-job` | `period_summary` week/month (+ embedding) | yes (chat tier) | `ConsolidationJob.java:48,67`; `PeriodSummaryService.java:73-141` |
| `PatternDetectionJob` -> `PatternDetectionService` | 02:40 | companion | `pattern` rows (Pearson), `pattern_event` | **no LLM** | `PatternDetectionService` javadoc l.14-18 |
| `ReflectionJob` (catch-up, chat-day, evaluate, effects, propose) | 03:40 | reflection | text signals, pattern lifecycle, effect links, AI hypotheses | propose: smart tier | `ReflectionJob.java:52-79` |
| `HypothesisPipelineService` (propose/critique/revise) | called from `ReflectionJob` | companion + reflection | `pattern(kind=ai_hypothesis)` | yes smart (`gpt-6.2-sol` prod) | `HypothesisPipelineService.java:91-139` |
| `KnowledgeRecheckJob` -> `KnowledgeRecheckService` | quarterly 09:20 | reflection, `knowledge-recheck-job` | new `proposed` drift pattern rows (never edits the confirmed fact) | yes smart | `KnowledgeRecheckService.java:83-96,145-157` |
| `FactMergeJob` -> `FactMergeService` | Mon 07:30 | companion, `fact-merge-job` | auto-merge (mute losers `merged`, `superseded_by`), merge proposals (`learned_fact source=merge`), `fact_merge_ledger` | yes (`companion_fact_merge`, gpt-6-luna effort low) | `FactMergeJudge.java:40-47,80`; `FactMergeService.java:94-120,170-215` |
| `GraphPromotionListener` -> `GraphPromotionService` | `KnowledgeFactPromotedEvent`, `KnowledgeFactChangedEvent`, pattern/goal/person events, `@Async` | knowledge-graph | `knowledge_node` PREFERENCE/PATTERN/GOAL/PERSON + edges | edge structurer (chat tier) | `GraphPromotionListener.java:37-132`; `GraphEdgeStructurer.java:82-100` |
| `GraphMaintenanceJob` -> `GraphMaintenanceService` + reconcile + `LifeEventExtractionService` | 03:20 | knowledge-graph | edge decay x0.99/night, prune <0.05, stale candidates (>30d), pattern-evidence reinforcement +0.05; LIFE_EVENT candidates | decay: no LLM; extraction: yes | `GraphMaintenanceService.java:58-60,69-85`; `LifeEventExtractionService.java:99-117,149` |
| `ProfileAssemblerJob` -> `ProfileAssembler.rebuild` | Mon 03:45; also quarterly | companion + knowledge-graph | singleton INSIGHT node "Rólad tanultam" | yes smart (`gpt-6.1-terra` prod) | `ProfileAssembler.java:99-104,185-199` |
| `QuarterlyReviewJob` -> `QuarterlyReviewService` | 04:00 on quarter start | companion + knowledge-graph | SEASON candidate nodes (user confirms in L2 inbox) | yes smart | `QuarterlyReviewService.java:95-111,154` |
| `WeeklyLessonService.propose` | weekly review (proactive) | proactive | `learned_fact source=weekly_review` candidates | review LLM (not in this scope) | `WeeklyLessonService.java:91-141` |
| `QuestionAnswerService.record` | user answers a proactive question | proactive | `knowledge_fact source=question` (direct, no inbox) | no | `QuestionAnswerService.java:48-76` |
| `TeamChatReplyService` -> `KnowledgeFactService.captureFromTeamChat` | user's reply on a csapatfal "ügy" | team-chat | `knowledge_fact source=team_chat` direct (REQUIRES_NEW), exception row | LLM draft (`factText`) | `TeamChatReplyService.java:175-182,219-229`; `KnowledgeFactService.java:339-351` |
| `AboutMeService` ("Rólam is") | user tap | companion | copies a person_fact into `knowledge_fact source=person_fact` | no | `AboutMeService.java` |
| `KnowledgeFactService.create/update/confirm` | user in Tudástár | companion | manual facts, edit text, mute, "Így van" (reinforce + `ownerConfirmedAt`) | no | `KnowledgeFactService.java:128-199` |
| `PatternService.confirm` (user) | user confirms an observation | companion | `knowledge_fact source=pattern` + `PatternConfirmedEvent` -> PATTERN node; drift-confirm supersedes old fact | no | `PatternService.java:176-260` |

Event name caveat: the audit brief lists `MemoryProjectionService` as a writer. It is **not**: `MemoryProjectionService` is a server-side PCA of vectors for a (retired) admin explorer (`J/feature/companion/memory/service/MemoryProjectionService.java:20-45`, javadoc "left with the web retirement"). The writer is `MemoryProjectionWriter` (+ `MemoryProjectionListener`).

## 5. Temporal handling, contradiction, supersession, forgetting

### 5.1 Data model vs what is actually written

| Mechanism | Schema | Writers | Readers | Status |
|---|---|---|---|---|
| `knowledge_fact.valid_from/valid_to` | `KnowledgeFactEntity.java:104,107` | **none** in companion code (grep `setValidFrom/setValidTo` hits only `ClaimLifecycle`, `SzakertokProposer`, `PredictionGenerator`) | `KnowledgeFactRetrievalQuery.java:39-40`; `LexicalMemoryQuery.java:41-42`; `DenseMemoryQuery.java:43-44` | IMPLEMENTED BUT UNUSED (always NULL => `occurred_on` falls back to `created_at`) |
| `knowledge_fact.conflicts_with` | `:115` | **none** | `KnowledgeFactRetrievalQuery.java:53-62` pulls the conflicting peer into the candidate set and flags `conflicting` | IMPLEMENTED BUT UNUSED |
| `memory_item.state=superseded`, `superseded_by`, `valid_*` | `MemoryItemEntity.java:45,107-120` | none (only `suppressed` via `MemoryProjectionWriter.suppressItem`) | retrieval SQL | IMPLEMENTED BUT UNUSED |
| `knowledge_fact.superseded_by` + `muted_reason in (user,refuted,superseded,merged)` | `:111,133` | drift-confirm (`PatternService.java:204-205`), auto-merge (`FactMergeService.java:~180`), merge-accept (`FactCandidateService.java:132-135`); revival clears the link (`KnowledgeFactEntity.unmute` ~l.163) | prompt block excludes muted (`include_in_prompt=false`); retrieval requires `superseded_by is null` (`KnowledgeFactRetrievalQuery.java:38`) | IMPLEMENTED |
| `person_fact.active` + volatile supersede | `PersonFactEntity.java:40,56` | `PersonFactService.capture` `:107-114` sets the old active `relationship_state` row `active=false` (row kept, no valid_to) | `promptFacts` filters active (`PersonFactService.java:~170`) | IMPLEMENTED (third-party only, one kind) |
| Edge decay | `knowledge_edge.weight` | `GraphMaintenanceService.java:69-85` x0.99/night, prune < 0.05; reinforce +0.05 | graph traversal | IMPLEMENTED (edges only, never facts) |
| Fact decay / expiry / TTL | — | — | — | NOT IMPLEMENTED (facts never fade). Candidates: snooze 14 days (`FactCandidateService.java:61-69`), stale graph CANDIDATE nodes pruned after `candidate-max-age-days: 30` (yml graph block) |
| Retrieval recency decay | yml `recall.decay-days: 90`, `ambient-recall.*.decay-days` | — | applies to vector recall (legacy) and fusion `recency-max-boost: 0.003` (new platform) | IMPLEMENTED (read side, other agent's scope) |

### 5.2 Forgetting / correction

* Forget a fact: `ForgetService.forgetFact` (`ForgetService.java:48`) and a text veto (`:78`); "Ne" in the inbox creates a permanent veto (`FactCandidateService.java:86-90`). IMPLEMENTED.
* Chat forget ("ezt ne jegyezd meg"): `ChatForgetService.forgetLatest/forgetAll` (`ChatForgetService.java:52,75`) cascades to extracted facts, person facts, mentions, embeddings. IMPLEMENTED (not traced in depth; see recon of read/forget if any).
* User edit of fact text in place: `KnowledgeFactService.update` (`:143-176`) overwrites `fact_text` (no revision row; history lost). Mute = `MUTED_USER` (`:167`).
* "Így van" confirmation: `KnowledgeFactService.confirm` (`:185-199`) sets `reinforcementCount+1`, `ownerConfirmedAt` (IMPLEMENTED; recorded timestamp but no code reads `ownerConfirmedAt` for staleness in this scope - UNVERIFIED elsewhere).
* There is **no fact revision/version table**: edits overwrite; history only through `supersededBy` chains and `fact_merge_ledger`.

### 5.3 Scenario evaluation

Facts for scenarios: A/B/C/D/E concern the user's own facts (`knowledge_fact`).

| Scenario | Detect change? | Decide "current"? | Preserve history? | Update profile? | Supersede? | Prevent stale retrieval? | Represent uncertainty? | Ask clarification? |
|---|---|---|---|---|---|---|---|---|
| **A** "I'm a software developer" (Jan) then "promoted to Tech Lead" (Jun) | **No automatic detection.** Chat extractor (`FactExtractionService`) gets a new candidate "Tech Lead vagyok" only if the model emits it; dedupe is exact-text (`:130-131`), so it does not collide with "Szoftverfejlesztő vagyok". No conflict check against confirmed facts (the confirmed list is used ONLY for exact dedupe, `:115-116`). Weekly merge judge is told not to group differing claims (`FactMergeJudge.java:44`) and the planner only merges same-category sets (`FactMergePlanner.java:67-110`) | No. After the user accepts both, **both** stay in the prompt (facts-always, ordered by reinforcement then citations then recency `KnowledgeFactService.java:257-275`); the older one, if reinforced more, ranks first | Both rows kept, so history is preserved by accident (append). No `valid_to` on the old one | The "profile" is a style profile; it does not change. The Tudástár list simply has two rows | Only if the user mutes the old one by hand (`MUTED_USER`) or the quarterly re-check later fires (see below) | **No**: no validity window, no recency-wins rule. Facts-always injects all non-muted facts (cap 200) | No confidence/uncertainty on `knowledge_fact` | Not automatic. The only auto-question path is the quarterly drift row, which applies only to facts that came from a confirmed *pattern* with a promoted fact (`KnowledgeRecheckService.java:145-157`: kinds reflection-owned + `promotedFactId != null` + `testPlan == null`), NOT to chat-sourced facts |
| **B** preference change ("I used to like X, now Y") | Same as A. If the user says it in the **journal**, the nightly `PersonExtractionService`/`TextSignal` do not touch own-preference facts | No | Appends | No | Only via user mute or drift-confirm | No | No | No |
| **C** temporary vs permanent ("I have a cold this week") | Prompt asks for durable facts only and excludes one-off events (`FactExtractionService.java:59-61`), so a temporary state is *supposed* to be dropped by the LLM. No data-level way to store "temporary until date". A temporary fact wrongly accepted stays forever (no expiry). The "kímélő mód"/recovery state lives in another module (not in companion memory) | n/a | n/a | n/a | n/a | n/a | n/a | n/a |
| **D** explicit correction ("No, I'm actually a Tech Lead, not a developer") | No correction intent detection. The correction text is just another turn; extractor may emit the new fact as a candidate | The user can: refine/accept the new candidate, then mute/edit the old fact in the Tudástár (`KnowledgeFactService.update` `:143-176`); edit overwrites text without history | If user edits: history lost; if mutes: preserved as muted (`MUTED_USER`) | No | Manual only | After mute: yes (excluded from prompt block and retrieval) | No | No |
| **E** two conflicting facts valid in different contexts ("I prefer morning workouts" / "on weekends I train in the evening") | No contextual-qualifier model. The schema could carry it (`conflicts_with` pulls the peer into the retrieval candidate set and marks `conflicting`, `KnowledgeFactRetrievalQuery.java:53-62`) but nothing writes `conflicts_with`. Merge judge keeps them separate (it only groups "same"/overlapping) | No | Both kept | No | No | Both injected via facts-always | No | No |

Honest summary: the retrieval side is *ready* for temporal and conflict handling (`as_of` windows, `conflicting` flag, `superseded_by is null`), but the write side never populates the necessary columns. Supersession exists only for (1) drift-confirm of a pattern-derived fact, (2) duplicate/overlap merge, (3) person `relationship_state`. The only LLM contradiction/staleness check is `KnowledgeRecheckService` (quarterly, 28-day context, smart tier), restricted to pattern-confirmed facts without a test plan; it never edits the original fact; a drift proposal needs user acceptance (`PatternService.java:198-209`), and a refuted pattern mutes its fact (`KnowledgeFactService.muteFromRefutedPattern` `:315-324`).

## 6. Knowledge building

| Capability | Status | Evidence / notes |
|---|---|---|
| Entity resolution (people) | PARTIAL | deterministic: `TextFold` name/alias match, exactly-one rule (`PersonFactExtractionService.java:137`), `PersonNameCanonicalizer` in people module; candidate persons from nightly LLM with literal-occurrence check (`PersonExtractionService.java:113`: `DAY_MIN_OCCURRENCES = 1`), reject-list semantics |
| Entity resolution (generic: places, orgs, concepts) | NOT IMPLEMENTED | graph node kinds are fixed: PATTERN, PREFERENCE, GOAL, LIFE_EVENT, SEASON, INSIGHT, PERSON (`GraphNodeEntity.java:44-51`) |
| Graph construction | IMPLEMENTED | `GraphService.upsertNode` keyed by `(createdBy, sourceKind, sourceId)` (idempotent, not semantic); edge kinds TRIGGERS/PRECEDED_BY/SUPPORTS/CONFLICTS/RELATES_TO (`GraphEdgeEntity.java:41-55`); structurer LLM proposes edges to the 24 newest active nodes only (`GraphEdgeStructurer.java:CANDIDATE_POOL_MULTIPLIER=3 x top-k 8`); edge starts at `confidence x 0.5` weight |
| Graph contradiction | PARTIAL | edge kind `CONFLICTS` can be proposed by the structurer; nothing consumes it to resolve facts (UNVERIFIED in traversal; other recon) |
| Semantic dedup | PARTIAL | weekly LLM judge (`FactMergeJudge`) over live `chat/weekly_review/manual/merge` facts, chunks of 120 per category (`FactMergeService.java:58`); `same` => auto-merge (survivor = highest reinforcement; pattern facts are survivor-only, never losers `FactMergePlanner.java:37-41,79-93`); `combine` => rewritten sentence only as a user-confirmed proposal (`FactMergePlanner.java:96-110`, drift guard: never rewrite a merge result) |
| Canonicalization | PARTIAL | `FactOwner.resolve`, `normalize` for dedupe; no canonical form of facts (free Hungarian sentences) |
| Hierarchical summarization | IMPLEMENTED | day (`DailySummaryService`, from structured L0 data, **not from chat**) -> week (`PeriodSummaryService.generateWeek`) -> month (`generateMonth`) -> quarter SEASON nodes (`QuarterlyReviewService`); idempotent: an existing rung is **never regenerated** (`PeriodSummaryService.java:80,113`) so late-arriving daily summaries do not refresh a finished week |
| Profile generation | PARTIAL | `ProfileAssembler`: input = 30-day feedback rollups + reviewed decisions + graph habit titles + memory block; output <=5 sentences "how to talk to him"; honest absence rule (no signals => no call) (`ProfileAssembler.java:99-104,150-175`); not a biography |
| Portrait | IMPLEMENTED (read-time) | `KnowledgePortraitService` regenerates on read when facts change (`PortraitRefreshRule`, min age 24h) - a view over facts, not a memory writer |
| Pattern detection | IMPLEMENTED | Pearson pairs, deterministic (`PatternDetectionService`); lifecycle proposed -> monitoring -> confirmed/refuted/dormant is pure arithmetic (`HypothesisLifecycle.decide` `:55-93`), user verdict outranks stats; AI hypotheses (propose/critique/revise, smart tier) land as `proposed` rows |
| Inference/belief | IMPLEMENTED (code) | `belief = 0.5 gate + 0.3 user replies + 0.2 streak` (`HypothesisLifecycle.java:~100`) |

### Inference (not evidence-verified by running): behaviour at scale

* **After 10 conversations:** 0-30 candidates (cap 3/turn, dedupe exact-text); user must triage them in the inbox. Until accepted, nothing is "known" except vectors of past turns. The chat answer relies mostly on recall of past turn vectors (legacy `memory_embedding` + new `memory_item`).
* **After 100 conversations:** facts list grows with paraphrases (exact-text dedupe only); weekly merge folds some. All non-muted facts (<=200) ride every prompt (facts-always, `properties.facts().promptCap()` `KnowledgeFactService.java:271`; WARN log when trimmed). Daily/weekly rungs exist only for days that have structured data (daily summary is built from training/fuel/sleep/weight/check-in/mentions/intention digests, not from chat text, `DailySummaryService.java:134-145`). A chat-only day yields no summary.
* **After 1000 conversations / years:** cap 200 will silently truncate by reinforcement rank (lowest-reinforced and newest facts dropped first - a freshly changed fact has reinforcement 0 and loses to the stale, well-reinforced old one: this is the practical failure mode for scenario A). Chat-turn vectors accumulate unboundedly with no decay on the write side (only retrieval-time recency decay) and without importance scoring. Superseded history is not summarized. Weekly/monthly rungs are idempotent and never refreshed.

## 7. Prompt inventory

All prompts are Hungarian; `{{NÉV}}` is replaced by `PromptPersona.render`. "Model" = prod resolution via `LlmModelRouter` (chat tier = gpt-6-luna with effort `high` unless stated; smart tier = gpt-6.1-terra effort `high`); yml default provider is Gemini (`gemini-2.5-flash` / `gemini-2.5-pro`).

| ID | File:line | Purpose | Inputs | Output schema | Tier / model (prod) | Limitations |
|---|---|---|---|---|---|---|
| P1 `TÉNYKINYERÉS` fact extraction | `J/feature/companion/service/FactExtractionService.java:58-67` (call `:94-96`, ctx `companion_fact_extract`) | extract NEW durable facts about the user from one turn | transcript `"Felhasználó: <u>\nBoop: <a>"` (`:91`), user name | JSON array `[{"fact","category":"train|fuel|health|life","owner":"szunya|mocor|falat|deru|mezo"}]`, `[]` if none | `complete` = chat tier gpt-6-luna, effort high | no confidence/importance/temporal fields; assistant text present in input; no conflict check; exact-text dedupe only; only 1 turn of context |
| P2 `SZEMÉLYTÉNY` person facts | `J/feature/companion/service/PersonFactExtractionService.java:44-58` (call `:~88`, ctx `companion_person_fact_extract`) | durable facts about KNOWN other people | transcript + `ISMERT SZEMÉLYEK: names` | `[{"name","kind":preference|relationship_state|shared_activity|important_date|sensitivity,"fact","confidence":"low|medium|high"}]` | chat tier | LLM-given confidence unverified; stored active without confirmation |
| P3 nightly people extractor `[person-extractor]` | `J/feature/companion/service/PersonExtractionService.java:151-?` (call `:248`, ctx `people_extraction`/`enrich_and_candidates`) | enrich mentions' tone/intensity/context; propose unknown named people; extract facts about known people | day narrative (journal, gratitude, decisions, ritual reflection, daily summary, USER chat rows `:520`, workouts, notes), toneless mention list, known names, memory block | `{"mentions":[...],"candidates":[{"name","quotes"}],"facts":[{"person","kind","fact","confidence"}]}` | chat tier | candidates need a literal name occurrence (`:113`); max 5 candidates, 12000 chars narrative (`:~120`) |
| P4 life-event extractor `[life-event-extractor]` | `J/feature/companion/graph/service/LifeEventExtractionService.java:99-117` (call ctx `companion_graph`/`extract_life_events`) | propose dated life events + edges to existing nodes | day narrative (journal, ritual reflection, daily summary) + numbered node list | `[{"title","summary","edges":[{"index","kind":TRIGGERS|PRECEDED_BY,"confidence"}]}]` max 3 | chat tier | candidates only (user confirms); once per day gate counts soft-deleted too |
| P5 graph edge structurer `[graph-edge-structurer]` | `J/feature/companion/graph/service/GraphEdgeStructurer.java:82-100` | typed edges from a newly promoted node to existing active nodes | new node + <=24 newest active nodes | `[{"index","kind","confidence"}]` | chat tier | floor `edge-confidence-floor: 0.4` (yml graph block), top-k 8; weight = conf x 0.5 |
| P6 `SZÖVEG-JEL-KINYERÉS` text signal | `J/feature/companion/reflection/service/TextSignalExtractor.java:51-63` (call `:~80`, ctx `companion_reflection`) | mood/energy/stress 1-5, people, closed topic list, keywords from a journal/gratitude/chat-day text | the text | `{"mood","energy","stress","confidence":"sure|unsure","people","topics","keywords"}` | chat tier | code nulls numbers unless `sure` (`:84-91`), clamps 1..5, intersects topics with 12-word closed vocabulary |
| P7 `NAPI-ÖSSZEFOGLALÓ-FELADAT` daily summary | `J/feature/companion/service/DailySummaryService.java:74-79` (call `:126`, ctx `companion_daily_summary`) | 3-5 sentence past-tense narrative of one finished day | deterministic Hungarian digest of that day's L0 data (train, fuel, sleep, weight, medication, check-ins, mentions, intention) | free text | chat tier | not fed from chat text; generated once, existing day never regenerated (`:116-118`); free-text fields from paused days are stripped (`proseOf`) |
| P8 `HETI-KONSZOLIDACIO-FELADAT` | `J/feature/companion/service/PeriodSummaryService.java:51-55` (call `:135`, ctx `companion_consolidation`) | condense a week's daily summaries | dated daily narratives | free text 4-6 sentences | chat tier | idempotent: never refreshed; blank answer => no row |
| P9 `HAVI-KONSZOLIDACIO-FELADAT` | `PeriodSummaryService.java:57-61` | condense weekly rungs into a month | weekly rungs | free text | chat tier | built strictly bottom-up |
| P10 `NEGYEDEVES-SZEZON-FELADAT` | `J/feature/companion/quarterly/service/QuarterlyReviewService.java:95-111` (call `:154`, ctx `companion_quarterly`) | name the quarter's "season" | month rungs of this and previous quarter + feedback rollups | `[{"title","summary"}]` max `quarterly.max-candidates: 2` | smart tier | candidate only; "already processed" gate counts rejected quarters |
| P11 `ROLAD-TANULTAM` profile | `J/feature/companion/profile/service/ProfileAssembler.java:99-104` (call `:185`, ctx `companion_profile`) | <=5 sentence "how to talk with him" | feedback rollups (30 d), reviewed decisions (outcome rating, quarter trend), graph PATTERN/PREFERENCE titles, memory block | free text | smart, feature-model `gpt-6.1-terra` | style profile only; weekly overwrite of one node; honest-absence skip |
| P12 `[[PORTRAIT]]` | `J/feature/companion/service/portrait/PortraitPrompt.java:~17-40` (call `KnowledgePortraitService.java:105`) | 3-4 sentence portrait + topic groups of facts | confirmed facts (id | category | text), people | `{"text","groups":[{"topic","name","art","factIds"}]}` | chat tier; regenerated on read, never persisted as memory input |
| P13 `TÉNY-ÖSSZEVONÁS` fact merge judge | `J/feature/companion/service/merge/FactMergeJudge.java:40-47` (call `:80`, ctx `companion_fact_merge`) | find 2-3 member groups that say the same (`same`) or overlap (`combine`) | numbered fact texts per category chunk (<=120) | `{"groups":[{"verdict":"same|combine","members":[1,2],"sentence":"..."}]}` | `completeSmart` but feature-model override = gpt-6-luna, effort low (yml) | explicitly does NOT group differing claims (`:44`) => no contradiction resolution; code validates indexes/size; `combine` only as user-approved proposal |
| P14 `TUDÁS-ÚJRAELLENŐRZÉS` re-check | `J/feature/companion/reflection/service/KnowledgeRecheckService.java:83-96` (call ctx `companion_recheck`, `completeSmart`) | does a user-confirmed claim still hold in the last 28 days? | the claim + 28-day observation context (`ObservationContextService`) | `{"verdict":"holds|drift|unknown","text","claim"}` | smart tier | only for pattern-promoted facts without test plan; drift output is a NEW `proposed` row, original untouched; permanent dedupe per pattern; budgeted (`ObservationBudget`) |
| P15 `HIPOTÉZIS-JAVASLAT` | `J/feature/companion/service/HypothesisPipelineService.java:91-118` (call `:632`, ctx `companion_hypothesis`/propose) | propose cautious, source-grounded hypotheses with a pre-registered test plan | day/week context, open hypotheses, series catalogue | JSON array (title, mechanism, category, testPlan, observation, question, evidenceRefs, topicKey) | smart, `gpt-6.2-sol` | must cite `[type:id]` evidence keys; critique gate follows |
| P16 `HIPOTÉZIS-KRITIKA` | `HypothesisPipelineService.java:120-131` (`:702`) | score hypothesis (statistical/confounders/l3align/actionability, grounded/contradicted/actionable) | the hypothesis + shared context | JSON object | smart | thresholds `hypotheses.keep-threshold 0.75`, `revise 0.50`, `cold-start 0.55` (yml) |
| P17 `HIPOTÉZIS-REVÍZIÓ` | `HypothesisPipelineService.java:133-137` (`:720`) | rewrite borderline hypothesis | the hypothesis + critique | `{"title","mechanism","category"}` | smart | |
| P18 `GYORS-ÉSZREVÉTEL` quick notice | `J/feature/companion/reflection/service/QuickNoticeService.java:88-102` (call `:226`, ctx `companion_reflection`/quick_notice) | after a fresh journal/gratitude text: say what was noticed + one question + optional test plan | the entry + pre-screen context | `{"text","question","hypothesisKey","newTestPlan","evidenceRefs"}` | chat tier | gated by `QuickNoticePreScreen` and `ObservationBudget` (max 2/day, quiet hours 22:00-07:00, yml reflection.notice) |
| P19 chat system prompt memory sentence | `J/feature/companion/service/ChatService.java:112-118`, `ConversationTurnService.java:95` | tells the chat model how memory works (background save; about himself: asks first) | — | — | — | behaviour instruction only; no remember tool |

Not LLM (deterministic "extractors"): `ForgetIntent` (regex), `MentionDetectionService` (TextFold name/alias, word-start), `PatternDetectionService` (Pearson), `HypothesisLifecycle`, `GraphMaintenanceService`, `FactMergePlanner`, `PersonFactService.capture` (whitelist/dedupe/volatile).

## 8. Memory platform vs legacy: duality and what feeds what

| Aspect | Legacy | New "memory platform" |
|---|---|---|
| Tables | `memory_embedding`, `learned_fact`, `knowledge_fact`, `daily_summary`, `period_summary`, graph nodes | `memory_item`, `memory_vector` (versioned by `embedding_version`), `memory_retrieval_run/result/feedback` |
| Write path | `MemoryEmbeddingWriter` writes `memory_embedding` first (capped to `embed-max-chars: 2000`), then publishes `MemoryProjectionEvent.Upsert` with FULL text (`MemoryEmbeddingWriter.java:397-403`) | `MemoryProjectionListener` (AFTER_COMMIT) -> `MemoryProjectionWriter.upsert` chunks the full text (REQUIRES_NEW), hash-idempotent, re-embeds with the *current* provider unless chunk 0 reusable (`MemoryProjectionWriter.java:40-100`); failure only WARN-logged, legacy stays authoritative (`MemoryProjectionListener.java:21-30`) |
| Fields set at projection | — | `topics=[]`, `people=[]`, `salience=0.5` always (`MemoryEmbeddingWriter.java:401`) => salience/people/topics columns are present but not meaningfully populated by this writer (other `ProjectionCommand` constructors: none found; grep shows only this call site) |
| Source kinds projected | — | those embedded: chat_turn, daily_summary, journal_entry, gratitude, decision, reflection, weekly_summary, monthly_summary, note kinds (activity/check-in). **`knowledge_fact`, `person_fact`, `learned_fact` are not projected to vectors** |
| Fact retrieval in new platform | — | `FactMemoryRetriever` -> `KnowledgeFactRetrievalQuery` (tsvector + trigram, `reinforcement_count` tie-break, pinned boost) directly over `knowledge_fact` (`KnowledgeFactRetrievalQuery.java:20-75`) |
| Chat serving (prod = NEW) | `legacy()` path only on `OLD`, `SHADOW`, or fallback on retrieval failure (`ChatMemoryContextAdapter.java:50-56,65-71`) | `unifiedOrLegacy` -> `MemoryContextService.retrieveForServing`; `ChatMemoryPayload("", promptBlock, "", ...)` -> in NEW mode the adapter returns EMPTY `factsBlock` and `graphBlock` (`:62`), BUT the conversation path (`conversation.enabled: true`, yml) puts the facts-always block in the stable context separately (`ChatService.java:834-836`) |
| Background consumers | `PromptMemoryAssembler.recall` (legacy ambient recall) | `MemoryContextBlock.render` with policies (`reflection`, `weekly-memoir`, `character-evidence`, `extraction`, `personal-context`...) used by profile, quarterly, life-event and person extraction (`ProfileAssembler.java:250-265`) |
| Note | `extraction` policy exists in yml (`policies.extraction`, `candidate-limit: 10`, `max-tokens: 300`) with the comment "Post-turn fact-extraction's own retrieval (a later Part-B task)". **`FactExtractionService` does not call it** (no MemoryContextBlock dependency, `FactExtractionService.java:71-83`): PLANNED BUT NOT IMPLEMENTED for the chat extractor. |

So in production: writes are dual (legacy rows + new projection); reads for chat are new-platform retrieval + legacy facts-always; background generators (profile/quarterly/life-event/person) read through the new platform.

## 9. Docs vs code discrepancies noted

* `docs/features/companion.md:4677` states `knowledge_fact` additive columns (`valid_from/to`, `superseded_by`, `conflicts_with`) exist and "defaults preserve all existing rows" — true, but the doc does not say nothing populates `valid_*`/`conflicts_with`; do not read it as temporal support.
* `docs/features/companion.md:1754-1757` says second-fact-contradicting-the-original on drift confirm was "deferred to S6"; the code now does supersede (`PatternService.java:198-209`) — doc partly stale (the S6 note at that line predates it).
* The brief's `MemoryProjectionService` is a PCA/visualisation service, not a memory writer (class javadoc).
* `FactExtractionService` javadoc says "cheap-tier LLM call" (`:38`); in prod the chat tier is `gpt-6-luna` run at reasoning effort `high` (yml `reasoning-effort.chat: high`, applied unless a feature override exists) — "cheap" is true on price, not on thinking effort.

## 10. Gaps / risks list (audit-ready, ordered)

1. No write-time contradiction/supersession for user facts; stale facts persist and outrank new ones in facts-always (ordering by `reinforcement_count` desc, `KnowledgeFactService.java:257-268`).
2. `valid_from/valid_to/conflicts_with` and `memory_item` supersession are dead columns (writers absent), while retrieval SQL depends on them.
3. No importance/confidence at extraction; `salience` constant 0.5; `topics`/`people` empty in `memory_item`.
4. Semantic dedupe is delayed (weekly) and LLM-judged; write-time dedupe is exact normalized string equality only, so reinforcement signal fragments across paraphrases.
5. Assistant text is part of both the extraction input and the chat-turn vector; no deterministic "fact must be traceable to the user message" check.
6. No explicit "remember this" intent, no temporary-fact type, no expiry for facts.
7. Fact edits overwrite text without revision history (`KnowledgeFactService.update`).
8. Period summaries are write-once; chat-only days produce no daily summary (daily summary reads structured data, not chat).
9. Prompt cap 200 silently drops lowest-reinforced facts (WARN log only, `KnowledgeFactService.java:271-275`).
10. `policies.extraction` retrieval for the chat extractor configured but unused.
