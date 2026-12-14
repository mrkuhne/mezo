# Recon C: Memory READ / RETRIEVAL pipeline (Mezo backend, rev b13456981)

All paths are repo-relative under `backend/src/main/java/io/mrkuhne/mezo/feature/companion/` (abbrev. `C/`) unless stated. Config = `backend/src/main/resources/application.yml` (abbrev. `yml`). Prod = `k8s/backend/deployment.yaml` (abbrev. `k8s`). Prod overrides are LIVE; yml defaults are dev/test only. Test profile forces `serving-mode=OLD` (`backend/src/test/resources/application.properties:34`).

## 0. Verdict table

| Component | Status | Evidence |
|---|---|---|
| Unified platform retrieval (dense+lexical+graph, RRF, selector, renderer, audit) serving chat | IMPLEMENTED, live in prod (`NEW`) | `k8s:146-147` `MEZO_MEMORY_SERVING_MODE=NEW`; `C/memory/service/ChatMemoryContextAdapter.java:56` |
| Serving-mode default in code | `SHADOW` (`yml:1284` `${MEZO_MEMORY_SERVING_MODE:SHADOW}`) | legacy serves, new runs async for audit only |
| Facts retriever in chat | IMPLEMENTED BUT UNUSED for chat (skipped by `RecallShape`); used by other policies | `C/memory/config/MemoryPlatformProperties.java:76-78`, `C/memory/service/FactMemoryRetriever.java:35-40` |
| Graph retriever | IMPLEMENTED, on (`mezo.feature.knowledge-graph.enabled: true`, `yml:470-471`) | `C/memory/service/GraphMemoryRetriever.java:16-21` |
| LLM query rewrite | PARTIALLY IMPLEMENTED: only for rule-detected CONTEXT_DEPENDENT turns | `C/memory/service/MemoryQueryPreparer.java:41` |
| LLM reranker | IMPLEMENTED BUT UNUSED: `reranker.enabled: false` (`yml:1357`), no prod override | `C/memory/service/LlmMemoryReranker.java:65` |
| `serving.item-max-chars: 600` | IMPLEMENTED BUT UNUSED: bound in properties (`MemoryPlatformProperties.java:115`) but read nowhere in `src/main` (grep: only the record) | grep |
| Salience / topics / people columns as ranking signals | IMPLEMENTED BUT UNUSED: every writer passes constant salience 0.5, empty topics/people (`C/embedding/MemoryEmbeddingWriter.java:399-401`, `C/memory/service/MemorySourceRepairService.java:33-35`); fusion salience term is therefore always 0 | |
| Feedback (`memory_retrieval_feedback`) effect on ranking | PARTIALLY: only `suppress` sets `state='suppressed'` (excluded by `i.state='active'`); other actions stored, never read by retrieval | `C/memory/service/MemoryItemFeedbackService.java:43-80` |
| Hard time filter from natural language ("tegnap", "múlt héten") | NOT IMPLEMENTED: only ISO `YYYY-MM-DD` literals parsed | `C/memory/service/MemoryQueryAnalyzer.java:30,53-56,72-83` |
| Multi-hop graph | IMPLEMENTED (max-hops 2) | `yml:1487`, `C/graph/repository/GraphTraversalQuery.java:67-102` |
| Legacy pgvector path (`PromptMemoryAssembler` over `memory_embedding`) | IMPLEMENTED; serves OLD/SHADOW and is the fail-back in NEW | `C/memory/service/ChatMemoryContextAdapter.java:50,53,69-72,75-82` |
| Retrieval audit (run/result rows) | IMPLEMENTED, synchronous in the chat path | `C/memory/service/MemoryRetrievalAuditWriter.java:36-86` |
| `MemoryRecallService` | does not exist (retired; mentioned in `MemoryContextService.java:252` javadoc) | |

## 1. Serving modes and what serves the chat prompt

`C/memory/dto/RetrievalServingMode.java`: `OLD`, `SHADOW`, `NEW`.

