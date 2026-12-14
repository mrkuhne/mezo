# Recon D - Memory data model (schema, FKs, indexes, prod stats)

Revision b13456981, worktree `mystifying-wilson-1bddbd`. Read-only. Sources: Liquibase changelogs under `backend/src/main/resources/db/changelog/{1.0.0,1.1.0}/script/*.sql`, JPA entities under `backend/src/main/java/io/mrkuhne/mezo/feature/**/entity`, and the **live prod schema** (`\d`, `pg_class`, `information_schema`, counts only - no content columns read). Prod facts are dated 2026-12-14. Where prod schema and changelog agree I cite the changelog; where I only observed it in prod I write "prod `\d`".

Conventions: `OwnedEntity` (`techcore/persistence/OwnedEntity.java:14-23`) supplies `created_by` (not null, not updatable), `is_deleted` (soft delete) and `created_at` to almost every table. Ownership column is `created_by` everywhere except `knowledge_portrait.user_id`, `credit_account.user_id`. Every memory table below has `created_by -> app_user(id) ON DELETE CASCADE` unless noted.

Prod: PostgreSQL with pgvector `0.8.4`, `pg_trgm 1.6`, `unaccent 1.1`, `pgcrypto 1.3` (`SELECT extname, extversion FROM pg_extension`). 227 base tables in `public`. 3 `app_user` rows, all ACTIVE; the chat/knowledge/person/character memory is effectively single-user (owner), while the generated artifacts (summaries, patterns, retrieval audit) cover all 3.

---

## 1. Per-table reference

Legend: PK = `id uuid default gen_random_uuid()` unless stated. "soft" = `is_deleted boolean`. Entity `@Table` line given for the JPA mapping.

### 1.1 Raw conversation (episodic source)

| Table | Columns of interest (type) | FKs (ON DELETE) | Indexes / unique | Notes |
|---|---|---|---|---|
| `ai_conversation` (entity `feature/companion/entity/AiConversationEntity.java:22`; DDL `1.0.0/script/202607031400_mezo-fnnq.2_create_ai_conversation_message.sql:4`) | `title varchar(120)`, `last_message_at`, `context_kind varchar(10)`, `context_date date`, `seed_pattern_id`, `channel varchar(8)` (`web`/`boop`), `daily bool` | `created_by`->app_user CASCADE; `seed_pattern_id`->pattern SET NULL (prod `\d`) | `idx_ai_conversation_created_by_last_message_at (created_by, last_message_at DESC)` (DDL:15) | soft. No summary column. Delete is soft only (`companion/service/ConversationService.java:135-153`: "nothing is purged"); daily conversation cannot be deleted (line 138-142). |
| `ai_message` (`AiMessageEntity.java:27`; DDL same file :17) | `role` (user/assistant), `content text`, `tool_calls jsonb`, `refs jsonb`, `recalled_memories jsonb`, `forgotten_memories jsonb`, `tool_outcomes jsonb`, `extraction_blocked bool`, `answer_mode`, `follow_ups jsonb`, `photo_ids jsonb`, `photo_note`, `file_id`, `served_smart`, `deeper_price_tenths` | `conversation_id`->ai_conversation CASCADE; `created_by`->app_user CASCADE | `idx_ai_message_conversation_id_created_at`, `idx_ai_message_created_by` (DDL:33-34) | soft. `recalled_memories` records which memory items were injected per answer (provenance of an answer, not of a fact). No embedding column, no per-message sentiment. |
| `chat_file` (`ChatFileEntity.java:24`; `1.1.0/script/202612101500_mezo-r36n9.314_chat_files.sql`) | `name`, `mime_type`, `size_bytes`, `read_mode` FILE/TEXT, `extracted_text`, `bytes bytea`, `model_bytes bytea`, `file_note` | `created_by` CASCADE (prod `\d`); **no FK to ai_conversation** | `idx_chat_file_owner_conversation` | hard-deleted with conversation (`ConversationService.java:149`). Prod: 0 rows. |
| `chat_photo_upload` | `image_id` PK, `created_by` | `created_by` CASCADE | pk only | Bytes live in `stored_image`. Prod: 0 rows. |
| `chat_action` | `conversation_id`, `message_id`, `type`, `payload jsonb`, `status`, `expires_at`, `executed_at`, `undo jsonb` | conv/msg/user all CASCADE | partial idx on conv, msg | Action cards, not memory. |
| `companion_message` | `message_date`, `kind` (morning/sleep/...), `content jsonb`, `generated_at` | user CASCADE | `uq_companion_message_created_by_date_kind` partial `WHERE is_deleted=false` | Generated feed output. Not embedded into memory (no kind in `ck_memory_embedding_kind`). |

### 1.2 Retrieval substrate (memory platform "new" + legacy)

