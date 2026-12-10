# Boop chat: real memories + "what I built on" — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, this repo's default — munkamenet
> frame). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Real, relevant memories reach every Boop chat answer (generous budget, quotas, floor), and after each answer a
cheap post-hoc attribution marks which memories and facts it built on; the app shows „Erre építettem” / „Ezeket is
megkaptam”.

**Architecture:** All recall changes are scoped to the `CHAT_AMBIENT` policy of the shared memory platform (new
`PolicyLimits` knobs; facts retriever skipped via `appliesTo`; dense cosine floor; quota selection pass), plus one pure
speed fix in the lexical SQL. Attribution is a sibling of `CouncilAttribution` (afterCommit, own pool, time box) that
writes `used` flags + used facts + a status into `ai_message.recalled_memories` (jsonb, additive — no migration).

**Tech Stack:** Java 21 / Spring Boot, Postgres + pgvector + pg_trgm, OpenAPI contract-first, SwiftUI (BoopKit + Boop).

**Spec:** `docs/superpowers/specs/2026-12-10-boop-chat-emlekek-forrasok-design.md` (owner OK 2026-12-10). Issue
`mezo-r36n9.371`, branch `feat/boop-chat-emlekek`.

## Global Constraints

- `CHAT_AMBIENT` memory budget **6000** estimated tokens (`chat-max-tokens`); `@Max` raised 6000 → **8000**.
- Quotas of the budget: `chat_turn` **40%**; `daily_summary` **25%**; own writing (`journal_entry`, `gratitude`,
  `reflection`, `checkin_note`, `activity_note`, `character_reply`, and any unknown kind) **20%**; `weekly_summary` +
  `monthly_summary` **15%**. Unused share spills to the others, strongest first.
- Past-conversation cap: **3** items per source conversation for `CHAT_AMBIENT` (other policies keep 2).
- Facts-always is unchanged; facts never come from the memory recall in `CHAT_AMBIENT`.
- Nothing below the relevance floor enters; empty is a valid result.
- Attribution: cheap model (`completeCheap`/`complete` as `CouncilAttribution` uses), time box 15 s, caps **12**
  memories + **12** facts, facts offered whole up to **200**.
- Attribution status values: `pending` | `done` | `failed` | `skipped`; a `pending` older than **2 minutes** reads as
  `failed`.
- Copy (exact): „Erre építettem”, „Ezeket is megkaptam”, subtitle „Ezekre az emlékekre építettem a választ.”,
  „Tudom rólad” subtitle „Ezeket vettem figyelembe a válasznál.”
- Never emoji, never "Mezo" in a visible string; no real personal data in commits/docs/tests.
- Other memory consumers (proactive, reflection, memoir, similar days, character, extraction) must behave exactly as
  before — no change to `MemoryCandidateFusion` math.

## Deviations from the spec (session's calls)

- §5.2 handles are **not** added to Boop's own prompt: the attribution numbers its own list from the stored offered set
  and the facts-always list, so Boop's prompt stays byte-identical (no cache or behaviour change).
- §5.4 facts stay plain strings on iOS: no fact action needs an id in the app; the server-side items carry `refId`.
- The attribution status lives on the jsonb envelope (`recalled_memories.attribution`), not a new column — no
  migration.

## Review Focus

1. **A question with no fitting memory at all** ("szia") → zero memory items, no „Emlékek” bubble, attribution still
   runs for facts. → test in Task 2 (`noneFitReturnsEmpty`) and Task 4 (`noMemoriesStillAttributesFacts`).
2. **Attribution model replies garbage / out-of-range / repeated handles** → only valid handles kept, status `done`
   with whatever survived (possibly none). → Task 4 `parseDropsUnknownAndDuplicateHandles`.
3. **The app reopens an old conversation** (rows from before this change, no `attribution`, no `used`) → renders
   exactly as today. → Task 5 `legacyMessageRendersAsBefore`.
4. **Server restarts while attribution is pending** → the row stays `pending` forever in the DB; the mapper must turn it
   into `failed` after 2 minutes so the app stops waiting. → Task 4 `stalePendingReadsAsFailed`.
5. **Concurrent background writers on one answer row** (follow-ups, council, attribution) → none erases another's keys.
   → Task 4 `attributionKeepsCouncilItems` + `councilKeepsAttribution`.

---

### Task 1: Lexical retriever stops timing out