- Switch: `ChatMemoryContextAdapter.resolve` (`C/memory/service/ChatMemoryContextAdapter.java:39-58`). Request is always built as `ConsumerPolicy.CHAT_AMBIENT`, budget `serving.chatMaxTokens` (line 44-46).
- `OLD` (`:50`): legacy only: `legacy()` (`:75-82`) = `PromptMemoryAssembler.recall` (pgvector `memory_embedding` ANN, per-kind-group caps, `similarity × exp(-age/τ)`; `yml:1439-1483`) + `GraphPromptAssembler` + `KnowledgeFactService.renderPromptBlock`.
- `SHADOW` (`:51-55`, code default): legacy serves; `MemoryShadowRunner.submit` (`C/memory/service/MemoryShadowRunner.java:24-45`) runs the unified retrieval async on `applicationTaskExecutor`, audits it (`serving_mode=SHADOW`), result discarded; failure swallowed.
- `NEW` (`:56`, `unifiedOrLegacy` `:60-73`): the unified platform serves. Payload is `("", context.promptBlock(), "", refs, recalled)` (`:67`): facts block and graph block empty because facts ride the stable prompt separately (below) and graph is a retriever. Any `RuntimeException` (incl. audited total retriever outage, `MemoryContextService.java:202-207`) -> WARN + fall back to legacy (`:69-72`).
- PROD = NEW. `k8s:146-147` (`MEZO_MEMORY_SERVING_MODE`, "NEW"); bd mezo-i7x5v owner decision 2026-09-17 confirmed implemented in manifest; comment at `k8s:125-130` states the rollback = delete env entry. No other manifest in the repo sets it (grep `SERVING_MODE` over `k8s/` returns only this line).
- Other prod overrides relevant here: `MEZO_COMPANION_EMBEDDING_PROVIDER=openai`, `MEZO_COMPANION_EMBEDDING_MODEL=text-embedding-3-small`, `MEZO_MEMORY_EMBEDDING_PROVIDER=openai`, `MEZO_MEMORY_EMBEDDING_VERSION=openai-text-embedding-3-small-768-v1`, `MEZO_MEMORY_REEMBEDDING_ENABLED=true`, batch 150, cron `0 5 * * * *` (`k8s:170-183`). Reranker, execution timeouts, fusion weights, limits are NOT overridden in prod: yml values below are live.

### Where the chat turn reaches memory (default conversation-first path)
`mezo.companion.conversation.enabled: true` (`yml:1068-1070`) and `conversation.recall.enabled` default true (`C/config/ConversationRecallProperties.java:15`).
`ChatService.routeAndAssemble` (`C/service/ChatService.java:733-760`):
1. `recallPeople` (`:737,~858`): deterministic name/alias mention match, not similarity (`C/service/PeopleRecall.java:43-44` MAX_PERSONS=5, FACTS_PER_PERSON=3; `yml:1177-1178` enabled).
2. `conversationRecall` (`:748`, impl `:787-795`) -> `chatMemoryContextAdapter.resolve(userId, conversationId, userContent, history, today)`; failure -> `ChatMemoryPayload.empty()` (turn answers without memories).
3. `stableContext` (`:751`, `:835-837`): ALL confirmed facts (`knowledgeFactService.renderPromptBlock`) + character dossier go in the STABLE system prompt, independent of the query. Ordering: reinforcementCount desc, citations, created_at desc; cap `facts.prompt-cap: 200` (`yml:1122`, `C/service/KnowledgeFactService.java:257-277`), WARN on trim. So preferences/profile facts are retrieved independently of similarity (facts-always); `include_in_prompt=false` is the user kill-switch.
4. Also volatile context: `personalContextAssembler.render`, `memoryBlocks` (people + forget/pause blocks) (`:869-880`).
(Legacy gear path `turnGearRouter` only when `conversation.enabled=false`, `:754-760`, a CHAT-gear turn skips resolve.)

`history` passed = `historyFor(...)` = prior turns in the conversation, loaded BEFORE the current user row is persisted (`:321`, `:1213-1227`); `chat.history-window: 20` (`yml:1091`), Boop daily thread = today's rows only. History is used ONLY to rewrite the query (section 3); it is not part of the retrieval query otherwise.

Second call path (LLM tool): `search_personal_memory` (`C/tools/ConversationContextTools.java:70-88`) -> `PersonalMemorySearchService.search` (`C/service/PersonalMemorySearchService.java:23-28`) -> the same `ChatMemoryContextAdapter.resolve` (CHAT_AMBIENT, NEW pipeline) with a planner-written query. `PastRecall` (`C/service/PastRecall.java:18-24`, used `C/service/ConversationTurnService.java:162`) force-injects this tool when the message matches a Hungarian regex ("beszéltünk", "emlékszel", "mondtam", "korábban", "múltkor", ...). So a past-referring turn runs the full pipeline twice (ambient + tool), each audited.

## 2. Sequence diagram: default PROD mode (NEW), chat turn

