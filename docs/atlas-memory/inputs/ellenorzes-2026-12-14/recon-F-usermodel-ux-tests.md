# Recon F — User modeling, iOS memory UX, tests and observability

Revision b13456981, worktree `mystifying-wilson-1bddbd`. Read-only. All paths are repo-relative. Backend paths are shortened to `B/` = `backend/src/main/java/io/mrkuhne/mezo/feature/`; tests `T/` = `backend/src/test/java/io/mrkuhne/mezo/feature/`; iOS `K/` = `ios/BoopKit/Sources/BoopCore/`.
Prod serving mode is NEW (`k8s/backend/deployment.yaml:146-147`); the yml default is SHADOW (`backend/src/main/resources/application.yml:1284`). The conversation-first prompt path is on (`application.yml:1068-1070`). A previous audit already sits in `docs/memory-audit/` (commit 01278513f), which I did not read.

---

## SCOPE 1 — User modeling and personalization

### 1.1 Representation inventory

"Verified" means typed in, or explicitly confirmed by, the owner. "Inferred" means model- or statistics-derived.

| # | Representation | Store | Producer | Verified / inferred | Structure |
|---|---|---|---|---|---|
| 1 | Account name | `app_user` | signup | verified | scalar, substituted into prompts as `{{NÉV}}` (`B/auth/service/PromptPersona.java:22`, `render` at line 59) |
| 2 | Biometric profile, latest weight, active goal | `biometric_profile`, `weight_log`, `goal` | user entry | verified | structured rows, rendered to text by `B/companion/service/PersonalBaselineContext.java:32-40` |
| 3 | Companion preferences: `aboutMe`, `customInstructions`, `useLearnedProfile`, `personality`, `stepsOpen`, `followUps` | `companion_preferences` (`B/companion/entity/CompanionPreferencesEntity.java:23-36`) | user | verified, free text | JSON-quoted free text plus enums |
| 4 | Knowledge facts ("Mit tud rólam Boop") | `knowledge_fact` (`B/companion/entity/KnowledgeFactEntity.java`) | sources `chat\|pattern\|manual\|weekly_review\|question\|team_chat\|person_fact\|merge` (`:35-52,86`) | mixed. A chat-extracted fact is a candidate (`FactCandidateService.java:33`, accept/refine/reject) and becomes a fact only after the owner decides. Facts also carry `owner_confirmed_at` ("Így van", `:146`), `reinforcement_count` (`:90`), `muted_reason` (`:133`), `valid_from/to` and `superseded_by`. | one natural-language sentence plus a category in `train\|fuel\|health\|life` and an owner persona in `szunya\|mocor\|falat\|deru\|mezo` (`:75,127`) |
| 5 | Knowledge portrait | `knowledge_portrait` (`B/companion/entity/KnowledgePortraitEntity.java`) | `B/companion/service/portrait/KnowledgePortraitService.java:52`, an LLM summary of facts, regenerated on read when a fingerprint changes. It needs at least 3 facts (`:27`). | inferred. It is only a UI artifact and is **not** injected into prompts (no caller outside the controller). | prose plus groups |
| 6 | Learned communication profile "[Rólad tanultam]" | the singleton `knowledge_node(kind=INSIGHT, source_kind='profile')`, `B/companion/profile/service/ProfileAssembler.java:47-60,154` | weekly smart-tier LLM synthesis (`ProfileAssemblerJob.java:44`) of feedback rollups, reviewed decisions and graph PATTERN/PREFERENCE titles | inferred | one prose paragraph, capped by `renderMaxTokens` |
| 7 | Character: dimensions, claims, observations, portraits, maturity | `character_dimension`, `character_claim`, `character_claim_revision`, `character_observation`, `character_portrait_revision` | 46 classes implement `CharacterDetector` (`B/character/detector/*Detector.java`). They are deterministic and stateless, and `DetectorRegistry.runAll` runs them (`B/character/detector/DetectorRegistry.java:19`). Signals feed one cheap-tier LLM call per expert persona that writes 0-3 observations (`B/character/service/CharacterObservationService.java:88,139-141`). The weekly konzílium (`CharacterConferenceService.java`) runs a proposal round, cross-talk and a verdict round that create, revise or retire claims. | inferred. Claim `confidence` is **LLM-assigned** and clamped (`ClaimProposal.java:15`, `ClaimRuling.java:7`), not computed. The owner can send feedback (`CharacterFeedbackService`). Stale claims go back to council after `staleClaimDays` (`StaleClaimReview.java:21-30`). | claim = sentence plus `confidence`, `status` (ACTIVE\|RETIRED), `sensitive`, `evidence` jsonb, `userFeedback`, `confidenceHistory` (`CharacterClaimEntity.java:41-109`) |
| 8 | Maturity | derived per dimension | `B/character/service/MaturityFormula.java:22`: `min(100, round(20·activeCount + 40·meanConfidence))` | formula, but its input is LLM confidence | scalar 0-100 |
| 9 | Patterns / insights | `pattern`, `pattern_event` (`B/companion/entity/PatternEntity.java:89-208`) | `PatternDetectionService` (Pearson `r/n/p`), `HypothesisPipelineService` (gather, propose and critique on the SMART tier, `kind=ai_hypothesis`, `confidence` = critique score), `HypothesisEvaluationService` (belief, `evidenceHits/Misses`) | statistically or LLM-inferred. The owner confirms or rejects in the inbox (`PatternService.decide`, `:111`). The first confirm promotes the pattern to a `knowledge_fact` of source `pattern` (`PatternService.java:149-155`). | structured (r, n, p, belief, testPlan jsonb) plus wording |
| 10 | Effect links | `effect_link` (`B/companion/reflection/entity/EffectLinkEntity.java:52-99`) | `EffectLinkCalculator` computes Cliff's delta in pure code, tagged days against untagged days (`:11-19`) | statistical, no LLM. Strength band and confidence tier are independent. | structured |
| 11 | Text signals and observations ("Észrevételek") | `text_signal`, plus open `pattern` rows | `TextSignalExtractor`, `KnowledgeObservationService`, `QuickNoticeService` | LLM-inferred, with a pre-screen (`QuickNoticePreScreen`) | short text |
| 12 | People memory | `person`, `person_fact`, `mention` (`B/people/entity/PersonFactEntity.java:50-58`) | `PersonFactExtractionService` (LLM), plus `MentionDetectionService` (deterministic name matching) | `confidence` low\|medium\|high is LLM-set. The owner can edit or undo (`updatePersonFact`, `undoPersonFact`). A fact can be copied into `knowledge_fact` ("Rólam is"). | structured plus sentence |
| 13 | Knowledge graph | `knowledge_node/edge` (`B/companion/graph/**`) | `GraphPromotionService`, `LifeEventExtractionService` (LLM), `PersonGraphEdgeAdapter`. Candidates need the owner's decision (`decideGraphCandidate`). | mixed | typed nodes and edges plus summary |
| 14 | Life goals | `lifegoal` feature, 12 endpoints (`api/feature/lifegoal/lifegoal.yml`) | the owner proposes goals (`proposeLifeGoal` is an LLM draft); the evaluation job scores pillars from signals (`LifeGoalScorer`) | verified goals, computed progress | structured |
| 15 | Episodic memory | `memory_embedding` (legacy) and `memory_item`/`memory_vector` (platform) | projection listeners over journal, check-in notes, turns, summaries | raw plus LLM summaries (daily, weekly and monthly consolidation: `DailySummaryJob`, `ConsolidationJob`) | embeddings plus text |
| 16 | Season, capacity, habits and intentions | domain tables | owner entry plus rules | verified or rule-derived | structured |