| Table | Columns of interest | FKs | Indexes | Notes |
|---|---|---|---|---|
| `memory_item` (`companion/memory/entity/MemoryItemEntity.java:35`; DDL `1.0.0/script/202609041020_mezo-6dii.1_memory_platform.sql:10`) | `source_kind varchar(32)`, `source_id uuid`, `chunk_index int`, `title`, `content text`, `search_text text`, `occurred_on date not null`, `content_hash varchar(64)` (sha256 hex check), `schema_version int`, `topics text[]`, `people text[]`, `salience numeric(4,3) default .5 (0..1 check)`, `valid_from/valid_to date` (+`ck_memory_item_validity`), `state` (`active`/`suppressed`/`superseded`), `superseded_by uuid`, `provenance jsonb`, `search_vector tsvector GENERATED ALWAYS (to_tsvector('simple', search_text))`, `updated_at` | user CASCADE; `superseded_by`->memory_item SET NULL | `uq_memory_item_owner_source (created_by, source_kind, source_id, chunk_index)`; `uq_memory_item_id_created_by (id, created_by)`; `idx_memory_item_created_by_state_occurred_on`; `idx_memory_item_created_by_source`; GIN `idx_memory_item_search_vector` (DDL:53); GIN trigram `idx_memory_item_search_text_trgm` (DDL:54, `gin_trgm_ops`); `idx_memory_item_superseded_by` | soft + `state`. **Canonical retrieval row**, a projection of source tables: backfilled from `memory_embedding` (DDL:198-209, `provenance.sourceTable='memory_embedding'`), then kept in sync by `MemoryProjectionEvent` (`companion/memory/service/MemoryProjectionEvent.java:7`). No `source` FK to the real source row; `source_kind/source_id` are soft references (no FK). |
| `memory_vector` (`MemoryVectorEntity.java:30`; DDL:57) | `memory_item_id`, `embedding_version varchar(80)`, `provider`, `model`, `dimensions smallint` (`ck = 768`), `embedding vector(768)`, `embedded_content_hash`, `status` pending/ready/failed, `failure_code` | user CASCADE; `(memory_item_id, created_by)`->memory_item CASCADE | `uq_memory_vector_item_version (memory_item_id, embedding_version)`; **partial HNSW** `idx_memory_vector_embedding_hnsw USING hnsw (embedding vector_cosine_ops) WHERE is_deleted=false AND status='ready' AND embedding IS NOT NULL` (DDL:87-89; no `WITH (m, ef_construction)` -> pgvector defaults m=16, ef_construction=64, verified via `pg_indexes.indexdef`) | soft. Multiple embedding generations per item (versioned, per-provider). |
| `memory_embedding` (legacy; `companion/entity/MemoryEmbeddingEntity.java:38`; DDL `1.0.0/script/202607032033_mezo-fnnq.9_create_memory_embedding_pgvector.sql:9`) | `kind varchar(20)` (check list: chat_turn, daily_summary, weekly_summary, monthly_summary, journal_entry, reflection, gratitude, decision, activity_note, checkin_note, character_reply), `ref_id uuid`, `content text`, `embedding vector(768) NOT NULL`, `occurred_on date` | user CASCADE only | `uq_memory_embedding_kind_ref_id (kind, ref_id)` **not owner-scoped, plain unique constraint**; **HNSW** `idx_memory_embedding_vector (embedding vector_cosine_ops)` (DDL:30, no owner filter, defaults m/ef); btree `(created_by, kind, occurred_on DESC)` | soft. **Still the write-side of record**: `MemoryEmbeddingWriter` writes it, then publishes a projection to `memory_item`/`memory_vector` (`companion/embedding/MemoryEmbeddingWriter.java:395-410`, with hard-coded `salience 0.5` at :401 and `MemoryProvenanceEnvelope.empty()` at :402). Legacy chat recall (`PromptMemoryAssembler.java:8,115`, `MemoryEmbeddingAnnQuery.java:52,72`) still reads it when `serving-mode` is OLD/SHADOW (code default SHADOW: `application.yml:1284`; `ChatMemoryContextAdapter.java:49-56`). Prod runs NEW (all 277 retrieval runs `serving_mode='NEW'`). |
| `memory_retrieval_run` (`MemoryRetrievalRunEntity.java:28`; DDL:91) | `consumer_policy` (CHAT_AMBIENT, MORNING_BRIEFING, WEEKLY_MEMOIR, PREDICTION_EVIDENCE, REFLECTION, SIMILAR_DAYS, CHARACTER_EVIDENCE, EXTRACTION), `query_mode`, `raw_query text`, `rewritten_query`, `embedding_version`, `shadow_embedding_version`, `serving_mode` OLD/SHADOW/NEW, `duration_ms`, `retriever_trace jsonb`, `error_code`, `trace_id` | user CASCADE | `idx_memory_retrieval_run_owner_created_at`, `uq_..._trace_id`, `uq_..._id_owner` | **Retrieval history.** Physically purged after `audit.retention-days: 30` (`application.yml:1314`, job `MemoryRetrievalRunRepository.java:31`). |
| `memory_retrieval_result` (`MemoryRetrievalResultEntity.java:26`; DDL:122) | `run_id`, `candidate_kind`, `candidate_ref_id`, `memory_item_id`, `rank`, `selected bool`, `content_snapshot text`, `occurred_on`, `score_breakdown jsonb` | `(run_id, created_by)`->run CASCADE; `(memory_item_id, created_by)`->memory_item **SET NULL (memory_item_id)** | `uq_..._run_rank (run_id, rank)`, `idx_..._owner_item` | Stores a **copy of the memory text** (`content_snapshot`) -> forgotten text survives here up to 30 days. |
| `memory_retrieval_feedback` (`MemoryRetrievalFeedbackEntity.java:24`; DDL:153) | `run_id`, `result_id`, `memory_item_id`, `action` useful/irrelevant/suppress | composite CASCADE to result; item SET NULL | `uq_..._owner_result_active (created_by, result_id) WHERE is_deleted=false` | Per-retrieval user feedback. Prod: 0 rows. Feedback `suppress` flips `memory_item.state` (`MemoryItemFeedbackService.java:77`). |
| `message_feedback` (`feedback/entity/MessageFeedbackEntity.java:34`) | `artifact_kind` (chat_message, feed_message, weekly_review, memoir, prediction, day_review, meal_coach, team_chat_line,...), `artifact_id`, `verdict` up/neutral/down, `reason` (inaccurate/too_much/bad_timing/not_about_me) | user CASCADE | `uq (created_by, artifact_kind, artifact_id)` | Soft refs to artifacts (no FK). |
| `feedback_rollup` | `scope`, `window_days`, `stats jsonb`, `computed_at` | user CASCADE | `uq (created_by, scope, window_days)` | Derived aggregate. |

### 1.3 Facts (semantic memory)

