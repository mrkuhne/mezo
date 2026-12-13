# Atlas Intelligence — status

Program: bd `mezo-r36n9.420`, branch `feat/atlas-intelligence`. Audited commit: `cba03ee2d` (= `origin/main` on 2026-12-12).
Method: six code-level audits (read-only, checked against code, data models and tests; docs used only to find the way). Reports:
[A AI platform](audit/A-ai-platform.md), [B personal intelligence](audit/B-personal-intelligence.md), [C agent actions](audit/C-agent-actions.md),
[D multimodal](audit/D-multimodal.md), [E data, dashboard, review](audit/E-data-dashboard-review.md), [F iOS client](audit/F-ios-client.md).
Brief: [00-megbizas.md](00-megbizas.md). Design: [ATLAS-INTELLIGENCE-ARCHITECTURE.md](ATLAS-INTELLIGENCE-ARCHITECTURE.md).

Status vocabulary (brief section 3): `production-ready`, `works, needs improvement`, `partial`, `missing`, `obsolete or redundant`. `not audited` = no report covers it.

## 1. The ten capabilities — starting assumption vs audited state

| Capability | Brief's starting state | Audited state on main | What this program adds | State on the branch |
|---|---|---|---|---|
| Living Interface | Almost entirely missing | `missing` — no server-side living state; only building blocks (`BoopScores.compute`, `CapacityDayService#day`) and a client-only 3-phase rule `ios/Boop/Nap/MaPhases.swift:19` | Deterministic `GET /api/atlas/living-state` (time of day, recovery, load, energy, activity phase, attention, primary context, confidence, evidence refs, validUntil); no model call (arch 4.2) | `works, needs improvement` — server side built and tested (rules, data-use, expiry, fixtures); no client, not deployed |
| Adaptive Dashboard | Small part done | `partial` — fixed client-side section order only, no server input: `ios/Boop/Ma/MaSections.swift:6-30` | `GET /api/atlas/dashboard-decision` (visible/highlighted modules, order, CTA, rationale, evidence, expiry) with stability window and opt-out (arch 4.3) | `works, needs improvement` — decision endpoint, stability window, opt-out, CTA to discovery / experiment / review; tested incl. the review→dashboard chain; no client |
| Cinematic Navigation | Partly done, mainly client side | `partial` — client-only; server has no interaction context or semantic event feed: events gap `E §5`, closed screen-key list `ios/Boop/BoopChat/ChatActionCard.swift` (open_screen); animation/navigation code itself not audited | `POST /api/atlas/interactions` (origin, destination, opener, evidence) and `GET /api/atlas/events` over `atlas_event`; client owns animation (arch 4.4) | `partial` — the server half only: interaction contexts and the semantic event feed, tested; every transition and animation is client work that does not exist yet |
| Generative UI | Barely exists | `partial` — only typed AI part is `actions[]` / `ChatAction` with free-form payload: `api/feature/companion/companion.yml:1836`; answer text is free prose, no block schema (`A`), client Markdown limited: `ios/BoopKit/Sources/BoopCore/Chat/ChatText.swift:21-40` | `AtlasResponse` with typed blocks, server-resolved numbers, `show_view` tool, optional `MessageResponse.atlas`, `POST /api/atlas/views` (arch 4.1) | `works, needs improvement` — typed answers with server-read numbers in chat and on demand, 18 view kinds plus 5 capability kinds, text guard; tested with a scripted model only; no client renderer |
| Digital Twin | Data and memory foundations exist | `partial` — substrate exists (`knowledge_node`/`knowledge_edge`, facts, patterns, portrait) but ~9 overlapping stores, no unified item read model (`missing`), edges not readable by clients: `BE/companion/graph/entity/GraphEdgeEntity.java:39` | `GET /api/atlas/twin` read model classified by provenance, confirm/reject/correct/delete routed to owning service, data-use settings (arch 4.5) | `works, needs improvement` — one read model over the existing stores plus personal experiments, provenance, confirm / reject / correct / delete, data-use switches; no new store; tested; no client |
| Atlas Discoveries | Mostly done | `works, needs improvement` — nightly pattern engine solid (`BE/companion/service/PatternDetectionService.java`, `PearsonCorrelation.java:16`) but no multiple-comparison control, no CI, and `PatternResponse` has no numeric r/n/p (`companion.yml` ~2231) | Shared stats, multiple-comparison flag, confounder check, evidence read model, wording from fact sheet only (arch 4.6) | `works, needs improvement` — recomputed statistics (interval, multiple-comparison flag, confounders, coverage), feedback, experiment offer; tested on synthetic series; wording by a real model not verified |
| AI Agent | Partly done | `partial` — single cards `production-ready` (`BE/feature/chataction/service/ChatActionService.java:46-104`), but no multi-step plan, no dependencies, no plan-level confirm/undo; flag default false: `application.yml:943` | Composite `agent_plan` handler with per-step ledger, `propose_agent_plan`, central `HealthSafetyGuard` around every `prepare` (arch 4.8) | `works, needs improvement` — multi-step plan card with per-step ledger, owner confirmation, undo, retry, and the health guard around every handler; tested end to end through a chat turn with a scripted model |
| Atlas Vision | Partly done | `partial` — ~9 single-purpose pipelines (e.g. `BE/feature/meal/service/MealAiDraftService.java:119`), no generic import proposal, no video, no lab/statement import (`D §0`) | Persisted `import_proposal` with provenance, units, duplicates, correction, confirm, undo; still-frame movement analysis, off by default (arch 4.9) | `partial` — document import (proposal, correction, confirm, undo) and still-frame movement notes, both **off by default**; tested with text / CSV fixtures and a scripted model; no real image, PDF or video was processed |
| Personal Experiments | Mostly done | `works, needs improvement` — three systems with different verdicts; most complete is season: `BE/season/entity/SeasonExperimentEntity.java:33`; proactive experiment job is off in prod (`application.yml:654-694`) | Full life cycle on the existing store (baseline, adherence, outliers, overlap, abort, safety screen, decision, follow-up) (arch 4.7) | `works, needs improvement` — full life cycle in a new store (`atlas_experiment`, a deviation from the plan to reuse an existing one), safety screen, baseline, adherence, verdict vocabulary, decision, write-back to the discovery, review and twin; legacy experiments listed read-only |
| Weekly Review | Basic function done | `works, needs improvement` — numbers `production-ready` (`BE/companion/service/MeWeekService.java:76`), prose via `WeeklyReviewGenerator`; month = text only, quarter internal only, year and arbitrary period `missing` | `GET /api/atlas/reviews/storyboard?kind=week\|month\|year\|custom` with typed scenes and number-checked narrative (arch 4.10) | `works, needs improvement` — storyboard for week / month / year / custom with typed scenes, personal experiment results included; optional model narration is guarded and **off by default**; tested; no client |

## 2. Capability matrix of the existing system

Evidence anchors are copied from the reports (`B/` = `backend/src/main/java/io/mrkuhne/mezo/`, `C/` = `B/feature/companion`, `BE/` = `B/feature`). Reports: A–F as linked above.

### 2.1 AI infrastructure (report A unless noted)