There is **no** single "user model" object. Understanding is spread over about 10 stores with different trust levels. The facts table is the only one that is both owner-gated and always injected.

### 1.2 Where each representation reaches an LLM prompt

The Boop turn is on the conversation-first path (`ChatService.routeAndAssemble`, `B/companion/service/ChatService.java:733-760`).

| Prompt section | Injection point | Content | Dynamic? |
|---|---|---|---|
| Stable system prompt | `stableSystemPrompt` (`ChatService.java:675`) | voice, with the Boop identity line swapped in, persona-substituted | static |
| Facts-always | `stableContext` (`ChatService.java:834`) calls `KnowledgeFactService.renderPromptBlock` (`KnowledgeFactService.java:229`, header `:56`) | **every** `include_in_prompt` fact, ordered by reinforcement count, then citation weeks, then recency, with a safety cap `facts.promptCap` (`:253-282`) | semi-static, cached prefix |
| `[Karakter]` dossier | `stableContext` calls `characterBlock` (`ChatService.java:1194`) calls `CharacterPromptAssembler.render` (`B/character/service/CharacterPromptAssembler.java:82`) | per dimension, a first-sentence portrait digest (once maturity clears `portraitMinMaturity`) plus ACTIVE claims, ranked `confidence × exp(-age/60d)`, with human confidence words, a sensitive flag, a `maxTotalChars` cap, and the last 5 user self-replies (`:99-103`) | nightly or weekly |
| `[Beszélgetés]`, "Ma — Boop látja" | `conversationContext` (`ChatService.java:810-824`), `dayBlock` (`:693-701`), `BoopDayContext.render` (`B/companion/service/BoopDayContext.java:324`) | sleep last night and the night before, resting HR and HRV against the 14-day usual, steps, today's check-ins, day goal, gym and sport today and tomorrow, meals and kcal so far, and more | per turn, deterministic |
| "Elmúlt napok" | `BoopDayContext.renderRecent` (`:136`) | recent days and the last logged values | per turn |
| `[Háttér — Boop látja]` | `ContextSnapshotAssembler.renderBoopBackground` (`B/companion/service/ContextSnapshotAssembler.java:225`) | profile and weight trend, goal, season, `[Kapacitás]`, life goals, mesocycle with kímélő mód, practice, medication | per turn |
| Personal context | `PersonalContextAssembler.assemble` (`B/companion/service/PersonalContextAssembler.java:31`), called at `ChatService.java:820` | `[Fiók]` plus `PersonalBaselineContext`, `[Rólam]` (aboutMe, JSON-quoted), custom instructions, `[Rólad tanultam]` (only if `useLearnedProfile`; `ProfilePromptAssembler.render` `:43`, header `:34`), `[Hangnem]` | per turn |
| `[Emberek]` | `PeopleSnapshotBlock.render` (`B/companion/service/PeopleSnapshotBlock.java:62`) in the chat snapshot, plus `PeopleRecall.recall` (`PeopleRecall.java:54`) for people named in the message | up to N people, with mention count this week and up to 3 facts each | per turn, deterministic |
| `[Emlékek]` ambient recall | `ChatMemoryContextAdapter.resolve` (`B/companion/memory/service/ChatMemoryContextAdapter.java:39`); NEW goes through `MemoryContextService.retrieveForServing` (`B/companion/memory/service/MemoryContextService.java:143`), with the legacy `PromptMemoryAssembler.recall` as fallback (`:78-81`) | hybrid dense, lexical, fact and graph retrieval. The block `[Emlékek]` is defined at `PromptMemoryAssembler.java:62`. | per turn, query-dependent |
| `[Összefüggések]` | `GraphPromptAssembler.assemble` (`B/companion/graph/service/GraphPromptAssembler.java:63`) | traversed graph nodes | per turn |
| `[Észrevételek]` | `ReflectionPromptBlock` (`B/companion/reflection/service/ReflectionPromptBlock.java:58`) | open observations Boop is "watching" | per turn |
| Memory honesty | `ChatService.memoryBlocks` (`:846`), `ChatMemoryBlocks.pauseBlock` (`B/companion/service/ChatMemoryBlocks.java:78`), `forgetBlock` | forgot-this-turn and learning-paused instructions | per turn |
| Tools (pull model) | `B/companion/tools/*` (`MemoryTools`, `InsightsTools`, `DayTools`, `TrainTools`, `FuelTools`, `PersonalRecordTools` and others, 75 tool definitions counted by grep) | the planner or answerer fetches sleep, meals, training, goals and similar on demand | pull |

