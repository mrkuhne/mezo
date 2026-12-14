# Recon E — Memory lifecycle, background processing, privacy (rev b13456981)

Paths below are repo-relative; JAVA = `backend/src/main/java/io/mrkuhne/mezo/feature`, YML = `backend/src/main/resources/application.yml`.
Prod overrides (k8s/backend/deployment.yaml, per coordinator): MEMORY_SERVING_MODE=NEW (l.146), COMPANION on (l.148), embeddings openai text-embedding-3-small (l.170-176), REEMBEDDING_ENABLED=true batch 150 cron `0 5 * * * *` (l.178-182), PROACTIVE on (l.187), LLM_LOG on (l.200). Everything else = application.yml defaults.

## A. Lifecycle and background processing

### A.0 Infrastructure facts
- **No ShedLock / advisory lock / queue / outbox / dead-letter anywhere.** `backend/src/main/java/io/mrkuhne/mezo/techcore/configuration/SchedulingConfiguration.java:9-12` states "Single instance by design - no ShedLock until the app ever runs more than one replica". Only protections: Spring never re-enters one `@Scheduled` method; per-user idempotent bodies. Pool = 4 threads (`YML:37-45`, `spring.task.scheduling.pool.size: 4`). Master switch `mezo.techcore.scheduling.enabled: true` (`YML:545-546`); per-job beans gated by `mezo.techcore.cron.*.enabled` (`YML:547-717`, all true for the memory jobs below).
- `@Async` uses Boot's default `applicationTaskExecutor` (`techcore/configuration/AsyncConfiguration.java:12`; no `spring.task.execution.*` tuning in YML, grep: only `scheduling` under `task:`). Event handlers are in-JVM `@TransactionalEventListener(AFTER_COMMIT)`: a pod restart or a thrown error loses the event (all handlers `log.warn` and swallow). No retry; healing is by nightly sweeps only.
- Fan-out: `JAVA/auth/service/UserFanOut.java` runs each body per ACTIVE+onboarded user under `LlmActorContext.runAs`, catches `Throwable` per user (fan-out continues); `forEachUserAllowed` additionally filters by AI-credit gate (`UserFanOut.java:forEachUserAllowed`).
- Learning pause ("Most ne tanulj", mezo-rrjxe) is honoured by: DailySummaryService.generate (`JAVA/companion/service/DailySummaryService.java:110`), ProfileAssemblerJob (`.../profile/service/ProfileAssemblerJob.java:48`), QuarterlyReviewJob (`.../quarterly/service/QuarterlyReviewJob.java:103`), DayReviewWarmupJob (`.../service/DayReviewWarmupJob.java:42`), FactExtractionListener/TurnEmbeddingListener (`ChatTurnCompleted.learningPaused()`; `service/FactExtractionListener.java:32`, `embedding/TurnEmbeddingListener.java`), ChatDaySignalService (`reflection/service/ChatDaySignalService.java:46`), PatternDetectionService (`service/PatternDetectionService.java:56`), and the retrieval visibility SQL (`memory/repository/MemorySourceVisibilitySql.java` via `LearningPauseSql`).