| Table | Columns of interest | FKs | Indexes | Notes |
|---|---|---|---|---|
| `knowledge_fact` (`companion/entity/KnowledgeFactEntity.java:30`; DDL `1.0.0/script/202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:6` + ALTER at `202609041020_mezo-6dii.1_memory_platform.sql:180-192`) | `fact_text text`, `category` train/fuel/health/life, `source` (chat, pattern, manual, weekly_review, question, team_chat, person_fact, merge), `owner` (szunya/mocor/falat/deru/mezo = AI character), `reinforcement_count int`, `last_reinforced_at`, `include_in_prompt bool`, `pinned bool`, `valid_from/valid_to date`, `superseded_by uuid`, `conflicts_with uuid`, `provenance jsonb`, `muted_reason` (user/refuted/superseded/merged), `muted_at`, `source_person_fact_id`, `owner_confirmed_at` | user CASCADE; `superseded_by`,`conflicts_with` self-FK SET NULL; `source_person_fact_id`->person_fact **NO ACTION** | `idx_knowledge_fact_owner_pinned_validity (created_by, pinned, valid_from, valid_to)`; `uq_..._source_person_fact`; btree on superseded_by / conflicts_with; **no embedding, no tsvector, no trigram** | soft. **Only table with explicit fact-level temporal/supersession columns.** `ck_knowledge_fact_validity` enforces `valid_to >= valid_from`. Not projected into `memory_item` (prod `memory_item.source_kind` contains no `knowledge_fact`); retrieved through a separate path `FactMemoryRetriever`/`KnowledgeFactRetrievalQuery` (`companion/memory/service/FactMemoryRetriever.java`, `memory/repository/KnowledgeFactRetrievalQuery.java`). |
| `learned_fact` (`LearnedFactEntity.java:33`; DDL same file :27) | `candidate_text`, `derived_from_message_id`, `user_decision` accept/reject/refine, `refined_text`, `promoted_fact_id`, `category`, `source` (chat, weekly_review, merge), `week_start`, `evidence text`, `owner`, `snoozed_until`, `merge_member_ids uuid[]` | user CASCADE; `derived_from_message_id`->ai_message **SET NULL**; `promoted_fact_id`->knowledge_fact SET NULL | idx on (user, decision), (user, week_start), message, promoted | soft. **Candidate / review queue** for `knowledge_fact`; is the only place that links a fact to its source chat message (`derived_from_message_id`). 33 of 92 knowledge facts are reachable from a learned_fact; 59 (pattern-promoted, person_fact, manual) have no candidate row. |
| `fact_merge_ledger` (`FactMergeLedgerEntity.java:28`; `1.1.0/script/202609291800_mezo-d6ivw.10_fact_merge.sql:18`) | `member_key varchar(400)`, `kind` auto/proposal, `learned_fact_id` | user CASCADE; **learned_fact_id has no FK** | `uq (created_by, member_key) WHERE is_deleted=false` | Dedup ledger. |
| `memory_forget_veto` (`MemoryForgetVetoEntity.java:28`; `1.1.0/script/202609271200_mezo-d6ivw.6_memory_forget.sql:15`) | `domain` fact_text/pattern, `veto_key varchar(500)` (normalized text) | user CASCADE | `uq (created_by, domain, veto_key) WHERE is_deleted=false` | Tombstone preventing re-learning of a forgotten fact. Stores the normalized forgotten text itself (a residue). Prod: 0 rows. |
| `effect_mute` (same changelog :30) | `subject_kind` person/event, `subject_key`, `mode` muted/forgotten | user CASCADE | uq on subject | Prod: 0 rows. |
| `person_fact` (`people/entity/PersonFactEntity.java:27`; `1.1.0/script/202609261000_mezo-d6ivw.3_person_fact.sql:1`) | `person_id`, `kind` (preference, relationship_state, shared_activity, important_date, sensitivity), `fact_text varchar(300)`, `confidence` low/medium/high, `source_ref_kind` (chat_turn, nightly_day), `source_ref_id varchar(64)`, `active`, `include_in_prompt`, `seen_at` | person CASCADE; user CASCADE | `idx_person_fact_person_id`, `idx_person_fact_source_ref (created_by, source_ref_kind, source_ref_id)` | soft + `active`. `source_ref_id` is a varchar soft reference (no FK). |
| `pattern` (`PatternEntity.java:36`; `1.0.0/script/202607032245_mezo-fnnq.12_create_pattern.sql:6`) | `kind` statistical/ai_hypothesis/reflection, `pair_key`, `title`, `mechanism`, `evidence jsonb`, `r`, `n`, `p`, `confidence numeric(4,3)`, `belief numeric(4,3)`, `evidence_hits/misses`, `status` (proposed, monitoring, confirmed, rejected, refuted, dormant, forgotten, trivial), `promoted_fact_id`, `hypothesis_key`, `origin`, `last_detected_at`, `rechecked_at` | user CASCADE; `promoted_fact_id`->knowledge_fact SET NULL | uq `(created_by, kind, pair_key)`, uq `(created_by, hypothesis_key)`, status/last_detected idx | soft + status lifecycle. Calibrated confidence (Bayesian `belief`, hits/misses). |
| `pattern_event` (`PatternEventEntity.java:32`; `1.0.0/script/202608141000_mezo-tk88.1_create_pattern_event.sql`) | `pattern_id`, `kind` (snapshot, confirmed, monitoring, rejected, reinforced, promoted, observation, evidence, user_reply, revised, refuted, dormant,...), `occurred_at`, `payload jsonb` | pattern CASCADE; user CASCADE | `idx (pattern_id, occurred_at)` | **Append-only history** of a pattern's life (revision log). |

### 1.4 Graph, portrait, summaries

| Table | Columns | FKs | Indexes | Notes |
|---|---|---|---|---|
| `knowledge_node` (`companion/graph/entity/GraphNodeEntity.java:39`; `1.0.0/script/202608221600_mezo-b3pp.6_create_knowledge_graph.sql:6`) | `kind` PATTERN/PREFERENCE/GOAL/LIFE_EVENT/SEASON/INSIGHT/PERSON, `title varchar(120)`, `summary`, `status` candidate/active/archived, `source_kind`, `source_id`, `occurred_on`, `meta jsonb`, `user_archived_at`, `snoozed_until`, `updated_at` | user CASCADE | `uq (created_by, source_kind, source_id) WHERE source_id IS NOT NULL AND is_deleted=false`; `(created_by, status)` | A **derived projection** of other tables (prod source_kind: knowledge_fact 37, pattern 39, person 10, goal 5, extractor 16, quarterly 2, life_goal 1, profile 1). No embedding. |
| `knowledge_edge` (`GraphEdgeEntity.java:36`; same DDL :30) | `from_node_id`, `to_node_id`, `kind` TRIGGERS/PRECEDED_BY/SUPPORTS/CONFLICTS/RELATES_TO, `weight numeric(4,3)` (0..1 check), `evidence jsonb`, `last_reinforced_at` | nodes CASCADE; user CASCADE | `uq (created_by, from, to, kind) WHERE is_deleted=false`; btree on from, to | Typed relationship edges between nodes; no valid_from/valid_to. |
| `knowledge_portrait` (`KnowledgePortraitEntity.java:29`; `1.1.0/script/202612101500_mezo-r36n9.319_knowledge_portrait.sql:5`) | PK `user_id`, `text`, `groups jsonb`, `input_digest jsonb`, `fingerprint varchar(64)`, `generated_at` | user CASCADE | pk | One row per user; derived cache (overwritten, no history). |
| `daily_summary` (`DailySummaryEntity.java:27`; `1.0.0/script/202607032115_mezo-fnnq.10_create_daily_summary.sql`) | `summary_date`, `narrative text` | user CASCADE | `uq (created_by, summary_date) WHERE is_deleted=false` | Conversation/day summary (one per day). |
| `period_summary` (`PeriodSummaryEntity.java:36`; `1.0.0/script/202608231400_mezo-b3pp.13_create_period_summary.sql`) | `granularity` week/month, `period_start`, `summary_text` | user CASCADE | `uq_period_summary (created_by, granularity, period_start)` - **not partial**, includes soft-deleted rows | Hierarchical rollup. |
| `memoir` (`proactive/entity/MemoirEntity.java:28`) | `week_start`, `title`, `body`, `anchors jsonb` | user CASCADE | uq on week | Weekly AI "memoir" output. Not embedded. |
| `day_review` (`DayReviewEntity.java:38`) | `date`, `envelope jsonb`, `inputs_hash`, `computed_at` | user CASCADE | uq on date | Derived cache. |
| `weekly_score` | scores 0-100 | user CASCADE | uq on week | Metric rollup, not text memory. |

### 1.5 User-authored sources embedded into memory