**Files:**
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/LexicalMemoryQuery.java:28-43`
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/LexicalMemoryRetriever.java:28`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/HybridMemoryRetrieverIT.java` (extend)

**Interfaces:** Produces nothing new; `LexicalMemoryQuery.search(...)` signature unchanged.

- [ ] **Step 1: Measure on production (read-only).** Run `EXPLAIN (ANALYZE, BUFFERS)` of the lexical SQL for the
  owner's user id with a real-looking 15–25-word Hungarian query (invented text, not a real message). Record the plan
  and the time in the bd issue (numbers only). Identify the dominant node (expected: the visibility `exists` subqueries
  and the per-row trigram scoring over every active item).
- [ ] **Step 2: Write the failing test** `lexicalPrunesToIndexMatches`: seed 3 items (one sharing words with the
  query, two unrelated); assert only the matching item is returned and that a query with no shared word returns empty.
  (Today the unrelated items can come back with a tiny trigram score > 0.)
- [ ] **Step 3: Run it** — `./mvnw -q test -Dtest=HybridMemoryRetrieverIT -Dmezo.test.use-testcontainers=true` →
  FAIL.
- [ ] **Step 4: Implement.** Add to `SQL_HEAD`'s WHERE an index-prunable condition
  `and (i.search_vector @@ %TSQUERY% or i.search_text % :query or :query <% i.search_text)` so the GIN indexes cut rows
  before scoring and the visibility predicate runs only on candidates. In `LexicalMemoryRetriever`, pass
  `rawQuery` instead of `denseQuery` when `denseQuery.length() > 2 * rawQuery.length()` (the rewrite bloats the text;
  the user's own words are the better keyword source).
- [ ] **Step 5: Run the test** → PASS; run `MemoryContextServiceIT`, `MemoryRetrievalDeterministicEvalIT` → PASS
  (no recall regression for other policies).
- [ ] **Step 6: Re-measure** with the same `EXPLAIN ANALYZE` against the new SQL on production (read-only). Expected:
  well under 200 ms. If not, rewrite the dominant node the plan shows (e.g. move `MemorySourceVisibilitySql.predicate`
  into an outer query over the top `candidateLimit*3` scored rows) and re-measure. Record numbers in the issue.
- [ ] **Step 7: Commit** `perf(companion): lexical memory retrieval prunes by index before scoring (mezo-r36n9.371)`.

### Task 2: `CHAT_AMBIENT` recall policy — no facts, floor, quotas, budget

**Files:**
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/config/MemoryPlatformProperties.java`
  (`PolicyLimits`, `Retrieval`, `limitsFor`)
- Modify: `backend/src/main/resources/application.yml:~1143-1149` (serving block)
- Modify: `.../memory/service/FactMemoryRetriever.java` (`appliesTo`)
- Modify: `.../memory/service/MemoryContextService.java` (`aboveRelevanceFloor`, selection call)
- Modify: `.../memory/service/MemoryContextSelector.java` (new quota pass)
- Modify: `.../memory/service/MemoryRetrievalAuditWriter.java` or the score-breakdown builder (add `denseCosine`)
- Test: `MemoryContextSelectorTest`, `MemoryContextServiceIT`, `MemoryPlatformPropertiesIT`, new
  `backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/ChatAmbientRecallPolicyIT.java`

**Interfaces:**
- Produces: `record PolicyLimits(boolean enabled, int candidateLimit, int maxTokens, boolean rerank, boolean deep,
  Double minDenseSimilarity, Map<String, Double> kindQuotas, int maxItemsPerChatSource, Set<String> skippedRetrievers)`
  — keep a 5-arg compatibility constructor (`null`, `Map.of()`, `2`, `Set.of()`) so every other policy is unchanged.
- Produces: `Retrieval` gains `@DecimalMin("0.0") @DecimalMax("1.0") double chatMinSimilarity`; `chatMaxTokens`
  `@Max(8000)`.
- Produces: `MemoryContextSelector.select(List<FusedCandidate> ranked, int maxTokenBudget, LocalDate asOf,
  Map<String, Double> kindQuotas, int maxItemsPerChatSource)`; the existing 3-arg `select` delegates with `Map.of()`, 2.
- Produces: `static String MemoryContextSelector.quotaGroup(String sourceKind)` → `"chat"`, `"days"`, `"periods"`,
  `"own"`.