```mermaid
sequenceDiagram
  participant CS as ChatService.routeAndAssemble
  participant AD as ChatMemoryContextAdapter
  participant MS as MemoryContextService
  participant QP as MemoryQueryPreparer/Analyzer
  participant LLM as CompanionLlm (chat-model)
  participant QE as MemoryQueryEmbedder
  participant EP as OpenAI embeddings (768d)
  participant R as Retrievers (pool threads)
  participant DB as Postgres
  participant FU as Fusion/Selector/Renderer
  participant AU as AuditWriter (REQUIRES_NEW)
  CS->>CS: PeopleRecall (name match) + stable facts (all, cap 200)
  CS->>AD: resolve(user, conv, userContent, history[<=20], today)
  AD->>MS: retrieveForServing(CHAT_AMBIENT)
  MS->>QP: prepare(request, rewrite=true)
  alt NO_MEMORY_NEEDED (greeting list)
    QP-->>MS: mode NO_MEMORY_NEEDED
    MS->>AU: write empty run (no embed, no retrievers)
    MS-->>AD: empty block
  else SELF_CONTAINED / CONTEXT_DEPENDENT
    opt CONTEXT_DEPENDENT (history + marker, <160 chars)
      QP->>LLM: rewrite(query, last<=6 turns x<=500 chars)
      LLM-->>QP: dense query (<=500 chars, else raw)
    end
    MS->>QE: embed(denseQuery) timeout 6000 ms, fail-open
    QE->>EP: embedQuery
    EP-->>QE: float[768] (or empty on error)
    par each retriever, deadline 200 ms from START, queue wait <=2000 ms
      MS->>R: dense -> DenseMemoryQuery (HNSW cosine, LIMIT 60)
      R->>DB: 1 query
      MS->>R: lexical -> LexicalMemoryQuery (tsvector+trigram, LIMIT 60)
      R->>DB: 1 query
      MS->>R: graph -> seedsFor (activeNodes scan) + recursive CTE (topK 8)
      R->>DB: 2 queries
      Note over R: facts retriever SKIPPED for CHAT_AMBIENT
    end
    MS->>MS: dense floor cos>=0.55 (dense candidates only)
    MS->>FU: weighted RRF k=60 + bounded modifiers
    MS->>FU: select(budget 12000 tok = 36000 chars, quotas chat40/days25/own20/periods15, 3 turns per past conversation)
    MS->>AU: write run + ALL fused candidates (rank, breakdown)
    MS->>FU: render "[Hosszú távú memória]" block (+ partial-failure notice)
    MS-->>AD: MemoryContext
  end
  AD-->>CS: ChatMemoryPayload(memoriesBlock)
  Note over AD: any RuntimeException (or ALL retrievers failed) -> legacy PromptMemoryAssembler path
```

Other modes: `OLD`: adapter calls `PromptMemoryAssembler.recall` (1 embed + up to 5 kind-group ANN queries on `memory_embedding`) + graph assembler; no run audit. `SHADOW`: as OLD for serving plus the diagram above on a background thread, `serving_mode=SHADOW`.

## 3. Stage-by-stage trace with parameters

### 3.1 Query preparation
| Item | Value | Ref |
|---|---|---|
| NO_MEMORY_NEEDED | exact folded phrase match (trailing punct stripped): szia, hello, jo reggelt, jo estet, koszonom, koszi, kosz, rendben, ok, oksa, ki vagy, mit tudsz, hogyan mukodsz, altalanos kerdesem van | `C/memory/service/MemoryQueryAnalyzer.java:22-25,43-44` |
| CONTEXT_DEPENDENT | usable history AND raw length < 160 AND (a referential marker among elotte, utana, akkor, arrol, azzal, ehhez, vele, o, az OR first word es/de/viszont) | `:21,26-28,45-48` |
| otherwise SELF_CONTAINED | dense query = raw query, history ignored | `:50,56` |
| Date bounds | ISO `YYYY-MM-DD` regex only; min/max of found dates -> `from`/`to`; used as a +boost in fusion (not a filter), a hard filter only for REFLECTION | `:30,53-56`; `C/memory/service/MemoryCandidateFusion.java:80-88`; `MemoryContextService.java:227-249` |
| Rewrite history window | last 6 turns, each <= 500 chars; rewritten query accepted if non-blank and <= 500 chars else raw | `C/memory/service/MemoryQueryPreparer.java:21-23,45-79` |
| Rewrite failure | caught, raw query used (fail-open); no timeout in the rewriter itself (provider call timeout only; unverified value) | `:60-63`; `C/memory/service/LlmMemoryQueryRewriter.java:36-43` |
| Lexical/fact keyword shaping | queries <= 8 words OR <= 200 chars pass through folded; longer -> top 8 content words (>=3 letters, not stop word, not numeric), OR-ed; prune tsquery = same keywords OR-ed | `C/memory/repository/MemoryKeywordQuery.java:29-34,48-65` |

The dense retriever uses the (possibly rewritten) `denseQuery`; lexical uses `denseQuery` too (`LexicalMemoryRetriever.java:28`); facts and graph use `rawQuery` (`FactMemoryRetriever.java:45`, `GraphMemoryRetriever.java:44`).

### 3.2 Embedding
| Item | Value | Ref |
|---|---|---|
| Port | `EmbeddingPort`, `DIMENSIONS = 768`, `embedDocuments`/`embedQuery`, L2-normalized client-side | `C/EmbeddingPort.java` (`int DIMENSIONS = 768`) |
| Adapters | `GeminiEmbeddingAdapter` (default `provider: ${MEZO_COMPANION_EMBEDDING_PROVIDER:gemini}`, model `gemini-embedding-001`, task types RETRIEVAL_DOCUMENT/QUERY) / `OpenAiEmbeddingAdapter` (prod) / `FakeEmbeddingAdapter` | `yml:1183-1186`; `C/llm/OpenAiEmbeddingAdapter.java:42,62-70` |
| Prod model | `text-embedding-3-small` requested at 768 dims, SDK timeout 20 s, maxRetries 1; serving generation `openai-text-embedding-3-small-768-v1` | `k8s:170-177`; `OpenAiEmbeddingAdapter.java:63-69` |
| Query-embedding budget | `execution.query-embedding-timeout-ms: 6000`, ONE call per retrieval, before fan-out; on timeout/error -> `Optional.empty()` and dense recall skipped (fail-open) | `yml:1350`; `C/memory/service/MemoryQueryEmbedder.java:71-107` |
| Embedded chunk size | `embedding.embed-max-chars: 2000` (chunks written as multiple `memory_item` rows; only chunk 0 embedded inline) | `yml:1190`; `C/memory/service/MemoryProjectionWriter.java:56-69` |
| Doc embeds | after commit listeners (turn, journal, gratitude, decision, reflection), nightly note catch-up; hourly re-embedding job in prod | `C/embedding/*`, `k8s:178-183` |