| Table | Columns | Notes |
|---|---|---|
| `journal_entry` (`JournalEntryEntity.java:28`) | `occurred_on`, `text`, `source varchar(12)`, `client_ref` | soft. UPDATE trigger `trg_journal_entry_learning_pause_taint` -> `learning_pause_taint_mark('text')` (prod `\d`). Embedded as `memory_embedding.kind=journal_entry`. |
| `gratitude_entry` (`GratitudeEntryEntity.java:22`) | `occurred_on`, `text varchar(280)`, `life_area` | Same taint trigger. Kind `gratitude`. |
| `decision_entry` (`DecisionEntryEntity.java:29`) | `decided_on`, `decision_text`, `context_snapshot jsonb`, `review_due`, `reviewed_at`, `outcome_rating`, `outcome_text` | Same taint trigger. Kind `decision`. Prod: 0 rows. |
| `life_goal` (`LifeGoalEntity.java:26`) / `goal` (`GoalEntity.java:32`) | title, why_text, frame, dimension, status (draft...), start_date, target_date, activated_at, closed_at, obstacle_text, `if_then_plans jsonb` | **Not embedded** (no `memory_embedding.kind` for goals); reach memory only via `knowledge_node(kind=GOAL, source_kind=goal/life_goal)`. |
| `text_signal` (`reflection/entity/TextSignalEntity.java:39`; `1.0.0/script/202609071000_mezo-eq85.1_text_signal.sql:4`) | `source_kind` journal_entry/gratitude/chat_day, `source_id`, `occurred_on`, `content_hash`, `version int`, `mood/energy/stress smallint 1-5`, `confidence` sure/unsure, `people text[]`, `topics text[]`, `keywords text[]`, `provenance jsonb` | `uq (created_by, source_kind, source_id, version) WHERE is_deleted=false` - **versioned** extraction of mood/energy/stress (the only emotional-state columns). |
| `person` (`PersonEntity.java:32`) | `name`, `aliases text[]`, `relationship`, `affect_baseline` (positive/neutral/mixed/negative), `affect_trend int[]`, `known_facts text[]`, `ties text[]`, `notes`, `status` candidate/active/archived, `source_kind` manual/extractor/seed | **Entity table** (people). `known_facts text[]` duplicates `person_fact` rows. |
| `mention` (`MentionEntity.java:27`) | `person_id`, `ts`, `source` voice/camera/chip/text/chat, `excerpt varchar(500)`, `tone`, `intensity 1-3`, `context_label`, `source_ref_kind` (journal_entry, reflection, gratitude, decision, activity_note, checkin_note, chat_turn, workout_note, sport_note), `source_ref_id uuid` | person CASCADE; `uq (created_by, person_id, source_ref_kind, source_ref_id) WHERE source IN (text,chat)`. Person-to-source-message provenance (soft ref, no FK). |

### 1.6 Character council / team chat

| Table | Key columns | FKs | Notes |
|---|---|---|---|
| `character_dimension` (`character/entity/CharacterDimensionEntity.java:25`; `1.0.0/script/202608272000_mezo-1gim.1_create_character_tables.sql:7`) | `key`, `title`, `kind` CORE/CHAPTER/META, `portrait text`, `maturity 0-100`, `version int` | user CASCADE | A "chapter" of the user's portrait; current portrait text in place, history in revisions. |
| `character_claim` (`CharacterClaimEntity.java:29`; DDL :29) | `dimension_id`, `text`, `confidence numeric(3,2) (0..1)`, `status` ACTIVE/RETIRED, `proposed_by`, `evidence jsonb`, `sensitive bool`, `user_feedback jsonb`, `confidence_history jsonb`, `observed_from/observed_to date`, `valid_from/valid_to date`, `reviewed_at`, `answered_at`, `origin_conference_id` | user CASCADE; `dimension_id`->dimension **NO ACTION** | The richest "claim" model: confidence + history + sensitivity + observed window + valid window. Prod: 20 rows (18 ACTIVE, 3 sensitive, 3 with `observed_from`, 0 with `valid_from`). |
| `character_claim_revision` (`CharacterClaimRevisionEntity.java:24`; `1.1.0/script/202609211040_mezo-zwy6v_daily_council.sql:26`) | `claim_id`, `operation` NEW/UP/DOWN/RETIRE/REVISE/MOVE/REPLY, `before_snapshot jsonb`, `after_snapshot jsonb`, `reason`, `undone_at` | claim **NO ACTION**; user CASCADE | **Full before/after revision log with undo.** |
| `character_portrait_revision` (`CharacterPortraitRevisionEntity.java:23`; DDL :91) | `dimension_id`, `version`, `portrait`, `conference_id`/`reply_id` (exactly one, check) | dimension NO ACTION; reply NO ACTION | Versioned portrait text. |
| `character_observation` (`CharacterObservationEntity.java:26`; DDL :54) | `expert_key`, `dimension_keys jsonb`, `day`, `text`, `salience smallint 1-5`, `signals jsonb`, `consumed_by_conference_id` | user CASCADE | Atomic day-level observations with **integer salience**. Prod: 362 rows, 3 users. |
| `character_reply` (`CharacterReplyEntity.java:25`; `1.0.0/script/202609201120_mezo-njcgs_create_character_reply.sql`) | user's reply to an observation/claim/conference item: `source_type`, `source_id`, `source_evidence`, `source_text`, `text varchar(2000)`, `status`, `outcome` (UPDATED/WITHDRAWN/UNCHANGED/NEEDS_CLARIFICATION), `claim_id`, `discussion jsonb` | user CASCADE | Embedded as `character_reply` kind (prod: 1). |
| `character_run`, `character_conference`, `character_council_edition`, `character_maturity_week`, `character_szakertok_day`, `character_council_quota` | job/run bookkeeping and editions | all user CASCADE **except `character_council_quota` (no FK at all, retention-purged by day: `CharacterCouncilQuotaLedger.java:35`)** | Process tables. |
| `team_chat_thread` (`TeamChatThreadEntity.java:26`), `team_chat_line` (`TeamChatLineEntity.java:26`), `team_chat_exception`, `team_chat_exception_hit` (`1.1.0/script/202609261500_mezo-a9bo7_team_chat.sql`, `202609271000_mezo-d6ivw.7_team_chat_reply.sql`) | thread: `flag_key`, `owner_character`, `status`, `opened_at/closed_at`; line: `kind` OPEN/GUEST/RESOLVE/SKEPTIC/USER/REPLY, `character`, `body text`, `facts jsonb`; exception: `fact_text varchar(160)`, `keywords jsonb`, `knowledge_fact_id`, `source_thread_id`, `source_line_id`, `active`, `window_started_at` | user CASCADE; thread/exception cross-FKs NO ACTION; `knowledge_fact_id`, `source_line_id` have no FK | Character-to-user chat. Lines are **not** embedded into `memory_item`. Exceptions mint knowledge facts (`source='team_chat'`). Prod: 0 exceptions, 31 threads, 73 lines. |
| `companion_flag_log`, `companion_flag_trace` | `flag_key`, `source`/`outcome`, `evidence jsonb`, `occurred_at` | user CASCADE | Detector audit trail (what flags fired), not memory content. |

### 1.7 Preferences, learning controls, audit, account

