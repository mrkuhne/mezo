# Boop chat search (words + meaning) — Implementation Plan

> **For agentic workers:** executed inline (superpowers:executing-plans, native), per `munkamenet`. Steps use `- [ ]`.

**Goal:** the drawer's search field finds chat messages by word/fragment (accent-insensitive) and by meaning, and a tap
opens the conversation at that message.
**Architecture:** one new read endpoint in `feature/companion` (word scan over `ai_message` + dense search over the
existing `chat_turn` memory vectors); BoopCore gets `ChatAPI.search` + a debounced `ChatSearchModel`; the drawer swaps
its groups for the results list of the approved spike and `ChatStore2.open(_:focus:)` scrolls to the message.
**Tech:** Spring Boot / JDBC (`NamedParameterJdbcTemplate`), Postgres `unaccent` + pgvector; SwiftUI, BoopCore.
**Spec:** `docs/superpowers/specs/2026-12-10-boop-chat-kereses-design.md` · spike: `spike/boop-chat-kereses`
(`SpikeSearchResults` in `ChatDrawer.swift`, picture `docs/superpowers/specs/2026-12-10-boop-chat-kereses-spike.png`).
Issue `mezo-r36n9.315`, branch `feat/boop-chat-kereses`.

## Global Constraints
- q trimmed, 2–200 characters, otherwise 400 (`COMPANION_SEARCH_QUERY_INVALID`).
- Word hits: newest first, max 20; meaning hits: max 8, distance cut-off (start 0.55, calibrated in Task 2); meaning
  never repeats a word-hit message.
- Embedding failure/timeout → word hits + `meaningSkipped: true`, HTTP 200. Embedding through `MemoryQueryEmbedder`
  (its own timeout) with `properties.servingEmbeddingVersion()`.
- Every query owner-scoped, skips `is_deleted` messages and conversations. The search text is stored nowhere new.
- Visible copy (Hungarian, exact): „Találatok”, „Hasonló téma”, „Nincs találat erre: „<q>””,
  „Net nélkül csak a címekben keresek”, VoiceOver „Találat: <snippet>. <title>, <date>”. No emoji, never „Mezo”.
- Look = the approved spike (rows: snippet 3 lines, match bold in `VK.ink`, `title · date` in `VK.ink3`, glass row
  `VK.fg.opacity(0.06)` radius 14).

## Review Focus
1. Accents/case: „VERCUKOR” and „vercukor” find „vércukor”; a hit inside a word („térdemre” for „térdem”) is highlighted
   at the right character offsets (UTF-16 offsets for Swift!) → backend test + Swift test on offsets with „ő/ű”.
2. LIKE wildcards in q („100%”, „a_b”) are matched literally → escape `%`, `_`, `\` (backend test).
3. Typing fast: only the latest query's results show (an older slow response must not overwrite) → Swift test.
4. Deleted message or deleted conversation never appears, in either part (backend IT).
5. A meaning hit whose turn has no preceding user message (Boop's own opener) points at the answer itself (backend IT).

---

### Task 1: Contract + word search
**Files:** `api/feature/companion/companion.yml` (+ regenerate), new `feature/companion/repository/ChatSearchQuery.java`,
new `feature/companion/service/ChatSearchService.java`, `controller/CompanionController.java`, message keys
(hu/en `messages*.properties`), test `BoopChatSearchIT`, unit `ChatSearchSnippetTest`.
**Produces:** `GET /api/companion/search?q=` operationId `searchConversations` → `ChatSearchResponse { hits:
[ChatSearchHit], meaningSkipped: boolean }`, `ChatSearchHit { conversationId: uuid, conversationTitle: string?,
messageId: uuid?, role: user|assistant?, at: date-time, snippet: string, highlights: [[int,int]], kind: word|meaning }`.
`ChatSearchSnippet.of(String content, String needleFolded) -> Snippet(text, List<int[]>)` (pure; ±70 chars, word
boundary, „…”, offsets in UTF-16 units of the snippet).
- [ ] IT `wordHitIgnoresAccentsAndCase`: messages „Guggolásnál fáj a térdem” / „Vércukor reggel 5,4” → q „TERDEM” returns
  1 word hit with that messageId, highlights cover „térdem”; q „vercukor” finds the other.
- [ ] IT `titleOnlyMatchYieldsConversationHit` (messageId null), `deletedNeverFound`, `otherUsersNeverFound`,
  `queryTooShortIs400`, `wildcardsAreLiteral` („100%” matches only text containing „100%”).
- [ ] Unit snippet tests: mid-text match gets leading/trailing „…”, several occurrences → several ranges, „ő” before
  the match keeps offsets right.
- [ ] Run → FAIL; implement: SQL `lower(unaccent(content)) like '%'||lower(unaccent(:q))||'%' escape '\'`, join
  conversation not deleted, order by `m.created_at desc limit 20`; title match via the same expression on
  `ai_conversation.title`. Folding for highlights in Java: `Normalizer` NFD + strip marks + lower (same length per
  char for Hungarian letters — map back by index).
- [ ] Run focused IT + `ArchitectureTest` (`-Dmezo.test.use-testcontainers=true`) → PASS; commit
  `feat(api): chat search by words (mezo-r36n9.315)`.