### A.1 Job table (JAVA = feature/companion unless noted; times are server-local unless zone given)
| Job | file:line | Trigger / default cron (YML) | Enabled? | Reads / writes | LLM? | Idempotency | Concurrency | Error handling |
|---|---|---|---|---|---|---|---|---|
| DailySummaryJob | service/DailySummaryJob.java:56 | `mezo.companion.summary.cron` `0 20 2 * * *` (YML:1520); catch-up 7 days (YML:1521) | yes (`daily-summary-job`, YML:554-557) | L0 data (+people mentions, notes) -> `daily_summary`; embeds via MemoryEmbeddingWriter; also turn-embedding catch-up, NoteEmbeddingCatchUp (which runs MemorySourceRepair), NoteMentionCatchUp, TrainingNoteMentionSweep (l.80-128) | yes, cheap tier, `companion_daily_summary` (DailySummaryService.java:124) | existing row returned, never regenerated (DailySummaryService.java:113-116) | none | per-day/per-step try/catch, warn |
| ConsolidationJob weekly | service/ConsolidationJob.java:48 | `0 30 3 * * MON` (YML:1530), backfill 8 wks | yes (YML:626-629) | daily -> weekly `period_summary`, embed | yes (PeriodSummaryService) | per-period; existing rung kept | none | try/catch per rung (l.95-99) |
| ConsolidationJob monthly | :67 | `0 50 3 1 * *` (YML:1531), backfill 3 | yes | weekly -> monthly rungs | yes | same | none | same |
| ProfileAssemblerJob | profile/service/ProfileAssemblerJob.java:44 | `0 45 3 * * MON` (YML:1997) | yes + needs KNOWLEDGE_GRAPH switch | rebuilds the user PROFILE graph node (anchor quarter) from facts/decisions/graph | yes (render, 400 tok) | rebuild overwrites; skips on pause | none | try/catch per user |
| GraphMaintenanceJob | graph/service/GraphMaintenanceJob.java:49 | `mezo.companion.graph.cron` `0 20 3 * * *` (YML:1505) | yes | edge decay/prune/reinforce, candidate-node prune after 30 d (`candidate-max-age-days`, YML:1508), `reconcile` (promote/retract nodes from facts/goals), life-event + person extraction for yesterday | yes (LifeEvent/Person extraction) | reconcile is state-diff based | none | 4 independent try/catch blocks |
| MemoryReembeddingJob | memory/service/MemoryReembeddingJob.java:28 | `${MEZO_MEMORY_REEMBEDDING_CRON:0 10 4 * * *}` (YML:1311); **prod `0 5 * * * *` hourly** | default `false` (YML:1308), **prod true** | `memory_item` lacking a `memory_vector` of target version -> new vectors; batch 100 (prod 150) | embedding API only | only-missing selection (`reembedMissing`) | none | per-user log; no per-row retry besides next run |
| MemoryRetrievalRetentionJob | memory/service/MemoryRetrievalRetentionJob.java:30 | `0 50 3 * * *` (YML:1316), `retention-days: 30` (YML:1314) | yes (YML:711-712) | **hard-deletes** retrieval audit runs (`memory_retrieval_run` + results) older than 30 d | no | cutoff-based | none | fan-out catches |
| ProvenanceRetentionJob | service/ProvenanceRetentionJob.java:39 | `0 55 3 * * *` (YML:1166), 90 d | yes (YML:716-717) | NULLs `ai_message.tool_outcomes` older than 90 d (`scrubToolOutcomesOlderThan`) | no | idempotent | none | @Transactional, no catch (scheduler logs) |
| LlmLogRetentionJob | llmlog/service/LlmLogRetentionJob.java:35 | `0 40 3 * * *` (YML:829), `payload-days: 90` (YML:828) | yes | NULLs 4 prompt/response payload columns after 90 d (rows stay) | no | idempotent | none | - |
| FactMergeJob | service/merge/FactMergeJob.java:37 | `0 30 7 * * MON` Europe/Budapest (YML:1271) | yes (YML:647-650); credit-gated `FACT_MERGE` | duplicate/near-duplicate confirmed facts -> merge proposals / merges (`learned_fact` source=merge, `knowledge_fact.superseded_by`) | yes | `runFor` per user; forget withdraws open proposals (ForgetService.java:94) | none | per-user try/catch |
| KnowledgeRecheckJob | reflection/service/KnowledgeRecheckJob.java:38 | `0 20 9 1 1,4,7,10 *` (YML:1249) quarterly | yes | re-checks confirmed plan-less facts against data -> drift observations | yes (smart tier) | per fact budget-gated (quiet hours) | none | per-user try/catch |
| ReflectionJob | reflection/service/ReflectionJob.java:53 | `0 40 3 * * *` (YML:1238); catch-up 7 d | yes; credit-gated `NIGHT_SEARCH` | steps: text-signal catch-up, chat-day signals, evaluate hypotheses, effect links, propose hypotheses (l.63-67) | yes | steps idempotent by day | none | `step()` isolates each step (l.71-75) |
| QuarterlyReviewJob | quarterly/service/QuarterlyReviewJob.java:93 | `0 0 4 1 1,4,7,10 *` (YML:2007) | yes | season proposals + profile rebuild | yes | per quarter | none | try/catch; pause skip |
| PatternDetectionJob | service/PatternDetectionJob.java:27 | `0 40 2 * * *` (YML:2016), lookback 60 d | yes | statistical pair detection -> `pattern` rows | no (stats) | upsert | none | try/catch |
| FeedbackLearningJob | feedback/service/FeedbackLearningJob.java:28 | `0 10 3 * * *` (YML:1562), 30 d window | yes | rollups of user feedback on retrieval/messages | no | upsert | none | try/catch |
| FlagSweepJob | flags/service/FlagSweepJob.java:28 | `0 5 * * * *` hourly (YML:1572) | yes | composite flag evaluate+log | no | - | none | try/catch |
| DayReviewWarmupJob | service/DayReviewWarmupJob.java:36 | `0 30 2 * * *` (YML:~2753-2756), 3 d | yes | pre-assembles day review | yes | assemble per day | none | per-day try/catch |
| LearningPauseExpiryJob | feature/auth/service/LearningPauseExpiryJob.java:34 | `0 */10 * * * *` (YML:593) | yes | closes elapsed pauses | no | - | none | - |
| CharacterObservationJob | feature/character/service/CharacterObservationJob.java:32 | `mezo.character.observation.cron` `0 50 2 * * *` (YML:2821) | yes | observations onto core dimensions | yes | per-day | none | fan-out |
| CharacterCouncilJob | .../CharacterCouncilJob.java:30 | `0 */15 * * * *` (YML:2774) retry/lease (`lease-minutes:60`, `max-attempts:3`, YML:2786-2787) | yes | council/edition rows | yes | lease + attempt counter (only retry/lease mechanism in the codebase) | lease column | attempts capped |
| CharacterConferenceJob | .../CharacterConferenceJob.java:35 | `0 30 19 * * SUN` (YML:2827) | yes | weekly konzilium | yes | - | none | - |
| CharacterMonthlyJob | .../CharacterMonthlyJob.java:43 | Sunday 20:00, narrowed in code to 1st Sunday (YML:2842) | yes | monthly deep read; stale CHAPTER retire after 90 d (YML:2844) | yes | - | none | - |
| CharacterMaturityJob | .../CharacterMaturityJob.java:31 | `0 55 23 * * *` (YML:2835) | yes | maturity/portrait | no/yes | - | none | - |
| SzakertokDailyJob | .../szakertok/SzakertokDailyJob.java:39 | `0 40 5 * * *` Europe/Budapest (YML:2763) | yes (YML:572-575) | experiments/offers | yes | - | none | - |
| CharacterReplyRecoveryJob | .../CharacterReplyRecoveryJob.java:32 | fixedDelay `recovery-delay-ms: 60000` (YML:2813) | yes | retries stuck `character_reply` rows older than lease | yes | `service.retry` | none | - |
| TeamChatExpiryJob | .../chat/TeamChatExpiryJob.java:32,45,56 | expiry `0 10 4 * * *` (YML:2869), catch-up `0 20 * * * *` (2872), morning-release `0 0 7 * * *` (2874) | yes (YML:586-588) | expires team-chat threads (`expire-after-days:7`), releases overnight raises | no | - | none | - |
| TextSignalCatchUpService | reflection/service/TextSignalCatchUpService.java:42 | called from ReflectionJob (`catch-up-days: 7`, YML:1240) | with Reflexio on | re-extracts missing/stale text signals | yes | missing/stale detection | none | step isolation |
| NoteEmbeddingCatchUp | embedding/NoteEmbeddingCatchUp.java:~60-88 | called from DailySummaryJob; `note-batch-size: 200` (YML:1237 area) | with `embed-notes: true` | embeds journal/activity/check-in notes; **reaps** vectors whose source is gone (l.~84 doc "reap ALWAYS runs first"); then `sourceRepair.repair` (l.88) | embedding | compare stored vs candidate | none | per-row isolation |
| MemorySourceRepairService | memory/service/MemorySourceRepairService.java:22 | not scheduled; invoked by NoteEmbeddingCatchUp (nightly 02:20 per user) | yes | suppress orphaned `memory_item` (source deleted/forgotten/paused), re-project changed sources | embedding | `orphaned()`/`changed()` queries (`memory/repository/MemorySourceRepairQuery.java:20-91`) | row lock `findSourceForUpdate` | per-row try/catch |
| FactTextBackfillRunner | service/FactTextBackfillRunner.java:28 | startup, `mezo.companion.fact-text-backfill.mode: "off"` (YML ~1135) | off by default | one-shot rewrite of title-only facts | yes | plan/apply modes | - | - |
| KnowledgeBackfillRunner | KnowledgeBackfillRunner.java:34-45 (`CommandLineRunner`, @Order 220) | every startup | runs when companion on | promotes stuck confirmed observations (`patternService`) | no | selects `promotedFactId IS NULL` | - | per-row try/catch |