| Table | Key columns | FKs | Notes |
|---|---|---|---|
| `companion_preferences` (`CompanionPreferencesEntity.java:16`) | `about_me varchar(4000)`, `custom_instructions varchar(4000)`, `use_learned_profile bool`, `personality` default/supportive/factual/data/strict, `steps_open`, `follow_ups` | user CASCADE; uq per user partial | The **explicit user-stated preferences** store. Prod: 0 rows (the owner has set none). |
| `learning_pause` (`auth/entity/LearningPauseEntity.java:20`; `1.1.0/script/202612101600_mezo-rrjxe_learning_pause.sql:5`) | `started_at`, `planned_end_at`, `ended_at`, `duration_choice` TODAY/UNTIL_MORNING/UNTIL_RESUMED, `end_reason`, `reminded_at` | user CASCADE | `uq_learning_pause_one_open (created_by) WHERE is_deleted=false AND ended_at IS NULL` (DDL:25). Prod: 0 rows. |
| `learning_pause_taint` (DDL `202612101700_mezo-rrjxe_learning_pause_taint.sql:6`) | PK `(source_kind, source_id)`, `created_by`, `tainted_at` | user CASCADE | Filled by **DB triggers** (`learning_pause_taint_mark(...)`) on `journal_entry`, `gratitude_entry`, `decision_entry` (prod `\d`); read via `LearningPauseRepository.java:34-40`. Marks items edited during a pause so extractors skip them. No `created_at`; prod: 0 rows. |
| `llm_log_history` (`llmlog/entity/LlmLogEntity.java:45`; `1.0.0/script/202607281200_mezo-2zyu_create_llm_log_history.sql:15`) | `feature`, `operation`, `entity_kind`, `entity_id`, models, tokens, `cost_usd`, **`system_prompt`, `user_message`, `response_text`, `conversation_history`** (full prompts incl. injected memory), `payload_scrubbed_at` | `created_by`->app_user **ON DELETE SET NULL** (DDL:52) | Retention: 4 payload columns NULLed after 90 days (`application.yml:826`, job `LlmLogRetentionJob.java:29`); metadata kept forever. After account delete the rows stay (user nulled) with metadata, and payloads until the scrub. Prod: 6081 rows, 611 scrubbed, 471 already user-less. |
| `app_user` | `email`, `password_hash`, `name`, `role`, `status` ACTIVE/DISABLED (`ck_app_user_status`, `1.0.0/script/202609021200_mezo-qw37.1_multi_user_accounts.sql:13`), `timezone`, `language`, `tokens_valid_from` | referenced by CASCADE FKs | Only disable (`AdminController.java:54` -> `AdminService.setStatus`). See section 6. |

---

## 2. Mermaid ER (key columns, real relationships)

```mermaid
erDiagram
    app_user ||--o{ ai_conversation : "CASCADE"
    app_user ||--o{ memory_item : "CASCADE"
    app_user ||--o{ memory_embedding : "CASCADE"
    app_user ||--o{ knowledge_fact : "CASCADE"
    app_user ||--o{ learned_fact : "CASCADE"
    app_user ||--o{ person : "CASCADE"
    app_user ||--o{ character_claim : "CASCADE"
    app_user ||--o{ llm_log_history : "SET NULL"
    app_user ||--o| knowledge_portrait : "CASCADE"
    ai_conversation ||--o{ ai_message : "CASCADE"
    ai_message ||--o{ learned_fact : "derived_from_message_id SET NULL"
    learned_fact }o--o| knowledge_fact : "promoted_fact_id SET NULL"
    pattern }o--o| knowledge_fact : "promoted_fact_id SET NULL"
    pattern ||--o{ pattern_event : "CASCADE"
    pattern ||--o{ ai_conversation : "seed_pattern_id SET NULL"
    knowledge_fact }o--o| knowledge_fact : "superseded_by / conflicts_with SET NULL"
    knowledge_fact }o--o| person_fact : "source_person_fact_id NO ACTION"
    person ||--o{ person_fact : "CASCADE"
    person ||--o{ mention : "CASCADE"
    memory_item ||--o{ memory_vector : "CASCADE (item,owner)"
    memory_item }o--o| memory_item : "superseded_by SET NULL"
    memory_retrieval_run ||--o{ memory_retrieval_result : "CASCADE"
    memory_item ||--o{ memory_retrieval_result : "memory_item_id SET NULL"
    memory_retrieval_result ||--o{ memory_retrieval_feedback : "CASCADE"
    knowledge_node ||--o{ knowledge_edge : "from/to CASCADE"
    character_dimension ||--o{ character_claim : "NO ACTION"
    character_claim ||--o{ character_claim_revision : "NO ACTION"
    character_dimension ||--o{ character_portrait_revision : "NO ACTION"
    character_reply ||--o{ character_portrait_revision : "reply_id NO ACTION"
    team_chat_thread ||--o{ team_chat_line : "NO ACTION"
    team_chat_exception ||--o{ team_chat_exception_hit : "NO ACTION"

    memory_item {
        uuid id PK
        uuid created_by FK
        varchar source_kind "soft ref, no FK"
        uuid source_id "soft ref, no FK"
        int chunk_index
        text content
        date occurred_on
        numeric salience "constant 0.5 in prod"
        date valid_from "never set in prod"
        date valid_to "never set in prod"
        varchar state "active|suppressed|superseded"
        uuid superseded_by FK
        jsonb provenance
        tsvector search_vector "generated"
    }
    memory_vector {
        uuid id PK
        uuid memory_item_id FK
        varchar embedding_version
        smallint dimensions "=768"
        vector embedding "HNSW cosine partial"
        varchar status
    }
    memory_embedding {
        uuid id PK
        varchar kind
        uuid ref_id "soft ref"
        text content
        vector embedding "HNSW cosine"
        date occurred_on
    }
    knowledge_fact {
        uuid id PK
        text fact_text
        varchar category
        varchar source
        varchar owner
        int reinforcement_count
        bool pinned
        date valid_from
        date valid_to
        uuid superseded_by FK
        uuid conflicts_with FK
        jsonb provenance
        varchar muted_reason
    }
    learned_fact {
        uuid id PK
        text candidate_text
        uuid derived_from_message_id FK
        varchar user_decision
        uuid promoted_fact_id FK
    }
    character_claim {
        uuid id PK
        text text
        numeric confidence
        bool sensitive
        date observed_from
        date valid_from
        jsonb confidence_history
    }
    ai_message {
        uuid id PK
        uuid conversation_id FK
        varchar role
        text content
        jsonb recalled_memories
    }
```

Not drawn because they are **soft references (no FK)**: `memory_item.(source_kind, source_id)` -> source rows; `memory_embedding.(kind, ref_id)` -> source rows; `memory_retrieval_result.candidate_ref_id`; `mention.source_ref_id`; `person_fact.source_ref_id`; `text_signal.(source_kind, source_id)`; `knowledge_node.(source_kind, source_id)`; `fact_merge_ledger.learned_fact_id`; `team_chat_exception.knowledge_fact_id`; `message_feedback.artifact_id`.

---

## 3. Representability table

Y = yes, structured column(s); P = partial / only in jsonb or one sub-store; N = no.

