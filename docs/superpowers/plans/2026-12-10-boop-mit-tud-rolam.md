# „Mit tud rólam Boop” Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, this session — munkamenet).
> Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A new Boop page that shows what Boop knows about the owner — „Így ismerlek”, facts on colourful shelves of
small groups opening as card decks, people — with fix / evidence / mute / forget per fact; then the full
„Most ne tanulj” learning pause.

**Architecture:** Release 1: a shared BoopCore client over the existing companion/people operations (merged early for
`.320`), one new server read model (`GET /api/companion/portrait`: the picture text + the shelf groups, one cheap-model
call, stored per user, refresh-ruled), and the page in the Világos kit. Release 2: the October learning-pause backend
(store, online + batch gates, expiry) adapted to today's code, then the switch and the strip in the app.

**Tech Stack:** Spring Boot / JPA / Liquibase / OpenAPI-first (backend); SwiftUI, BoopKit (BoopCore, BoopDesign/Vilagos).

**Spec:** `docs/superpowers/specs/2026-12-10-boop-mit-tud-rolam-design.md` (+ §7 builder answers). Look: the approved
round-2 spike on `spike/boop-mit-tud-rolam` (`ios/Boop/Tudas/TudasPolcSpike.swift`, `-previewTudas polc|deck|polcPerson`).
Pause: `2026-10-07-most-ne-tanulj-design.md` + plan `2026-10-07-most-ne-tanulj.md` on `origin/feat/emlekezet-learning-pause`.

## Global Constraints

- Topics, order and names: Egészség (`health`), Edzés (`train`), Étkezés (`fuel`), Életmód (`life`); empty topics hidden.
- Hidden facts: `mutedReason ∈ {refuted, superseded, merged}`. Muted by the owner (`includeInPrompt = false` and
  `mutedReason ∈ {user, null}`) stay in their group, dimmed, with „Használd újra”.
- „Frissen tanultam” = visible facts with `createdAt` in the last 14 days, newest first, at most 6; shelf hidden when empty.
- Group tile = one portrait group; facts with no group go to a last tile „Egyéb” of their topic.
- Group art: only from the allow-list `PortraitArt.allowed` (drawn assets that exist in `Assets.xcassets`):
  `meal-breakfast meal-main meal-snack meal-drink edzes-dumbbell edzes-run ikon-hike ikon-sleep ikon-bed ikon-morning
  ikon-evening ikon-heart-rate ikon-hrv ikon-steps ikon-weight ikon-supplements ikon-caffeine ikon-target ikon-trend
  ikon-journal ikon-chat ikon-file ikon-yoga ikon-swim ikon-cycling ikon-ball ikon-recovery ikon-memory ikon-facts`;
  anything else → `ikon-facts`.