How domain data reaches the model:
- Push, as deterministic text snapshots: BoopDayContext and ContextSnapshotAssembler. Sleep, meals, training, check-ins, capacity and the calendar are all in there. Calendar events carry times only, never titles (`BoopDayContext.java:62-65`).
- Pull, through the tool catalogue.
- Not-yet-persisted knowledge: everything the detectors and effect links find reaches chat only through the `[Karakter]` dossier, `[Észrevételek]`, or a confirmed pattern becoming a fact. Effect links have a hub endpoint (`listPersonEffects`) and I found no direct injection site. **Verify this with a grep of `EffectLinkService` consumers.** I saw only `EffectLinkService.java:406`, which mentions PeopleSnapshotBlock.

### 1.3 Observations for the audit
- **Verified and inferred knowledge are mixed in one prompt.** Facts are owner-gated and labelled "MEGERŐSÍTETT TÉNYEK". The `[Karakter]` header says "értelmezések, nem tények" (`CharacterPromptAssembler.java:56-59`), and the `[Rólad tanultam]` profile is only "nyersanyag". The separation is by header text, not by structure.
- **Confidence is mostly model-asserted.** Character claims, person facts and hypothesis scores come from an LLM. Only effect links and the pattern r/n/p are computed in code.
- **Facts-always has no relevance filtering.** Every enabled fact goes into the cached prefix, and the cap is a "safety brake" that only logs a WARN (`KnowledgeFactService.java:253-282`). Scale limit: prompt growth is linear in fact count.
- **The portrait is display-only.** It is a second LLM summary of facts that is never fed back, so it cannot drift into the prompts.
- **Decay.** Claims decay at 60 days, as a re-rank only (`CharacterPromptAssembler.java:RECENCY_DECAY_DAYS`). Facts do not decay and are ordered by reinforcement.
- **The learning-pause gate is a centralised cross-cutting control.** `LearningPauseRegistryTest` enumerates every learner and its gate (`backend/src/test/java/io/mrkuhne/mezo/LearningPauseRegistryTest.java:35-47`).

---

## SCOPE 2 — iOS memory UX

The iOS client is hand-written: a raw JSON client in `K/` plus a generated OpenAPI client (`ios/BoopKit/Sources/BoopAPI/openapi.yaml`, a copy of the backend contract). Matching is by operationId and path string, verified per line.

### 2.1 Screens and models mapped to endpoints