| Concept | Verdict | Evidence (table.column) |
|---|---|---|
| Atomic facts | **Y** | `knowledge_fact.fact_text` (one statement, `category`, `owner`); `person_fact.fact_text varchar(300)`; `character_claim.text`. |
| Raw messages | **Y** | `ai_message.content/role/created_at`; `team_chat_line.body`; `journal_entry.text`. Retained indefinitely (soft delete only). |
| Conversation summaries | **P** | `daily_summary.narrative` (one per user-day, not per conversation); `period_summary.summary_text` (week/month). No per-`ai_conversation` summary column; `ai_conversation.title` only. |
| Preferences | **P** | Explicit: `companion_preferences.about_me/custom_instructions/personality`. Inferred: `knowledge_node.kind='PREFERENCE'` (37 nodes), `person_fact.kind='preference'`. No generic preference key/value table; unused in prod (0 prefs rows). |
| Goals | **P** | `life_goal`, `goal` own tables (rich), but not embedded; in memory only as `knowledge_node.kind='GOAL'`. |
| User attributes (age, diet, injuries...) | **P** | `knowledge_fact.category` (train/fuel/health/life) free text; structured profile lives in domain tables (`biometric_profile`, `diet_settings`, `diagnosis`) outside the memory model. No typed attribute/value store. |
| Entities (people, places, things) | **P** | People: `person` (+`aliases text[]`, `relationship`). Generic entity: `knowledge_node` (7 kinds, `title/summary/meta`). No places/things/organisations table; `memory_item.people text[]`/`topics text[]` are untyped strings (prod: 3 items with people, 20 with topics of 312). |
| Entity relationships | **P** | `knowledge_edge.kind` (TRIGGERS/PRECEDED_BY/SUPPORTS/CONFLICTS/RELATES_TO, `weight`, `evidence`) between nodes; `person.relationship` enum; `person.ties text[]`. 82 edges, 54 are generic RELATES_TO. No predicate/triple model, no temporal validity on edges. |
| Source messages / provenance links | **P** | `learned_fact.derived_from_message_id` FK (only for chat-derived candidates; SET NULL on message delete); `mention.source_ref_kind/source_ref_id`; `person_fact.source_ref_*`; `memory_item.provenance jsonb` (`MemoryProvenanceEnvelope.java:11-18`: sourceTable, projectorVersion, conversationId, patternId...); `knowledge_fact.provenance jsonb`. **No FK** from `knowledge_fact` or `memory_item` to a message. Writer sets `MemoryProvenanceEnvelope.empty()` (`MemoryEmbeddingWriter.java:402`) although the column is filled with `sourceTable/projectorVersion` (all 312 prod items have non-empty provenance - from backfill/projector, not message ids). |
| Confidence | **P** | Calibrated: `pattern.confidence/belief/evidence_hits/misses`, `character_claim.confidence + confidence_history`. Categorical: `person_fact.confidence low/medium/high`, `text_signal.confidence sure/unsure`, `effect_link.confidence_tier`. **None on `knowledge_fact` or `memory_item`** (only `reinforcement_count`). |
| Importance | **P** | `memory_item.salience` exists but is **constant 0.500** for all 312 prod rows (`MemoryEmbeddingWriter.java:401`); `character_observation.salience 1-5` is real; `knowledge_fact.pinned`/`include_in_prompt`/`reinforcement_count` act as importance proxies. |
| Emotional significance | **P** | `text_signal.mood/energy/stress 1-5` (per journal/gratitude/chat-day); `mention.tone/intensity`; `person.affect_baseline/affect_trend`. Nothing on `memory_item`/`ai_message`. |
| Observation time (when learned/observed) | **Y** | `memory_item.occurred_on`, `memory_embedding.occurred_on`, `character_claim.observed_from/observed_to`, `text_signal.occurred_on`, `created_at` everywhere, `knowledge_fact.last_reinforced_at`. (`knowledge_fact` has no `observed_on`: only `created_at`.) |
| Temporal validity (valid_from/valid_to) | **P** | Columns exist on `memory_item`, `knowledge_fact`, `character_claim` with check constraints. Prod: `memory_item.valid_*` 0/312, `knowledge_fact.valid_*` 0/92, `character_claim.valid_from` 0/20. **Schema yes, never populated** (only `ClaimLifecycle.java:215,307` and `SzakertokProposer.java:232` ever call `setValidTo`; nothing sets it for `knowledge_fact`). |
| Historical versions | **P** | Versioned: `character_claim_revision` (before/after snapshots + undo), `character_portrait_revision.version`, `text_signal.version`, `pattern_event` log, `memory_vector.embedding_version`. **Not versioned**: `knowledge_fact.fact_text` (edit in place), `memory_item.content` (updated in place, `content_hash` only), `knowledge_portrait`, `daily_summary`, `person`. |
| Superseded facts | **P** | `knowledge_fact.superseded_by` (set by `PatternService.java:205`, `FactCandidateService.java:133`, `FactMergeService.java:180`) + `muted_reason='superseded'/'merged'`; `memory_item.state='superseded'` + `superseded_by` (constant defined `MemoryItemEntity.java:45` but no writer ever sets it - prod: 0 superseded items). |
| Retrieval history | **Y** | `memory_retrieval_run` + `memory_retrieval_result.score_breakdown/selected/rank/content_snapshot` + `memory_retrieval_feedback`; but purged after 30 days (`application.yml:1314`; prod earliest run 2026-11-14). Per-answer use also in `ai_message.recalled_memories`. `knowledge_fact` usage tracked via `FactUsageCountRow` queries (no dedicated column). |
| Sensitivity | **P** | `character_claim.sensitive bool` (3 of 20 prod rows), `person_fact.kind='sensitivity'`, `knowledge_fact.include_in_prompt`, `ai_message.extraction_blocked`. No `sensitivity` column on `memory_item`, `knowledge_fact`, `ai_message`. (`sensitivity_profile` is **food** sensitivity, `SensitivityProfileEntity.java:23` - unrelated.) |
| Explicit vs inferred | **P** | `knowledge_fact.source` (`manual`/`question` explicit vs `pattern`/`weekly_review`/`chat` inferred), `person.source_kind` manual/extractor/seed, `pattern.kind` + `origin`, `character_claim.proposed_by`, `knowledge_fact.owner_confirmed_at` (0 set in prod), `learned_fact.user_decision`. `memory_item` has no explicit/inferred marker. |

---

## 4. Duplicated data and competing sources of truth