### 3.3 Candidate retrievers (each limit = `serving.candidate-limit: 60`, `yml:1288`)
| Retriever | Query | Signal / scoring | Hard filters | Ref |
|---|---|---|---|---|
| dense | `memory_vector JOIN memory_item`, `ORDER BY v.embedding <=> :vec` (pgvector cosine distance), `LIMIT 60`; local score `clamp(1 - distance, 0, 1)` | cosine | `created_by=userId` (both tables), `v.is_deleted=false`, `v.status='ready'`, embedding not null, `v.embedding_version = serving version`, `embedded_content_hash = i.content_hash` (stale vectors dropped), `i.is_deleted=false`, `i.state='active'`, `valid_from<=asOf<=valid_to` (nullable), `occurred_on <= asOf`, source-visibility predicate, excludes `chat_turn` of the CURRENT conversation, optional `source_kind` (policy-scoped) | `C/memory/repository/DenseMemoryQuery.java:28-61`, `DenseMemoryRetriever.java:35-56` |
| lexical | CTE `scored`: `ts_rank_cd(search_vector, tsquery) + greatest(similarity(search_text,q), word_similarity(q,search_text)) * 0.25`; `WHERE score > 0 ORDER BY score DESC LIMIT 60`; prune: `search_vector @@ to_tsquery('simple', prune) OR q <% search_text` | FTS `simple` config (no stemming, accent-folded `lower(unaccent())` text) + pg_trgm; `<%` uses pg_trgm default `word_similarity_threshold` 0.6 (not set anywhere in repo: UNVERIFIED for prod DB) | same filters as dense (owner, active, validity, asOf, visibility, current-conversation exclusion, source_kind) | `C/memory/repository/LexicalMemoryQuery.java:28-64,92-108` |
| facts | `knowledge_fact`, same FTS+trigram score; pinned always seeds; conflict peers pulled in | pinned desc, score, reinforcement | `include_in_prompt`, not deleted, `superseded_by is null`, validity. SKIPPED for CHAT_AMBIENT and for any kind-scoped policy | `C/memory/repository/KnowledgeFactRetrievalQuery.java:27-68`, `FactMemoryRetriever.java:35-40` |
| graph | seeds = active nodes whose folded title/summary has a query token (>=3 chars, minus 28 stopwords) at a word start, ranked title-hit then token-hit count, `graph.max-seeds: 8`; then recursive CTE UNDIRECTED over `knowledge_edge`, `max-hops: 2`, ordered `weight desc, hops asc`, `limit min(candidateLimit, graph.top-k=8)`; candidate text `A --kind--> B`, local score = edge weight | keyword match, not vector | owner, active non-deleted nodes, `occurred_on <= asOf` | `C/graph/service/GraphTraversalService.java:84-108,~140`, `C/graph/repository/GraphTraversalQuery.java:67-102`, `GraphMemoryRetriever.java:41-57`, `yml:1487-1488,1516` |

ANN index: `idx_memory_vector_embedding_hnsw ... USING hnsw (embedding vector_cosine_ops) WHERE is_deleted = false AND status = 'ready' AND embedding IS NOT NULL` (`backend/src/main/resources/db/changelog/1.0.0/script/202609041020_mezo-6dii.1_memory_platform.sql:87-89`; pgvector HNSW defaults m/ef_construction, none overridden). Per-connection `SET hnsw.iterative_scan = strict_order` (`yml:56`) so owner/version filters still fill `LIMIT`. No `hnsw.ef_search` override. FTS: GIN on generated `search_vector tsvector (to_tsvector('simple', search_text))` (`...sql:32-33,53`), trigram GIN on `search_text gin_trgm_ops` (`:54`). `search_text = lower(unaccent(content))` (`:201`). Legacy `memory_embedding` also HNSW cosine (`202607032033_..._create_memory_embedding_pgvector.sql:30`).

Source kinds in the canonical store: chat_turn, journal_entry, gratitude, decision, reflection, daily_summary, weekly_summary, monthly_summary, activity_note, checkin_note, character_reply (visibility SQL `C/memory/repository/MemorySourceVisibilitySql.java:33-61`). Visibility excludes: soft-deleted sources, deleted conversations, learning-paused ("Most ne tanulj") sources, blank text, forgotten turns ("ezt ne jegyezd meg", `:21-30`), unclosed reflections.