| UX capability | iOS view and model | BoopAPI call (file:line) | Backend operation |
|---|---|---|---|
| "Mit tud rólam Boop" page: shelves, group tiles, people | `ios/Boop/Tudas/TudasPage.swift`, `TudasStore`, entry `TudasEntryRow` at `ios/Boop/Shell/AccountSheet.swift:22`, `TudasPage.swift:37` | `K/Tudas/TudasClient.swift:12` | `GET /api/companion/fact` (`listFacts`) |
| Portrait ("Így ismerlek") | `TudasPage`/`TudasShelves` | `TudasClient.swift:42` | `GET /api/companion/portrait` |
| Fact edit | `TudasEditSheet` (`ios/Boop/Tudas/TudasFactSheets.swift:7`) | `TudasClient.swift:19` | `PATCH /api/companion/fact/{id}` |
| Fact delete ("felejtsd el") | `TudasFactPage.swift:69-75` | `TudasClient.swift:24` | `DELETE /api/companion/fact/{id}` |
| Fact confirm ("Így van") | `TudasFactPage.swift:202` | `TudasClient.swift:28` | `POST .../fact/{id}/confirm` |
| Fact evidence ("honnan tudom") | `TudasEvidenceCard` (`TudasFactSheets.swift:71`) | `TudasClient.swift:32` | `GET .../fact/{id}/evidence` |
| Fact usage ("leggyakrabban használt", "Még nem kellett") | `TudasFactPage.swift:105,224` | `TudasClient.swift:37` | `GET .../fact/usage` |
| "Igaz még?" review of candidates | `ios/Boop/Tudas/TudasReview.swift` | `TudasClient.swift:48,55` | `GET .../fact/candidate`, `POST .../candidate/{id}/decision` |
| People facts: edit, undo | Tudás people shelf | `TudasClient.swift:85,91,96` | `GET /api/people`, `PATCH`/`DELETE /api/people/{p}/facts/{f}` |
| Learning pause ("Most ne tanulj") | `ios/Boop/Tudas/TudasPause.swift` (row, sheet, strip) | `K/Tudas/LearningPause.swift:68-83` | `GET\|PUT\|DELETE /api/auth/learning-pause` |
| Chat history: list, create, rename, delete, messages | `ios/Boop/BoopChat/ChatDrawer.swift`, `ChatStore2` | `K/Chat/ChatAPI.swift:155-181` | `listConversations`, `createConversation`, `renameConversation`, `deleteConversation`, `listMessages` |
| Chat search (words and meaning) | `ios/Boop/BoopChat/ChatSearchResults.swift`, `K/Chat/ChatSearch.swift` | `ChatAPI.swift:283` | `GET /api/companion/search` |
| Streaming send | `K/Chat/ChatStream.swift:80-82` | | `POST .../message/stream` |
| "Mit kaptam meg" / source attribution per answer | `ios/Boop/BoopChat/ChatDetailSheet.swift` (tabs sources, memories, facts, council), `MemoryGroupsView`, `MemoryGistView`, `K/Chat/ChatMemoryText.swift`, `ChatMemoryGroups.swift` | `ChatAPI.swift:214` | `GET .../conversation/{id}/turn-memory?messageId=` (`TurnMemoryService`) |
| Hide or flag a recalled memory | `ChatDetailSheet.swift:18,315` (`onHide`) | `ChatAPI.swift:206` | `PUT /api/companion/memory/retrieval/{run}/result/{res}/feedback` (writes `memory_retrieval_feedback`) |
| "Felejtsd el" in chat | the deterministic `ForgetIntent` pre-screen on the backend (`ChatService.java:841`); iOS shows the forgotten and learned lists (`ChatAPI.swift:116`) | | |
| Forget everything learned in a conversation | `K/Chat/ChatAPI.swift:184` | | `POST .../conversation/{id}/forget-learned` |
| Remove a person fact from the turn view | `ChatAPI.swift:235` | | `DELETE /api/people/{p}/facts/{id}` |
| Answer thumbs up/down | `ChatAPI.swift:190,201` | | `listFeedback`, `putFeedback`, `deleteFeedback` |
| Deepen an answer | `ChatAPI.swift:139` | | `deepenMessage` |
| Preferences (personality, steps, follow-ups) | `ios/Boop/BoopChat/ChatSettingsSheet.swift:21-55` | `ChatAPI.swift:245,257` | `GET\|PUT /api/companion/preferences`. **The PUT replaces the whole row. `aboutMe`, `customInstructions` and `useLearnedProfile` are read and written back unchanged, with no UI to edit them** (`ChatAPI.swift:123-127`). |
| Patterns and graph candidate inbox, month summary, reviewed week ("A heted") | `ios/Boop/AHeted/AHetedPage.swift` | `K/AHeted/AHetedClient.swift:14-65` | `listPatterns`, `decidePattern`, `listGraphCandidates`, `decideGraphCandidate`, `getPeriodSummary`, `getMemoirArchive`, `getWeeklyReview`, `getMeWeek` |
| Experts ("Szakértők"): today card, page, claim feedback, experiments, prediction feedback | `ios/Boop/Szakertok/*`; `MaPage.swift:32,93` | `K/Szakertok/SzakertokClient.swift:9,13,21,38,52,58` | `getSzakertokToday`, `getSzakertokPage`, `submitCharacterClaimFeedback`, `tickSzakertokExperiment`, `putFeedback`, `decideSzakertokExperiment` |

Visible gaps in the iOS experience:
- There is no UI to edit "about me", custom instructions or the learned-profile switch (see the preferences row).
- There is no "what exactly is injected" preview. `GET /api/companion/personal-context` exists only in the backend.
- There is no manual "add a fact" action. `createFact` is never called (`grep` of `createFact` in `ios/` finds nothing).
- Team-chat threads and remembered-thread undo are not in the app (see 2.2).

### 2.2 Backend memory endpoints NOT called by iOS

Operations listed per `api/feature/**/*.yml`; "NOT" means no operationId or path match in `ios/Boop`, `ios/BoopKit/Sources/BoopCore`, `BoopLive` or `BoopWidgets`.