1. **`memory_embedding` vs `memory_item` + `memory_vector`**: three physical copies of the same text/vector. `memory_embedding.content` is the write-side copy; `memory_item.content` + `search_text` are projections (`MemoryEmbeddingWriter.java:395-410`); `memory_vector.embedding` is a second copy of the vector (per generation); `memory_retrieval_result.content_snapshot` is a fourth copy for 30 days. The migration backfilled `memory_item` from `memory_embedding` once (DDL `202609041020_...:198-209`); thereafter an event projection keeps them synced. Prod drift: 7 source rows have a `memory_item` but no `memory_embedding` (daily_summary 5, chat_turn 2); 1 item has no ready vector; 288 embedding rows vs 312 items (chunking 17 items with `chunk_index>0`). `uq_memory_embedding_kind_ref_id` is not owner-scoped while `uq_memory_item_owner_source` is.
2. **Two vector generations in parallel**: prod `memory_vector` holds both `gemini-embedding-001-768-v1` (203) and `openai-text-embedding-3-small-768-v1` (311); 202 items have both. `memory_embedding.embedding` (Gemini-era, `application.yml:1276-1278`) is never re-embedded, so the legacy table vector space no longer matches the serving provider in prod (mezo-lb2yb). Legacy chat path would query the wrong space if `serving-mode` ever fell back to OLD.
3. **`learned_fact` vs `knowledge_fact`**: `learned_fact` is the candidate/decision queue, `knowledge_fact` the accepted store, linked by `learned_fact.promoted_fact_id`. Both carry `category`, `owner`, `source`. `knowledge_fact.source` has 8 values while `learned_fact.source` has 3, so "where did this come from" is answered differently per table. 59/92 knowledge facts have no `learned_fact` (pattern promotions, person facts, manual).
4. **`knowledge_fact` vs `pattern` vs `knowledge_node`**: `pattern.promoted_fact_id` -> `knowledge_fact`; `knowledge_node` mirrors `knowledge_fact` (37), `pattern` (39), `person` (10), `goal` (5) via `source_kind/source_id`. The graph is a projection with its own `title varchar(120)`/`summary`, so wording can diverge.
5. **`person.known_facts text[]` / `person.ties text[]` vs `person_fact` vs `mention` vs `knowledge_fact(source='person_fact')`**: four representations of "facts about a person" (prod: 11 persons, 11 person_facts, 35 mentions, 2 promoted knowledge facts).
6. **`memory_item` vs `knowledge_fact` retrieval**: knowledge facts are not in `memory_item` (no `source_kind='knowledge_fact'`); `FactMemoryRetriever` reads them with a separate query, then `MemoryCandidateFusion` fuses. `knowledge_fact` has no embedding or FTS, so fact retrieval is keyword/structured only.
7. **`character_claim` vs `knowledge_fact`**: two claim stores with different shapes. `character_claim` has confidence, history, sensitivity, observed/valid windows, revisions; `knowledge_fact` has none of those. `character_claim` text is not mirrored into `memory_item`/`knowledge_fact` (only `character_reply` is embedded).
8. **Summaries**: `daily_summary.narrative` (95) = `memory_item(kind=daily_summary)` (95) = `memory_embedding(kind=daily_summary)` (90); `period_summary` (24) = `memory_item(weekly+monthly)` (24). `memoir`, `day_review`, `knowledge_portrait`, `companion_message` are additional LLM-written summaries of the same period with no cross-references.
9. **`ai_message.recalled_memories jsonb`** duplicates the per-answer subset of `memory_retrieval_result` (and survives past the 30-day purge).
10. **`companion_preferences.about_me`** (explicit) vs `knowledge_fact(source=manual)` vs `knowledge_portrait.text` (derived): three "who am I" stores.

---

## 5. Prod stats (read-only, counts/sizes/dates only; 2026-12-14)

Sizes are `pg_total_relation_size`. "Users" = `count(DISTINCT created_by)` (`user_id` for portrait).

| Table | Rows | Users | Table+index size | min(created_at) | max(created_at) |
|---|---:|---:|---|---|---|
| app_user | 3 | 3 | 120 kB | 2026-06-14 | 2026-12-08 |
| ai_conversation | 45 (1 soft-deleted) | 1 | 72 kB | 2026-08-24 | 2026-12-14 |
| ai_message | 222 (113 user, 109 assistant) | 1 | 1440 kB | 2026-08-24 | 2026-12-14 |
| chat_file | 0 | 0 | 16 kB | - | - |
| companion_message | 450 | 2 | 928 kB | 2026-08-24 | 2026-12-09 |
| daily_summary | 95 | 3 | 104 kB | 2026-08-25 | 2026-12-14 |
| period_summary | 24 (19 week, 5 month) | 3 | 96 kB | 2026-08-31 | 2026-12-14 |
| day_review | 82 | 3 | 288 kB | 2026-09-04 | 2026-12-12 |
| memoir | 18 | 3 | 96 kB | 2026-08-30 | 2026-12-13 |
| **memory_item** | 312 (311 active, 1 suppressed; 17 chunk>0) | 3 | 2640 kB (1032 kB table, 1608 kB idx) | 2026-08-24 | 2026-12-14 |
| **memory_vector** | 514 (203 gemini, 311 openai; all `ready`) | 3 | 4560 kB | 2026-08-24 | 2026-12-14 |
| **memory_embedding** (legacy) | 288 | 3 | 2704 kB | 2026-08-24 | 2026-12-14 |
| memory_retrieval_run | 277 (all serving NEW) | 3 | 976 kB | 2026-11-14 | 2026-12-14 |
| memory_retrieval_result | 7917 (2292 selected) | 3 | 12 MB | 2026-11-14 | 2026-12-14 |
| memory_retrieval_feedback | 0 | 0 | 24 kB | - | - |
| message_feedback | 41 | 1 | 56 kB | 2026-08-24 | 2026-12-14 |
| knowledge_fact | 92 (0 deleted, 0 with valid_from/valid_to, 0 owner_confirmed, 87 non-empty provenance, 7 with superseded_by, 9 with muted_reason) | 1 | 184 kB | 2026-08-24 | 2026-12-10 |
| learned_fact | 58 (35 accept/refine promoted, 2 reject, 21 undecided) | 3 | 144 kB | 2026-08-24 | 2026-12-14 |
| fact_merge_ledger | 12 | 1 | 40 kB | 2026-11-16 | 2026-12-14 |
| memory_forget_veto | 0 | 0 | 24 kB | - | - |
| knowledge_node | 111 (99 active, 12 archived) | 1 | 144 kB | 2026-08-24 | 2026-12-10 |
| knowledge_edge | 82 (54 RELATES_TO) | 1 | 192 kB | 2026-08-25 | 2026-12-10 |
| knowledge_portrait | 1 | 1 | 48 kB | 2026-12-10 (generated_at) | 2026-12-10 |
| pattern | 113 | 3 | 416 kB | 2026-08-30 | 2026-12-14 |
| pattern_event | 2917 | 3 | 1512 kB | 2026-08-30 | 2026-12-14 |
| text_signal | 46 | 1 | 104 kB | 2026-09-07 | 2026-12-14 |
| effect_link / effect_mute | 5 / 0 | 1 / 0 | 40 kB / 16 kB | 2026-10-11 | 2026-10-12 |
| person / person_fact / mention | 11 / 11 / 35 | 1 | 48 / 56 / 96 kB | 2026-09-08 | 2026-11-12 |
| character_dimension / claim / claim_revision | 9 / 20 / 6 | 1 | 48 / 80 / 96 kB | 2026-08-31 | 2026-12-13 |
| character_observation | 362 | 3 | 416 kB | 2026-09-01 | 2026-12-14 |
| character_portrait_revision / character_reply / character_run | 14 / 1 / 222 | 1 / 1 / 3 | small | 2026-09-01 | 2026-12-14 |
| team_chat_thread / team_chat_line / team_chat_exception | 31 / 73 / 0 | 2 | 120 kB | 2026-09-26 | 2026-11-19 |
| companion_flag_log / companion_flag_trace | 145 / 498 | 3 | 192 kB / 240 kB | 2026-08-24 | 2026-12-14 |
| companion_preferences | 0 | 0 | 24 kB | - | - |
| learning_pause / learning_pause_taint | 0 / 0 | 0 | 24 / 16 kB | - | - |
| llm_log_history | 6081 (611 scrubbed, 471 user-less) | 3 | 39 MB | 2026-08-24 | 2026-12-14 |
| journal_entry / gratitude_entry / decision_entry | 7 / 16 / 0 | 1 | small | 2026-08-24 | 2026-09-29 |
| life_goal / goal | 1 / 5 | 1 | small | 2026-08-24 | 2026-11-20 |