### Task 2: Meaning search
**Files:** `ChatSearchQuery` (dense part reusing `DenseMemoryQuery.nearest(userId, vector, servingVersion, today,
null, 8, "chat_turn")`), `ChatSearchService`, `FakeEmbeddingPort`/test support, `BoopChatSearchIT`.
**Consumes:** `MemoryQueryEmbedder.embed(String) -> Optional<float[]>`; vector literal like `DenseMemoryRetriever`
(extract its `vectorLiteral` to a shared static if private — small refactor, same file family).
- [ ] IT `meaningHitPointsAtQuestion`: chat_turn memory for an assistant message whose previous user message is
  „lépcsőn lefelé szúr a lábam”, fake embedding near q → hit kind meaning, messageId = the user message.
- [ ] IT `meaningSkipsWordHits`, `farHitsAreCut` (distance > cut-off excluded), `openerWithoutQuestionPointsAtAnswer`,
  `embeddingDownGivesWordHitsAndFlag` (embedder empty → 200, `meaningSkipped` true).
- [ ] Implement; calibrate the cut-off with a read-only prod probe: embed 3 test phrases, look at the distance
  spread of the owner's chat_turn vectors (SELECT only, numbers recorded in the issue, no texts copied).
- [ ] PASS + ArchitectureTest; commit `feat(api): chat search by meaning (mezo-r36n9.315)`.

### Task 3: BoopCore — API + search model
**Files:** `ios/BoopKit/Sources/BoopCore/Chat/ChatAPI.swift` (+ `ChatSearch.swift` new: `ChatSearchHit`,
`ChatSearchResult`, `ChatSearchModel`), `ChatStore2.swift` (`open(_ id: String, focus: String?)`, `focusMessageId`
published), tests `ChatSearchTests`.
**Produces:** `ChatAPI.search: @Sendable (String) async throws -> ChatSearchResult` (default throws `.server`);
`@MainActor final class ChatSearchModel: ObservableObject { @Published query; @Published state: idle|searching|
results(words:[ChatSearchHit], similar:[ChatSearchHit], meaningSkipped:Bool)|offline }` with 300 ms debounce, ≥2 chars,
latest-wins; `ChatSearchHit.highlightRanges(in:) -> [Range<String.Index>]` from UTF-16 offsets.
- [ ] Tests: decoding a sample response; debounce + latest-wins (slow first response arrives after the second);
  under 2 chars → idle; transport error → offline; offsets with „ő” map to the right substring.
- [ ] Implement, `swift test`/`xcodebuild test` BoopKit → PASS; commit `feat(ios): chat search model (mezo-r36n9.315)`.

### Task 4: Drawer results + jump to message
**Files:** `ios/Boop/BoopChat/ChatDrawer.swift` (port `SpikeSearchResults` → `ChatSearchResults` in new
`ios/Boop/BoopChat/ChatSearchResults.swift`), `BoopTabView.swift` (wire model, `open(id, focus:)`), the chat list view
(scroll to `focusMessageId` with `ScrollViewReader`, 1.5 s highlight; reduced motion → no animated scroll),
`ChatPreview` stub search results for `-previewSearch`.
- [ ] Results: words under „Találatok”, meaning under „Hasonló téma” (section hidden when empty), spinner in the field
  while searching, empty text, offline → today's title filter + the quiet line.
- [ ] Tap: close drawer, open thread focused; a title-only hit opens the thread at the bottom.
- [ ] Dynamic Type AX5 + VoiceOver labels, smallest width (iPhone SE size sim), reduced motion — screenshots.
- [ ] Boop `xcodebuild test` → PASS; commit `feat(ios): search results in the chat drawer (mezo-r36n9.315)`.

### Task 5: Docs, review, ship
- [ ] Docs: `docs/features/companion.md` (endpoint), `docs/features/boop-ios.md` (drawer search), handbook
  `docs/boop-handbook/09-boop/boop-ful-beszelgetes.md`, `_funkciok.json` row, `_jegyek.json` row, milestone entry;
  `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs` 0/0.
- [ ] Final fresh-context review (most capable model), fix Critical/Important with tests first.
- [ ] Merge (rebase → detached `--no-ff` → codemap → push), deploy green + pod on the release version, live
  `GET /api/companion/search` check through the app on the phone, install on the phone, `_kiadasok.json` row,
  Notion sync once, beads backup, delete the simulator, Hungarian report + notification.

## Kész, ha…
- [ ] Word, fragment, accent-less and uppercase queries find the right message (IT green).
- [ ] A meaning query finds a turn without the word in it; far hits are cut; embedding outage → word hits only (IT).
- [ ] Deleted / other users' data never found; wildcards literal; 2–200 char rule.
- [ ] Drawer looks like the approved spike; empty / searching / offline states; Dynamic Type largest, VoiceOver labels,
  smallest iPhone width, reduced motion — screenshots in the issue.
- [ ] Tap opens the conversation at the message with the highlight; title-only hit opens the conversation.
- [ ] Parity: groups, rename, delete, new-chat button and title filter offline still work as before.
- [ ] Gates: focused ITs + `ArchitectureTest` (testcontainers), BoopKit + Boop `xcodebuild test`, codemap, lint-docs 0/0.
- [ ] Shipped: merged to main, deploy green and pod on the new version, a real search on the phone returns hits,
  app installed on the phone.

## Amire most adsz engedélyt
- Merge to main, backend deploy (automatic after merge), install on your phone (it must be unlocked then).
- No production data change. Only read-only database queries (counting and distance numbers to set the meaning cut-off;
  no texts copied anywhere).
- Cost: one small meaning-lookup call per search (a fraction of a fillér); no new subscription.
- No file owned by another open issue is touched (the drawer and chat files are free; checked at start of build).