| Contract | Operations not called by iOS |
|---|---|
| `api/feature/companion/companion.yml` | `getCompanionPersonalContext` (`:93`), `getFlagTrace` (`:109`), `addPersonFactAboutMe` and `removePersonFactAboutMe` (`:604,632`), `previewForgetLearned` (`:656`; iOS only POSTs), `createFact` (`:735`), `patternMonitor` (`:1011`), `patternPairDetail` (`:1030`), `recoverObservations` (`:1060`), `listPersonEffects`, `muteEffectSubject`, `unmuteEffectSubject` (`:1091-1145`), `listObservations` (`:1166`), `replyToPattern` (`:1195`), `listKnowledgeObservations` (`:1236`), `forgetObservation` (`:1257`), `getMemoryOverview`, `listMemorySummaries`, `searchSimilarDays`, `getMemoryLlmUsage` (`:1414-1560`) |
| `api/feature/character/character.yml` | `getCharacterOverview`, `getCharacterDimension`, `getCharacterExperts`, `getCharacterFeed`, `bootstrapCharacter`, `listCharacterConferences`, `getCharacterConference`, `getCharacterRuns`, `getCharacterRun`, `getTeamEditions`, `getMaturityHistory`, `listCharacterReplies`, `createCharacterReply`, `retryCharacterReply`, `getCharacterCouncilStatus`, `getCharacterClaimRevisions`, `undoCharacterClaimRevision`, `getTeamChatDay`, `replyTeamChatThread`, `applyTeamChatAction`, `answerTeamChatThread`, `undoTeamChatRemembered` (`:29-732`). iOS uses only `szakertok/*` and the claim feedback. |
| `api/feature/memory-retrieval/memory-retrieval.yml` | `listMemoryRetrievalFeedback` (`:7`). iOS calls only the PUT (`:44`). |
| `api/feature/knowledge-graph/knowledge-graph.yml` | `listGraphNodes`, `archiveGraphNode`, `restoreGraphNode`, `listArchivedGraphNodes`, `countGraphEdges` |
| `api/feature/people/people.yml` | `createPerson`, `updatePerson`, `deletePerson`, `logMention`, `deleteMention`, `getFactsBySource`, `markPersonFactsSeen`, `decidePerson`. iOS calls get, patch fact and undo fact. |
| `api/feature/lifegoal/lifegoal.yml` | **all 12** (`listLifeGoals` through `evaluateLifeGoal`) |
| `api/feature/llm-usage/llm-usage.yml` | all 4 (`getLlmUsageSummary` and the rest) |
| `api/feature/proactive/proactive.yml` (insights-adjacent) | `getFeed`, `getMemoir`, `getWeeklySuggestion`, `getPredictions`, experiments, challenges, weekly-review `regenerate`, `lessons` and `digest`. The AHeted client calls only the weekly review and the memoir archive. |
| `api/feature/me-week/me-week.yml` | `getMeWeekTrend` |
| Chat actions | all four action operations are used (`confirm`, `undo`, `dismiss`, `today-workout`) |
| `api/feature/admin/admin.yml` | there are no memory operations at all. It has invites and users only (invite create/list/delete, users list, reset-password, setStatus). |

Reading: the team-chat ("csapatfal") remembered-thread feature, the character conferences, effect links, observations, life goals and the memory overview and similar-days endpoints were web-only surfaces and are **orphaned on the backend**. I did not run a reachability analysis of non-HTTP consumers. The backend still schedules their producers (council, team chat, edition jobs), so they cost LLM calls with no iOS consumer, except where their output reaches chat through `[Karakter]` or facts. Whether team-chat output is surfaced elsewhere (for example push) needs a check of `TeamChatPushPolicy`.

Admin memory explorer: **retired**. `docs/features/admin-memory-explorer.md` front matter says `status: retired`, dated 2026-11-19. `MemoryHealthQuery` (`B/companion/memory/repository/MemoryHealthQuery.java`) has **no remaining consumer**. A grep of `backend/src` finds only its own file. `MemoryObservatoryService` survives as the backend for the unused overview, similar-days and llm-usage endpoints (`B/companion/service/MemoryObservatoryService.java:84,183,197,224,264`). The `similar-days` path is also used by the `MemoryTools` chat tool (`SimilarDaysRecall`).

---

## SCOPE 3 — Tests and observability

### 3.1 Inventory (backend, `T/`)

About 484 test files match memory-related names. Selected, by area:

| Area | Unit (no DB) | Integration (Testcontainers, fake LLM) | Notes |
|---|---|---|---|
| Retrieval platform | `MemoryCandidateFusionTest`, `MemoryContextSelectorTest`, `MemoryQueryAnalyzerTest`, `MemoryKeywordQueryTest`, `LlmMemoryRerankerTest`, `RetrieverDeadlineTest` (all `T/companion/memory/`) | `MemoryContextServiceIT`, `HybridMemoryRetrieverIT`, `MemoryProjectionServiceIT`, `MemoryProjectionFailureIsolationIT`, `MemoryReembeddingIT`, `MemorySourceRepairIT`, `ChatAmbientRecallPolicyIT`, `MemoryRetrievalRetentionIT`, `MemoryRetrievalFeedbackApiIT`, `MemoryPlatformPersistenceIT` | execution and wiring |
| Legacy ambient recall | `PromptMemoryAssemblerTest` | `PromptMemoryAssemblerIT`, `ChatServiceAmbientRecallIT`, `AmbientRecallEvalIT`, `AmbientRecallTuningIT`, `ChatMemoryRolloutIT`, `ChatMemoryShadowRolloutIT` | |
| Facts | `FactTextComposerTest`, `FactUsagePlacesTest`, `CandidateSnoozeTest` | `KnowledgeFactServiceIT`, `KnowledgeFactPromptCapIT`, `KnowledgeFactMuteReasonIT`, `CompanionFactApiIT`, `CompanionFactCandidateApiIT`, `CompanionFactProvenanceApiIT`, `FactCandidateServiceIT`, `FactCandidateMergeDecisionIT`, `FactExtractionServiceIT`, `ConversationFactsIT`, `KnowledgePortraitApiIT` | |
| Forget and learning pause | `ForgetIntentTest`, `LearningPauseWindowTest`, `LearningPauseRegistryTest` | `ForgetServiceIT`, `ForgetVetoWritersIT`, `ChatForgetServiceIT`, `ChatForgetTurnIT`, `ChatForgetRecallIT`, `CompanionForgetApiIT`, `LearningPause*IT` (about 10, including `LearningPauseLeakMatrixIT`, `LearningPauseTaintIT`) | strong **negative-behaviour** coverage |
| Attribution and provenance | `AnswerAttributionTest`, `CouncilAttributionTest`, `TurnProvenanceTest` | `AnswerAttributionIT`, `CouncilAttributionIT`, `TurnMemoryServiceIT`, `CompanionTurnMemoryApiIT`, `ProvenanceRetentionJobIT` | |
| Profile and personal context | `ProfileAssemblerCapTest` | `ProfileAssemblerIT`, `ProfilePromptAssemblerIT`, `ProfilePromptAssemblerFailureIT`, `PersonalContextAssemblerIT`, `PersonalBaselineContextIT`, `CompanionAboutMeApiIT`, `AboutMeServiceIT` | |
| Character | `DetectorTest` (98 `@Test`), `CheckinTwoDetectorTest` (32), `MaturityFormulaTest`, `ObservationTextTest`, `CharacterExpertCatalogTest`, `DeliberationAssemblerTest`, `ExperimentResultRuleTest` | `CharacterObservationServiceIT`, `CharacterConferenceServiceIT`, `KonziliumProposalRoundIT`, `KonziliumVerdictRoundIT`, `CharacterPromptAssemblerIT`, `CharacterPromptWiringIT`, `ClaimLifecycleIT`, `CharacterClaimRevisionIT`, `CharacterMaturityIT`, `CharacterCouncilServiceIT`, `CharacterFeedbackIT`, plus the whole `T/character/chat/` team-chat set (19 files) | The 46 detectors share about 130 unit tests. The LLM stages use a fake. |
| Patterns, hypotheses, effects | `PatternGateTest`, `PatternWordingTest`, `EffectLinkCalculatorTest`, `HypothesisLifecycleTest`, `TestPlanValidatorTest` | `PatternDetectionServiceIT`, `HypothesisPipelineServiceIT`, `GroundedHypothesisPipelineIT`, `HypothesisEvaluationServiceIT`, `EffectLinkServiceIT`, `EffectMuteIT`, `KnowledgeRecheckServiceIT` | |
| People | `PeopleRecallTest`, `PeopleSnapshotBlockTest`, `PersonAffectTrendCalculatorTest` | `PeopleRecallIT`, `PeopleRecallFailOpenIT`, `PeopleRecallStreamIT`, `PersonFactServiceIT`, `MentionDetectionServiceIT`, `PersonExtractionServiceIT` | |
| Graph | `GraphPromptAssemblerTest`, `GraphEdgeLineRendererTest` | 33 ITs under `T/companion/graph/` (promotion, retraction, traversal, seed selection, fact opt-out) | |
| Life goals | `LifeGoalScorerTest`, `LifeGoalTriggerRulesTest`, `SignalCatalogTest` | `LifeGoalApiIT`, `LifeGoalEvalJobIT`, `LifeGoalCompanionAdapterIT` | deterministic scoring, no prose-quality check |
| Cross-user ownership | | about 47 files mention another user or ownership (for example `KnowledgeFactServiceIT`, `GraphApiIT`, `MemoryPlatformPersistenceIT`, `CompanionAboutMeApiIT`, `MemoryLlmUsageIsolationIT`) | per-endpoint isolation checks, plus the retrieval eval's `ownership` family |
| ArchUnit | `backend/src/test/java/io/mrkuhne/mezo/ArchitectureTest.java` | | layering only |

### 3.2 Eval harnesses (semantic quality)