### 3.4 Deadlines and execution
| Item | Value | Ref |
|---|---|---|
| Per-retriever run budget | `execution.retriever-timeout-ms: 200`, measured from when the task STARTS on the pool | `yml:1341`; `C/memory/service/RetrieverDeadline.java:57-61` |
| Queue wait cap | `retriever-queue-wait-ms: 2000` (worst-case wait = 2000 + 200 per retriever, awaited sequentially in the collect loop but the budgets overlap) | `yml:1344`; `RetrieverDeadline.java:44-52`; `MemoryContextService.java:364-406` |
| Late finish | A result completed after its deadline is discarded as TIMEOUT even if it arrived | `MemoryContextService.java:373-376` |
| Isolation | one retriever failing/timing out never cancels peers; trace entry `{durationMs, candidateCount, error}` | `:380-405` |
| Executor | the shared `applicationTaskExecutor` (same pool as dawn jobs, embed hop, reranker, shadow runs) | `:110,340` |
| Partial failure | `0 < success < attempted` -> error_code `MEMORY_RETRIEVAL_PARTIAL_FAILURE`, budget reduced by the notice length, notice prepended to the prompt block: "[Memóriakeresés: részleges eredmény; egyes keresők nem válaszoltak. A hiányzó találat nem bizonyítja, hogy nincs adat.]" | `:53,174-176,188-192,213-215` |
| Total failure | success=0 with attempted>0 -> NEW: audited then exception -> adapter falls back to legacy; other callers get empty context (`retrieve`) or an exception (`retrieveOrFail`) | `:202-207`, `ChatMemoryContextAdapter.java:69-72` |
| A skipped retriever | `appliesTo=false` (facts for chat; facts+graph for kind-scoped) is neither success nor failure | `MemoryRetriever.java:34`, `MemoryContextService.java:332-362` |

### 3.5 Fusion (`C/memory/service/MemoryCandidateFusion.java`)
Weighted Reciprocal Rank Fusion over each retriever's ordered list: `rrf += weight / (rrfConstant + rank)` (`:42`), `rank` 1-based position in that retriever's list. Raw similarity/BM25 scores are NOT mixed; only ranks.
| Parameter | Value (live) | Ref |
|---|---|---|
| `rrf-constant` | 60 | `yml:1318` |
| `retriever-weights` | dense 1.0, lexical 1.0, facts 1.0, graph 1.0 | `yml:1321-1325` |
| `pinned-boost` | +0.005 (pinned facts only) | `yml:1327`, `:56` |
| `source-reliability-max-boost` | 0.004 x factor: knowledge_fact 1.0; journal_entry/decision/gratitude/daily/weekly/monthly_summary 0.75; knowledge_edge 0.60; everything else (chat_turn, reflection, activity_note, checkin_note, character_reply) 0.50 | `yml:1328`, `:90-98` |
| `temporal-max-boost` | +0.004 if `occurred_on` inside the ISO-date window of the query | `yml:1329`, `:80-88` |
| `salience-max-adjustment` | +-0.002 x (salience-0.5)x2; salience is constant 0.5 -> always 0 | `yml:1330`, `:52-53` |
| `recency-max-boost` | up to +0.003, linear over `indicators.old-after-days: 365` (0 at >=365 d); no recency for undated (graph edges) | `yml:1331,1417`; `:71-78` |
| Sort | finalScore desc, then occurred_on desc (nulls last), then stableId | `:64-67` |
| Dedup key | (candidateKind, stableId): same memory_item found by dense+lexical sums both RRF terms | `:39-45` |
Magnitude note: max RRF per list ~ 1/61 = 0.0164; max two-list ~0.033. Modifiers total up to ~0.016, i.e. comparable to a rank-1 vs rank-10 gap; recency/reliability genuinely reorder mid-ranks.

Pre-fusion relevance floor: for CHAT_AMBIENT, dense candidates with raw cosine `< serving.chat-min-similarity: 0.55` are dropped (`yml:1298`, `MemoryContextService.java:263-278`). Lexical and graph candidates have NO similarity floor (lexical only requires score > 0 and the prune predicate). For SIMILAR_DAYS the floor is `recall.min-similarity: 0.25` (`yml:1434`).

### 3.6 Selection and rendering
| Item | Value | Ref |
|---|---|---|
| Token budget CHAT_AMBIENT | `min(request.maxTokenBudget, serving.chat-max-tokens: 12000)`; 3 chars/token -> 36 000 chars total, minus notice | `yml:1293`; `MemoryContextService.java:438-445,176`; `MemoryContextSelector.java:24,46` |
| Group quotas (chat only) | chat_turn 40 %, daily_summary 25 %, own (journal/gratitude/decision/reflection/notes/facts/edges/unknown) 20 %, weekly+monthly 15 %; pass 1 respects quotas, pass 2 spills leftover budget in rank order | `MemoryPlatformProperties.java:66-67`; `MemoryContextSelector.java:44-73,92-120` |
| Max turns per past conversation | 3 for chat (default 2 for other policies); key = conversation id | `MemoryPlatformProperties.java:78,90`; `MemoryContextSelector.java:174-188` |
| Near-duplicate drop | Jaccard of folded tokens >= 0.80 vs an already selected non-conflicting item | `:153-166` |
| Conflict handling | a fact + its conflicting counterpart are taken as a pair or not at all | `:98-109,138-151` |
| Greedy skip | an item that does not fit is skipped and later smaller items may still fit (no truncation of content: "without cutting item content") | `:114-118`; `MemoryContextRenderer.java:33-39` |
| Per-item size | up to 2000 chars (chunk size); `item-max-chars: 600` is NOT applied | see Verdict table |
| Rendered format | header `[Hosszú távú memória]\n`, lines `- label|date|indicator|content [source=<table>;id=<uuid>;memory_item=<uuid>]`; indicators conflict/summary/old (age > 365 d) | `MemoryContextRenderer.java:22,43-56,67-84` |
| Prompt position | `memory.memoriesBlock() + graphBlock + blocks` inside the VOLATILE turn context after "Ma" (not the cached prefix) | `C/service/ChatService.java:748-756` |
| Disclosure | each selected item -> `RecalledMemoriesEnvelope.Item` with `clamp(finalScore,0,1)` (RRF-scale, so tiny values) | `ChatMemoryContextAdapter.java:~97-102` |