| Capability | Status | Evidence | Note |
|---|---|---|---|
| Model providers (Gemini, OpenAI) | production-ready | `application.yml:859`; `C/llm/OpenAiCompanionLlm.java:49-51`; `GeminiCompanionLlm.java:33-34`; `backend/pom.xml:145,156` | Prod overrides to OpenAI by env; Chat Completions only. Single `CompanionLlm` port, String in/out (`C/CompanionLlm.java`) |
| Prompts and prompt registry | works, needs improvement | `C/service/TurnPlanner.java:30-40`; `ChatService.SYSTEM_PROMPT`; no prompt files under `backend/src/main/resources` | No registry, no versioning, no prompt id in the llm log (only feature/operation); ~147 files hold text blocks; HU prompts + EN suffix (`C/llm/OutputLanguageDirective.java`) |
| Model routing | production-ready | `C/llm/LlmModelRouter.java:55-111`; `C/config/ModelTier.java`; `application.yml:861-930` | CHEAP/SMART tiers, per-feature/call-kind overrides, budget degrade, reasoning effort, timeouts; override maps mostly empty |
| Structured output (provider-enforced) | partial | `C/llm/LlmResponseSchemas.java:18-31`; `llm-schema/{recipe_breakdown,meal_draft}.json`; `OpenAiCompanionLlm.java:114-118` | 2 features, tool-free requests only, OpenAI only (Gemini ignores); `BeanOutputConverter` unused |
| Structured output (everything else) | works, needs improvement | `C/service/TurnPlanParser.java:28-45`; `FactExtractionService`; `PortraitParser`; `MailOutputValidator` | Brace-substring + Jackson idiom duplicated across ~25 files; repair lap exists only in the planner |
| Tool calling | production-ready | `C/llm/SpringAiCompanionLlm.java:470-500`; `C/tools/RecordingToolCallback.java`; `C/tools/CompanionToolRegistry.java` | 26 read `@Tool` methods + 17 `propose_*`; per-turn budget 15; reads are internal-sphere only (`ArchitectureTest.java:105-118`). Tool + reasoning pinned to effort `none` on OpenAI (`OpenAiCompanionLlm.java:124`) |
| Agent orchestration (plan, read, answer) | production-ready | `C/service/TurnPlanner.java`, `PlanExecutor`, `TurnAnswerer`, `ChatService.pipelineAnswer`; `application.yml:1013-1050` | Planner emits JSON steps, parallel executor, tool-free smart answer, one replan, one repair lap; legacy tool-loop fallback. Test profile runs with `conversation.enabled=false` |
| Post-answer checks ("advisors") | works, needs improvement | `C/advisor/CompanionAdvisorChain.java`; `ActionClaimCheck.java:70-94` | Deterministic regex checks + corrective re-prompt; not Spring AI advisors (naming collision); LLM-judge `TurnVerdictCheck` off live path |
| Background processing | production-ready | `feature/auth/service/UserFanOut.java`; `A §2` job table (56 `@Scheduled`) | Per-user fan-out, one failure never aborts, premium-only variant; each job switchable via `mezo.techcore.cron.<name>.enabled` |
| Scheduled learning | production-ready | `A §2`, `B §2.3` (DailySummaryJob 02:20, PatternDetectionJob 02:40, ReflectionJob, ConsolidationJob, ProfileAssemblerJob, QuarterlyReviewJob, ...) | Nightly/weekly/monthly/quarterly ladder; cron-key to job mapping partly inferred (A: "verify before relying") |
| Streaming | production-ready | `C/controller/CompanionStreamController.java:35-41`; `C/service/ChatStreamService.java:71-76,210,307,436-453` | SSE `delta/tool/phase/done/error`; prose deltas only, no partial-structured streaming; disconnect stored as CANCELLED with billed tokens (`SpringAiCompanionLlm.java:317-372`) |
| Retry and timeout | partial | `application.yml:36`; per-feature `request-timeouts`; planner repair lap | No app-level retry wrapper; no `spring.ai.retry.*` key; yml claims "3 retries" (A: unverified) |
| Fallback and circuit breaking | missing | grep `CircuitBreaker\|Resilience4j\|RetryTemplate` in `backend/src/main` + pom: 0 hits | No automatic Gemini/OpenAI failover; degradation per feature (budget gate, deterministic fallbacks, advisor `degraded`) |
| Token and cost handling | production-ready | `BE/llmlog/entity/LlmLogEntity.java`; `LlmLogWriter.java`; `LlmPricingService`; `BE/llmlog/context/LlmCallContextHolder.java:83-115`; `LlmBudgetService` | Every call logged with frozen pricing snapshot; 30-day cap 30 USD, 70 % degrade, 90 % throttle, 100 % 429. Promo OpenAI rates "until 2026-11-21" (`application.yml:841-844`) now stale |
| Prompt caching | works, needs improvement | `SpringAiCompanionLlm.java:470-500`; `OpenAiCompanionLlm.java:139-146` | Prefix stability is a convention (volatile content must go in `turnContext`); Gemini implicit only |
| AI observability | production-ready | `BE/llmlog/controller/LlmUsageController.java`; `api/feature/llm-usage/llm-usage.yml`; `AiDraftsController` | Owner-only usage API; payloads NULLed after 90 days (`LlmLogRetentionJob`); `ai_draft_outcome` telemetry only for meal/meso drafts (A, D) |
| Evaluation system | works, needs improvement | `backend/src/test/.../feature/companion/eval/{ToolSelectionEvalIT,ToneJudgeEvalIT,ChatActionEvalIT}`; `docs/features/contextual-feed-evaluation.md` | Opt-in real-model tag `eval`, excluded by default (`pom.xml:56`); no golden-output regression gate in CI, no prompt-version tracking |
| LLM test fakes | production-ready | `C/llm/FakeCompanionLlm.java` (2240 lines, in `src/main`); `FakeEmbeddingAdapter` | Marker/sentinel dispatch; a new prompt without a fake branch silently returns generic text |
| Embeddings | production-ready | `C/EmbeddingPort.java`; `C/llm/GeminiEmbeddingAdapter`, `OpenAiEmbeddingAdapter` | 768-d structural; prod OpenAI `text-embedding-3-small`; provider change needs `serving-embedding-version` + `MemoryReembeddingJob` |
| Vector store and retrieval | production-ready | `db/changelog/1.0.0/script/202607032033_mezo-fnnq.9_create_memory_embedding_pgvector.sql:30`; `202609041020_mezo-6dii.1_memory_platform.sql:87`; `C/memory/service/MemoryContextService.java:51`; `MemoryCandidateFusion` | Hybrid dense+lexical+fact+graph with RRF, audit tables. Two vector generations coexist. `serving-mode` yml default SHADOW, prod NEW (`k8s/backend/deployment.yaml:146`) — A: prod value not verified, B: verified in deployment |
| Persona and language | production-ready | `feature/auth/service/PromptPersona.java`; `C/llm/OutputLanguageDirective.java` | EN directive appended at the end to keep cache prefix |
| Answer modes | production-ready | `C/llm/AnswerMode.java` | ADAPTIVE/THINKING/FAST |

### 2.2 Personal intelligence (report B unless noted)

