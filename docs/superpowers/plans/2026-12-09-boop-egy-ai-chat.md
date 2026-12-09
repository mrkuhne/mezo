# Boop — Az egy AI, slice 1: the chat — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline, in the session that owns
> `mezo-r36n9.18` (repo rule: one piece of work = one session; `munkamenet` §After the plan OK). Steps use
> checkbox (`- [ ]`) syntax.

**Goal:** the iPhone chat streams its answer, shows what Boop looked up, recalled and knows, learns visibly, keeps a
daily conversation plus free threads, and offers answer modes and a personality — on a server that recalls memory
before every turn again.

**Architecture:** the server's conversation-first turn (`ChatService.routeAndAssemble`, shared by sync and stream)
gains ambient recall, relevant facts, a per-request mode, a personality preference and follow-ups; everything rides
the existing `MessageResponse` and is persisted on `ai_message`. The app gets a hand-written SSE client next to the
outbox, a new chat store and a chat screen built from the approved spike.

**Tech stack:** Spring Boot + Spring AI + Liquibase + pgvector (backend), OpenAPI contract-first, SwiftUI +
swift-openapi-generator + the Világos kit (iOS).

**Spec:** `docs/superpowers/specs/2026-12-09-boop-egy-ai-chat-design.md` · spike `spike/boop-egy-ai-chat`
(`ios/Boop/BoopChat/ChatSpike.swift`, screenshots `docs/superpowers/research/boop-standalone/b8-chat-spike/`) ·
terrain `docs/superpowers/research/boop-standalone/18-b8-server-map.md`.

## Global Constraints

- Contract first: edit `api/feature/companion/companion.yml`, then `cd api/generate && npm run generate:api`, then
  `ios/scripts/sync-openapi.sh`; never edit `api/openapi.yml` by hand.
- `companion` must not import `feature.boop`. Liquibase scripts go to `backend/src/main/resources/db/changelog/1.1.0/script/`
  and are registered in `1.1.0/1.1.0_master.yml`; never a bare `?` in jsonb SQL.