Non-chat consumer limits (live yml `:1371-1425`): reflection cand 30 / 800 tok / rerank (lookback 90 d), morning-briefing 20/600, weekly-memoir 30/1200 rerank deep, prediction-evidence 30/800 rerank, similar-days 30/600 (kind-scoped `daily_summary`), character-evidence 30/1200 rerank deep, extraction 10/300, personal-context 15/400. All reranking is moot because `reranker.enabled=false`. Entry seam `C/memory/service/MemoryContextBlock.java:~70-95` (fail-open, returns EMPTY on any failure; `limits.enabled` per-surface kill switch).

### 3.7 Reranker
Gated by `reranker.enabled: false` (`yml:1357`; no prod override) -> `shouldRerank` returns false immediately (`LlmMemoryReranker.java:65`). If enabled: triggers on `request.deep()`, policy `rerank=true`, any conflicting selected item, top-2 final-score gap < `uncertainty-delta 0.002`, or dense top-1 != lexical top-1 (`:71-84`); exposes top `max-candidates 20`, each cut to `max-content-chars 600`; hard `timeout-ms 200` (`yml:1360`, `:111`) then falls back to fused order; smart-tier LLM (`completeSmart`, openai `smart-model gpt-6.1-terra`, `yml:967`). With a 200 ms limit on a smart-tier LLM call it would nearly always time out, and the audit reranker "score" is just `1/(rank+1)` (`MemoryRetrievalAuditWriter.java:68`), not a model score.

## 4. Questions asked in the brief