- [ ] **Step 1: Write failing selector tests** in `MemoryContextSelectorTest`:
  - `quotaGivesEachGroupItsShareThenSpills`: ranked list where the top 20 are `daily_summary`, then `chat_turn`s;
    budget fits ~10 items; with quotas `{chat:0.4, days:0.25, own:0.2, periods:0.15}` assert chat turns are selected
    even though ranked lower, and days do not exceed their share while other groups still have candidates.
  - `unusedShareSpillsToOthers`: only `daily_summary` candidates exist → they may use the whole budget.
  - `chatSourceCapThreeForChatAmbient`: 5 turns from one conversation → 3 selected with cap 3, 2 with the 3-arg
    overload.
  - `selectedKeepRankOrder`: output order equals the ranked order of the selected items.
- [ ] **Step 2: Run** `./mvnw -q test -Dtest=MemoryContextSelectorTest` → FAIL (method missing).
- [ ] **Step 3: Implement the quota pass.** Algorithm (two passes over the same `ranked` list, sharing all existing
  rules — conflict pairs, near-duplicate, chat-source cap):
  ```text
  groupBudget[g] = floor(maxChars * quota[g])            # pass 1: per-group, rank order, skip when group full
  for c in ranked: if fits(groupUsed[g(c)] + len(c) <= groupBudget[g(c)]) and fits total: take
  for c in ranked not taken: if fits total: take          # pass 2: spill-over, rank order
  return taken sorted by original rank
  ```
  Empty `kindQuotas` → exactly today's single greedy pass.
- [ ] **Step 4: Run** → PASS (and all pre-existing `MemoryContextSelectorTest` cases still PASS).
- [ ] **Step 5: Write failing service IT** `ChatAmbientRecallPolicyIT` (Testcontainers, fixtures invented):
  - `factsRetrieverSkippedForChatAmbient`: trace has `facts.skipped == true`; no selected `knowledge_fact`.
  - `noneFitReturnsEmpty`: query unrelated to every seeded memory (dense cosine below floor, no lexical match) →
    zero items, empty prompt block.
  - `discussedTopicBringsPastConversation`: a past `chat_turn` on the same topic is selected and present in the block.
  - `budgetIsSixThousandTokens`: with many fitting items the rendered block stays ≤ 6000×3 chars.
  - `otherPoliciesUnchanged`: a `MORNING_BRIEFING` (or `WEEKLY_MEMOIR`) request still gets facts from the facts
    retriever.
- [ ] **Step 6: Run** → FAIL.
- [ ] **Step 7: Implement.**
  - `limitsFor(CHAT_AMBIENT)` → `new PolicyLimits(true, serving.candidateLimit(), serving.chatMaxTokens(), false,
    false, serving.chatMinSimilarity(), CHAT_QUOTAS, 3, Set.of("facts"))` with
    `CHAT_QUOTAS = Map.of("chat", 0.40, "days", 0.25, "own", 0.20, "periods", 0.15)`.
  - `FactMemoryRetriever.appliesTo`: also false when
    `limitsFor(input.request().consumerPolicy()).skippedRetrievers().contains(name())` (inject
    `MemoryPlatformProperties`).
  - `MemoryContextService.aboveRelevanceFloor`: for `CHAT_AMBIENT`, drop dense candidates with
    `localScore < minDenseSimilarity`; lexical candidates pass (their own `score > 0` on an index-matched set); a
    memory survives if any retriever kept it. `SIMILAR_DAYS` keeps its current floor untouched.
  - Selection: pass `limits.kindQuotas()` and `limits.maxItemsPerChatSource()` into the new `select` overload (both
    the first select and the post-rerank select).
  - Audit: add `denseCosine` (the dense `localScore`, null when dense did not find it) to the score breakdown JSON so
    the floor can be tuned later from `memory_retrieval_result`.
  - `application.yml`: `chat-max-tokens: 6000`, new `chat-min-similarity: <value from Task 3>` with a comment naming
    this issue and the measurement.
- [ ] **Step 8: Run** `ChatAmbientRecallPolicyIT`, `MemoryContextServiceIT`, `MemoryPlatformPropertiesIT`,
  `MemoryCandidateFusionTest`, `MemoryShadowRunnerActorTest` → PASS.