- Portrait text: 3–4 sentences, Hungarian, second person, Boop's voice; null when fewer than 3 usable facts.
- Portrait refresh: regenerate on read when the input fingerprint changed **and** (last generation ≥ 24 h old **or** a
  fact present at the last generation is now missing or changed — the owner's own fix / mute / forget). First read
  with no row generates at once. LLM failure keeps the stored row (or returns null text, empty groups).
- Forget: confirm → 5 s toast „Elfelejtettem” + „Visszavonom” → DELETE when the toast ends or when the page / deck
  closes or the app backgrounds. Writes online only; offline the actions are disabled with „Most nincs kapcsolat”.
- Source words (spec §7.8): chat „beszélgetésből”, pattern „egy észrevételből”, manual „te írtad”, weekly_review
  „heti átnézésből”, question „egy kérdésre válaszoltad”, team_chat „beszélgetésből”, person_fact „egy emberről szóló
  beszélgetésből”, merge „összevont tény”, unknown → „Boop tanulta”.
- Copy: never emoji, never „Mezo”; Hungarian; empty state „Még keveset tudok rólad” + „Mesélj magadról”.
- Pause promise, verbatim: „Amíg szünetel a tanulás, magamtól semmit nem jegyzek meg — és abból, amit közben mondasz
  vagy írsz, később sem tanulok.” Durations „ma estig” · „holnap reggelig” · „amíg vissza nem kapcsolom”.
- Cache key `tudas/page`; cached page shows instantly, fresh behind; cleared on sign-out.

## Review Focus

1. **Many facts in one group (40+)** — the deck must stay smooth and its dots must not overflow: cap dots at 12 and
   show „7 / 41” text above 12. Test: `TudasDeckDotsTests.capsAboveTwelve` (pure helper `deckIndicator(count:index:)`).
2. **A fact forgotten while its group was the only fact of the group** — the tile disappears, the deck closes, no
   crash. Test: `TudasShelvesTests.emptyGroupDropsAfterForget`.
3. **Portrait groups pointing at facts that no longer exist / are hidden** — ignored; a group with no visible fact is
   not shown. Test: `TudasShelvesTests.groupsIgnoreUnknownAndHiddenFacts`; server `PortraitParserTest.dropsUnknownIds`.
4. **The model answers garbage / non-JSON** — text kept if present, groups empty (all facts land in „Egyéb”), no 5xx.
   Test: `PortraitParserTest.garbageGivesNoGroups`, IT `KnowledgePortraitApiIT.llmGarbageDegrades`.
5. **Largest Dynamic Type** — carousels stack vertically (kit does it), deck cards grow, the four action buttons wrap
   to two rows. Checked in the simulator at AX5 (Kész, ha).

---

## Release 1 — the page

### Task 1: BoopCore Tudas client (early standalone merge for `.320`)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Tudas/TudasWire.swift`, `ios/BoopKit/Sources/BoopCore/Tudas/TudasClient.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/TudasClientTests.swift`

**Interfaces — Produces** (as announced in the shared notes `tudas-client.md`):
- `public struct KnowledgeFact: Decodable, Identifiable, Equatable, Sendable` — `id: String, text: String, category: String,
  source: String, includeInPrompt: Bool, reinforcementCount: Int, mutedReason: String?, createdAt: Date?,
  lastReinforcedAt: Date?, patternTitle: String?` (lenient: missing → defaults; `factText` → `text`).
- `public struct FactCandidate: Decodable, Identifiable, Equatable, Sendable` — `id, text (candidateText), category, source,
  evidence: String?, weekStart: String?, createdAt: Date?, derivedFromMessageId: String?`.
- `public struct FactEvidenceItem: Decodable, Equatable, Sendable` — `type, source?, date?, time?, quote?, fields: [String:String]?, text?`.
- `public struct PersonSummary: Decodable, Identifiable, Equatable, Sendable` — `id, name, initial, relationshipHu?, facts: [PersonFact]`;
  `PersonFact` — `id, personId, text (factText), active: Bool, includeInPrompt: Bool, createdAt: Date?`.
- `public struct KnowledgePortrait: Decodable, Equatable, Sendable` — `text: String?, groups: [PortraitGroup], generatedAt: Date?`;
  `PortraitGroup` — `topic: String, name: String, art: String, factIds: [String]`.
- `public struct TudasClient: Sendable { public init(raw: RawJSONClient) }`, all `async throws(PlanFetchError)`:
  `facts()`, `updateFact(id:text:includeInPrompt:) -> KnowledgeFact`, `forgetFact(id:)`, `evidence(factID:) -> [FactEvidenceItem]`,
  `candidates()`, `acceptCandidate(id:)`, `rejectCandidate(id:)`, `refineCandidate(id:text:)` (→ `FactCandidate`),
  `people() -> [PersonSummary]` (reads `persons` of `GET /api/people`), `updatePersonFact(personID:factID:text:) -> PersonFact`,
  `forgetPersonFact(personID:factID:)` (DELETE `/api/people/{pid}/facts/{fid}`), `portrait() -> KnowledgePortrait`.

- [ ] **Step 1: Failing tests** with `StubTransport` (pattern `DayReviewTests.swift`): `decodesFactsLeniently` (missing
  `reinforcementCount` → 0, unknown fields ignored, `factText` → `text`); `updateSendsOnlyGivenFields` (PATCH body for
  `includeInPrompt:false` is exactly `{"includeInPrompt":false}`); `refineSendsDecisionAndText` (body
  `{"decision":"refine","refinedText":"…"}` — verify field names against `FactDecisionRequest` in companion.yml first);
  `peopleReadsPersons`; `forgetMapsNotFound` (404 → `.notFound`); `portraitDecodesNullText`.
- [ ] **Step 2:** run `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'id=<own sim>' -skipPackagePluginValidation -derivedDataPath ../build/kit -only-testing:BoopCoreTests/TudasClientTests` → FAIL.
- [ ] **Step 3:** implement the wires + client.
- [ ] **Step 4:** same command → PASS.
- [ ] **Step 5:** commit `feat(boop): shared Tudas client — facts, candidates, people, portrait (mezo-r36n9.319)`; rebase,
  local `--no-ff` merge to main, push; message `.320` (local_508eb319…) and update `tudas-client.md` (status: on main).

### Task 2: Server — `GET /api/companion/portrait`

**Files:**
- Modify: `api/feature/companion/companion.yml` (path + `KnowledgePortraitResponse`, `PortraitGroupResponse`), regenerate
  `api/openapi.yml` per `docs/features/_platform-api-backend.md` §7.
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/202612101500_mezo-r36n9.319_knowledge_portrait.sql`
  + its entry in `1.1.0_master.yml` (rollback `drop table knowledge_portrait`).
  Table `knowledge_portrait(user_id uuid pk references app_user, text text null, groups jsonb not null default '[]',
  input_digest jsonb not null default '{}', fingerprint varchar(64) not null, generated_at timestamptz not null)`.
- Create in `backend/src/main/java/io/mrkuhne/mezo/feature/companion/`: `entity/KnowledgePortraitEntity`,
  `repository/KnowledgePortraitRepository`, `service/portrait/{PortraitInput, PortraitFingerprint, PortraitRefreshRule,
  PortraitPrompt, PortraitParser, PortraitArt, KnowledgePortraitService}`; controller method in `CompanionController`.
- Modify: `llm/FakeCompanionLlm.java` (a branch on the prompt marker `[[PORTRAIT]]` returning fixed JSON; a
  `[[PORTRAIT-GARBAGE]]` test switch); `ResetDatabase` (truncate `knowledge_portrait`).
- Test: `PortraitFingerprintTest`, `PortraitRefreshRuleTest`, `PortraitParserTest` (unit),
  `backend/src/test/java/.../feature/companion/KnowledgePortraitApiIT.java`.

**Interfaces — Produces:** response JSON `{text: string|null, groups: [{topic, name, art, factIds: [uuid]}],
generatedAt: date-time|null}`.
- `PortraitInput(List<FactLine> facts, List<PersonLine> people)`; `FactLine(UUID id, String category, String text)` —
  the visible, in-prompt facts, strongest first, max 40; `PersonLine(String name, String relationshipHu)`.
- `PortraitFingerprint.of(PortraitInput) -> String` (SHA-256 hex over sorted id|text and name|rel lines);
  `PortraitFingerprint.digest(PortraitInput) -> Map<String,String>` (fact id → sha of text).
- `PortraitRefreshRule.shouldRegenerate(Optional<Stored> stored, String fingerprint, Map<String,String> digest, Instant now) -> boolean`
  per Global Constraints.
- `PortraitParser.parse(String raw, Set<UUID> knownIds) -> Parsed(String text, List<Group> groups)` — finds the first
  JSON object, `text` trimmed (null if blank), groups with topic ∈ {health,train,fuel,life}, name 1–24 chars, art via
  `PortraitArt.normalize`, unknown ids dropped, a fact id in at most one group (first wins), groups with no ids dropped.
- `PortraitPrompt.system()` / `PortraitPrompt.user(PortraitInput)` — marker `[[PORTRAIT]]`; asks for
  `{"text": "...", "groups": [{"topic","name","art","factIds"}]}`, 2–6 groups per topic, short everyday names
  (Gyomor, Térd, Heti rend), art only from the allow-list, text per Global Constraints, no numbers not in the facts.
- Service: `KnowledgePortraitService.get(UUID userId) -> KnowledgePortraitResponse`, `@ConditionalOnProperty` companion
  switch like its neighbours; under 3 usable facts → `{text:null, groups:[], generatedAt:null}` without a call; the LLM
  call goes through `CompanionLlm.complete(system, user)` (cheap tier, the usual usage advisor/quota path).

- [ ] **Step 1: Unit tests first:** fingerprint stable under order, changes with a text edit; refresh rule —
  `noRowGenerates`, `sameFingerprintNever`, `newFactWithin24hWaits`, `newFactAfter24hGenerates`,
  `removedFactGeneratesAtOnce`, `editedFactGeneratesAtOnce`; parser — `parsesGroups`, `dropsUnknownIds`,
  `artOutsideAllowListBecomesFacts`, `factInTwoGroupsKeepsFirst`, `garbageGivesNoGroups`, `blankTextIsNull`.
- [ ] **Step 2:** `./mvnw -q test -Dtest='Portrait*Test'` → FAIL; implement; → PASS.
- [ ] **Step 3: IT** `KnowledgePortraitApiIT`: `fewFactsNoCall` (2 facts → null text, LLM not invoked),
  `firstReadGeneratesAndStores`, `secondReadSameFactsServesStored` (one LLM call total), `forgetRegeneratesAtOnce`,
  `llmGarbageDegrades` (200, text from stored or null, groups `[]`), `otherUsersFactsNeverInPrompt`.
- [ ] **Step 4:** `./mvnw -q verify -Dmezo.test.use-testcontainers=true -Dit.test='KnowledgePortraitApiIT' -Dtest='ArchitectureTest,Portrait*Test'` → PASS.
- [ ] **Step 5:** commit `feat(api): knowledge portrait read model for 'Mit tud rólam Boop' (mezo-r36n9.319)`.

### Task 2b: Server — confirm a fact, fact use

**Files:**
- Modify: `api/feature/companion/companion.yml` — `POST /api/companion/fact/{factId}/confirm` (200 → `KnowledgeFactResponse`,
  404 other owner) ; `GET /api/companion/fact/usage?days=30` (1–90, default 30) → `[{factId, total, places: {morning, chat,
  weekly, learning, background}, lastUsedAt, recent: [{date, place, question}]}]` (`recent` = the 3 newest picks; `question` only for
  `CHAT_AMBIENT` = the run's `raw_query` trimmed to 120 chars — the owner's own words; for `EXTRACTION` runs whose query starts
  „NAPI ÖSSZEFOGLALÓ” the place is `daySummary`); `KnowledgeFactResponse.ownerConfirmedAt` (date-time, nullable).
- Create: Liquibase `…_mezo-r36n9.319_fact_owner_confirmed.sql` (`alter table knowledge_fact add column owner_confirmed_at
  timestamptz null`, rollback drops it); `service/FactUsageService` + a native aggregate query in the memory repository
  (selected `knowledge_fact` results joined to their run, `created_by = user`, `created_at > now - days`, grouped by
  `candidate_ref_id` and `consumer_policy`); `FactUsagePlaces.of(String consumerPolicy) -> String` (MORNING_BRIEFING→morning,
  CHAT_AMBIENT→chat, WEEKLY_MEMOIR→weekly, EXTRACTION→learning, everything else→background).
- Modify: `KnowledgeFactService.confirm(userId, factId)` (+1 `reinforcement_count`, `last_reinforced_at = now`,
  `owner_confirmed_at = now`; not gated by the learning pause), entity + mapper field.
- Test: `FactUsagePlacesTest`; IT `FactConfirmAndUsageApiIT` — `confirmIncrementsAndStamps`, `confirmOtherUsersFact404`,
  `usageCountsOnlySelectedOwnFacts`, `usageGroupsByPlace`, `usageRespectsDays`, `unusedFactAbsent`, `recentKeepsThreeNewestWithChatQuestionOnly`.
- [ ] Unit → IT → `ArchitectureTest` green; commit `feat(api): confirm a fact, fact use per place (mezo-r36n9.319)`.

**Interfaces — Produces (Task 1 client gains):** `confirmFact(id:) -> KnowledgeFact`, `factUsage(days:) -> [FactUsage]`;
`FactUsage { factId, total, places: [String: Int], lastUsedAt: Date? }`; `KnowledgeFact.ownerConfirmedAt: Date?`.
(These two land after the early client merge; `.320` is told when they are on main.)

### Task 3: BoopCore — shelves builder and store

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Tudas/TudasShelves.swift`, `ios/BoopKit/Sources/BoopCore/Tudas/TudasStore.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/TudasShelvesTests.swift`, `TudasStoreTests.swift`

**Interfaces — Produces:**
- `public struct TudasPage: Equatable, Codable` — `portrait: String?, generatedAt: Date?, topics: [TudasTopic],
  fresh: [TudasFactRef], people: [PersonSummary], factCount: Int, isEmpty: Bool`;
  `TudasTopic` — `key, name, groups: [TudasGroup], count, usedCount`; `TudasGroup` — `id, name, art, topic, facts: [TudasFact]`;
  `TudasFact` — `id, text, sourceWord, date: Date?, muted: Bool, patternTitle: String?`; `TudasFactRef(fact, groupID)`.
- `public enum TudasShelves { static func build(facts:people:portrait:now:) -> TudasPage; static func sourceWord(_:) -> String;
  static func deckIndicator(count: Int, index: Int) -> DeckIndicator }` (`.dots(count, index)` up to 12, else `.text("7 / 41")`).
- `@MainActor @Observable public final class TudasStore` — `init(client: TudasClient?, cache: ServerCache?, now:)`;
  `page: TudasPage?`, `state: .idle|.loading|.failed|.offline`, `evidence: [String: [FactEvidenceItem]]`;
  `load(force:)` (cache first, then facts + people + portrait in parallel; portrait failure alone still builds the page);
  `edit(factID:text:) async -> String?` (error message or nil), `setUse(factID:_:) async`,
  `forget(factID:)` (marks pending, hides locally, returns undo token), `undoForget(_:)`, `commitPendingForgets() async`,
  the same three for person facts, `loadEvidence(factID:) async`, `clear()`.

- [ ] **Step 1: Failing tests** — shelves: `topicsInFixedOrderEmptyHidden`, `hiddenReasonsDropped`,
  `ownerMutedStayDimmed`, `ungroupedGoToEgyeb`, `groupsIgnoreUnknownAndHiddenFacts`, `freshIsLast14DaysMax6`,
  `emptyGroupDropsAfterForget`, `sourceWordsCoverEverySource`, `capsAboveTwelve`; store: `cacheShowsFirstThenFresh`,
  `portraitFailureStillBuildsPage`, `forgetHidesThenCommits` (DELETE only after `commitPendingForgets`),
  `undoRestoresWithoutRequest`, `offlineKeepsCacheReadOnly`, `editErrorReturnsMessage` (400 → server message).
- [ ] **Step 2:** run `-only-testing:BoopCoreTests/TudasShelvesTests -only-testing:BoopCoreTests/TudasStoreTests` → FAIL; implement; → PASS.
- [ ] **Step 3:** commit `feat(boop): Tudas shelves builder and store (mezo-r36n9.319)`.

**Round-3 additions to Task 3 (spec §9):** `TudasFact` gains `certainty: Certainty (.strong|.confirmed|.once)`,
`confirmations: Int`, `use: FactUse? (total, rows: [(place, count)] sorted desc, lastUsedAt)`; `TudasPage` gains
`mostUsed` (top 6, total > 0) and `unused` (total == 0, max 6) and `reviewQueue` (visible, reinforcement 0, no owner
confirmation, newest first, max 10); store gains `confirm(factID:) async` (optimistic, rolls back on error) and loads
usage in parallel (usage failure → cards without the use card). Tests: `certaintyRule` (all branches),
`placesSortedAndLabelled` (labels „reggeli üzenet”, „beszélgetés”, „heti összefoglaló”, „új dolgok felismerése”,
„háttérelemzés”, „a napod összefoglalása”), `recentLines` (date + place + quoted question for chat), `mostUsedAndUnusedShelves`, `reviewQueueRule`, `confirmIsOptimisticAndRollsBack`.

### Task 4: The page, the deck and the entry points

**Files:**
- Create: `ios/Boop/Tudas/TudasPage.swift` (hero, shelves, people, states), `ios/Boop/Tudas/TudasDeck.swift` (deck +
  `TudasFactCard`), `ios/Boop/Tudas/TudasFactSheets.swift` (edit sheet, forget confirm, evidence block),
  `ios/Boop/Tudas/TudasPreview.swift` (fixture answers for `/api/companion/fact`, `/api/people`, `/api/companion/portrait`,
  evidence; invented data).
- Modify: `ios/Boop/Connect/PreviewTransport.swift` (one `if let reply = Self.tudasReply(...)` line),
  `ios/Boop/RootView.swift` (inject `TudasStore` live + preview; `clear()` on sign-out),
  `ios/Boop/BoopChat/ChatSettingsSheet.swift` and `ios/Boop/Shell/AccountSheet.swift` (row „Mit tud rólam Boop” with
  `VKGlossIcon(art: "ikon-memory")`, opens the page full-screen over the sheet), `ios/Boop/BoopChat/BoopTabView.swift`
  only if the empty state's „Mesélj magadról” needs a hook to focus the composer.
- Delete: `ios/Boop/Tudas/TudasSpike.swift`, `TudasPolcSpike.swift` and the `previewTudas` spike branch in RootView
  (replaced by `-preview tudas|tudasDeck|tudasEmpty|tudasOffline` through the normal preview transport).

Look = the round-2 spike, built from kit pieces (`VKHeroPanel(.alvas)`, `VKBoopFace`, `VKSceneCarousel` inside a 16 pt
inset, `VKCardBackground`, `VKGlossIcon`, `vkToast`); hue per topic: health `VKHue.regeneracio`, train `.terheles`,
fuel `.kaja`, life `.alvas`; group tiles cycle the four hues by index so neighbours differ. Deck: bottom-up cover,
`VKSceneCarousel(widthFraction: 0.86)`, card = hue gradient + drawn art + text + source line, the four actions
(Javítom · Honnan · Ne használd/Használd újra · Felejtsd) on the card's foot; dots or „n / m” per `deckIndicator`.
VoiceOver: tile „Térd, 4 dolog”, card reads the fact then the source, actions are buttons with full names
(„Most ne használd”, „Felejtsd el”). Reduced motion: cover without move transition.

- [ ] **Step 1:** build the views; `xcodebuild build` for the own simulator → SUCCEEDED.
- [ ] **Step 2:** walk in the simulator: `-preview tudas`, deck, edit, evidence, forget + undo, empty, offline, light look
  (`-appearance light`), AX5 text, reduced motion, smallest width (iPhone 17e / SE size sim if available, else 375 pt
  `-previewWidth`); screenshots to `docs/superpowers/plans/assets/2026-12-10-mit-tud-rolam/`.
- [ ] **Step 3:** `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop …` and the BoopKit suite → PASS.
- [ ] **Step 4:** commit `feat(boop): 'Mit tud rólam Boop' page, deck and entry points (mezo-r36n9.319)`.

**Round-3 look for Task 4 (spike `TudasKartyaSpike.swift`, `-previewTudas kartya|kartyaUj|atnezes|atnezesKesz`):** the
deck is a full-screen paged page per fact (`TudasFactPage.swift`; under the use bars a „Legutóbb ehhez kellett” block of up to 3 lines: date · place · „question”) — not cards in a short carousel; the quick review is
`TudasReview.swift` (swipe deck + two round buttons + summary; „már nem igaz” opens a two-choice sheet Javítom /
Felejtsd el; VoiceOver: custom actions „Igaz” and „Már nem igaz” on the card instead of the swipe; reduced motion: no
fling/rotation); hero entry „Igaz még?” only when `reviewQueue` is not empty; the two new shelves on the main page.

### Task 5: Release 1 — review, docs, ship

- [ ] Final fresh-context review on the most capable model over the branch diff; fix Critical/Important test-first.
- [ ] Docs: `docs/features/boop-ios.md` dated entry; companion feature doc row for the portrait endpoint; feature-index
  row; handbook `docs/boop-handbook/10-ai/mit-tud-rolam-boop.md` (new) + `tenyek-rolad.md` updated; `_funkciok.json`
  rows (facts, evidence, forget, people, portrait → `app`); `_kiadasok.json` row (merge sha); `node scripts/gen-codemap.mjs`;
  `node scripts/lint-docs.mjs` 0/0.
- [ ] Gates once more on the final code; rebase; local `--no-ff` merge; push; CODEMAP regenerate; fast-forward primary.
- [ ] Deploy: watch the `deploy` run for the merge commit green, pod tag = release version, `GET /api/companion/portrait`
  answers on prod (read: `knowledge_portrait` has one row after the first page open).
- [ ] Phone install (`ios/scripts/install-on-phone.sh`, announced first); open the page on the phone, check the
  portrait and the shelves on real data. State saved (ÁLLAPOT).

## Release 2 — „Most ne tanulj”

### Task 6: Pause backend, slice B1 (store, API, online gates)

Body = old plan Tasks 1–8 (`git show origin/feat/emlekezet-learning-pause:docs/superpowers/plans/2026-10-07-most-ne-tanulj.md`),
with these adaptations decided now:
- Liquibase file and changeset ids dated at build time in `1.1.0/` (the old `1.0.0`-style names are not reused).
- Contract: `GET /api/auth/learning-pause`, `PUT /api/auth/learning-pause {duration: TODAY|UNTIL_MORNING|UNTIL_RESUMED}`,
  `DELETE /api/auth/learning-pause` → `{paused, plannedEndAt, startedAt}` (re-check the old Task 3 shape against
  `feature/auth` today; keep its names if they still fit).
- Online gates: chat turn (event flag + the post-turn learners: fact candidates, person facts, memory write),
  journal / gratitude / decision / reflection / check-in / training notes, team-chat reply (ANSWER_ONLY), chat honesty
  (prompt block + no learning chips on paused turns). Re-locate each hook in today's code before editing; a learner
  added since October gets the same gate and a leak-matrix row.
- The registry guard (old Task 8) is kept: a learner without a declared gate fails `LearningPauseRegistryTest`.
- Gates: focused ITs per gate + `ArchitectureTest`; commit per old task.

### Task 7: Pause backend, slice B2 (batch gates, leak matrix, expiry)

Body = old plan Tasks 10–17, adapted: every nightly / weekly job that reads records gets the paused-interval filter
(recall + raw records, embeddings and mention catch-ups, daily summary, consolidation, reflection, people and life
events, proactive / profile, character); expiry sweep + „Újra figyelek” as an in-app line (no push in quiet hours);
the 3-day reminder for an open-ended pause. Done only when `LearningPauseLeakMatrixIT` covers every registered learner.

### Task 8: The switch and the strip in the app

**Files:** `ios/BoopKit/Sources/BoopCore/Tudas/LearningPause.swift` (+ `LearningPauseTests`), `ios/Boop/Tudas/TudasPauseRow.swift`
(row + duration sheet + promise), `ios/Boop/Tudas/TudasPauseStrip.swift`; small additive edit in the chat header
(`ios/Boop/BoopChat/BoopTabView.swift` — agree with the chat session first if it is still building there).
- `LearningPauseClient.get/start(_ duration)/resume()`; `LearningPauseState { paused, plannedEnd: Date?, label: String }`
  with labels „eddig: ma 24:00” / „eddig: holnap 7:00” / „amíg vissza nem kapcsolod”.
- Tests: `labelForEachDuration`, `expiredReadsAsNotPaused` (plannedEnd in the past → not paused, no request).
- The row at the bottom of the page; the strip on the page top and in the chat header with „Újra tanulhatsz”.
- Simulator walk as in Task 4 Step 2 for the row, the sheet and both strips.

### Task 9: Release 2 — review, docs, ship

Same as Task 5, plus: the handbook page gains the pause section, `_dontesek.json` needs no new row (decisions exist),
a second `_kiadasok.json` row, a prod check that pausing then chatting writes no candidate and no person fact
(read-only `SELECT`s on the owner's rows during a 2-minute test pause the owner starts himself on the phone, or I start
and end within the plan's OK). Then Notion sync once (boop-notion §2), beads backup, close `mezo-r36n9.319` and
`mezo-rrjxe`, delete the own simulator, archive per munkamenet.

## Kész, ha…

- [ ] Task 1 merged to main before the UI, `.320` told, notes updated.
- [ ] Portrait, confirm and usage endpoints: unit + IT green, `ArchitectureTest` green; prod answers, stores one portrait row, and the usage numbers match a direct `SELECT` for two facts.
- [ ] Page matches the approved spike: hero, „Frissen tanultam”, four topic shelves of group tiles, the two use shelves, people,
  the full-screen fact page (certainty, use, evidence, confirm, three actions), the „Igaz még?” quick review; empty / loading / failed / offline states; light and dark look; AX5 text; VoiceOver labels on every
  control; reduced motion; smallest width; smooth deck and shelf scroll in the simulator.
- [ ] Every control and data field on the touched sheets (chat settings, account) still present.
- [ ] BoopKit + Boop test suites green; `gen-codemap`; `lint-docs` 0/0.
- [ ] Docs + handbook + `_funkciok.json` + `_kiadasok.json` updated; release 1 deployed, installed, walked on the phone.
- [ ] Pause: leak matrix covers every learner; switch + sheet + strips built; release 2 deployed, installed, walked;
  prod check shows nothing learned during a test pause.
- [ ] Notion synced once (`check` exits 0), beads backup committed, everything pushed.

## Amire most adsz engedélyt

- Three merges to main (the shared client early; release 1; release 2) and two server deploys.
- Two phone installs (release 1 and release 2) — you only need to keep the phone unlocked / plugged in.
- A new server table for the stored picture and one new empty column on the facts („mikor erősítetted meg”) — schema
  changes through the normal migration, no existing data touched.
- New, small AI spend: at most one cheap-model call a day per user for „Így ismerlek” and the shelf groups (plus one
  right after your own fix / forget), a few forints a month.
- A short test pause on production during release 2 (start → one chat message → resume), checked with read-only queries;
  no data is changed by hand.
- Small additive edits in shared files: chat settings sheet, account sheet, the app root, the preview transport,
  the chat header (strip).