- Do previous turns / current intent shape the query? Only via the LLM rewrite for CONTEXT_DEPENDENT turns (rule-based trigger on a closed list of Hungarian pronoun/connective tokens, `MemoryQueryAnalyzer.java:26-28,45-48`). A follow-up without a marker ("Mennyi volt?", "És a térdem?" is caught by "és"? the list is `es`/`de`/`viszont`, folded, so yes) is otherwise embedded alone, with no history. Longer messages (>= 160 chars) never rewrite. No intent classifier other than the greeting list and the date regex. The tool path (`search_personal_memory`) lets the planner LLM write a self-contained query (`ConversationContextTools.java:70-76`), partially compensating.
- Are preferences/profile retrieved independent of similarity? Yes for confirmed facts: facts-always in the stable prompt (cap 200, `ChatService.java:835-837`, `KnowledgeFactService.java:229-243,257-277`), people by name match, character dossier, "Ma" day block and personal context assembler. Not for journal/preferences written as narrative: only via similarity/keyword. The facts retriever is deliberately off for chat (`FactMemoryRetriever.java:35-40`).
- Can unrelated historical conversations be proactively surfaced? Yes, by design: chat_turn items from OTHER conversations compete in every turn (the current conversation's own turns are excluded, `DenseMemoryQuery.java:47-52`; current thread is covered by the history window). A past turn enters if dense cosine >= 0.55 OR it shares a content keyword / close trigram with the query (lexical has no similarity floor), up to 3 turns per conversation and 40 % of the 36 000-char budget (+ spill-over when other groups have little). So a one-word keyword overlap can surface an unrelated old turn, and spill-over (pass 2, `MemoryContextSelector.java:53`) will fill budget with whatever else ranks, as long as it is a candidate.

## 5. Places where useful context can be lost / excluded / misprioritized

1. Lexical retriever deadline. bd mezo-r36n9.85 (2026-11-18, P2, OPEN): lexical `{error:TIMEOUT,durationMs:200}` 10/10 runs for the larger-history user; bd mezo-r36n9.393 (2026-12-11, P1, OPEN): lexical TIMEOUT 33/33 owner runs 2026-12-04..10, dense failed 3/33, facts 1/33; every run `MEMORY_RETRIEVAL_PARTIAL_FAILURE`. Mitigations in code: deadline measured from start (mezo-lb2yb, `RetrieverDeadline`), keyword prune index condition (mezo-r36n9.371: "348 ms -> ~14 ms", `LexicalMemoryQuery.java:92-97`, `MemoryKeywordQuery.java:21-24`). Whether prod still times out after those fixes is UNVERIFIED (the tickets are open; I did not query the DB). A hard-coded 200 ms for a CTE with `ts_rank_cd` + trigram scoring + correlated `exists` visibility subqueries over `ai_message`/source tables per candidate row (`MemorySourceVisibilitySql.java`) stays a structural risk as data grows; `MemoryContextService.java:380-384` also reports `durationMs=200` for any timeout, hiding actual latency.
2. Late-but-valid results are discarded (`MemoryContextService.java:373-376`), and a cancelled retriever's DB statement has no server-side `statement_timeout` here (UNVERIFIED), so cancelled queries may keep running on the pool/DB connection.
3. Shared executor contention: retrievers, embed hop, shadow runs, reranker and nightly jobs share `applicationTaskExecutor`; queue wait can consume up to 2000 ms before a retriever starts (`yml:1344`).
4. Embedding failures. bd mezo-lb2yb (P1, OPEN; comment: fixed in mezo-r36n9.10 v2.402.0, verification pending): Gemini embed failed on every call from 2026-10-21 (HTTP 402, credits ended), nothing new in the store for three weeks, no alert. Code now: query embed failure -> dense throws `COMPANION_QUERY_EMBEDDING_UNAVAILABLE` (`DenseMemoryRetriever.java:36-44`) -> counted as failure -> partial-failure notice in the prompt; the failure is logged only as WARN (`MemoryQueryEmbedder.java:96-104`), no metric/alert found in the retrieval path. Failed document embeds leave no vector row, so a source is silently unsearchable by dense until the hourly re-embed job heals it (`k8s:178-183`); dense filter `v.status='ready' AND embedded_content_hash = i.content_hash` hides stale/failed vectors (`DenseMemoryQuery.java:39-41`). Provider switch hazard: serving version string and provider must be flipped together (`yml:1274-1277`).
5. Query-embed budget 6000 ms is on the critical chat path and serial before the fan-out (`yml:1350`); a slow provider adds up to 6 s latency to every turn. If the rewrite also runs, a second LLM call precedes it with no explicit timeout in the rewriter (`LlmMemoryQueryRewriter.java:36-43`).
6. Narrow rewrite trigger: any follow-up without one of ~12 trigger words uses the bare message as the dense query (`MemoryQueryAnalyzer.java:45-48`); messages >= 160 chars never rewritten. Lexical also receives only this query.
7. Raw-score floor asymmetry: dense floor 0.55 (calibrated on `openai-text-embedding-3-small`, comment `yml:1294-1297`) is dense-only; lexical hits pass unconditionally and are ranked by position only, so a weak keyword match can outrank a strong dense hit when dense list is short (RRF uses ranks only, `MemoryCandidateFusion.java:42`). The floor is calibrated to one model; changing `serving-embedding-version` model without recalibration would silently shift recall.
8. Facts are removed from retrieval for chat and come only through the facts-always block capped at 200 with reinforcement ordering (`KnowledgeFactService.java:269-277`); beyond the cap, facts are dropped by rank, not by relevance (WARN only).
9. Budget/selection: 12 000 tokens x 3 chars/token estimate; items up to 2000 chars are never truncated, so one oversize item skips and a smaller lower-rank item takes its place; group quota pass can leave a high-ranked own-writing item behind a low-ranked chat turn in pass 1 when its group is full (spill-over only helps if budget remains). `item-max-chars` is not applied.
10. Temporal: natural-language dates never parsed; ISO dates only boost (+0.004). Time-sensitive questions ("múlt héten") rely on semantic similarity plus a mild recency (<= 0.003).
11. Salience, topics, people on `memory_item` are constants/empty, so no importance/confidence weighting exists; confidence is not modelled in retrieval at all (fact `reinforcement_count` only orders the facts block and fact seeds).
12. Chat turns embedded as one unit (user+assistant, `embed-chat-turns: true`, `yml:1188`), chunked at 2000 chars; chunk>0 items do not get an inline embedding (`MemoryProjectionWriter.java:67`: `chunkIndex == 0 ? embedding : null`), so long sources are searchable densely mainly via chunk 0 until the re-embed job processes later chunks (UNVERIFIED how/when).
13. Audit is synchronous and un-guarded: `writeAudit` (`MemoryContextService.java:199,286-290`) is not in a try/catch; a DB failure in the REQUIRES_NEW audit transaction (`MemoryRetrievalAuditWriter.java:36`) throws out of `execute`, so in NEW the adapter discards the whole unified result and serves legacy.
14. Graph seeds scan every active node of the user in Java per turn (`GraphTraversalService.java:~115-128`), O(nodes) and bounded only by the 200 ms deadline; stopword list is small (28).
15. Duplicate work: a turn matching `PastRecall` runs the full pipeline twice (ambient + tool), plus 1 audit run each (`ConversationTurnService.java:162`).
16. Fail-open silence: every consumer except `retrieveOrFail` returns an empty block on total failure (`MemoryContextBlock.java:~85-93`), so a surface may behave as if the user has no memory without a user-visible signal; the partial notice is the only in-prompt signal.

## 6. Cost estimate per retrieval (code-derived, NEW, CHAT_AMBIENT)

| Resource | Count | Notes |
|---|---|---|
| Embedding API calls | 1 (0 if NO_MEMORY_NEEDED, blank query, or provider failure) | `MemoryQueryEmbedder.embed`, feature `companion_recall/recall_embed` |
| LLM calls | 0 normally; +1 cheap-tier rewrite when CONTEXT_DEPENDENT; +0 rerank (disabled) | `companion_recall/query_rewrite` |
| Retriever DB queries | dense 1 + lexical 1 + graph 2 (`activeNodes` full scan, then CTE only if seeds) = 4; facts 0 (skipped) | |
| Audit DB writes | 1 run insert + `saveAllAndFlush` of ALL fused candidates (up to 60 dense + 60 lexical + <=8 graph, deduped, so <=128 rows) + selected flag | `MemoryRetrievalAuditWriter.java:49-79` |
| Plus per turn (outside retrieval) | facts-always read (all `knowledge_fact` rows), people recall queries | `ChatService.java:737,751` |
| Tool path | same again per `search_personal_memory` call | |
| Complexity | dense: HNSW ANN + per-hit join to `memory_item` and a correlated visibility subquery per returned row; lexical: GIN-pruned scan + per-candidate trigram scoring (O(matching rows)); graph: O(active nodes) in Java; fusion/selection O(n^2) near-duplicate check over selected (n small), `ranked::indexOf` O(n^2) in selection sort with quotas (`MemoryContextSelector.java:58`) | |
| Index use | HNSW partial index (usable only because the query repeats its predicate; planner may still choose seq scan for small tables); GIN `search_vector`; GIN `search_text gin_trgm_ops`; btree `(created_by, state, occurred_on desc)` | `...memory_platform.sql:50-56,87-89` |
| Latency bound (worst case, caller thread) | rewrite (unbounded by this code) + 6000 ms embed + <= 2000 ms queue + 200 ms run + audit write | `yml:1341-1350` |

## 7. Prompt inventory (retrieval-time LLM prompts)

| # | Prompt | File:line | Purpose | Inputs | Output | Model | Live? |
|---|---|---|---|---|---|---|---|
| P1 | `MEMORY-QUERY-REWRITE-FELADAT` | `C/memory/service/LlmMemoryQueryRewriter.java:19-24` (call `:36-43`) | Rewrite last user question into one self-contained Hungarian search question using short history. Exact text: "Írd át a felhasználó utolsó kérdését egyetlen, önmagában érthető magyar keresőkérdéssé a megadott rövid beszélgetési előzmény alapján. Csak a keresőkérdést add vissza, magyarázat, címke és idézőjel nélkül." | system prompt above; history = last <= 6 turns x <= 500 chars; user message = current query | free text; accepted if non-blank and <= 500 chars (`MemoryQueryPreparer.java:57-59`), else raw query | `companionLlm.complete(...)` = active provider's chat tier (prod openai `chat-model: gpt-6-luna`, `yml:966`) | Live, only for CONTEXT_DEPENDENT; billing label `companion_recall/query_rewrite` |
| P2 | `MEMORIA-UJRARANGSOROLAS` | `C/memory/service/LlmMemoryReranker.java:41-45` (call `:108-110`, user text `:169-179`) | Order candidate memory ids by relevance. Exact text: "Rendezd relevancia szerint a kapott memóriaazonosítókat. Csak egy JSON UUID-tömböt adj vissza, új azonosítót ne találj ki." | user text = lines `<stableId>|<content cut to 600 chars>` for top <= 20 fused candidates; NOTE: the user's query is NOT included in the prompt, so the model ranks "relevance" without knowing the question | JSON array of UUIDs, parsed `UUID[]`; unknown ids ignored, missing ids appended in fused order (`:117-127`); parse failure/timeout -> fused order | `completeSmart` = smart tier (`gpt-6.1-terra`, `yml:967`), 200 ms hard timeout | DISABLED (`reranker.enabled: false`) |
No other LLM prompt participates in retrieval. (Post-turn attribution `AnswerAttribution`, extraction, etc. are write/after-answer paths, other scopes.)

## 8. Notes / doc-vs-code differences
- `serving-mode` comment in yml (`:1283`, "Safe beta rollout: legacy context serves") is stale for prod: prod is NEW since mezo-i7x5v. Doc/stale-ness: `RetrievalServingMode` javadoc says "legacy serving, background comparison, or unified serving".
- `serving.item-max-chars` documented as "Maximum characters retained from one projected item" (`MemoryPlatformProperties.java:114`) but never applied.
- Javadoc in `MemoryContextRenderer` ("without cutting item content") matches code; the yml comment for `chat-max-tokens` mentions "~45 emlék" but items run up to 2000 chars so the real count varies (comment itself notes it).
- `docs/memory-audit/*` exists in the repo (earlier audit); not used as evidence here.
- DB, cluster and dashboards were not queried; all runtime-rate statements (timeouts per run) come from the bd tickets quoted above and are UNVERIFIED against current prod.