- [ ] **Step 9: Commit** `feat(companion): chat recall — real memories by relevance, quotas, 6000-token budget
  (mezo-r36n9.371)`.

### Task 3: Measure and set the chat relevance floor

**Files:** `backend/src/main/resources/application.yml` (`chat-min-similarity`); notes in the bd issue only.

- [ ] **Step 1: Measure (read-only SQL on production).** Use the owner's own past user questions that already have
  embeddings (`chat_turn` memory items) as probe queries: for 15 of them, list the top 30 other memory items by cosine
  with their cosine values and kinds. Read the pairs and mark, for each probe, the cosine below which neighbours stop
  being about the same topic. Record only the numbers (per-probe cut, median, spread) in the issue — no contents.
- [ ] **Step 2: Pick the floor** = the median cut, rounded to 0.05, clamped to [0.25, 0.60]. Write it into
  `chat-min-similarity` with the comment `# mezo-r36n9.371: median topic cut over 15 probe questions (2026-12-10)`.
- [ ] **Step 3: Re-run** `ChatAmbientRecallPolicyIT` (fixtures use explicit vectors, independent of the value) → PASS.
- [ ] **Step 4: Commit** `chore(companion): chat recall floor from measurement (mezo-r36n9.371)`.

### Task 4: Post-hoc attribution — `AnswerAttribution` + storage + contract

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AnswerAttribution.java`
- Modify: `.../companion/entity/RecalledMemoriesEnvelope.java` (envelope `attribution`, item `used`)
- Modify: `.../companion/service/FollowUpStore.java` (new `storeAttribution`; `storeCouncil` keeps attribution)
- Modify: `.../companion/service/ChatService.java` (`routeAndAssemble`, `finishAnswer`, remove `RelevantFacts` use)
- Delete: `.../companion/service/RelevantFacts.java`, `backend/src/test/.../service/RelevantFactsIT.java`
- Modify: `.../companion/service/KnowledgeFactService.java` (public `promptFacts(UUID)`)
- Modify: `.../companion/service/FactUsageService.java` + `.../companion/repository/AiMessageRepository.java` (chat
  place from attributed facts)
- Modify: `.../companion/llm/FakeCompanionLlm.java` (attribution branch)
- Modify: `api/feature/companion/companion.yml` (`RecalledMemory.refId`, `RecalledMemory.used`,
  `MessageResponse.attribution`), regenerate; `.../companion/mapper/CompanionMapper.java:276+`
- Test: create `AnswerAttributionTest`, `AnswerAttributionIT`; extend `BoopChatSlice1IT`, `FactConfirmAndUsageApiIT`,
  `CouncilAttributionIT`

**Interfaces:**
- Consumes: `CHAT_AMBIENT` items now carry no `knowledge_fact` (Task 2).
- Produces: `record RecalledMemoriesEnvelope(List<Item> items, String attribution)` + constructor
  `RecalledMemoriesEnvelope(List<Item> items)` (attribution null). Constants `ATTRIBUTION_PENDING = "pending"`,
  `_DONE`, `_FAILED`, `_SKIPPED`.
- Produces: `Item` gains trailing `Boolean used`; the existing 10-arg and 6-arg constructors set `used = null`.
- Produces: `AnswerAttribution.attributeLater(UUID userId, UUID messageId, AnswerMode mode, String question,
  String answer)` and package-private `Result attribute(UUID userId, RecalledMemoriesEnvelope offered, String question,
  String answer)` with `record Result(Set<Integer> usedMemoryIndexes, List<KnowledgeFactEntity> usedFacts)`.
- Produces: `FollowUpStore.storeAttribution(UUID messageId, String status, Set<String> usedMemoryKeys,
  List<RecalledMemoriesEnvelope.Item> usedFacts)` — `REQUIRES_NEW`; key of a memory = `retrievalResultId` else
  `memoryItemId` else `kind:refId`.
- Produces: `List<KnowledgeFactEntity> KnowledgeFactService.promptFacts(UUID userId)` (the facts-always list, same
  order).
- Produces (wire): `RecalledMemory.refId` (uuid, nullable), `RecalledMemory.used` (boolean, nullable),
  `MessageResponse.attribution` (string enum, nullable).

- [ ] **Step 1: Write failing unit tests** `AnswerAttributionTest` (fake LLM):
  - `parseDropsUnknownAndDuplicateHandles`: reply `"e2, e2, e99, t1, t1, x3"` with 3 memories + 2 facts offered →
    memories {2}, facts {1}.
  - `capsAtTwelveEach`: 20 valid memory handles → 12 kept, in reply order.
  - `noneMeansNothingUsed`: reply `"nincs"` → empty result, status `done`.
  - `skippedForFastOrBlank`: FAST mode / blank answer → no LLM call, status `skipped`.
  - `factsOfferedUpToTwoHundred`: 250 prompt facts → handles t1…t200 only.
- [ ] **Step 2: Run** `./mvnw -q test -Dtest=AnswerAttributionTest` → FAIL.
- [ ] **Step 3: Implement `AnswerAttribution`** as a sibling of `CouncilAttribution` (same afterCommit start, own
  2-thread daemon pool `answer-attribution`, watchdog 15 s, `LlmActorContext.capture/runAsCaptured`,
  `LlmCallContext("companion_chat", "answer_attribution", "conversation", conversationId)`). Flow: load the answer row
  (its stored `recalled_memories` = everything Boop saw, including mid-turn tool recalls merged by `completeTurn`) →
  number memory items `e1..eN` (excluding `person`, `council_claim`, `knowledge_fact`) and `promptFacts` `t1..tM` (≤200)
  → one cheap call → parse → `storeAttribution(..., "done", ...)`. Any exception or the watchdog firing →
  `storeAttribution(..., "failed", Set.of(), List.of())`. Prompt text (Hungarian, marker
  `BOOP_ANSWER_ATTRIBUTION_V1`):
  ```text
  Egy coach (Boop) épp válaszolt a felhasználónak. Válasz előtt megkapta az alábbi számozott emlékeket (e…) és
  tényeket (t…). Döntsd el, melyikre épít a válasz TÉNYLEGESEN: a tartalma, a tanácsa vagy az érvelése felhasználja.
  Ha csak hasonló témáról szól, az nem számít. Csak a jelöléseket add vissza vesszővel elválasztva (például: e3, t12),
  a legfontosabbal kezdve, semmi mást. Ha egyikre sem épít, írd azt: nincs.
  ```
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Write failing ITs** `AnswerAttributionIT` (fake LLM sentinel, Testcontainers):
  - `doneWritesUsedFlagsAndFacts`: after a Boop turn, the row ends with `attribution == done`, the cited memory has
    `used == true`, the others `used == false`, cited facts present as `knowledge_fact` items with `refId`.
  - `noMemoriesStillAttributesFacts`: a turn with no recalled memory → facts attributed, `done`.
  - `failureMarksFailed`: fake LLM throws → `failed`, no `knowledge_fact`, memory `used` stays null.
  - `attributionKeepsCouncilItems` / `councilKeepsAttribution`: run both writers in either order → both sets of keys
    survive.
  - `stalePendingReadsAsFailed`: a row with `pending` and `createdAt` 3 minutes ago → API returns `failed`.
  - In `FactConfirmAndUsageApiIT`: `chatUsageComesFromAttributedFacts` — an attributed fact counts once under place
    `chat`.
- [ ] **Step 6: Run** → FAIL.
- [ ] **Step 7: Implement the wiring.**
  - `ChatService.routeAndAssemble`: drop `relevantFacts.forTurn`; `RoutedContext.facts` becomes `List.of()` (remove the
    field if unused). Delete `RelevantFacts` + `RelevantFactsIT`.
  - At answer persist (both sync and stream paths through the shared `completeTurn`/`persistMessage`): when the turn
    is not FAST and the answer is not blank, write the envelope with `attribution = pending`
    (an envelope with empty items is allowed when pending).
  - `finishAnswer`: call `answerAttribution.attributeLater(userId, assistant.getId(), mode, question, answer)` next to
    `councilAttribution`.
  - `FollowUpStore.storeAttribution`: load row, keep every item except old `knowledge_fact`, set `used` on memory
    items by key, append used facts, set `attribution = status`, `updateRecalledMemories`. `storeCouncil`: preserve the
    envelope's `attribution` and `used` values.
  - `FactUsageService`: the `chat` place counts and picks from `ai_message.recalled_memories` `knowledge_fact` items of
    rows with `attribution = 'done'` (new native query in `AiMessageRepository`, jsonb, `jsonb_exists` — never a bare
    `?`); other places unchanged.
  - Contract: add the three fields, regenerate (`./mvnw -q generate-sources`), keep `api/openapi.yml` in sync; mapper
    maps `refId`, `used`, and `attribution` (pending older than 2 min → `failed`).
  - `FakeCompanionLlm`: branch on `BOOP_ANSWER_ATTRIBUTION_V1` with sentinel `[fake-attribution:<reply>]` and
    `[fake-attribution-broken]` → throws.
- [ ] **Step 8: Run** `AnswerAttributionIT`, `BoopChatSlice1IT`, `CouncilAttributionIT`, `FactConfirmAndUsageApiIT`,
  `ConversationAmbientRecallIT`, `ChatServiceAmbientRecallIT` → PASS.
- [ ] **Step 9: Commit** `feat(companion): post-hoc answer attribution — used memories and facts (mezo-r36n9.371)`.

### Task 5: iOS — „Erre építettem” / „Ezeket is megkaptam”

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Chat/ChatModels.swift` (wire `used`, `attribution`; `ChatMemory.used`;
  `ChatMessage.attribution`)