| Harness | File | Measures | Runs by default? |
|---|---|---|---|
| Deterministic OLD vs NEW retrieval eval | `T/companion/memory/eval/MemoryRetrievalDeterministicEvalIT.java`, with `MemoryEvalMetrics.java` (recall@5, nDCG@5, MRR, context precision, ownership leaks, empty-query false positive) and `MemoryEvalMetricsTest.java` | ranking over **scripted vector geometry**, with no network embedder | yes, as an ordinary IT. It tests the plumbing and the metric maths, not real embedding quality (own javadoc, `:11-15`). |
| Ambient-recall table eval | `T/companion/AmbientRecallEvalIT.java:22-30`, `AmbientRecallTuningIT.java` | hand-seeded axis vectors: which gists enter the prompt, in what order. A regression net for `ambient-recall.*` tuning. | yes |
| Real-provider chat evals | `T/companion/service/ConversationQualityEvalIT`, `CompletePersonalContextEvalIT`, `ComplexPersonalQueryEvalIT` (`@Tag("eval")`, `:35,54,36`); `T/companion/eval/ToolSelectionEvalIT`, `ToneJudgeEvalIT`, `ModelCompareEvalIT`, `FastPathClassifierEvalIT`, `ChatActionEvalIT`. Datasets: `backend/src/test/resources/companion/conversation-quality-cases.json`, `tool-selection-cases.json`, `backend/src/test/resources/eval/model-compare`, `scripts/eval/model-compare-judge.mjs`. | tool-selection accuracy, tone via blind judge, personal-context answers. `ConversationQualityEvalIT` says "scores require a separate blind review". | **no.** `eval` is excluded by `mezo.excludedTestGroups` (`backend/pom.xml:56`), and a real API key is required. |
| **324-question holdout (mezo-i7x5v)** | **Dataset on main:** `backend/src/test/resources/eval/memory/v1/holdout.json` (324 queries, 300 sources, 9 families x 36: paraphrase, follow_up, exact_value, old_salient, near_negative, negation, superseded, empty, ownership), plus `development.json`, `tuning.json` (108 queries each), `review.json` (owner-approved, `reviewedAt 2026-09-05`, sha256), and a synthetic generator `SyntheticMemoryCorpusGenerator.java` (seed 20260904). **Harness NOT on main:** `MemoryRetrievalGeminiEvalIT`, `MemoryEvalGate` and `MemoryEvalReport` exist only on the unmerged branches `feat/memory-gemini-release-eval` and `feat/memory-eval-gate-rerun` (commits 5505285d9 and 666cf6e33; `git merge-base --is-ancestor 5505285d9 HEAD` is false). Results: `docs/research/raw/measurements/2026-09-17-memory-retrieval-gemini-eval.md` and `.json`. | recall@5 0.155 to 0.837, nDCG@5 0.130 to 0.709, MRR 0.120 to 0.659, empty-query false positives 0.833 to 0.000, ownership leaks 0, p95 367 to 375 ms. The aggregate was **FAIL** (recall below 0.85, context precision, p95 and unpriced embedding cost), and the owner overrode it on 2026-09-17. | The harness is **not reproducible from main** without checking out the branch. The corpus is synthetic (3 personas), not real user data. |

### 3.3 Coverage matrix

U = unit, IT = integration with fake LLM or embedder, EVAL = semantic-quality measurement, none = no test found.

| Area | U | IT | EVAL | Evidence |
|---|---|---|---|---|
| Dense, lexical and fusion retrieval (platform) | yes | yes | **yes, synthetic, real Gemini only on a side branch** | `MemoryCandidateFusionTest`, `HybridMemoryRetrieverIT`, `holdout.json` |
| Ambient recall tuning (legacy) | yes | yes | deterministic table | `AmbientRecallEvalIT` |
| Query rewrite and LLM rerank | yes | yes | not isolated (optional in the 324 run, which ran without rewrite or rerank) | `LlmMemoryRerankerTest` |
| Embedding lifecycle and re-embedding | no | yes | none | `MemoryReembeddingIT`, `NoteVectorLifecycleIT` |
| Fact extraction quality (does it extract the right facts) | no | yes (fake LLM) | **none** | `FactExtractionServiceIT`, `ChatExtractionFlowIT` |
| Fact merge and consolidation quality | no | yes | **none** | `FactCandidateMergeDecisionIT`, `ConsolidationJobIT` |
| Supersession and contradiction handling | no | partial | `superseded` and `negation` families in the holdout | `holdout.json` families |
| Forget and learning pause | yes | **strong** | n/a | `ForgetServiceIT`, `LearningPauseLeakMatrixIT`, `LearningPauseRegistryTest` |
| Cross-user isolation | no | yes, per feature | ownership family (0 leaks) | see above |
| Prompt injection into prompts (block present, ordered, capped) | yes | yes | no | `CharacterPromptAssemblerIT`, `ProfilePromptAssemblerIT`, `GraphPromptAssemblerIT`, `PeopleSnapshotBlockTest`, `PersonalContextAssemblerIT` |
| Prompt-injection safety of stored text | partial | `ChatMemoryBlocksFailOpenIT`, JSON-quoting in `PersonalContextAssembler`, sanitisers in `PeopleSnapshotBlock` | none | |
| Character detectors | **yes (about 130 unit tests)** | `CharacterObservationJobIT` | none. Whether a detector finds a real pattern is not measured. | `DetectorTest` |
| Character observations, claims and portrait (LLM prose quality) | no | yes with fake | **none** | `CharacterConferenceServiceIT`, `PortraitWriterTest` |
| Maturity formula | yes | yes | n/a | `MaturityFormulaTest` |
| Patterns and hypotheses | yes | yes | none. Hypothesis outcomes are tracked live (`HypothesisEvaluationService`). | `PatternGateTest`, `HypothesisEvaluationServiceIT` |
| Effect links | yes | yes | n/a (statistical) | `EffectLinkCalculatorTest` |
| People memory and recall | yes | yes | none | `PeopleRecallTest` |
| Knowledge graph | yes | **strong** | none | `T/companion/graph/` |
| Profile assembler (learned communication profile) | cap only | yes | none | `ProfileAssemblerIT` |
| Whole-answer personalisation quality | no | no | opt-in real-provider evals plus manual blind review | `ConversationQualityEvalIT`, `CompletePersonalContextEvalIT` |
| Turn provenance and attribution | yes | yes | none. "Is the attribution actually what the model used" is not measured. | `AnswerAttributionTest` |
| iOS memory UX | `BoopKit/Tests/BoopCoreTests/TudasClientTests.swift`, `TudasStoreTests.swift`, `LearningPauseTests.swift`, `ChatMemoryTextTests.swift`, `ChatMemoryGroupsTests.swift`, `ChatSearchTests.swift`, `SzakertokStoreTests.swift`, `BoopTests/SzakertokTextTests.swift` | no UI tests found for the Tudás screens | none | |