Post-turn event listeners (all AFTER_COMMIT + @Async, no retry): FactExtractionListener (`service/FactExtractionListener.java:29-30`) -> extraction LLM -> `learned_fact` candidates (inbox, NOT prompt-visible until the user confirms); PersonFactExtractionListener (`:29`); TurnEmbeddingListener (`embedding/TurnEmbeddingListener.java:33`); ChatMentionListener (`service/ChatMentionListener.java:47`); GraphPromotionListener (9 handlers, `graph/service/GraphPromotionListener.java:37-131`); MemoryProjectionListener (**sync AFTER_COMMIT**, `memory/service/MemoryProjectionListener.java:20,30`, swallows RuntimeException); Journal/Gratitude/Reflection/Decision embedding listeners; TextSignalListener (4 handlers); AboutMeUndoListener; MesoReviewListener; TeamChatFactMirrorListener (`character/service/chat/TeamChatFactMirrorListener.java:31`).

### A.2 Which memory processes exist
| Process | Exists? | Evidence |
|---|---|---|
| Consolidation (daily -> weekly -> monthly) | yes | ConsolidationJob.java:48,67; DailySummaryService |
| Profile regeneration | yes, weekly + quarterly | ProfileAssemblerJob.java:44; QuarterlyReviewJob.java:93 |
| Duplicate removal / merging | yes (facts only), weekly, proposals need user decision or auto merge | FactMergeJob.java:37 |
| Embedding regeneration | yes (versioned, hourly in prod) | MemoryReembeddingJob.java:28; prod cron `0 5 * * * *` |
| Outdated cleanup | partial: graph edge decay/prune and candidate prune (30 d), stale CHAPTER retire (90 d), team-chat expiry (7 d), quarterly fact re-check. **No expiry/TTL for knowledge_fact, memory_item, daily/period summaries** | GraphMaintenanceJob.java:49; YML:1508,2844,2869 |
| Temporal conflict resolution | partial: `knowledge_fact.superseded_by` + mute reasons (superseded/merged) and drift observations from quarterly re-check; no automatic "newer statement wins" at write time found | ForgetService.java:releaseSuperseded; KnowledgeRecheckJob.java:38 |
| Conversation compaction | no summarisation of an ongoing conversation; history is windowed (`conversation.history-messages: 80`, `history-max-chars: 100000`, YML~1067-1070) and older pages fetched on demand. Cross-conversation compaction = daily/weekly/monthly summaries | YML conversation block |
| Graph maintenance | yes | GraphMaintenanceJob.java:49 |
| Memory quality assessment | partial: retrieval audit + user feedback (MemoryItemFeedbackService, FeedbackLearningJob), shadow runner (MemoryShadowRunner), health query; no automated content-quality scoring | memory/service/*; FeedbackLearningJob.java:28 |
| Expiration | retrieval audit 30 d (hard delete), tool outcomes 90 d, LLM payloads 90 d, candidates 30 d, team chat 7 d. Nothing expires facts/summaries/vectors | YML:1314,1165,828,1508 |
| Orphan cleanup | yes for vectors/items: reap in NoteEmbeddingCatchUp + MemorySourceRepair (nightly, tied to DailySummaryJob success path); soft-deleted rows are never physically purged (grep: only retention SQL for audit/mail) | NoteEmbeddingCatchUp.java:88; MemorySourceRepairQuery.java |

### A.3 Consistency gaps (current conversation vs async memory)
1. Same conversation turn N -> N+1: covered by replaying the last 80 messages (`history-messages`), not by memory. OK.
2. A fact stated in turn N is **not** a prompt-visible fact in N+1: extraction is async (FactExtractionListener) and only creates an undecided `learned_fact` candidate; prompt blocks use only confirmed `knowledge_fact` with `includeInPrompt` (`service/KnowledgeFactService.java:229-262`). Intentional human gate; consequence: cross-conversation recall of a new fact waits for the user's confirm.
3. Turn embedding is async AFTER_COMMIT (`TurnEmbeddingListener.java:33-34`): a following turn may run before the vector exists; failure = warn + lost until DailySummaryJob catch-up (`DailySummaryJob.java:80-93`, window `summary.catch-up-days: 7`). Fact extraction has **no** equivalent catch-up: a failed or crashed extraction is silently lost.
4. Race with forgetting: ChatForgetService sets `extraction_blocked` first (`ChatForgetService.java:89-95`, flush takes the row lock "the gate waits on"); extraction re-checks gate after the LLM call (`FactExtractionService.java:~108`, `MessageExtractionGate.java:28`). Good ordering.
5. Graph and memory_item side effects of fact edits are async/swallowed (GraphPromotionListener.java:67-74, MemoryProjectionListener.java:30-38) and healed only by nightly reconcile (03:20) / source repair (02:20): staleness window up to ~24 h on errors.
6. Memory serving mode `NEW` in prod: dual-store (legacy `memory_embedding` + canonical `memory_item`/`memory_vector`); every write publishes a projection event; divergence is healed only by repair + hourly re-embed.

## B. Privacy, security, user control

### B.1 AuthN/AuthZ and tenant isolation
- Stateless JWT resource server; everything except login/register/health/prometheus/exercise images requires auth (`backend/src/main/java/io/mrkuhne/mezo/techcore/security/SecurityConfig.java:48-58`). CSRF disabled (bearer tokens, no cookies; l.46). Actuator only on the management port (l.50-52).
- userId always from the principal: controllers call `currentUserId.get()` (`techcore/security/CurrentUserId.java`, `feature/auth/service/CurrentUser.java:47+`) - e.g. `feature/companion/memory/controller/MemoryRetrievalController.java:26,32`. Grep for `@RequestParam/@PathVariable userId` in `*Controller.java`: none for user-data routes. The only controller taking a foreign `userId` filter is `LlmUsageController.listLlmCalls` (`feature/llmlog/controller/LlmUsageController.java:45-47`), guarded by `currentUser.requireOwner()` (CurrentUser.java:79-86).
- Roles: single `owner` flag (no ROLE_*, no `@PreAuthorize`; grep empty). The RAG memory explorer admin endpoints (`/admin/users/:id/memory`) were **retired 2026-11-19** (`docs/features/admin-memory-explorer.md` status: retired; code removed). The remaining cross-user read is the owner-only LLM log (full prompt/response payloads up to 90 d, includes memory blocks injected into prompts).
- Per-row isolation: every memory query carries `created_by = :owner`; the visibility predicate `MemorySourceVisibilitySql.predicate` repeats `s.created_by={owner}` on each source join (`memory/repository/MemorySourceVisibilitySql.java:~25-60`), plus pause/forgotten-turn exclusion. Isolation is by convention in each repository (no Postgres RLS found): a missing filter in a new query would leak. `ArchitectureTest` was not checked for this.
- Provider-bound traffic: user text, facts and summaries go to OpenAI (prod provider openai, embeddings text-embedding-3-small); this is a data-processor disclosure item, no per-user opt-out except Learning Pause.

### B.2 Encryption / transport
- In transit: ingress TLS via cert-manager Let's Encrypt (`k8s/ingress.yaml:9-23`, secret `mezo-tls`, host `46.225.112.172.sslip.io`). Postgres exporter uses `sslmode=disable` inside cluster (`k8s/postgres/exporter-deployment.yaml:27`). In-cluster app->DB TLS not configured (no ssl param in `YML:46-52` datasource URL).
- At rest: **no application-level encryption of memory/chat/health columns** (grep of `Cipher|AES`: only `feature/mail/service/MailCredentialCipher.java` for mailbox credentials). Postgres StatefulSet is plain `pgvector/pgvector:pg16` on a 5 Gi PVC (`k8s/postgres/statefulset.yaml:22,47-54`), no storage encryption configured in manifests (node-disk encryption not verifiable from repo). Backups: nightly `pg_dump` custom-format to the `postgres-backup` PVC, 14-day rotation (`k8s/postgres/backup-cronjob.yaml:12,32-37`), offsite pull by the admin Mac (comment l.5) - dumps unencrypted per manifests; **forgotten/soft-deleted data persists in these backups up to 14 d on-cluster, longer offsite**. Secrets are SealedSecrets (`k8s/postgres/sealedsecret.yaml`).

### B.3 Sensitive data (health)
- Health data (sleep, weight, medication, check-ins, food, training) is part of the daily digest sent to the LLM (`DailySummaryService.java:140-150` addTrain/addFuel/addSleep/addWeight/addMedication/addCheckIns), embedded to OpenAI, and stored in `daily_summary.narrative` / `memory_item.content` plain text. Fact extraction prompt explicitly collects "egeszsegi jellemzo" (health characteristic) facts (`FactExtractionService.java:58-67`). No separate sensitivity classification or consent screen found for the memory pipeline other than Learning Pause. (Extraction JSON schema in the fake LLM has a `sensitive` flag - `llm/FakeCompanionLlm.java:1326` - for person-fact extraction only; not verified in the real path.)
- Learning Pause: `auth/learning-pause` PUT/DELETE (`api/feature/auth/auth.yml:199,240`); durations/expiry in `feature/auth/service/LearningPauseService.java:109-120`, expiry job every 10 min. Paused day/turn/notes excluded from summaries, extraction, embeddings, retrieval (see A.0). It is a per-time-window opt-out, **not a persistent opt-out** and there is no "incognito conversation" flag (grep `incognito|temporary` found no conversation-level feature).

### B.4 User inspection, correction, deletion
| Capability | Endpoint / code | Notes |
|---|---|---|
| List/edit/delete knowledge facts | `DELETE /api/companion/fact/{factId}` (`api/feature/companion/companion.yml:794`) -> ForgetService.forgetFact (`service/ForgetService.java:48`) | soft delete + veto |
| Forget observation (pattern) | `DELETE /api/companion/observation/{patternId}` (companion.yml:1255) -> forgetObservation | |
| About-me (person fact) remove | `DELETE .../turn-memory/person-fact/{id}/about-me` (companion.yml:630) | |
| "Ezt ne jegyezd meg" chip / phrase | `ForgetIntent` (`service/ForgetIntent.java:19-41`, Hungarian regex only) -> `ChatService.java:842` -> ChatForgetService.forgetLatest/forgetAll (`:53,:75`) | blocks extraction of that user message, soft-deletes mentions, rejects candidates, forgets facts of turn |
| Delete conversation | `DELETE /api/companion/conversation/{id}` (companion.yml:225) -> `ConversationService.java:135-152` | deletes photos/files, soft-deletes conversation; **messages stay**, no fact/graph/summary cleanup; daily conversation cannot be deleted (l.137-141) |
| People, mentions | `DELETE /api/people/{id}`, `/mentions/{id}`, `/facts/{id}` (people.yml:88,153,200) | |
| Team chat remembered exception | `DELETE /api/character/team-chat/threads/{id}/remembered` (character.yml:730) | |
| Mute effects | companion.yml:1143 | |
| Account deletion | **none** (grep `deleteUser|AccountDeletion|gdpr|erasure` empty; api/feature/auth/auth.yml lists only login/register/me/language/change-password/onboarding-complete/learning-pause) | FKs are `on delete cascade` from `app_user` (e.g. `202609271200_mezo-d6ivw.6_memory_forget.sql:23`) so DB-side erasure is possible but not exposed |
| Data export | **none** (no export endpoint in api/) | GDPR Art.15/20 gap |
| Retrieval inspection by user | MemoryRetrievalController (feedback on results only) | no "show me what you remember" for memory_item itself beyond the Tudastar facts UI |

### B.5 Forget / deletion propagation (what actually happens)
```mermaid
flowchart TD
  U[User: forget fact / ne jegyezd meg / delete] --> A{path}
  A -->|DELETE fact| FS[ForgetService.forgetFact\nForgetService.java:48]
  A -->|forget phrase or chip| CF[ChatForgetService\nChatForgetService.java:53/75]
  A -->|delete conversation| CD[ConversationService.delete\nConversationService.java:135]
  FS --> V[memory_forget_veto: fact-text key\nvetoes re-extraction]
  FS --> KF[(knowledge_fact is_deleted=true)]
  FS --> SUP[release superseded originals\nwithdraw open merge proposals]
  FS --> EV[KnowledgeFactChangedEvent]
  EV -->|async AFTER_COMMIT, swallow errors| GR[GraphPromotionService.syncFact -> node archived]
  EV -->|async| TC[team-chat exception follows fact]
  KF -->|live read, no copy| RET[FactMemoryRetriever / prompt block: gone immediately]
  CF --> BLK[ai_message.extraction_blocked=true]
  BLK --> X1[extraction + turn embedding + mention listeners skip]
  BLK --> X2[retrieval SQL hides turn: MemorySourceVisibilitySql.forgottenTurn]
  BLK --> X3[nightly MemorySourceRepair suppresses memory_item\nitem.state=suppressed, vectors soft-deleted\ncontent text STAYS in memory_item]
  CF --> M[person_fact undo, candidate REJECT, mentions soft-deleted]
  CD --> CV[conversation is_deleted, photos/files removed]
  CV --> X3
  KF -.NOT propagated.-> DS[(daily_summary / period_summary narratives\nalready written - never regenerated)]
  KF -.NOT propagated.-> PR[(PROFILE node text: until next Monday rebuild)]
  KF -.NOT propagated.-> CH[(character claims/observations derived from chat)]
  KF -.NOT propagated.-> LL[(llm_call payloads 90 d, retrieval audit 30 d, backups 14 d+)]
  CD -.NOT propagated.-> FACT[(knowledge_fact / learned_fact / graph nodes learned from that chat)]
```
Verified table:
| Store | Removed on forget fact | Removed on forget turn | On conversation delete |
|---|---|---|---|
| knowledge_fact | soft delete (`ForgetService.java:94-96`) | n/a (turn facts forgotten by `forgetItems`, ChatForgetService.java:~115) | no |
| learned_fact (candidate) | merge proposals withdrawn (ForgetService.java:~103); veto prevents re-propose (FactExtractionService vetoed keys) | REJECT decision | no |
| memory_item / memory_vector (chat_turn) | n/a (facts retrieved live from knowledge_fact) | hidden at query time immediately; item suppressed + vectors soft-deleted only at next repair (02:20) `MemoryProjectionWriter.java:138-149` | suppressed by repair (`c.is_deleted` in visibility SQL) |
| legacy memory_embedding | n/a | skipped/ reaped by writer (`MemoryEmbeddingWriter.java:374-378`) | reaped by catch-up |
| graph nodes/edges | node archived async; edges decay | mentions soft-deleted | no |
| daily_summary / period_summary | **no** (immutable once written, DailySummaryService.java:113-116; period summaries built on dailies) | **no** (open issue mezo-tdabt: "already-written daily summaries" explicitly out of scope; only blocks future quoting via mention soft-delete) | no |
| knowledge portrait / PROFILE node | rebuilt weekly Mon 03:45 | same | no |
| character claims | no hook found (character package does not reference ForgetService) | no | no |
| retrieval audit | independent 30 d hard delete | independent | independent |
| llm_call payloads | 90 d NULLing | 90 d | 90 d |
| physical row deletion | none; all `@SQLDelete` soft deletes (e.g. `entity/KnowledgeFactEntity.java:31-32`, `memory/entity/MemoryItemEntity.java:39-40`) | | |

bd issues (read-only): **mezo-tdabt** (open P3, "forgotten chat turns still resurface via memory search and daily summary") - shipped partial fix 2e3aa2837; remaining: already-written daily summaries, in-conversation history, and acceptance item 9 (prod DB check after a live forget) never done; **mezo-570jb** (open P3) - ChatMemoryBlocks/PeopleRecall "fail-open" claim false for SQL errors: a failing read aborts the Postgres turn transaction, so memory block failure can break the chat turn.

### B.6 Prompt injection / memory poisoning
- Pipeline: user text -> extraction LLM (`FactExtractionService.java:58-97`, transcript = user + assistant text, unfenced) -> `learned_fact` candidate -> **human confirm** -> `knowledge_fact` -> raw `fact.getFactText()` appended to the system prompt (`KnowledgeFactService.java:229-241`). The human confirmation gate and "only what the user asserted" extraction instruction are the main defences; no sanitisation, length cap, delimiter, or "treat as data" fencing of fact text in the prompt (grep for sanitize/fence in companion: only `llm/TurnImages.java:37` neutralises brackets/`<<< >>>` for file text and `FakeCompanionLlm`/Mail `<<<MAIL` fences).
- Poisoning surfaces beyond the user himself: uploaded files/photos (neutralised in TurnImages), mail intake and Penz news (third-party content; fenced `<<<MAIL id=` in scorer prompts per FakeCompanionLlm.java:753, not traced into memory), assistant answers (included in the extraction transcript). Merged/rewritten facts (FactMerge, FactTextBackfill) are LLM output written to the same table; merges can create `knowledge_fact` rows without a per-row human confirm if auto-merge applies (`FactMergeService`, not read in depth).
- Single-tenant-per-prompt (no cross-user text in a prompt), so poisoning is self-inflicted unless a third-party-content path exists.

## C. Risk list
| # | Sev | Risk | Evidence |
|---|---|---|---|
| R1 | High | No account deletion and no data export (GDPR erasure/portability) | api/feature/auth/auth.yml paths; grep empty |
| R2 | High | "Forgotten" content survives: soft deletes everywhere, `memory_item.content` kept when suppressed, no purge job, DB backups 14 d + offsite | MemoryProjectionWriter.java:143-149; MemoryItemEntity.java:39; backup-cronjob.yaml:36 |
| R3 | High | Already-written daily/period summaries and PROFILE node keep forgotten content; forget of a turn/fact never regenerates them (known, mezo-tdabt, still open) | DailySummaryService.java:113-116; ProfileAssemblerJob.java:44 |
| R4 | Med | Conversation delete leaves facts, candidates, graph nodes, summaries derived from it; user may expect deletion = forgetting | ConversationService.java:135-152 |
| R5 | Med | Forget intent is a Hungarian-only regex; English phrasing not recognised | ForgetIntent.java:19-35 |
| R6 | Med | No encryption at rest at app level; DB/backup plaintext; app->DB and exporter use no TLS (`sslmode=disable`) | statefulset.yaml; exporter-deployment.yaml:27 |
| R7 | Med | Health data sent to OpenAI (summaries, embeddings, extraction) with no sensitivity gate; only Learning Pause opt-out | DailySummaryService.java:140-150; deployment.yaml l.170-176 |
| R8 | Med | No lock/queue/outbox: single-instance assumption; scaling to 2 replicas double-runs every cron and LLM spend; async events lost on restart; fact extraction has no catch-up | SchedulingConfiguration.java:9-12; AsyncConfiguration.java |
| R9 | Med | Memory block SQL failure aborts the turn transaction (mezo-570jb) | bd show mezo-570jb |
| R10 | Med | Owner can read every user's prompts/responses (90 d) through `/llm-usage` incl. memory blocks; single owner flag, no audit of those reads | LlmUsageController.java:45-51 |
| R11 | Low | Tenant isolation is by hand-written `created_by` predicates (no RLS) | MemorySourceVisibilitySql.java |
| R12 | Low | Fact text injected unfenced into system prompt; mitigated by confirm gate; auto-merge/backfill paths write LLM-authored text | KnowledgeFactService.java:238 |
| R13 | Low | Forget side effects on graph/memory are async-swallowed; heal only nightly (up to ~24 h) | GraphPromotionListener.java:67-74; MemoryProjectionListener.java:30 |
| R14 | Low | Character claims/observations have no forget hook | character package lacks ForgetService reference |
| R15 | Info | Prod hourly re-embedding (`0 5 * * * *`, batch 150) + embedding model switch means two vector spaces coexist until re-embed completes; guarded by version column | YML:1311, deployment.yaml:176-182 |