(`knowledge_node` kinds in prod: PATTERN 39, PREFERENCE 37 [7 archived], LIFE_EVENT 16, PERSON 10, GOAL 6 [5 archived], SEASON 2, INSIGHT 1; 111 total.)

Vector indexes (prod `pg_indexes`): `idx_memory_vector_embedding_hnsw` partial HNSW cosine, default m/ef; `idx_memory_embedding_vector` full HNSW cosine, default m/ef. No IVFFlat anywhere. All vectors are 768-d (`ck_memory_vector_dimensions`, `memory_embedding.embedding vector(768)`).

Distribution facts: `memory_item.salience` min=max=0.500 (1 distinct value). `memory_item.source_kind` counts: chat_turn 126, daily_summary 95, checkin_note 35, weekly_summary 19, gratitude 16, journal_entry 7, reflection 7, monthly_summary 5, activity_note 1, character_reply 1. `text_signal`: 46 rows, 24 `unsure`. `memory_retrieval_run.query_mode`: RAW 271, REWRITE 6.

---

## 6. Account deletion

**Is there a delete-user path in the application?** No. `AppUserRepository` has no delete method (only name/email/language/last_seen updates, `feature/auth/repository/AppUserRepository.java:20-33`); `AdminController` offers create/list/delete **invites**, list users, reset password and `setStatus` (`AdminController.java:25-55`), where status is `ACTIVE|DISABLED` (`ck_app_user_status`, `202609021200_mezo-qw37.1_multi_user_accounts.sql:13`). A grep of `backend/src/main` for `deleteUser|deleteAccount|DELETE FROM app_user` finds nothing; the only `DELETE FROM app_user` is test support (`backend/src/test/java/io/mrkuhne/mezo/support/ResetDatabase.java:71`). A "disabled" account keeps every memory row and keeps being embedded/used. There is no export, no per-user purge job, and per-row deletion everywhere is soft (`@SQLDelete`, e.g. `ForgetService.java:96`, `ConversationService.java:132`) - the text stays in the row.

**Would a hard `DELETE FROM app_user` cascade to all memory tables?** At the SQL level, yes for every table I enumerated: I queried every public table with a `created_by` or `user_id` column (excluding `b1_backup_*`) against `pg_constraint`; all FKs to `app_user` are `ON DELETE CASCADE` except:

| Table | Behaviour on user delete | Memory impact |
|---|---|---|
| `llm_log_history` | `ON DELETE SET NULL` (DDL `202607281200_mezo-2zyu_create_llm_log_history.sql:52`) | Rows survive with `created_by NULL`; `system_prompt`, `user_message`, `response_text`, `conversation_history` (containing memory excerpts and chat) remain until the 90-day scrub (`application.yml:826`). Prod already has 471 such rows. |
| `pantry_catalog` | SET NULL | Not memory. |
| `character_council_quota`, `medication`, `medication_dose`, `pantry_item_definition_archive`, `workout_timing_profile` | **no FK on `created_by`** | Orphans survive. `medication`/`medication_dose` are health data (not AI memory); `character_council_quota` is retention-purged by day. |

Intra-user FKs without ON DELETE (NO ACTION): `character_claim->character_dimension`, `character_claim_revision->character_claim`, `character_portrait_revision->dimension/reply`, `team_chat_line/exception/exception_hit` cross-FKs, `knowledge_fact.source_person_fact_id->person_fact`. Because every referencing and referenced row is itself removed by the same user-delete cascade statement, NO ACTION is evaluated at statement end and should not block; the test helper `ResetDatabase.java:71` exercises a cascade delete of non-owner accounts against the full schema, which is indirect evidence but I did not run a deletion (read-only). Not covered by FK cascade because they are not DB rows: image bytes in `stored_image` (has FK, cascades), but any external stores (LLM provider logs, Notion) are out of scope here.

**Targeted forgetting (per fact) is weaker than it looks**: `ForgetService.deleteAndVeto` soft-deletes the `knowledge_fact` and writes the normalized text into `memory_forget_veto.veto_key` (`ForgetService.java:94-96`, veto DDL `202609271200_mezo-d6ivw.6_memory_forget.sql:15`); the `memory_item`/`memory_embedding` copies of source text are suppressed/soft-deleted, not erased; `learned_fact.candidate_text`, `memory_retrieval_result.content_snapshot` (30 days), `llm_log_history` payloads (90 days) and `ai_message.recalled_memories` keep copies. Conversation delete is soft (`ConversationService.java:132`) and only chat files/photos are hard-deleted.

---

## 7. Notable gaps and risks for the audit (data-model level)

1. Temporal validity and supersession are **modelled but not exercised** for the main stores: 0/312 `memory_item` and 0/92 `knowledge_fact` have `valid_from/valid_to`; `memory_item.state='superseded'` has no writer; `salience` is a constant.
2. No provenance FK from facts/items to the originating message; only `learned_fact.derived_from_message_id` (nullable, SET NULL) and jsonb provenance.
3. `knowledge_fact` (the "curated facts" store) has no embedding, FTS or confidence; recall relies on structured filters plus fusion.
4. Dual embedding generations and a legacy `memory_embedding` still on the write path; legacy table's vector space (Gemini) differs from prod serving (OpenAI).
5. `period_summary` unique constraint `uq_period_summary` is not partial on `is_deleted` (all other uniques are `WHERE is_deleted=false`).
6. `uq_memory_embedding_kind_ref_id` is globally unique (not per owner) and `memory_embedding` HNSW has no owner partitioning (owner filter applied post-ANN; relevant once more than one user is active).
7. No application-level account deletion or export; `llm_log_history` is the one memory-bearing table that outlives its user.