- Modify: `ios/BoopKit/Sources/BoopCore/Chat/ChatStore2.swift:~325-355` (poll until attribution settles)
- Modify: `ios/Boop/BoopChat/ChatAnswerView.swift:~79-91` (pill counts)
- Modify: `ios/Boop/BoopChat/ChatDetailSheet.swift` (two sections, captions)
- Modify: both `PreviewTransport.swift` (`ios/Boop/Connect`, `ios/Rpg/Connect`) sample data
- Test: `ios/BoopKit/Tests/BoopCoreTests/ChatStore2Tests.swift`, `ChatStoreTests.swift`

**Interfaces:**
- Consumes (wire): `recalled[].used: Bool?`, `attribution: String?` (Task 4).
- Produces: `ChatMemory.used: Bool?`; `ChatMessage.attribution: String?`;
  `ChatMessage.builtOnMemories: [ChatMemory]` (`used == true`, not hidden), `ChatMessage.receivedMemories:
  [ChatMemory]` (`used != true`, not hidden); `ChatMessage.isLegacy: Bool` (`attribution == nil`); `ChatMessage.showsFacts: Bool` (`attribution == "done"` and facts
  non-empty, or `attribution == nil` legacy with facts).

- [ ] **Step 1: Write failing tests** in `ChatStore2Tests`:
  - `mapsUsedAndAttribution`: wire with two memories (`used` true/false) + `attribution: "done"` → `builtOnMemories`
    1, `receivedMemories` 1.
  - `legacyMessageRendersAsBefore`: no `attribution`, no `used` → `isLegacy == true`, every memory in
    `receivedMemories`, `showsFacts == true` when facts exist (the view then uses today's single list and caption).
  - `failedHidesFactsKeepsReceived`: `attribution: "failed"` → `showsFacts == false`, memories in `receivedMemories`.
  - `pollStopsWhenAttributionSettles`: transport returns `pending`, then `done` → store updates memories/facts and
    stops polling; on `pending` forever it stops after the existing delays.
- [ ] **Step 2: Run** `xcodebuild test` for BoopKit (command per `ios/README.md`) → FAIL.
- [ ] **Step 3: Implement models + poll.** Extend `pollFollowUps` to also refresh `memories`, `facts`, `attribution`
  from the fresh message, and keep polling while `attribution == "pending"` (delays `[3, 4, 6, 8]`).
- [ ] **Step 4: Implement views.** Pill counts: „Emlékek” shows `builtOnMemories.count` when attribution is `done`,
  else today's count; „Tudom rólad” only when `showsFacts`. `ChatDetailSheet` memories page: section „Erre
  építettem” (subtitle „Ezekre az emlékekre építettem a választ.”) with the existing memory cards, then a collapsed
  disclosure „Ezeket is megkaptam” with the rest (same cards, „Nem ide illik” where `canHide`); when not `done`, only
  the „Ezeket is megkaptam” list (legacy rows keep today's caption and single list). Facts page subtitle „Ezeket
  vettem figyelembe a válasznál.” VoiceOver: disclosure label „Ezeket is megkaptam, N emlék”, hint „Kibontja”.
  Respect reduced motion for the disclosure animation.
- [ ] **Step 5: Run** BoopKit + Boop `xcodebuild test` → PASS.
- [ ] **Step 6: Simulator check** (Boop scheme, preview transport): both sheets in done / failed / legacy states,
  largest Dynamic Type, VoiceOver labels, smallest iPhone width, reduced motion; save screenshots to
  `docs/superpowers/specs/assets/2026-12-10-emlekek-*.png`.
- [ ] **Step 7: Commit** `feat(boop): chat sheets show what the answer built on (mezo-r36n9.371)`.

### Task 6: Docs, gates, ship

- [ ] **Step 1: Docs.** `docs/features/companion.md` (chat recall policy, attribution, removed `RelevantFacts`, config
  keys), `docs/features/boop-ios.md` (sheets), feature-index row, dated milestone; handbook `docs/boop-handbook/10-ai/emlekezet.md`
  and `09-boop/boop-ful-beszelgetes.md`; `_jegyek.json` row for `mezo-r36n9.371`; `_funkciok.json` if a row changes.
- [ ] **Step 2: Gates.** `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` → 0 errors / 0 stale; backend
  focused ITs above + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`; BoopKit + Boop `xcodebuild test`.
- [ ] **Step 3: Final review** — one fresh most-capable-model review of the whole branch diff; fix findings.
- [ ] **Step 4: Merge + push** — `git pull --rebase` onto `origin/main`, `git checkout --detach origin/main && git
  merge --no-ff feat/boop-chat-emlekek && node scripts/gen-codemap.mjs` (re-check), `git push origin HEAD:main`.
- [ ] **Step 5: Deploy check** — `deploy` green for the merge commit, pod image tag = release version.
- [ ] **Step 6: Live check (read-only SQL)** after 3 real questions on the phone: `CHAT_AMBIENT` runs select
  `memory_item` kinds, no facts-retriever items, lexical not `TIMEOUT`, block ≤ 6000 tokens; answer rows reach
  `attribution = done`; `llm_log_history` average per question within ~+13 Ft of 25 Ft.
- [ ] **Step 7: Install on the phone** (Release build to the owner's device) and walk through a real question.
- [ ] **Step 8: Close-out** — `_kiadasok.json` row (merge sha), Notion sync via the `boop-notion-sync` worker,
  `node scripts/check-beads-backup.mjs --fix` + commit, `bd close mezo-r36n9.371`, `bd dolt push`, `git push`,
  Hungarian report.

## Kész, ha…

- [ ] Production: on ≥ 3 real questions, `CHAT_AMBIENT` selected items include memories (days / journal / past
  conversations); no `knowledge_fact` from the facts retriever; lexical not `TIMEOUT`; block ≤ 6000 tokens.
- [ ] A question with no fitting memory gets none (IT `noneFitReturnsEmpty`).
- [ ] Quotas and spill-over proven (selector tests); a topic already discussed brings the past conversation (IT).
- [ ] Every non-FAST answer ends `attribution = done` (or `failed` on error) within ~15 s; „Erre építettem” lists only
  memories the attribution picked; „Tudom rólad” lists only attributed facts and hides on failure.
- [ ] Old answers render exactly as before.
- [ ] iOS: done / failed / legacy states; VoiceOver labels; largest Dynamic Type; reduced motion; smallest width; no
  emoji, no "Mezo"; screenshots attached.
- [ ] Parity: every existing control on the chat sheets still present („Nem ide illik”, „Visszahozom”, more-buttons).
- [ ] Cost: average per question ≤ ~38 Ft over the first real questions.
- [ ] Gates green: focused ITs + `ArchitectureTest` (Testcontainers), BoopKit + Boop tests, codemap, lint-docs.
- [ ] Docs + handbook + `_jegyek` / `_kiadasok` updated; Notion synced.
- [ ] Merged to main, deploy green, version live, app installed on the phone and walked through.

## Amire most adsz engedélyt

- Beolvasztás a fő ágba és feltöltés (merge + push to main).
- Élesítés a szerveren (deploy) — **nincs adatbázis-szerkezet változás és nincs éles adatmódosítás**; csak olvasó
  lekérdezések az éles adatbázison (mérés, ellenőrzés).
- Telepítés a telefonodra (Release build).
- Külön szimulátoros próbaverzió kihagyása: a végén képernyőképek mindkét lapról (spec §10).
- Egy kérdés átlagos ára kb. 25 Ft-ról kb. 35 Ft-ra nő (felső határ ~38 Ft).