- Backend gates: focused ITs + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true -DargLine="-Xmx2g"`.
  iOS gates: the two `xcodebuild test` commands of `ios/README.md` (`DEVELOPER_DIR` set). Then
  `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs` (0 errors / 0 stale).
- Visible strings: Hungarian, plain, never emoji, never „Mezo”. Fixtures and docs use invented content only.
- Look: Világos kit, dark and light; largest Dynamic Type; VoiceOver labels on every control; reduced motion.
- A recall, facts, follow-up or preference failure never fails a turn.
- Do not touch `ios/Rpg*` (a fork with duplicate tests). Shared hot spots (`api/openapi.yml`,
  `ios/BoopKit/Sources/BoopAPI/**`, `1.1.0_master.yml`, `docs/features/boop-ios.md`): rebase right before merging,
  regenerate, keep both sides.

## Review Focus

1. Recall returns nothing (new account, thin day) → the answer still comes, „Emlékek” is simply absent.
2. Stream cut mid-answer (net drop, 40 s+ answer) → the arrived text stays, „Újra” works, no duplicate user message.
3. A question queued offline → delivered once, the stored answer shows the same disclosures as a streamed one.
4. A web-era conversation with null `tool_calls` / `recalled_memories` → opens without a crash, no empty disclosure.
5. Deleting the conversation that is open, or the daily one → the first returns to the daily conversation, the
   second is refused by the server.

---

## Step A — server (one merge, one deploy)

### Task 1: Ambient recall on the conversation-first path

**Files:** modify `…/companion/service/ChatService.java` (`routeAndAssemble` :536-554, `conversationContext` :556);
test: create `…/companion/service/ConversationAmbientRecallIT.java` (pattern: `BoopChannelChatIT`).

**Interfaces — consumes:** `ChatMemoryContextAdapter.resolve(userId, conversationId, query, history, today) →
ChatMemoryPayload(factsBlock, memoriesBlock, graphBlock, refs, recalled)`. **Produces:** `RoutedContext.memory`
non-empty on the conversation path; `[Emlékek]` block in the volatile context; `MessageResponse.recalled[]` filled.

- [ ] Failing IT `testSendMessage_shouldRecallAndReportMemories_whenConversationFirst`
  (`@TestPropertySource("mezo.companion.conversation.enabled=true")`, seed one embedded daily summary through
  `DatabasePopulator`): assert the fake LLM's captured context contains `PromptMemoryAssembler.MEMORIES_HEADER` and
  the response's `recalled` has one item with that summary's day; second test
  `…_shouldAnswerWithoutMemories_whenRecallThrows` (recall bean failing → answer present, `recalled` empty).
- [ ] Run: `cd backend && ./mvnw clean test -Dtest='ConversationAmbientRecallIT' -Dmezo.test.use-testcontainers=true -DargLine="-Xmx2g"` → FAIL.
- [ ] In the conversation-first branch call `chatMemoryContextAdapter.resolve(...)`, append **only**
  `memory.memoriesBlock()` after the facts block in `conversationContext`, and return `memory` in `RoutedContext`
  instead of `ChatMemoryPayload.empty()`. Do not add `factsBlock` (already rendered). Inject the adapter like the
  other optional memory beans.
- [ ] Run the IT plus `BoopChannelChatIT,ChatStreamServiceIT,CompanionStreamApiIT,ChatServiceAmbientRecallIT` → PASS.
  `AmbientRecallEvalIT` must stay green (no tuning keys change).
- [ ] Commit `feat(companion): ambient recall on the conversation-first path (mezo-r36n9.18)`.

### Task 2: Facts that bear on the question

**Files:** modify `ChatService.java` (after recall), create `…/companion/service/RelevantFacts.java`; test
`RelevantFactsIT.java`.

**Produces:** `RelevantFacts.forTurn(UUID userId, String question, LocalDate today, List<RecalledMemoriesEnvelope.Item> recalled) → List<Item>` —
at most **6** items of `kind = "knowledge_fact"`: the ones recall already returned, topped up from
`KnowledgeFactRetrievalQuery.search(userId, question, today, 6)` (dedupe by fact id; `similarity` clamped 0..1).
Merged into the persisted envelope with `RecalledMemoriesEnvelope.withExtra`. No contract change (`kind` is free-form).

- [ ] Failing tests: `testForTurn_shouldReturnMatchingFacts_whenQuestionMentionsThem` (3 enabled facts, one matching →
  first item is it, `kind == "knowledge_fact"`), `…_shouldCapAtSix_whenManyMatch`, `…_shouldReturnEmpty_whenSearchThrows`.
- [ ] Implement; wire into both turn paths through the shared prepare step. Run → PASS. Commit.

### Task 3: Answer mode

**Files:** `api/feature/companion/companion.yml` (`SendMessageRequest` :1425 gains optional `mode`:
`adaptive | thinking | fast`, default `adaptive`; `MessageResponse` gains `mode`), Liquibase
`2026120910xx_mezo-r36n9.18_chat_slice1.sql` (`ai_message.answer_mode varchar(16) null`), `AiMessageEntity`,
mapper, `ChatService` / `ChatStreamService` / `ConversationTurnService` / `LlmModelRouter`; test `AnswerModeIT.java`.

**Rules (fixed):**

| mode | answer model tier | reasoning effort | planner read rounds |
|---|---|---|---|
| `adaptive` | smart (today) | configured (today) | `max-read-rounds` (5) |
| `thinking` | smart | `xhigh` | 5 |
| `fast` | chat (cheap) | `low` | 1 |

The mode travels as a field of the turn (not a global), reaches `LlmModelRouter` through `LlmCallContext` so the
budget gate (DEGRADED → cheap model) still wins. Config keys `mezo.companion.conversation.mode.{thinking,fast}.*`
hold the three values above.

- [ ] Failing tests: `testSendMessage_shouldUseCheapTierAndOneRound_whenModeFast`,
  `…_shouldUseSmartTier_whenModeAbsent`, `…_shouldPersistMode_whenModeThinking` (assert on the fake LLM's recorded
  tier/effort and the stored row).
- [ ] Contract + regenerate, migration, implement, run (`AnswerModeIT,ChatServiceIT,ChatStreamServiceIT,ArchitectureTest`) → PASS. Commit.

### Task 4: Preferences — personality, steps open, follow-ups

**Files:** `companion.yml` (`CompanionPreferencesRequest/Response` gain `personality`:
`default | supportive | factual | data | strict`, `stepsOpen: boolean`, `followUps: boolean`), same migration
(`companion_preferences.personality varchar(16) not null default 'default'`, `steps_open boolean not null default
false`, `follow_ups boolean not null default true`), `CompanionPreferencesEntity`, mapper,
`PersonalContextAssembler` (fifth section `personality`, absent for `default`); test `PersonalityPreferenceIT.java`.

Tone lines (Hungarian, in the prompt): supportive „Biztató hangon beszélj, a jót is vedd észre.” · factual
„Röviden, tárgyszerűen, kertelés nélkül.” · data „Számokkal és összefüggésekkel indokolj.” · strict „Kérd számon,
amit vállalt, ne engedd el könnyen.” Each ends with „A tények, az óvatossági és őszinteségi szabályok nem változnak.”

- [ ] Failing tests: `testRender_shouldAddToneSection_whenPersonalityStrict`, `…_shouldAddNothing_whenDefault`,
  `testUpdatePreferences_shouldRoundTripNewFields`. Implement, run → PASS. Commit.

### Task 5: Suggested follow-ups

**Files:** `companion.yml` (`MessageResponse.followUps: string[]`, max 3), migration (`ai_message.follow_ups jsonb
null`), create `…/companion/service/FollowUpSuggester.java`, wire in `completeTurn`; test `FollowUpSuggesterIT.java`.

**Produces:** `FollowUpSuggester.suggest(userId, question, answer) → List<String>` — one cheap-tier call
(`LlmCallContext("companion_chat","follow_ups",…)`), ≤ 3 questions of ≤ 60 characters, in his voice; empty when the
preference is off, the mode is `fast`, or the call fails. Runs after the last `delta`, before `done`; time-boxed to
**2 s**, then `done` goes without them.

- [ ] Failing tests: `…_shouldReturnAtMostThree`, `…_shouldReturnEmpty_whenPreferenceOff`,
  `…_shouldReturnEmpty_whenLlmFails`; stream IT asserts `done.followUps`. Implement, run → PASS. Commit.

### Task 6: Threads, daily guard, Boop wording

**Files:** `companion.yml` (`CreateConversationRequest` gains optional `title` 1..120; `ConversationResponse` gains
`channel` and `daily: boolean`), same migration (`ai_conversation.daily boolean not null default false`, backfill
`true` where `channel = 'boop'` — every existing Boop conversation is a daily one), `ConversationService`
(`create`: boop + no title → `daily = true`, dated title as today; boop + title → `daily = false`;
`delete`: daily → 409 `COMPANION_DAILY_CONVERSATION`), `ChatService.today()/historyFor` (a non-daily Boop
conversation keeps its **whole** history, not today-only), `MemoirGenerator.java:78` and the two extraction
transcript labels (`FactExtractionService.java:91`, `PersonFactExtractionService.java:84`) say Boop for Boop
conversations; tests `ConversationThreadIT.java`.

- [ ] Failing tests: `testCreate_shouldMarkDaily_whenBoopWithoutTitle`, `…_shouldCreateThread_whenTitleGiven`,
  `testDelete_shouldRefuse_whenDaily`, `testSendMessage_shouldKeepFullHistory_whenThread`,
  `testList_shouldExposeChannelAndDaily`. Implement, run → PASS. Commit.
- [ ] **Reactions:** `api/feature/companion-feedback/companion-feedback.yml` `PutFeedbackRequest.verdict` pattern
  becomes `^(up|neutral|down)$`; same migration widens the verdict check constraint on `message_feedback`
  (`reason` stays legal only with `down`); failing test `testPutFeedback_shouldStoreNeutral_whenChatMessage` in the
  existing feedback IT → implement → PASS. Commit.
- [ ] Full companion package + `ArchitectureTest`; `ResetDatabase` knows any new table (none expected);
  `node scripts/gen-codemap.mjs`; update `docs/features/companion.md` (live path now recalls; modes; preferences;
  threads) and fix the stale comments at `ChatService.java:~480` and `companion.md:24`.
- [ ] **Merge to main (`--no-ff`), push, wait for `deploy`, verify:** pod tag = release; `\d ai_message` shows
  `answer_mode`, `follow_ups`; one real question from the phone's current build still answers; `ai_message`'s
  newest assistant row has non-null `recalled_memories`; `llm_log_history` shows `companion_recall` for that turn.
  Rollback: `mezo.companion.conversation.recall.enabled=false` (add this switch in Task 1, default true) restores
  today's behaviour without a release; the new columns are additive.

## Step B — app (one merge, one phone install)

### Task 7: Contract sync and the streaming client

**Files:** `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml` (add `renameConversation`,
`deleteConversation`, `getTurnMemory`, `previewForgetLearned`, `forgetLearned`, `decideFactCandidate`,
`forgetFact`, `putMemoryRetrievalFeedback`, `getCompanionPreferences`, `updateCompanionPreferences`, `listFeedback`, `putFeedback`, `deleteFeedback`), synced
`openapi.yaml`, create `ios/BoopKit/Sources/BoopCore/Chat/ChatStream.swift`; tests
`ios/BoopKit/Tests/BoopCoreTests/ChatStreamTests.swift`.

**Produces:**
```swift
public enum ChatStreamEvent: Equatable, Sendable {
    case phase(String)            // planning | retrieving | answering
    case tool(name: String)
    case delta(String)
    case done(ChatMessage)        // Task 8's model, decoded from the persisted MessageResponse
    case failed(code: String)
}
public struct ChatStreamClient: Sendable {
    public func stream(conversationId: String, text: String, mode: ChatMode) -> AsyncThrowingStream<ChatStreamEvent, Error>
}
public struct SSEParser { public mutating func feed(_ bytes: Data) -> [(event: String, data: String)] }
```
Its own `URLSession` configuration: request timeout **60 s**, resource timeout **300 s** (the shared transport's
20 / 40 s would cut answers). Auth and base URL as `RawJSONClient` (`BoopCore/Train/PlanTransport.swift:29`).

- [ ] Failing tests: `testParser_splitsEventsAcrossChunkBoundaries`, `testParser_ignoresCommentsAndBlankKeepAlives`,
  `testStream_emitsDeltasThenDone`, `testStream_endsWithFailed_onErrorEvent`, `testStream_throws_whenBytesEndWithoutDone`
  (stubbed byte source). Implement → PASS. Commit.

### Task 8: The chat model and store

**Files:** create `BoopCore/Chat/{ChatModels,ChatStore2,ChatCache}.swift` (the old `Ritmus/ChatStore.swift` is
deleted at the end of the step, `RitmusEnvironment.attachChat` rewired); extend `ChatReply`
(`Ritmus/RitmusPayloads.swift:174`) to carry the whole message JSON; tests `ChatStore2Tests.swift`.

**Produces:**
```swift
public enum ChatMode: String, Codable, CaseIterable, Sendable { case adaptive, thinking, fast }
public enum ChatReaction: String, Codable, Sendable { case up, neutral, down }
public struct ChatSource: Equatable, Sendable { public let title, why, got: String; public let domain: String; public let failed: Bool }
public struct ChatMemory: Equatable, Identifiable, Sendable { public let id, kind, label, gist: String; public let occurredOn: String?; public let match: Int; public let runId, resultId: String?; public var hidden: Bool }
public struct ChatMessage: Equatable, Identifiable, Sendable {
    public let id: String; public let mine: Bool; public var text: String
    public var sources: [ChatSource]; public var memories: [ChatMemory]; public var facts: [String]
    public var followUps: [String]; public var reaction: ChatReaction?; public var degraded: Bool; public var turnUserMessageId: String?
    public var state: State   // shown, streaming, queued, failed
}
public struct ChatThread: Equatable, Identifiable, Sendable { public let id, title: String; public let daily: Bool; public let lastAt: Date; public let preview: String }
@MainActor @Observable public final class ChatStore2 {
    public private(set) var thread: ChatThread?; public private(set) var messages: [ChatMessage]
    public private(set) var threads: [ChatThread]; public private(set) var lookingUp: [String]
    public var mode: ChatMode
    public func openDaily() async; public func open(_ id: String) async; public func newThread() async
    public func ask(_ text: String, online: Bool) async -> Bool; public func retry(_ id: String, online: Bool) async
    public func rename(_ id: String, to: String) async; public func delete(_ id: String, forgetLearned: Bool) async
    public func hide(_ memory: ChatMemory, in messageId: String) async   // „Nem ide illik” + undo
    public func react(_ reaction: ChatReaction, to messageId: String) async   // same again = clear; optimistic, rolls back on failure
}
```
Mapping rules: `sources` from `tools[]` (`title` = Hungarian label per tool name, table in `ChatModels.swift`;
unknown tool → „Adatok”); `memories` = `recalled` except `kind == "knowledge_fact"`/`"person"`; `facts` = gists of
`knowledge_fact`; null arrays → empty. Online → `ChatStreamClient`; offline → the existing outbox kind, the reply
decoded into the same `ChatMessage`. A thread's title = the first 40 characters of its first question.
Cache: last open thread + its messages + the thread list in the per-user storage folder; shown instantly, refreshed behind.

- [ ] Failing tests: `testAsk_streamsIntoOneMessage_andFinishesWithDisclosures`,
  `testAsk_keepsPartialTextAndMarksFailed_whenStreamBreaks`, `testAsk_queuesOffline_andDeliversOnce`,
  `testOpen_mapsLegacyMessageWithNullArrays`, `testDelete_openThread_returnsToDaily`,
  `testDelete_daily_isRefusedAndKeepsThread`, `testHide_sendsFeedback_andUndoRestores`,
  `testThreads_listDailyThenFreeThenWebEra`, `testCache_showsLastThreadBeforeNetwork`, `testReact_setsThenClearsOnSecondTap`,
  `testReact_rollsBackOnFailure`. Implement → PASS. Commit.

### Task 9: Napszem and the chat screen

**Files:** create `BoopKit/Sources/BoopDesign/Vilagos/VKBoopFace.swift` (from the spike's `SpikeFace` kind `.a`:
`VKBoopFace(size:thinking:)`, eyes shift when `thinking`, breathing off under reduced motion), rewrite
`ios/Boop/BoopChat/BoopTabView.swift` into `BoopChat/{ChatPage,ChatAnswerView,ChatComposer}.swift` from
`ChatSpike.swift`; `PreviewTransport.swift` chat fixtures gain tools / recalled / facts / followUps and a scripted
stream (`-previewOpen chatAnswer|chatAsk|chatStream|chatBroken|chatEmpty`).

Layout = spike **round 2** (`b8-chat-spike/21…24`): Napszem in the top bar next to the name, answers full width;
under an answer one row — three icon pills with counts (magnifier, memory, person card), each opening a popover
bubble (`.presentationCompactAdaptation(.popover)`, width ≤ 320, scrolls when taller than half the screen), and on
the right three reaction faces from the drawn 3D set (`kaja-ikon-react-good|neutral|bad`; no text; unpicked ones
dim and the picked one grows; VoiceOver labels „Jó válasz” / „Semleges” / „Rossz válasz”). **Every icon in the chat
is from the drawn 3D set** (spec §12.6 of the Világos design): bring the eight SVGs from the spike branch
(`ios/Boop/Assets.xcassets/Ikon/kaja-ikon-{search,memory,facts,react-good,react-neutral,react-bad,gallery,file}.imageset`
+ sources under `…/kaja/ikonok/`), add the **light-appearance variant** each existing icon has
(`ikon-<name>-light.svg` in `Contents.json`), check them at 34 pt in `nem-kaja-galeria.html`, and list them in
§12.6. The attach sheet's rows have a title only; follow-ups stacked right-aligned
directly above the composer, newest answer only.

Rules beyond the spike: a pill with no rows is not drawn; the *Utánanézett* bubble opens by itself under the newest
answer when `stepsOpen`; top bar capped at `.xxLarge` Dynamic Type; at accessibility text sizes the row wraps
(pills first line, reactions second); „+” opens the existing meal capture only; light appearance checked.
`VKBoopDot` stays everywhere outside the chat.

- [ ] Build, launch each preview state on this session's simulator, compare with the spike screenshots by eye;
  VoiceOver labels on list / new / mode / send / each disclosure („Utánanézett, 4 forrás, összecsukva”). Commit.

### Task 10: The list, threads, turn memory, settings

**Files:** create `BoopChat/{ChatDrawer,ChatSettingsSheet,TurnMemoryChips}.swift`, `BoopCore/Chat/{TurnMemory,ChatPreferences}.swift`;
tests `TurnMemoryTests.swift`, `ChatPreferencesTests.swift`.

- Drawer as the spike: search (local, titles + previews), Napok, Külön beszélgetések (swipe / long-press: Átnevezés,
  Törlés → sheet with the one question „Felejtsem el azt is, amit ebből tanultam?”), Boop beállításai.
- Turn memory: after `done`, poll `getTurnMemory(messageId: turnUserMessageId)` at 2 s, 3 s, 5 s, then stop; chips
  „Megjegyeztem” (Visszavonom → `forgetFact`), „Megjegyezném” (Igen / Ne → `decideFactCandidate`),
  „Elfelejtettem”.
- Settings: personality (five rows, „Boop saját hangja” first), Lépések kinyitva, Javasolt folytatások, Amit Boop
  lát (Naptár, Apple Health status rows). Saved through `updateCompanionPreferences`, optimistic with rollback.

- [ ] Failing tests: `testPoll_stopsAfterThreeTries`, `testDecide_removesProposedChip`,
  `testUndo_callsForgetFact`, `testPreferences_rollBackOnFailure`. Implement → PASS; preview states
  `-previewOpen chatDrawer|chatSettings|chatLearn`. Commit.

### Task 11: Verification, docs, ship

- [ ] One full round against **Kész, ha…** below on the final build; both `xcodebuild test` commands; backend
  focused gates once more if the backend changed after Step A; codemap + docs lint.
- [ ] Delete `Ritmus/ChatStore.swift`, its tests, and the spike hook; update `docs/features/boop-ios.md` (chat
  section), feature index row, roadmap milestone, the `boop` skill §6 block, handbook pages under
  `docs/boop-handbook/` (chat, memory indicators, modes, personality), `_funkciok.json` rows (Szavanként érkező
  válasz, Mire emlékezett Boop, Korábbi beszélgetések → Kész), `_kiadasok.json`, `_dontesek.json` (the five owner
  decisions of 2026-12-09).
- [ ] Final fresh-context review on the most capable model; fix Critical / Important with failing tests first; file
  minors under the epic.
- [ ] Merge, push, fast-forward the primary checkout, install on the phone
  (`ios/scripts/install-on-phone.sh`), walk through with real questions, Notion sync once, tracker backup, report.
- [ ] File follow-ups under `mezo-r36n9`: 1b photo sending, 1c file sending, graph not growing since mid-November,
  failing council expert calls, full-text chat search, hand-over note to `mezo-r36n9.288.20/.21` about a day-load
  score on Ma.

---

## Kész, ha…

**What he sees**
- [ ] Each state of the spike (round 2) on the phone: empty, answer with the icon row, each bubble open, a reaction picked, answering,
  list, mode menu, settings; plus loading, failed with „Újra”, offline queued, broken stream, a legacy conversation.
- [ ] Napszem in the chat; no emoji; no „Mezo”; dark and light; smallest iPhone width; reduced motion.
- [ ] A real question about yesterday shows real sources, at least one real memory, and facts.
- [ ] A separate conversation can be started, renamed, deleted; the daily one cannot be deleted.
- [ ] Alapos and Gyors visibly differ in speed; the personality changes the tone of the next answer.

**UX and performance bar**
- [ ] Largest Dynamic Type and VoiceOver on every touched control; first word of a streamed answer within the
  server's own first-token time (no added client delay); the last conversation shows instantly from cache; smooth
  scroll in a 100-message conversation; nothing new at app launch.

**Parity**
- [ ] Day-context chips („Boop látja · most”), ready questions, voice input, offline queue, retry and the way back to
  the home still work.

**Gates** — backend focused ITs + `ArchitectureTest`; `xcodebuild test` BoopKit and Boop; codemap; docs lint 0 / 0.

**Docs** — `companion.md`, `boop-ios.md`, feature index, milestone, handbook, `_funkciok`, `_kiadasok`, `_dontesek`.

**Shipped** — both merges on main, `deploy` green and the version live, new columns present, app on the phone and
walked through, Notion `check` exits 0.

## Amire most adsz engedélyt

- Two merges to main (server, then app) and their pushes.
- One server deploy with a schema change through Liquibase: five new columns (`ai_message.answer_mode`,
  `ai_message.follow_ups`, `ai_conversation.daily`, three on `companion_preferences`). The only data write: marking
  his existing Boop conversations as daily. Rollback: the columns are additive; recall has an off switch.
- Installing the new build on his phone (he unlocks it).
- Editing shared files other open work also touches: the merged API description, the iPhone API list, the changelog
  master, `boop-ios.md`.
- Running cost: one extra embedding search per question, one extra small model call per answer for follow-ups,
  Alapos uses more reasoning. No new subscription.
- Notion sync at the end.

## Eltérések a tervtől

(filled during the build)