**Answer:** the tests mostly verify execution, wiring, isolation and the gating of learning. Semantic memory quality is measured in exactly one place, the retrieval ranking on a synthetic corpus, and the real-embedder run lives off main. Extraction, character, pattern, profile and attribution quality are **not** measured. The `ConversationQualityEvalIT` family leaves scoring to manual blind review.

### 3.4 Observability

| Mechanism | Where | What it gives |
|---|---|---|
| LLM call log | `llm_log_history` (`B/llmlog/entity/LlmLogEntity.java:45-220`) | per call: feature and operation tags (`LlmCallContext("character","observe","expert",...)`, `CharacterObservationService.java:140`), model, latency, status and error code, tool rounds, token counts, cost, and system prompt, history, user message and response text (truncated and scrubbed by `LlmLogRetentionJob`) |
| Usage endpoints | `LlmUsageController`; contract `api/feature/llm-usage/llm-usage.yml` (summary, breakdown, calls, call detail) | cost and volume per feature; **not called by iOS** |
| Per-user memory LLM usage | `GET /api/companion/memory/llm-usage` (`MemoryObservatoryService.java:264`) | not called by iOS |
| Retrieval audit | `memory_retrieval_run` (`B/companion/memory/entity/MemoryRetrievalRunEntity.java:39-91`: consumer policy, query mode, raw and rewritten query, embedding version, serving mode, `durationMs`, `retrieverTrace`, `errorCode`, `traceId`) and `memory_retrieval_result` (rank, selected, content snapshot, `ScoreBreakdownEnvelope`), written by `MemoryRetrievalAuditWriter.java:33` and pruned by `MemoryRetrievalRetentionJob.java:30` | full replay of why an item was recalled. No reader endpoint exists now. The explorer UI was retired. |
| Retrieval feedback (the only human quality signal) | `memory_retrieval_feedback` (`MemoryRetrievalFeedbackEntity.java:36-57`), written via the iOS hide or flag action | a thumbs-style signal per result, which can feed relevance analysis. **I found no job that aggregates it into a metric.** |
| Shadow mode | `MemoryShadowRunner`, `ChatMemoryContextAdapter.java:49-53` | the NEW engine ran beside OLD and was audited. Prod is now NEW. |
| Prompt trace | `MemoryPromptTraceQuery`, `TurnProvenance` (`:24`), `AnswerAttribution` (`:45`) persist per-turn recalled-memory and tool-outcome envelopes | per-turn provenance, served to the owner via `turn-memory` |
| Fact usage | `FactUsageService` / `getFactUsage` | how often each fact was cited |
| Character run log | `CharacterRunLog`, `character_run` | a run per detector, expert or council execution |
| Metrics (Micrometer, Prometheus) | actuator and `micrometer-registry-prometheus` (`backend/pom.xml:85-90`). Only `mezo_llm_fuse_tripped` (`B/llmlog/service/LlmBudgetService.java:105`), plus mail and penz health. | **There are no memory-quality metrics** (no recall, hit-rate, empty-recall, fallback-count or latency histograms for retrieval). |
| Logs | WARN on a fact-cap trim (`KnowledgeFactService.java:253-282`), on the NEW-to-legacy fallback (`ChatMemoryContextAdapter.java:~61-63`), and fail-open WARNs in the people, profile and pause blocks | |
| Owner alerts | `AdminAlertQuery.embeddingCallsSince` / `embedding_down` (from `docs/features/admin-memory-explorer.md` header note) | I did not verify this against code. |
| Orphan | `MemoryHealthQuery` has no consumer (see 2.2) | |

### 3.5 Is there a measurable definition of memory quality?

Partly:
1. **Retrieval quality** is defined and measurable: recall@5, nDCG@5, MRR, context precision, empty-query false positive rate, ownership leaks and p95 latency, against graded relevance in the 324-query holdout (`MemoryEvalMetrics.java`, `review.json` with the owner's approval and sha256). The release-gate thresholds were defined (nDCG and MRR above baseline, leaks 0, empty FP at most 0.05, recall at least 0.85, p95 at most 250 ms) but the gate class is on a side branch, and 2 of 4 failed gates were later called mis-specified by the owner decision (mezo-i7x5v).
2. **Production tracking is missing.** No scheduled eval, no live metric, and no job turning `memory_retrieval_feedback` or hypothesis hit rates into a dashboard.
3. **Everything above retrieval has no quality definition**: extraction precision (does a chat fact reflect what the user said), claim accuracy (the council self-audits, `[Karakter]` "önvizsgálat" lines, but there is no external ground truth), profile usefulness, and attribution fidelity.
4. **Pause and forget** are the best-defined behavioural guarantees: a registry test forces every learner to name its gate (`LearningPauseRegistryTest.java:35-47`).

### 3.6 Items I could not fully verify
- Whether effect links or team-chat output reach any prompt or push channel outside the pull tools (see 1.2 and 2.2).
- The `embedding_down` owner alert code. I only saw the doc note.
- The `docs/memory-audit/*` content. I only noted that it exists.
- The path-vs-operationId matching treats a generated-client method call as use only if its operationId appears in a Swift file. I hand-checked the mismatches listed in 2.2 (createFact, previewForgetLearned, replyToPattern, getCharacterOverview, graph archive, people create, memoir, lessons, digest, trend).