| Capability | Status | Evidence | Note |
|---|---|---|---|
| User profile (portrait, pragmatic profile) | works, needs improvement | `BE/companion/service/portrait/KnowledgePortraitService.java:41`; `BE/companion/profile/service/ProfileAssembler.java:74` | User portrait `production-ready`; AI-facing profile node is a second portrait (three prose portraits in total, see section 3) |
| Preferences | production-ready | `BE/companion/entity/CompanionPreferencesEntity.java`; `GET/PUT /api/companion/preferences` | User-authored only; "learned preferences" are graph mirrors of facts, no table |
| Memory (episodic) | production-ready | `BE/companion/memory/entity/MemoryItemEntity.java:41`; `memory/service/MemoryContextService.java:51`; `TurnEmbeddingListener` | Source row stays authoritative; no confidence, no confirmation state on `memory_item` |
| Facts (confirmed + candidates) | production-ready | `BE/companion/entity/KnowledgeFactEntity.java:33`; `LearnedFactEntity.java:36`; `FactExtractionService`; `FactCandidateService` | No `confidence` column, no `updated_at`; nothing becomes a fact without accept (IDENT-6) except auto "same" merges |
| Fact provenance ("Honnan tudom?") | production-ready | `BE/companion/reflection/service/KnowledgeObservationService.java:84`; `GET /api/companion/fact/{factId}/evidence` | `ObservationEvidenceItem` is the only typed evidence link; iOS consumes it (`TudasClient.evidence`) |
| Forget / learning pause | production-ready | `BE/companion/service/ForgetService.java:39`; `BE/auth/service/LearningPauseService.java:36` | Forget orchestrated for fact + pattern; claims, dimension portraits and `memory_item` copies not covered (B: verify before promising "forget everywhere") |
| Relationship network (people) | production-ready | `BE/people/entity/{PersonEntity,PersonFactEntity,MentionEntity}.java`; `GraphPromotionService.syncPerson` | `person_fact.confidence` is the only stored low/medium/high confidence on a fact-like item |
| Knowledge graph (digital-twin substrate) | works, needs improvement | `BE/companion/graph/entity/GraphNodeEntity.java:42`, `GraphEdgeEntity.java:39`; `GraphService.java:174,314,319` | API exposes nodes only (+ edge count); no edge read endpoint; no iOS graph screen (F §3); iOS uses only candidate inbox (`AHetedClient.swift:48,61`) |
| Experts (Szakértők, Konzílium) | production-ready | `BE/character/**` (47 detectors); `ClaimLifecycle.java:63-68`; `CharacterFeedbackService.java:64+`; iOS `ios/BoopKit/Sources/BoopCore/Szakertok/SzakertokClient.swift:9-46` | Code clamps LLM confidence to [0.30,0.90]; claim feedback + revisions + undo; shipped on iOS 2026-12-11 |
| Personal predictions | works, needs improvement | `BE/proactive/entity/PredictionEntity.java:31`; `PredictionJob`; `ExpertPredictionJudge` | Two mechanisms share table `prediction` (pattern-grounded vs expert, judged by different services); not consumed by iOS |
| Discoveries (statistical patterns) | works, needs improvement | `BE/companion/service/PearsonCorrelation.java:16`; `PatternGate.java:54`; `PatternDetectionService.java`; `application.yml:1914` | 40 curated pairs (B) / 53 pairs (E) nightly; no multiple-comparison control, no CI, no autocorrelation handling |
| Discoveries (AI hypotheses, Reflexió) | works, needs improvement | `BE/companion/service/HypothesisPipelineService.java`; `reflection/service/HypothesisLifecycle.java:99`; `entity/PatternEntity.java:39` | Belief computed in code; only correlational claims; reworded duplicates only discouraged by prompt (hash dedup only) |
| Named effects (Cliff's delta) | production-ready | `BE/companion/reflection/service/EffectLinkCalculator.java:20`; `EffectLinkService.java`; `GET /api/companion/effects` | Table is a 60-day window cache, no history; BE-only (not consumed by iOS) |
| Discovery user feedback | partial | `POST /api/companion/pattern/{id}/reply`; `pattern_event(kind=user_reply)` | Not `message_feedback`; no "obvious/trivial" reason code (`trivial` set by code only) |
| Experiments | works, needs improvement | `BE/season/entity/SeasonExperimentEntity.java:33`; `BE/proactive/entity/ExperimentEntity.java:32`; `character/service/szakertok/CouncilExperimentService:64` | Three systems, three verdict vocabularies; no experiment-to-discovery write-back; proactive one has 3 metrics and no effect size |
| Routines (Rutin = season) | production-ready | `BE/season/service/{ExperimentService,ExperimentEvaluator,ExperimentProposalDetector}.java`; `SeasonExperimentJob` 04:40 | "Rutin" = season (renamed 2026-12-09), not `feature/ritual` (Napzárás); habits/rituals are inputs to series, not producers |
| Weekly and monthly learning | production-ready | `BE/companion/service/ConsolidationJob`; `FactMergeJob`; `BE/proactive/service/WeeklyReviewJob`; `MemoirJob`; `ProfileAssemblerJob` | Weekly review lessons feed `learned_fact`; month = LLM text only (E) |
| Context building | production-ready | `BE/companion/service/ChatService.java:721,742,1029` | Conversation-first: stable facts + character dossier, volatile blocks, ambient recall (12000 tokens), tool-pulled rest; legacy gear path rollback-only |
| General feedback (up/neutral/down + reason) | production-ready | `BE/companion/feedback/entity/MessageFeedbackEntity.java:38`; `FeedbackLearningService`; `companion-feedback.yml` | Artifact kinds exclude pattern/discovery/claim/fact; iOS uses it |
| Transparency ("what the AI knows about me") | partial | `ios/BoopKit/Sources/BoopCore/Tudas/*`; BE `/observation`, `/effects`, `/memory/overview`, `/flags/trace` | iOS shows facts, people, portrait, candidates, usage only; no admin memory explorer API exists |
| Unified knowledge-item read model | missing | n/a | Closest: `RecalledMemoriesEnvelope`, `ObservationEvidenceItem` |
| Capacity / learned patterns | works, needs improvement | `BE/capacity/service/CapacityLearningService.java`; `capacity_pattern` | Report said "works (separate learned store)"; another parallel learned-about-user store |
| Multiple-testing control, CIs | missing | grep bonferroni/fdr/bootstrap/CI in `backend/src/main/java`: nothing relevant | Hit/miss streaks partly compensate |
| Semantic dedup / contradiction detection across stores | partial | `knowledge_fact.conflicts_with`; `FactMergeJudge` | Only inside `knowledge_fact` |
| Fact expiry sweep | partial | `knowledge_fact.valid_to`; `superseded_by` | No expiry job; quarterly re-check (`KnowledgeRecheckService`) only for plan-less confirmed facts |

### 2.3 Agent capabilities (report C unless noted)

| Capability | Status | Evidence | Note |
|---|---|---|---|
| Existing agent actions | production-ready | `BE/chataction/tools/ProposeTools.java:20-274` (17 `propose_*`); `ChatActionHandler.java:12` | 17 types on main (12 everyday + 5 plan cards). Switch default false `application.yml:943`, prod true `k8s/backend/deployment.yaml:190` |
| Read tools | production-ready | `C/tools/CompanionToolRegistry.java`; A §2 tool list | 26 on the conversation path; staleness in counts (section 4) |
| Write tools (propose only) | production-ready | `ProposeTools.java:12-14`; `ActionDrafter.java:47` | Proposal never writes: enforced by convention, not by a type/arch rule |
| Argument validation | production-ready | `ChatActionHandler.prepare`; `ActionPayload.java:16-139`; `ChatActionService.java:68` | Runs at draft time and again at confirm on the edited payload |
| Approval flow | production-ready | `ChatActionController.java:23`; `ChatActionService.java:46-74`; `companion.yml:1551` | Owner tap per card; optional edited payload replaces fully |
| Execution state | works, needs improvement | `ChatActionStatus.java:6`; `ChatActionService.java:76-88` | No FAILED/RUNNING/partial; a 4xx refusal expires the card; 5xx/429 leave it pending |
| Action history | partial | `ChatActionRepository.java:19`; `ConversationService.java:166`; `ChatActionAdapter.forMessages:113` | Per message only; no all-actions or cross-conversation endpoint |
| Undo | production-ready | `ChatActionService.undo:91-104`; `application.yml:947` | 24 h window global; refuses with 409 `CHAT_ACTION_CHANGED` if item changed; `rutin`/`open_screen` return empty undo maps (C: phone confirm of rutin not verified) |
| Idempotency | works, needs improvement | `ChatActionRepository.java:16`; `ChatActionService.java:64-66`; `ChatActionWaterIT.java:85` | Card id is the only key; row lock + status check; no client-supplied key; proposal creation not idempotent |
| Concurrency | production-ready | `ChatActionRepository.java:16,23` (PESSIMISTIC_WRITE) | Lock per card row; supersede query also locks (deadlock potential for multi-row plans) |
| Multi-step actions | partial | `TurnPlanner.java:55-73`; `PlanExecutor.java:92`; iOS `ChatActionCard.swift:29-35`, `ChatStore2.swift:609-658` | N independent cards, "confirm all" is a client-side sequential loop; no server atomicity |
| Dependencies between actions | missing | none | Planner does "look-up first, card next round" (`TurnPlanner.java:68`) |
| Plan-level confirm / undo | missing | none | Confirm/undo only per `chat_action` row |
| Planning and execution | production-ready | `C/service/TurnPlanner.java`, `PlanExecutor` | Plans are for reads + proposals; executor has no model; proposals sealed after look-up loop (`ConversationTurnService:186`) |
| Impact / risk metadata on a card | missing | none | Reversibility implicit (`ChatActionMapper.java:26`) |
| Permission handling | partial | `ChatActionService.java:116` (`locked()`); `ChatActionController.java:20`; `ChatActionApiIT.java:54` | Ownership only: foreign id gives 404; no role model; `LlmUsageController` owner-only (A) |
| Health safety limits | partial | `WeightActionHandler.java:37`; `WaterActionHandler.java:34`; `RutinActionHandler.java:50,126,142`; `RecipeCardFoods.unknownFor`; `ActionDays.java` | Inline per handler; no central policy (no weight change rate, kcal floor, daily water cap); medication has no handler, prompt-only refusal (`ProposeTools.java:266`) |
| Hallucinated-completion guard | production-ready | `C/advisor/ActionClaimCheck.java:70-94`; `ChatActionPort.java:23-33` | Blocks "I logged it" claims unless a card was tapped |
| Per-type enable list | production-ready | `ChatActionProperties.types`; `ChatActionHandlers.java:19-22`; `application.yml:945` | A type missing from the list is silently inert |
| Card expiry and correction | production-ready | `ChatActionAdapter.store:57-77`; `supersede:89-109`; `ChatActionMapper.statusAt:40` | End of owner day (min 3 h); plan cards 7 days; slot replacement via SUPERSEDED |
| Action model eval | works, needs improvement | `backend/src/test/.../companion/eval/ChatActionEvalIT.java` | Opt-in, real model, 23 cases (23/23 on 2026-12-12, A); not in CI |

### 2.4 Multimodality (report D unless noted)

| Capability | Status | Evidence | Note |
|---|---|---|---|
| Image processing (meal photo + text to draft) | production-ready | `BE/meal/service/MealAiDraftService.java:119,159`; `MealRecognition.java:50`; `MealImageDownscaler.java:17` | LLM recognises only; matching and confidence deterministic; background job variant `MealDraftJobService.java:71`. Duplicate-meal detection absent |
| Image storage | production-ready | `common/image/ImageStore.java:51`; `MealPhotoService.java` | Postgres `stored_image`, JPEG/PNG only, 4 MB, 40 MP; seven different photo caps across features (section 3) |
| Food and label recognition | production-ready | `BE/pantry/service/PantryPhotoService.java:68`; `ScrapeDraftValidator.java:14` | Per-100 g pinned, Atwater-based deterministic confidence; label prompt not fenced against injection |
| Barcode | production-ready | iOS `ios/Boop/Etel/BarcodeScanner.swift:61-70`; `PantryImportService.java:70` | Decode on device; server only OpenFoodFacts lookup (Hungarian coverage unverified, D) |
| Recipe import (URL, text, photo) and "Ezt főztem" | production-ready | `BE/recipe/service/RecipeImportService.java:65,88`; `RecipeCookedService.java:81`; `RecipeExtractionService.java:35` | JSON-LD first, AI second; fenced untrusted source; model can never supply a pantry id |
| Sleep screenshot to sleep draft | production-ready | `BE/biometrics/sleep/service/SleepShotService.java:55` | App-specific prompt (Sleep Cycle); closest analogue of a generic screenshot import |
| Chat photo attachment | production-ready | `C/service/ChatPhotoService.java:40`; `TurnImages.java`; `ChatService.java:298,325` | Max 4 per message; bytes only with the question's own turn; image-embedded text not separately fenced |
| Document processing (chat file) | works, needs improvement | `C/service/ChatFileService.java:36`; `ChatFileReader.java:76` | Only generic document path; read as conversation context, no structured extraction, no confirm |
| PDF | partial | `backend/pom.xml:158-162` (PDFBox 3.0.5); `ChatFileReader.java:76-130` | <=30 pages go to model as PDF, scanned >30 truncated, no OCR/tables; PDF-as-`Media` on the OpenAI provider not verifiable from repo |
| Excel / Word | partial | `backend/pom.xml:164` (POI 5.4.1); `ChatFileReader.java:155-214` | XLSX to tab-separated text, DOCX paragraphs, cached formula values, 120k char cap; no typed cells/units |
| Audio (server transcription) | production-ready | `C/service/TranscriptionService.java:49`; `CompanionVoiceController` | Gemini inline-audio call (`CallKind.TRANSCRIBE`), 5 MB, audio never stored |
| Audio (on-device) | production-ready | `ios/BoopKit/Sources/BoopCore/Ritmus/VoiceJournal.swift:175-195` | `SFSpeechRecognizer hu-HU`; server only as outbox fallback |
| Structured data import (generic) | missing | `D §0`; no generic pipeline | ~9 single-purpose pipelines share three primitives; no persisted import proposal, no content hash, no original-value-plus-unit record |
| Bank statements PDF/CSV, lab results, body-composition reports | missing | no code (grep penz/biometrics) | Only reachable by attaching to chat; `weight_log.source`/`external_id` exist (`WeightLogEntity.java:44-48`) but no import path |
| Bank SMS ingest (text) | production-ready | `BE/penz/service/PenzSmsIngestService.java:105` | Best precedent for dedupe (sha256), cross-check, provenance; not multimodal |
| Email parsing | production-ready | `BE/mail/service/imap/MimeMailExtractor.java:103-125` | Attachments never opened; gold-standard injection hygiene (`MailFence`) |
| Video | missing | no video handling except `ExerciseCatalogService.java:111` (URL string) | No ffmpeg in repo, no upload path, no `InlineVideo`; video support of prod models not verifiable (D). Feasible only as client-side frame sampling + existing multi-image call |
| Body / progress photos | missing | no code | Only meal/recipe/chat photos |
| Duplicate detection for imports | partial | `PenzSmsIngestService.java:105-125`; `PantryImportService.java:78-85,125` | Ad hoc per pipeline; none for photos/screenshots/files |
| Unit normalisation | partial | `PantryPhotoService.java`; `RecipeDraftLines`; `SmsConversion` | No generic original-value + unit + normalised record |
| Undo of AI-created record | partial | `ChatActionService.java:91` | Only chat actions; other drafts are save-after-review |
| Provenance / confidence persisted | partial | `MealProvenanceJson` (`meal.provenance`); `pantry_import`; `penz_transaction`; `weight_log.source` | Four shapes; confidence persisted only for meals; pantry confidence client-echoed |
| Vision model tests | partial | `FakeCompanionLlm` sentinels (`[fake-meal:...]`, `FakeCompanionLlm.java:397`) | No test calls a real model; vision prompt quality only by manual/replay evals |

### 2.5 Data architecture (report E unless noted)

| Capability | Status | Evidence | Note |
|---|---|---|---|
| Data sources (catalogue) | production-ready | `E §2` (sleep, daily metrics, samples, workouts, meals, water, supplements, weight, check-ins, habits, rituals, journal, goals, recovery, calendar) | All rows extend `OwnedEntity`; soft delete inconsistent (`@SQLRestriction` on some entities, explicit `DeletedFalse` finders on wearable/day_marker/sport) |
| Health data (HealthKit ingestion) | production-ready | `POST /api/wearable/*`; `wearable/controller/WearableController.java`; `DailyMetricEntity.java:20`; `HealthSampleEntity.java:22` | Idempotent by externalId/date; HRV has two representations (day aggregate vs samples) |
| Measurement time series | production-ready | `C/service/MetricSeriesService.java:110`; `MetricKey.java` | 60+ per-day metrics, absent day = no point; 829 lines, 60-case switch, behind the companion switch |
| Daily aggregations | production-ready | `BE/capacity/service/CapacityDayService.java:95/109/114`; `BE/boop/service/BoopScores.java:81`; `BoopDayAssembler.java:125`; `DayScoreService.java:148` | Two parallel day-score notions (Regeneráció/forma vs `DayEvaluationEngine`) |
| Data quality | partial | `daily_metric` has no source/quality column; `sleep_log.source`/`sourceQualityPct`; `weight_log.source` | Watch-null = no watch convention; per-domain only |
| Uncertainty | partial | `BoopRegeneracio` (`usedSignals`, state OK/ESTIMATE/NODATA); `CapacityDay.tanulo`/`calendarKnown`; `PatternEntity.confidence` NULL for statistical rows | Honest-null convention; no shared uncertainty type |
| Events | works, needs improvement | `E §5` (in-process Spring events, mostly AFTER_COMMIT) | No outbox/event log; none for day boundary, phase change, recovery period lifecycle, habit tick, day marker, home opened |
| User time zone | works, needs improvement | `application.yml:495` (`mezo.wearable.zone`); `C/service/OwnerToday.java`; `techcore/time/CapturedAtWindow.java:28` | One owner zone, no per-user zone; 222 bare `LocalDate.now()` sites; `WeeklyReviewWeekWindow` cuts week in UTC |
| Versioning (data) | not audited | `text_signal` versioned by `content_hash` (B), `serving-embedding-version` (A) | No report audits data versioning as a topic; only these incidental cases |
| Data provenance | partial | `KnowledgeFactEntity.provenance`; `MemoryItemEntity.provenance`; `MealProvenanceJson`; `ObservationEvidenceItem` | Many shapes, no shared type |
| Statistics utilities | partial | `PearsonCorrelation.java:25`; `PatternGate.java:54`; `EffectLinkCalculator.java:39`; `MetricWindowEvaluator` | No shared mean/median/SD/z-score/percentile/Spearman/CI helper |
| Home payload and ordering | works, needs improvement | `BoopBriefService.java:106`; `api/feature/boop/boop.yml:138-340`; `ios/Boop/Ma/MaSections.swift:6-30` | No server ordering, CTA, rationale or expiry; hash-cached brief (`BoopBriefService.java:323-341`) |
| Proactive feed | obsolete or redundant | `ProactiveFeedService.java:56`; jobs off `application.yml:654,660,665,693,306`; `WebOnlyGeneratorsOffIT` | Switched off in prod; iOS never calls `/api/proactive/feed` |
| Advice-card prioritisation | works, needs improvement | `BE/proactive/service/AdvicePriority.java` | Dormant (producer jobs off); hard-coded 24-key order |
| Day / week evaluation | production-ready | `DayEvaluationEngine.java:42-70`; `MeWeekService.java:76`; `WeeklyScoreService.java:125` | Deterministic score + cached LLM prose |
| Weekly review prose | works, needs improvement | `BE/proactive/service/WeeklyReviewGenerator.java`; job Mon 06:50 (`application.yml:2796`) | One smart call; `ProseNumberGuard` rejects invented numerals |
| Monthly review | partial | `PeriodSummaryService.java:108`; `GET /api/companion/memory/period-summary` | LLM text only, no numbers; `period_summary` CHECK allows only week/month |
| Quarterly review | partial | `BE/companion/quarterly/service/QuarterlyReviewService.java:140` | Not a user review: proposes SEASON graph candidates |
| Yearly / arbitrary-period review | missing | no class, no endpoint | `me/week` rejects non-Mondays; building blocks exist (`DayScoreService#scores(userId, from, to)`, `MetricSeriesService#series`) |
| iOS client contract conventions | production-ready | `ios/BoopKit/Package.swift:12-30`; `scripts/check-ios-contract.mjs:1-95`; `PlanTransport.swift:29-110` | Two client styles: generated strict, hand-written lenient (~25 clients); chat has no block renderer, no Swift Charts (hand-drawn charts in `BoopDesign`). Unknown-key behaviour of generated structs unproven (F) |

## 3. Redundancy and debt the audit found

- Overlapping knowledge stores: `knowledge_fact`, `learned_fact`, `person_fact`, `character_claim`, `knowledge_node` mirror, `memory_item`/`memory_embedding`, `pattern`, `effect_link`, `capacity_pattern`; one insight can exist as pattern + fact + node + memory + claim, each with its own lifecycle (B §6.1-2). No unified item read model.
- Three prose portraits: `knowledge_portrait` (`BE/companion/service/portrait/KnowledgePortraitService.java:41`), profile INSIGHT node (`ProfileAssembler.java:74`), `character_dimension.portrait` (B §6.3).
- Three experiment systems with different verdict vocabularies (`clear|none|insufficient` vs `better|worse|same|insufficient` vs `outcome_good bool`): proactive `experiment` (job off in prod), `season_experiment`, council/szakertok experiments (B §0, §5.4; E counts two). No experiment-to-discovery write-back.
- Duplicated statistics: Cliff's delta in `EffectLinkCalculator` and `season/service/ExperimentEvaluator.java:23-33`; mean/median/SD re-implemented in `CapacityDayService`, `MetricSeriesService.java:727`, `WeightTrendService`, `ExpenditureFilter` (E §9, B §5.3); no shared stats class.
- Two prediction mechanisms in the same `prediction` table (pattern-grounded vs expert), judged by different services (B §6.4); two hypothesis origins (statistical vs reflection) on one list guarded by `REFLECTION_OWNED_KINDS` (B §6.5).
- Three private copies of the untrusted-text fence: `MailFence`, `RecipeExtractionService.neutralise`, `TurnImages.TurnDocument.safe`; injection coverage uneven (label photo, meal recognition, sleep, URL scrape and chat images are not fenced) (D §7.2).
- Duplicated JSON parsing (~25 files; brace-substring idiom incl. `PantryPhotoService.parse`, `SleepShotService.parse`, `MealRecognition.parse`); `BeanOutputConverter` unused; schema enforcement only 2 features and OpenAI only (A §6, D §7.5).
- Proactive feed jobs switched off in production: `feed-job`, `setup-check-job`, `weekly-suggestion-job`, `challenge-job`, `experiment-job`, `feed-reactions` (`application.yml:305-307,654-694`; `WebOnlyGeneratorsOffIT`); `AdvicePriority` and `/api/proactive/feed` are dormant, iOS does not call the feed (E §6.2, §9).
- Weekly summary triplication: `weekly_review`, `period_summary` week rung, `memoir` all summarise the same week; two day-score notions (E §9).
- Two vector generations (`memory_embedding` legacy, `memory_item`/`memory_vector`) coexist (A).
- `FakeCompanionLlm` is 2240 lines of marker dispatch in `src/main`; every prompt needs a mirrored branch (A §6).
- Stringly-typed feature slugs shared across yml and Java (`throttled-features`, `feature-models`, `request-timeouts`, `reasoning-effort.features`); a typo is a silent no-op; `LlmCallContext.keepsPayload()` hard-codes penz/mail slugs (A §6).
- Seven different caps for "a photo" (5 MB incl. WebP in meal/label/recipe/sleep; `ImageStore` 4 MB JPEG/PNG; transcription 5 MB; chat file 20/10 MB; multipart 21/32 MB) (D §7.1).
- No confidence/provenance persisted except `meal.provenance`; duplicates not detected for media; stateless drafts cannot be resumed (D §7.3-4, 7).
- Naming collisions: "advisor" (answer checks vs Spring AI advisors), "plan" (`TurnPlanner`/`PlanExecutor` tool plans vs `PlanDraft` plan cards vs a new ActionPlan), `TeamChatAction`, test class `ChatActionPlanIT`; `search_personal_memory` registered under the same name on conversation and feed paths (A §1, C top warning, C §8.14).
- Test-profile blind spot: `mezo.companion.conversation.enabled=false` and `serving-mode=OLD` in tests, so a green default run does not cover the shipped default path (A §6).
- `rutin` and `open_screen` cards return an empty non-null undo map, so `undoUntil` may show on a no-op undo (C §8.7, not verified on device).
- `MetricSeriesService` is 829 lines with 25 repository dependencies (E §9); `MenuJob` runs every minute (A §6).
- Time: 222 bare `LocalDate.now()` sites cannot be clock-pinned; `WeeklyReviewWeekWindow` cuts the week in UTC; no per-user zone (E §4, §9).
- Retry/fallback: no `spring.ai.retry` config, no failover or breaker; stale promo pricing assumption (`application.yml:841-844`) feeds the cost dashboard and the 30 USD cap (A §6).
- iOS: `ios/Rpg*`/`RpgKit` mirrors `ios/Boop*` and has diverged (e.g. `Rpg/Etel` lacks `MealJobWatcher.swift`) (D §7.9); hand-rolled multipart for chat photo/file/transcribe bypasses the generated client (`ChatAPI.swift:245-292`, D §7.10); `Morning/Wall.swift` "living wall" is used by `ios/Boop/Nap/MaWall.swift:113` but not by `Ma/MaPage.swift`, treat as legacy (F §4).
- Day markers the brief expects (illness, travel, kímélő) are not in `feature/daymarker` (only ALCOHOL/CAFFEINE, unread by AI); they live in `recovery_period`/`planned_skip` in `train` (E §9).

## 4. Stale documentation found

- `docs/references/companion_tool_conventions.md` header → lists `GrowthTools` and 23 tools; code has no `GrowthTools`/`get_growth`, 26 read tools + 17 `propose_*` (A).
- `docs/features/companion.md` ~line 6820 → still documents `get_growth(scope)` (A).
- `docs/features/companion.md:2176` → "Twelve `propose_<type>` tools" and a handler row listing 11 + open_screen; code has 17; also the `ChatActionAdapter.OpenCards` reference is stale (`OpenCards` is its own class `service/OpenCards.java`) (A, C).
- `api/feature/companion/companion.yml:1841` (and `api/openapi.yml` mirror) → `ChatAction.type` description lists 12 types; `application.yml:945` has 17 (C, A).
- `api/feature/companion/companion.yml` `/undo` and `/dismiss` 400 text → copy-paste "The edited content is not valid (confirm)"; those operations cannot return 400 (C).
- `BE/chataction/service/ChatActionHandler.java` Javadoc → says 404/409/422 expire a card; actual rule is any 4xx except 429 and except 400 on an edited payload (C).
- Code comments → "46 tool definitions" / "42 eval cases" not reconciled with 43 definitions counted (A).
- `application.yml:~890-915` comment on `chat-effort` → says evidence is for a caller "that no longer runs on this tier"; `reasoning-effort.chat: high` "owed a re-measure" (A).
- `application.yml:841-844` → OpenAI promo rates "guaranteed until 2026-11-21", already past (A).
- `docs/CODEMAP.md` → blocks are generated; A did not diff them, D inspected meal/pantry/recipe/companion and found them consistent; `character` block omits `POST /api/character/claim/{claimId}/feedback` because the generator misses quoted path keys (`api/feature/character/character.yml:132`) (B); proactive row "complete" reads as live although generation is off (E).
- `docs/features/character.md` §1 (~lines 165-175) → says the user-facing surface is "a future Én-tab surface ... not built yet (§9)"; the Szakértők surface shipped 2026-12-11 (B).
- `docs/features/companion.md` (10k lines) → mixes dated "reviewed after..." notes with current behaviour; legacy gear text applies to rollback only (B).
- `PatternResponse.status` in `companion.yml` → omits `forgotten` (`STATUS_FORGOTTEN` exists, filtered from lists), benign (B).
- Brief assumption "admin memory explorer" → no backend admin API exists (`api/feature/admin/admin.yml` = invites/users only); transparency is under `/api/companion/memory/*` (B).
- `C/service/TranscriptionService.java:15-17`, `application.yml:~2591-2605`, `companion.yml` `transcribeVoiceNote` → speak of browser Web Speech/MediaRecorder/PWA; web is retired, real client is iOS `SFSpeechRecognizer` (D).
- `application.yml` photo comment → says every upload keeps its own 5 MB check; true for meal/label/recipe/sleep, not for `ImageStore` (4 MB) (D).
- `docs/features/today.md` → documents the retired web "Nap" pages (E).
- `docs/features/contextual-feed-evaluation.md` and `docs/features/proactive.md` (4215 lines) → feed/advice/challenge sections are valid code but not live behaviour (E).
- `docs/features/boop-ios.md:1674` → still describes `ChatStore`; live class is `ChatStore2` with streaming (F; not re-verified which file `ChatStore` is).
- `docs/CODEMAP.md:13` → iOS is not mapped (F).

## 5. Other live work this program must not collide with

### 5.1 Chat-cards session — branch `feat/boop-chat-tobbi` (bd `mezo-r36n9.417`; source: report C §6)
12 commits, merge-base `cba03ee2d`; 48 backend + `api` files (+3472/-36), 80 files overall incl. iOS and docs. No `api/` change, no `application.yml` change (the 8 new types are not added to `mezo.companion.actions.types`, so they stay off until that list is edited; whichever session merges second must watch this), no Liquibase migration. `ChatActionHandler`, `ChatActionPort`, `ChatActionDraft`, `ChatActionEntity`, `ChatActionStatus`, `ChatActionRepository` unchanged.
- The 8 new action types: `tick`, `sport`, `sport_event`, `pantry`, `supplement`, `food_settings`, `fix`, `remove` (tools `propose_tick|sport|sport_event|pantry|supplement|food_settings|fix|remove`). Do not re-implement.
- Files added (`BE/chataction/service/` unless noted): `CardWords`, `EntryChoice`, `EntryWords`, `FixActionHandler`, `FoodSettingsActionHandler`, `LoggedEntries`, `PantryActionHandler`, `RemoveActionHandler`, `SportActionHandler`, `SportEventActionHandler`, `SportNames`, `StackSlots`, `SupplementActionHandler`, `TickActionHandler`, `TickList`; `BE/meal/service/MealCorrectionService`. Tests: `ChatActionDailyIT.java`, `EntryWordsTest.java`.
- Files modified (shared framework): `ChatActionService.java` (new `EDIT_REFUSED` set), `tools/ActionDrafter.java` (`refusal()` adds "Ezek vannak" for `EntryChoice`), `tools/ProposeTools.java` (+8 `@Tool`), `MealActionHandler.java`, `C/service/ConversationTurnService.java` (answer-prompt rules), `C/service/TurnPlanner.java` (2 lines in `PROPOSE_RULES`), `messages_en.properties`/`messages_hu.properties` (+12 lines each).
- Files modified (domain): `biometrics/weight/{WeightLogRepository,WeightLogService}`, `fuel/{ProtocolItemRepository,SupplementIntakeRepository,IntakeService,ProtocolService}`, `habit/service/HabitService.java`, `journal/{JournalEntryRepository,JournalService}`, `meal/{MealItemRepository,MealRepository,WaterLogRepository,MealService,WaterLogService}`, `pantry/{PantryItemRepository,PantryQuickAddService}`, `train/{SportSessionRepository,SportService}`.
- Tests modified: `AbstractChatActionIT` (types list incl. the 8), `ChatActionBigPlansIT`, `ChatActionPlanIT`, `ChatActionEvalIT` (+88 eval cases).
- iOS (same session): `ChatAction.swift`, `ChatActionText.swift`, `ChatActionCard.swift`, new `ChatDailyCards.swift`, `ChatCardPreview.swift`, `Kaja/KajaPage.swift`, `Etel/EtelList.swift`, `Etel/EtelMenu.swift`, `Shell/*`, `RootView.swift`, `RitmusEnvironment.swift`, tests.
- Must not edit (or merge carefully): `ProposeTools.java`, `ActionDrafter.java`, `ChatActionService.java`, `MealActionHandler.java`, `TurnPlanner.java`, `ConversationTurnService.java`, `AbstractChatActionIT.java`, `ChatActionEvalIT.java`, `ChatAction.swift`, `ChatActionText.swift`, `ChatActionCard.swift`, the `messages_*.properties` tail, and the domain services above. New files in `feature/chataction/` (new package) do not collide.

### 5.2 Design session — branch `spike/boop-atlas-ma` (bd `mezo-r36n9.419`, "Atlas Graphite"; source: report F §7)
Tip `3b724a79f`; `ios` diff vs `origin/main`: 126 files, +4972/-193, mostly ~70 `Resources/Atlasz/*.heic`. Declared design-owned paths: `ios/Boop/Ma`, `ios/Boop/Naplo`, `ios/Boop/EdzesFul`, `ios/Boop/Test`, `ios/Boop/Shell`, `ios/BoopKit/Sources/BoopDesign/Atlasz`, `ios/Boop/Assets.xcassets`.
- Non-image files it changes: `ios/Boop/BoopApp.swift`, `ReviewSwitch.swift`; `Ma/` (MaAtlasRajz, MaAtlasz, MaCards, MaLayout new, MaNapCarousel, MaPage, MaPaintedCard, MaScenes, MaScrollProbe); `Naplo/NaploFourScene.swift`; `Shell/LookSwitcher.swift`, `Shell/VilagosShell.swift`.
- Touched although outside the declared set: `ios/Boop/AHeted/AHetedEntry.swift`, `AHetedParts.swift`; `ios/Boop/Szakertok/SzakertokExperts.swift`, `SzakertokMaCard.swift`, `SzakertokRow.swift`; `ios/Boop/Szokasok/SzokasokMaCard.swift`.
- `ios/BoopKit/Sources/BoopDesign`: `Atlasz/*` (12), `Grafit/*` (2, new), `Vilagos/*` (13: VKAppearance, VKBoop, VKBoopFace, VKCalendar, VKCard, VKChrome, VKDialRing, VKGlass, VKHero, VKMacro, VKScene, VKTimeline, VKTokens); tests `ATCompositionTests`, `ATLookTests`; `ios/BoopTests/MaLayoutTests.swift`; `ios/README.md`.
- Does not touch `BoopAPI`, `BoopCore`, `BoopShared`, `BoopChat`, `Tudas`, `Evad`; so contract and client-plumbing work there does not conflict (the `VKTokens`/`VKGlass` restyle will reach chat card views through the kit). Sibling `spike/boop-living-atlas` is a subset (Ma, AHeted, Szakertok, Shell, Atlasz, Vilagos). `claude/atlas-workout-recipes-5ff320` and `feat/atlas-intelligence` exist and were not inspected.
- Consequence for this program: the adaptive-dashboard wiring into `maSections` (`ios/Boop/Ma/MaSections.swift`) is design-session-owned code (F §4).

## 6. Baseline tests

Measured before any Atlas code was written, on the tree whose content equals `origin/main` at `cba03ee2d`
(2026-12-11), on the lead's machine with Docker:

| Gate | Command | Result |
|---|---|---|
| Whole backend suite | `./mvnw clean test -Dmezo.test.use-testcontainers=true -Dmezo.test.forks=3` | **Tests run: 10500, Failures: 0, Errors: 0, Skipped: 0** — BUILD SUCCESS, 19:50 min |
| CI on `main` for the same commit | `gh run list --branch main --limit 1` | `ci` success (51 min), `deploy-watch` success |
| Contract merge | `cd api/generate && npm ci && npm run generate:api` | succeeds; `api/openapi.yml` regenerated with the Atlas fragments |

The iOS suites were not run: this program changes no file under `ios/` (a parallel session owns the client).
The end-of-program numbers and the comparison with this baseline are in `ATLAS-INTELLIGENCE-EVALUATIONS.md`.

## 7. Final report

State of the branch `feat/atlas-intelligence` at the end of the program. Nothing here is on `main`, deployed, or
verified against production data, a real model or a device. "Tested" always means: automated tests with synthetic
owners and a scripted fake model (see [ATLAS-INTELLIGENCE-EVALUATIONS.md](ATLAS-INTELLIGENCE-EVALUATIONS.md)).

### Worked before the program

- The AI platform: model port with two tiers, tool catalogue, prompt assembly, model-call log, cost caps, fake model for tests (audit A).
- Single action cards in chat with owner confirmation and undo (audit C).
- The nightly pattern engine, facts, memory items, people, portrait and the knowledge graph stores (audit B).
- About nine single-purpose photo / screenshot pipelines (audit D).
- The weekly numbers (`MeWeekService`) and the weekly prose review; three separate experiment systems (audits B, E).
- The test infrastructure and the architecture rules.

### Improved by the program

- **Chat answers** can carry a typed, server-grounded view next to the prose (`MessageResponse.atlas`, optional and additive).
- **Action cards**: every existing handler is now behind the deterministic health guard; a multi-step plan is one card with one confirmation and one undo.
- **Patterns** are readable as discoveries with recomputed statistics (interval, multiple-comparison flag, confounders, coverage) instead of a bare sentence.
- **Experiments** gained a complete, safety-screened life cycle whose result is written back to the discovery, the review and the twin.
- **The weekly review** became a period storyboard (week, month, year, custom) with typed scenes.
- **The model-call log** keeps no payload for the three new document / image call types.
- **The fake model** can be scripted per prompt, so guard behaviour is testable.

### Newly implemented

| Capability | What exists on the branch |
|---|---|
| Atlas core | Evidence references, uncertainty rules, statistics helpers, block SPI and composer, text guard, untrusted-content fence, typed inference with validation and one repair lap, semantic event feed, preferences, data-use switches, 14 feature switches |
| Generative UI | `AtlasResponse` blocks; 15 resolvers; `show_view` chat tool; `POST /api/atlas/views`; kinds and metrics catalogue |
| Living Interface | `GET /api/atlas/living-state` (deterministic rules, expiry, evidence) |
| Adaptive Dashboard | `GET /api/atlas/dashboard-decision`, preference endpoint, stability window, CTAs |
| Interaction contexts | `POST /api/atlas/interactions`, `GET /api/atlas/interactions/{id}`, turn guidance |
| Digital Twin | `GET /api/atlas/twin`, node detail and actions, data-use endpoints, `twin_node` block |
| Discoveries | `/api/atlas/discoveries` (list, detail with view, feedback, experiment draft) |
| Personal Experiments | `/api/atlas/experiments` (drafts, from text, start, observations, abort, result, decision) |
| Agent plans + safety | `agent_plan` card, step ledger, plan view and retry, `propose_agent_plan` tool, `HealthSafetyGuard`, concern screen, `POST /api/atlas/safety/check` |
| Vision | `/api/atlas/imports` (create, fields, confirm, undo), still-frame movement notes — both off by default |
| Review | `GET /api/atlas/reviews/storyboard`, refresh, periods, `review_summary` block, optional guarded narration (off by default) |
| Cross-feature chain | discovery → twin item → experiment offer → experiment → result and decision → discovery feedback, review scene, twin item, dashboard highlight (one end-to-end test) |

Size: 42 new paths under `/api/atlas`, 120 new `Atlas*` schemas, 9 new tables in 6 changesets, one changed existing schema
(`MessageResponse`, one optional field). The merged contract was compared with `main` by meaning: nothing existing was
removed or changed.

### Needs client integration

Everything above is server side only. The client session integrates from
[ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md](ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md) (endpoints, types, fixtures,
states, checklist). In particular: a renderer for the block types (unknown types fall back to `fallbackText`), the
living state and dashboard decision as inputs of the home screen, the twin, discovery, experiment and review screens,
the plan card, the import flow, and passing an interaction context when a screen opens the chat. No Swift code, asset
or animation was written by this program.

### Actually tested

- **Whole backend suite on the final code, in the cloud** (draft, do-not-merge pull request #695, run 49058848540): **11212 tests, 2 failures, 1 skipped.** Every Atlas test passed. The two failures are existing tests outside this program that depend on the time of day (the run was at 04:09–04:27 local) and fail on `main` at the same hours; the branch does not touch those areas (bd `mezo-jt9k1`). Before the program `main` was green with 10500 tests.
- Locally on the final code (the machine was overloaded by other work, so no whole-suite run was possible): the touched areas (46 classes, 462 tests; the two failures were new tests with a wrong fixture, corrected and re-run green: 37 tests) and the remaining Atlas areas (30 classes, 266 tests; one infrastructure error, re-run green).
- Atlas tests: 73 test classes, 526 test methods (see the inventory in the evaluations document).
- Four end-to-end chain tests over HTTP: plan through a chat turn → confirm → undo; twin item → typed answer; review → dashboard highlight → seen; discovery → experiment → result → review → twin.
- Architecture rules (`ArchitectureTest`, 11 rules) on the integrated branch.
- The merged API contract against `main` (additive only).

### Found by the final independent review, and fixed

A fresh-context review of the whole branch (most capable model, read-only) reported one critical and several
important defects. All of the following were confirmed in the code, fixed and covered by a test:

| Finding | Fix |
|---|---|
| **Critical:** retrying a plan ran its failed or skipped steps with no validation and no health check, at any later time. | Each step is validated and safety-checked again before it runs; a step that is now refused, or would now need its own confirmation, is recorded as failed and not run; retry is possible only inside the undo window. |
| An experiment said "supported" / "not supported" from five days per side on effect size alone, and wrote that back to the discovery as a confirmation. | A rank-sum test must also pass (p < 0.05); otherwise the verdict is "inconclusive" and nothing is written back. |
| The multiple-comparison correction ran only over the pairs strong enough to list, so it was too lenient. | It runs over every examined pair; the count shown is the full one. |
| Switching personal experiments off alone, or the old habit feature off, stopped the server from starting. | The dependencies are optional now; two start-up tests with the switches off. |
| A switched-off data category still got through in five places (chat context from a screen, a running experiment's values, discovery side factors, sleep-based readiness, recovery periods in the review). | Checked in the shared readers; one test per place except the review's recovery periods. |
| An experiment could be extended past the safety length limit. | Refused past 28 days in total. |
| Journal text written during a learning pause but dated to another day could be quoted in a review. | Filtered by the note rule, not only by the day. |
| Two free-text fields from a screen reached the chat prompt without the untrusted-content fence. | Fenced, with the rule sentence. |
| A double tap on an experiment decision could write two events. | Row lock on decide and abort. |

Left open on purpose (recorded with risk and follow-up in the security document §9, rows 12–19, and in bd
`mezo-r36n9.423`): the number check's handling of dates, the view store sharing the chat turn's transaction, two
learning-pause questions and the supplement-dose question for the owner, a read of weights during import with the body
category off, a start/observation double tap, and a slow discovery detail with many patterns.

### Not verified

- Any behaviour of a **real model**: tool choice, wording, resistance to planted instructions, quality of extraction from real documents or images. Every model answer in the tests is scripted.
- Any **client**: no iOS code decodes these contracts yet; fixture files are checked against the generated server types, not against a live response or a Swift decoder.
- **Production**: no changeset was applied to a populated database; no deploy; no performance measurement under real data volume.
- The iOS test suites (untouched by this program).
- The gaps listed per requirement in the evaluations document (§8) and in the security document (§9).

### Could not be built, and why

- **Workout video analysis**: not built as video. The brief forbids sending real user video to an external service without consent and data-handling rules; the contract takes still frames chosen on the device instead, and is off by default.
- **Real-model evaluation runs**: not run; new paid inference needs separate approval.
- **Client-side parts of Living Interface, Adaptive Dashboard and Cinematic Navigation**: owned by the parallel design session; this program was not allowed to touch its files.
- **Data-use switches inside the existing chat context**: the existing chat slice was out of this program's write scope beyond the one port; the switches cover the Atlas capabilities only.

## 8. Migration notes (for the day this branch is merged)

1. **Database**: six additive Liquibase changesets (`2026121*_mezo-r36n9.420_atlas_*.sql`) create nine tables: `atlas_event`, `atlas_preference`, `atlas_experiment`, `atlas_experiment_day`, `atlas_plan_step`, `atlas_message_view`, `atlas_import_proposal`, `atlas_review_storyboard`, `atlas_interaction`. No existing table is altered. They have never been applied outside the test containers.
2. **Switches** (`mezo.feature.atlas-*.enabled`): eleven default to true, `atlas-import`, `atlas-movement` and `atlas-narration` default to false. To deploy dark, set the wanted switches to false in the deployment (the existing hyphenated switches are overridden by variables of the form `MEZO_FEATURE_LLM_LOG_ENABLED`; the Atlas ones follow the same naming — not verified on a deployment).
3. **Chat behaviour changes on deploy with the defaults**: the model gets two more tools (`show_view`, `propose_agent_plan`) and every action handler is guarded. Production has action cards on (`MEZO_COMPANION_ACTIONS_ENABLED=true`), so plan cards can appear as soon as the branch is live. A client that does not know `agent_plan` or `MessageResponse.atlas` must ignore them; check the current app before turning the two tools on (`atlas-view`, `atlas-agent-plan`).
4. **Action types**: `agent_plan` was added to `mezo.companion.actions.types`.
5. **Model routing**: task classes map to the two existing tiers; no new model id, key or provider.
   One new setting with a default: `mezo.atlas.experiment.alpha` (0.05), the chance level an experiment verdict must beat.
6. **Rollback**: switch the capability off (beans and endpoints disappear, stored rows stay); the tables can stay unused.
7. `main` has moved since the branch was cut; merge `main` into the branch and rerun the suite before merging the other way.

## 9. Known limits

Security and privacy limits: [ATLAS-INTELLIGENCE-SECURITY.md](ATLAS-INTELLIGENCE-SECURITY.md) §9. Evaluation gaps:
[ATLAS-INTELLIGENCE-EVALUATIONS.md](ATLAS-INTELLIGENCE-EVALUATIONS.md) §8. Others:

- Three experiment stores now exist side by side (legacy proactive, season, Atlas); the Atlas API lists the legacy ones read-only. Consolidation was not attempted.
- The planner's own proposal rules do not mention `propose_agent_plan`; the model reaches it through the tool catalogue only.
- Dashboard: habit progress is read from rows directly; a routine milestone is the streak only.
- Discoveries: when one outlier decides a verdict the raw verdict stays, flagged with an `outliers` reason; metric evidence references carry internal metric names.
- Review: several scenes are covered only by pure-function tests; interaction kinds `habit` and `action_plan` have no positive integration test.
- A twin read recomputes nothing statistical, but it does read every store on each call; there is no cache.
- No rate limiting, pagination beyond fixed caps, or background precomputation was added.
