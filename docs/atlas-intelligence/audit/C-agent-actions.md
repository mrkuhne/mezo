# Audit C: Agent actions (feature/chataction + companion port)

Repo state read: worktree HEAD == `origin/main` == `cba03ee2d` (local ref, not re-fetched). All paths below are relative to the worktree root
`/Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/unnepi-2b-biztonsagos-lezaras-ee90e7`. Backend prefix `B=backend/src/main/java/io/mrkuhne/mezo`.
Everything verified in code unless marked "(not verified)". Docs: `docs/features/companion.md` section "Boop action cards" starts at line ~2176.

NAMING WARNING: the word "plan" is already taken twice in the code: (a) `companion/service/TurnPlanner`/`PlanExecutor`/`TurnPlan`/`ValidatedPlan` = the per-turn *tool-call plan* (read tools + propose_ tools, run in parallel, no model in the executor); (b) "plan cards" (habit, recipe, rutin, menu, experiment) = `PlanDraft`, `PLAN_RULES`. A new multi-step "ActionPlan" must pick a name that collides with neither (e.g. `ActionBundle`/`ActionSequence`), or Javadoc/prompt confusion is guaranteed. Also `TeamChatAction` / `applyTeamChatAction` (`feature/character`, `api/openapi.yml:14410`) is an unrelated team-chat feature.

## 1. Capability table

| Capability | Status | Evidence | Note |
|---|---|---|---|
| Model proposes an action via tool call | production-ready | `B/feature/chataction/tools/ProposeTools.java:20-274` (17 `@Tool propose_<type>`), `ChatActionAdapter.java:49` (`tools()` filters by enabled types) | Spring AI `@Tool`; propose_ tools sit in the planner catalogue beside read tools. No structured-output path. |
| Server-side validation of arguments | production-ready | `ChatActionHandler.prepare` (`ChatActionHandler.java:20`), `ActionPayload.java:16-139` typed reads (`requireDecimal/requireInteger` with min/max), `ActionDrafter.java:31-49` | prepare runs at draft time AND again at confirm on the (edited) payload (`ChatActionService.java:68`). Bad field = 400 with fieldName. |
| Proposal never writes | production-ready | `ProposeTools.java:12-14` javadoc; `ActionDrafter.java:47` only `addProposal` | Enforced by convention, not by a type/arch rule. |
| Card payload (preview) shown to user | production-ready | `ChatAction` DTO (`api/feature/companion/companion.yml:1836`), `ChatActionMapper.java:24`; cards ride in `MessageResponse.actions[]` (`ChatService.java:713-717`, `ConversationService.java:166-175`) | Free-form `payload` JSON per type, `additionalProperties: true`. No typed schema per card. |
| Confirm (owner tap) endpoint | production-ready | `ChatActionController.java:23`, `ChatActionService.java:46-74`, `companion.yml:1551` | Optional edited payload = full replacement; `prepare` re-validates it. |
| Execution via domain service | production-ready | every `*ActionHandler.execute`, e.g. `WeightActionHandler.java:48`, `WaterActionHandler.java:40` | Handlers call domain services, never repositories (interface javadoc `ChatActionHandler.java:8`). Same transaction as the card state change. |
| Execution state | works-needs-improvement | `ChatActionStatus.java:6` (PENDING, DONE, UNDONE, DISMISSED, SUPERSEDED, EXPIRED), DB check `...407_chat_action.sql:24` | No `FAILED`/`RUNNING`/partial states: a 4xx domain refusal becomes EXPIRED with a reason key (`ChatActionService.java:76-88`); 5xx/429 propagate and the card stays pending. |
| Result returned | works-needs-improvement | `ChatActionService.saved` `:121` returns the card DTO | Result = the card (status/executedAt/undoUntil). The undo bookkeeping (written ids) is NOT exposed (not in DTO). |
| History | partial | `ChatActionRepository.java:19`, `ConversationService.java:166`, `ChatActionAdapter.forMessages:113` | Only per-message via the conversation messages list. No "all actions" endpoint, no cross-conversation history. |
| 24-hour undo | production-ready | `ChatActionService.undo:91-104`, `ChatActionProperties.undoWindow`, yml `application.yml:947` (24h) | Handler captures undo data in `execute` return value, stored in `chat_action.undo` jsonb. Refuses (409 `CHAT_ACTION_CHANGED`) if the item changed since. See section 3 for per-type. |
| Idempotent execution | works-needs-improvement | row lock `ChatActionRepository.java:16`; `ChatActionService.java:64-66`; test `ChatActionWaterIT.java:85` (parallel tap) | Idempotency key = the card id (`execute(owner, ref, payload)`); passed as `clientRef` only where the domain service accepts one (water, journal, meal, day_close). No client-supplied key; no per-request idempotency header. Exactly-once comes from the row lock + status check. |
| Ownership / foreign row = 404 | production-ready | `locked()` `ChatActionService.java:116`, finder `findWithLockByIdAndCreatedByAndDeletedFalse`; controller uses `CurrentUserId` `:20`; test `ChatActionApiIT.java:54` | Foreign id -> 404 `RESOURCE_NOT_FOUND`. |
| Concurrency | production-ready | `@Lock(PESSIMISTIC_WRITE)` `ChatActionRepository.java:16,23`; supersede query is also locked | Two quick taps serialise; second sees DONE and returns it unchanged. |
| Multiple proposals in one answer | partial | `TurnPlanner.java:55-73` ("tételenként egy lépés"), `PlanExecutor.java:92`, `ChatActionAdapter.distinct:80`, iOS `ChatActionCard.swift:29-35`, `ChatStore2.swift:609-658` | Works as N independent cards. No grouping, no ordering/dependency, no shared state; "confirm all" is client-side sequential loop. Draft order = order tools finish in the parallel executor (not verified whether re-sorted; `ToolCallAudit.addProposal` appends on arrival, `ToolCallAudit.java:63`). |
| Partial failure handling | partial | `ChatStore2.run:640-659` (per-card `actionProblems`, others proceed), `ChatActionService.confirm:46-58` | Per card: failed card gets a problem/expired, siblings still written. Client comment says "a card of several things never falls apart half-way" but that only means UI shows results together; there is NO server atomicity across cards. |
| Dependencies between actions | missing | none | A later draft cannot reference an earlier card's result; the planner does "look-up first, card next round" (`TurnPlanner.java:68`). |
| Plan-level confirmation / undo | missing | none | `confirm`/`undo` are per `chat_action` row only. |
| Impact / risk metadata on a card | missing | none | No `risk`, `impact`, `reversible` fields. Reversibility is implicit: `undo != null` -> `undoUntil` (`ChatActionMapper.java:26`). |
| Health safety limits | partial | weight 30-300 kg `WeightActionHandler.java:37`; water 10-5000 ml `WaterActionHandler.java:34`; rutin cut pace > 1 %/week refused `RutinActionHandler.java:50,126,142` (`CHAT_ACTION_PACE_UNSAFE`); allergen guard on recipes (`RecipeCardFoods.unknownFor`, `AllergenWords.java`); weeks 4-8; sleep hours; dates only today..7 days back `ActionDays.java:recent` | No change-rate check on weight, no calorie floor on meal/Rutin card beyond the season preview warning, no per-day caps (water total). Medication: NO handler; prompt-only refusal (`ProposeTools.java:266` "Gyógyszeradaghoz soha"; `ConversationTurnService` rules; the branch `feat/boop-chat-tobbi` strengthens the prompt text). Prompt rules are not enforced in code. |
| Hallucinated-completion guard | production-ready | `advisor/ActionClaimCheck.java:70-94`, markers `ChatActionPort.java:23-33` | Blocks past-tense "I logged it" claims unless a card was really tapped. Reusable concept for plans. |
| Feature switch | production-ready | `mezo.companion.actions.enabled` default **false** `application.yml:943`; types list `:945`; prod env `k8s/backend/deployment.yaml:190` = `true`; `ChatActionsEnabled.java:13`, `FeaturesConfiguration.java:411` | Needs `mezo.feature.companion.enabled` too. NOTE the switch is `mezo.companion.actions.*`, NOT `mezo.feature.*`. |
| Per-type enable list | production-ready | `ChatActionProperties.types` -> `ChatActionHandlers.java:19-22` | Type not listed = not offered to model, not executed, hidden from prompt block (`ChatActionAdapter.contextBlock:131`). |
| Card expiry | production-ready | `ChatActionAdapter.store:57-77`, `ChatActionMapper.statusAt:40` | End of owner day, min 3 h (`minValidity`); plan cards 7 days via `validFor()` (`PlanDraft.VALID_FOR`). Expiry is computed on read, not stored. |
| Correction/replace of untapped card | production-ready | `ChatActionAdapter.supersede:89-109`, `ChatActionHandler.slot/keepsPrevious/sameThing` | `correction=true` flag on the tool; "slot" = one card per key per conversation; SUPERSEDED status. |
| Model eval | works-needs-improvement | `backend/src/test/.../companion/eval/ChatActionEvalIT.java` (opt-in, real model, 23 cases) | Not run in CI. |

## 2. Core types and flow

### Classes (all under `B/feature/chataction/` unless noted)
- `service/ChatActionHandler.java:12` - THE extension interface (below).
- `service/ChatActionHandlers.java:15` - registry: `List<ChatActionHandler>` filtered by `properties.types()`; `find/require/enabled`. `require` -> 404.
- `service/ChatActionService.java:31` - confirm (`:46`), execute (`:60`), expire (`:76`), undo (`:91`), dismiss (`:107`). One `TransactionTemplate` per call under the row lock (`:127`). Error mapping: 4xx (except 429, and except 400 on an edited payload) -> card EXPIRED, in a second transaction (`:49-56`); 5xx/429 rethrown, card untouched.
- `service/ChatActionAdapter.java:35` - implements companion's `ChatActionPort` (`companion/port/ChatActionPort.java:20`): `tools()` (`:49`), `store()` (`:57`, saves drafts as rows, position = index, supersede, expiry), `forMessages()` (`:113`), `contextBlock()` (`:125`, last 12 cards in 36 h as `[Kártyák ebben a beszélgetésben]` lines for the prompt).
- `tools/ProposeTools.java:25` - one `@Tool(name="propose_x")` method per type; all delegate to `ActionDrafter.draft(context, type, ActionPayload.of(...), correction)`.
- `tools/ActionDrafter.java:25` - `draft()` `:31`: loads handler, for corrections on `keepsPrevious()` types injects `PlanDraft.PREVIOUS` from `OpenCards.newest`, runs `prepare`, adds `ChatActionDraft` to `ToolCallAudit` (`:47`), returns `[KÁRTYA KÉSZ] <handler.line>`; on 4xx returns `[HIÁNYZIK]`/`[NEM LEHET]` text for the model (`refusal :51`), on 5xx `[NEM SIKERÜLT]`.
- `service/ActionPayload.java:16` - typed lenient reads of the JSON payload (`text/decimal/requireDecimal/integer/requireInteger/date/time/uuid/list`); unreadable -> `ChatActionErrors.field(key)` = 400 with field name. `ActionPayload.of(k,v,...)` builds maps (null-tolerant).
- `service/ChatActionErrors.java:8` - `field()` 400, `stale(code)` 409, `changed()` 409 `CHAT_ACTION_CHANGED`, `unavailable()` 503, `notFound()` 404; codes are message keys in `messages_*.properties`.
- `service/ActionDays.java` (`recent`: today or <= 7 days back), `PlanDraft.java:11` (previous/merged/marked for plan-card corrections, `VALID_FOR` 7 d), `OpenCards.java:18`, `SkipWrites`, `LedgerWrites`, `PlannedWorkouts`, `CheckInSlotState`, `RecipeCardFoods`, `AllergenWords` = helpers.
- `entity/ChatActionEntity.java:26` extends `OwnedEntity` (`created_by` = owner, soft delete). Columns: conversation_id, message_id, position, type (varchar 24), payload jsonb, status (varchar 12, check constraint), reason (varchar 64), expires_at, executed_at, undo jsonb, updated_at. Migration: `backend/src/main/resources/db/changelog/1.1.0/script/202612121200_mezo-r36n9.407_chat_action.sql` (+ master entry `1.1.0_master.yml:921`). FKs cascade from user, conversation, message. Index only on message_id.
- `repository/ChatActionRepository.java:13` - lock finder, per-message finder, per-type pending list (locked), newest-pending, top-12 recent.
- `mapper/ChatActionMapper.java:19` - entity->`ChatAction` DTO; `statusAt()` turns stale pending/dismissed into expired; `undoUntil` only while DONE and `undo != null` and window open.
- `controller/ChatActionController.java:17` implements generated `ChatActionApi` (confirm/undo/dismiss). `config/ChatActionProperties.java:11` (prefix `mezo.companion.actions`: enabled, types, undoWindow, minValidity), `config/ChatActionsEnabled.java:13` (meta-annotation: companion switch AND actions switch).
- Companion side: `companion/port/ChatActionPort.java` (ADR 0012 consumer-owned port; markers; `withoutMarkers`), `companion/port/ChatActionDraft.java:13` (`type, payload, correction`), `companion/tools/ToolCallAudit.java:63-76` (`addProposal`, `sealProposals`, `proposals`), `companion/service/ChatService.java:708-719` (`withActions`: store drafts under the answer in the turn's transaction), `companion/service/ConversationTurnService.java:180` (a plan consisting only of ready proposals ends the look-up loop; `sealProposals()` after, `~:186`), `companion/service/PlanExecutor.java:92` (propose steps get `proposeTimeoutMs`), `companion/service/TurnPlanner.java:55,76` (`PROPOSE_RULES`, `PLAN_RULES` prompt text), `companion/advisor/ActionClaimCheck.java`.

### Life cycle (exact)
1. User message -> `ChatService` -> `TurnPlanner` (planner LLM emits JSON `{needsData, steps:[{tool,args,why}]}`) -> `PlanExecutor` runs steps in parallel through `RecordingToolCallback`; `propose_*` steps call `ProposeTools` -> `ActionDrafter.draft` -> `handler.prepare` (validate, resolve ids, defaults, display names) -> `ToolCallAudit.addProposal`.
2. Tool returns `[KÁRTYA KÉSZ] ...` to the answering model; final answer produced; `ConversationTurnService` seals proposals.
3. `ChatService.withActions` -> `ChatActionAdapter.store`: dedup within turn (`distinct`: same slot -> last wins; slot-less types dedup by (type,payload)), `supersede` earlier PENDING cards of the same slot/correction, insert rows (status pending, `expiresAt`).
4. Cards go to the phone in `MessageResponse.actions[]` (and later in message history). Nothing written to any domain yet.
5. Tap -> `POST /api/companion/actions/{id}/confirm` [+ edited payload]: lock row, if PENDING/DISMISSED: `prepare(edited ?? stored)` -> `execute(owner, cardId, payload)` -> store `payload` + `undo` + `executedAt` -> DONE. Else return the card unchanged.
6. Undo -> `/undo`: only if DONE, `undo != null`, `executedAt + undoWindow` not passed (else 409 `CHAT_ACTION_UNDO_EXPIRED`); `handler.undo` (may throw 409 `CHAT_ACTION_CHANGED`) -> UNDONE. Dismiss -> `/dismiss` pending->dismissed (still confirmable until expiry).
7. Next turn the prompt gets `contextBlock` lines (`[ELVÉGEZVE A KÁRTYÁN] HH:mm-kor: ...`), so the model knows what was tapped.

### Exact Java interface a new action type implements (`ChatActionHandler.java:12-62`)
```java
public interface ChatActionHandler {
    String type();                                                              // wire name, <= 24 chars, also the tool suffix
    Map<String,Object> prepare(UUID owner, Map<String,Object> input);           // validate + full payload, writes nothing
    Map<String,Object> execute(UUID owner, UUID ref, Map<String,Object> payload); // write via domain service, return undo data; ref = card id
    void undo(UUID owner, Map<String,Object> payload, Map<String,Object> undo);   // throw ChatActionErrors.changed() if changed since; gone = fine
    String line(Map<String,Object> payload);                                    // Hungarian one-liner for the prompt block / tool result
    default String slot(Map<String,Object> payload)      { return null; }       // same slot -> replaces earlier untapped card
    default Duration validFor()                          { return null; }       // null = end of owner's day (min 3 h)
    default boolean keepsPrevious()                      { return false; }      // plan-card style partial corrections
    default boolean sameThing(Map<String,Object> a, Map<String,Object> b) { return false; }
}
```
### Steps to add one type
1. `@Component @RequiredArgsConstructor @ChatActionsEnabled class XActionHandler implements ChatActionHandler` in `service/` (model: `WaterActionHandler.java`, `WeightActionHandler.java`; inject domain services, use `ObjectProvider<>` for optionally-disabled features as `HabitActionHandler`/`MealActionHandler` do).
2. Add a `@Tool(name="propose_x")` method in `tools/ProposeTools.java` delegating to `drafter.draft(...)` (`ProposeTools` is shared; the other live session edits it heavily).
3. Add the type to `mezo.companion.actions.types` in `application.yml:945` (and prod env if overridden; `TestPropertySource` types list in `AbstractChatActionIT.java:20-23`).
4. Messages for new refusal codes in `messages_hu.properties`/`messages_en.properties` (`ChatActionErrors.stale(code)`).
5. Prompt rules if needed (`TurnPlanner.PROPOSE_RULES`/`PLAN_RULES`, `ConversationTurnService` rules block).
6. If the domain lacks `exists/restore/delete` for undo, add them to the domain service (not the repository from chataction).
7. IT in `service/` extending `AbstractChatActionIT` (scripted `[fake-plan:...]`), regenerate `docs/CODEMAP.md` (`node scripts/gen-codemap.mjs`), update `docs/features/companion.md`, iOS: add `ChatAction.Kind` case + card view (unknown kind is hidden client-side), update `api/feature/companion/companion.yml` `type` description (it is stale, see section 8).
No contract change is needed for a new type: `ChatAction.payload` is free-form JSON.

## 3. Action type inventory on `origin/main` (17 types)

"Confirm" = needs the owner's tap (all do except as noted). Undo window 24 h for all that return undo data.

| type | tool | target domain service(s) | confirm | undoable | undo refused / notes | validFor |
|---|---|---|---|---|---|---|
| water | propose_water | `WaterLogService.logWater` (clientRef = card id) | yes | yes (delete log) | gone = ok | day |
| weight | propose_weight | `WeightLogService.log`; undo `delete` + `GoalEngineService.recomputeActiveGoal` | yes | yes | one weigh-in per date slot | day |
| journal | propose_journal | `JournalService` (source "boop", clientRef) | yes | yes | refused if entry rewritten since | day |
| checkin | propose_checkin | `CheckInService.saveJoining` + `CheckInSlotState` | yes | yes (restores slot's previous answers) | refused if slot filled in again since | day |
| day_close | propose_day_close | `DayCloseService` (+`JournalActionHandler`), clientRef | yes | yes (`takeBack`) | only an open day can be closed; expires if closed meanwhile | day |
| meal | propose_meal | `MealAiDraftService` (estimate at draft, `preview` writes nothing), `MealService.create`, `PantryService`, `DayPlanService` | yes | yes | refused if edited since (fingerprint `state`); shelf items stay | day |
| move_workout | propose_move_workout | `DayAdjustmentService` via `PlannedWorkouts`/`LedgerWrites` | yes | yes | expires if session done meanwhile | day |
| workout_time | propose_workout_time | same ledger services | yes | yes | | day |
| skip_workout | propose_skip_workout | `PlannedSkipService.upsert` via `SkipWrites` | yes | yes | | day |
| skip_meal | propose_skip_meal | same, via `DayPlanService` windows | yes | yes | | day |
| recovery | propose_recovery | `RecoveryReturnService` | yes | yes (restores earlier recovery on edit) | | day |
| open_screen | propose_open_screen | none (closed list `OpenScreenActionHandler` SCREENS, `Map.of` 9 screens) | **no tap-to-write**: phone navigates itself; `execute` returns empty map | n/a | list excludes medication screens | day |
| habit (plan) | propose_habit | `HabitAdminService.createDef` (via ObjectProvider) | yes | yes | refused if ticked on any day or edited | 7 d |
| experiment (plan) | propose_experiment | `ExperimentService.create` | yes | yes | refused if a day was marked; needs running Rutin, one at a time, 7-28 days | 7 d |
| recipe (plan) | propose_recipe | `RecipeWorkshopService.preview` (model writes it, nothing stored) -> `RecipeService.create` + shelf items | yes | yes | refused if eaten/edited; allergen guard | 7 d |
| menu (plan) | propose_menu | `MenuService.propose/adjust` (draft), `approveChosen` (tap: saves week, approves, makes shopping list = 2 effects in one tap) | yes | yes | refused if a list line ticked or meal swapped | 7 d |
| rutin (plan) | propose_rutin | `SeasonApiService` preview only (draft); `execute` returns empty map | yes at card level, but nothing is written: phone opens the guided flow with `payload.draft` | no real undo (no-op) | pace guard `CHAT_ACTION_PACE_UNSAFE` | 7 d |

Defaults: `application.yml:945` lists exactly these 17; `docs/features/companion.md:2176` says "Twelve propose_ tools" (stale, plan cards were added after).

"Everyday cards" on main: water/weight/journal/checkin/day_close/meal/skip_*/move/time/recovery = the first 12 (mezo-r36n9.407). The *new* "everyday cards" (tick, sport, ... see section 6) exist ONLY on `feat/boop-chat-tobbi`, not on main.

## 4. Contract to the iOS client

- Spec: `api/feature/companion/companion.yml:1551` (confirm), `:1586` (undo), `:1614` (dismiss); schemas `ChatAction` `:1836`, `ChatActionConfirmRequest` `:1851`; `MessageResponse.actions[]` `:1827`; bundled in `api/openapi.yml:10283-10387, 33361, 33406`. Generated Java: `io.mrkuhne.mezo.api.controller.ChatActionApi`, `api.dto.ChatAction`, `ChatActionConfirmRequest`.
- Endpoints: `POST /api/companion/actions/{actionId}/confirm` (body optional `{payload}`), `/undo`, `/dismiss`; each returns `ChatAction`. Errors: 400 invalid edit (`SystemMessageList`, with field name), 404 foreign/missing, 409 `CHAT_ACTION_CHANGED` / `CHAT_ACTION_UNDO_EXPIRED`. No list/get/create endpoint; cards arrive only through the conversation messages endpoints (`GET .../message(s)`, send-message response and stream `done` event).
- `ChatAction` JSON: `{id: uuid, type: string, status: pending|done|undone|dismissed|superseded|expired, payload: object (type-specific, free-form), reason?: localized string (when expired), expiresAt, executedAt?, undoUntil?}`. Payload shapes are documented only in handler Javadoc and `docs/features/companion.md`.
- iOS decode: `ios/BoopKit/Sources/BoopCore/Chat/ChatAction.swift` - `ChatActionValue` enum (string/number/bool/list/object/null, lenient), `ChatAction` struct (`:47`), `Kind` enum of 17 known types (`:50-54`), `Status`, `ChatWireAction` lenient decode (needs id/type/status else dropped, `:90`), `ChatActionProblem.of(error)` maps 409 codes to Hungarian text (`:111`), `ChatAPI.withActions` (`:127`) calls the three endpoints via `RawJSONClient` with operationIDs.
- Unknown kinds: `ChatAction.kind` is nil for an unknown `type`; `ChatMessage.actions` filters `kind != nil` (`ChatModels.swift:105`) so a newer server's card is simply not drawn (the OpenAPI text says the same: "A client that does not know the type shows nothing"). Unknown status -> `status(at:)` nil. Unknown payload keys ignored (read by key).
- Store: `ios/BoopKit/Sources/BoopCore/Chat/ChatStore2.swift:604-672` - `confirm(cards, edited, online)` runs the confirm calls sequentially, collects per-card problems, replaces cards, caches; `undo`, `dismiss` (optimistic + fire-and-forget), `reopen`, `refreshActions`; `onActionWritten` callback refreshes other screens.
- Views: `ios/Boop/BoopChat/ChatActionCard.swift` (700 lines: `:29-35` groups non-plan open cards into one "Mindet beírom" multi card when > 1, plan cards (`isPlan`) always single; open_screen button; closed cards with undo/reopen), `ChatPlanCards.swift` (plan cards with "változott" marks and `onSay`), `ChatActionText.swift` (card wording from payload, 413 lines), `ChatActionRutin.swift` (hands `payload.draft` to the guided flow), `Boop/Ritmus/RitmusEnvironment.swift`.
- iOS tests: `ios/BoopKit/Tests/BoopCoreTests/ChatActionTests.swift`, `ChatActionRutinTests.swift`.
- Any new multi-step contract must add its type/field to both `companion.yml` AND the Swift `Kind`/decoder; an old client would hide an unknown type entirely (a new `plan` object on the message would be ignored by old clients, i.e. fail-closed hidden, not broken).

## 5. Tests and how the proposal is faked

- Profile `companion-fake` + `@TestPropertySource` (`mezo.companion.conversation.enabled=true`, `mezo.companion.actions.enabled=true`, `mezo.companion.actions.types=...`): `backend/src/test/java/io/mrkuhne/mezo/feature/chataction/service/AbstractChatActionIT.java:18-47`.
- Faking: the user text carries `[fake-plan:{"needsData":true,"steps":[{"tool":"propose_water","args":{...},"why":"teszt"}]}]`; the fake planner runs those steps through the REAL `PlanExecutor`/`ProposeTools`/handlers, so only the LLM is faked (`turn()` `:34`, `propose()` `:44`). Multiple steps in one `turn(...)` = several proposals in one answer.
- ITs (Testcontainers needed; full suite `-Dmezo.test.use-testcontainers=true`): `controller/ChatActionApiIT.java` (HTTP life cycle, 404 for foreign owner, 400 bad edit, undo), `ChatActionWaterIT.java` (12 tests: no write on turn, confirm once, parallel tap, edit, expiry, undo window, 404 foreign, dismiss, correction replaces only one, context block, plan once), `ChatActionLogsIT.java` (weight, journal, checkin, day_close), `ChatActionPlanIT.java` (meal, move/time/skip/recovery, open_screen, injectable clock `SettableClock`), `ChatActionBigPlansIT.java` (habit, experiment, recipe, menu, rutin, corrections, allergen, pace-unsafe).
- Eval: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/ChatActionEvalIT.java` (`@Tag("eval")`, real model, opt-in).
- Gap: I found no test of two *different* cards confirmed in the same request or of cross-card failure ordering (the "all" confirm is client-only). ArchUnit: no chataction-specific rule found in `ArchitectureTest`; general layer rules apply (not verified in detail).

## 6. `feat/boop-chat-tobbi` delta (issue mezo-r36n9.417; 12 commits, merge-base == `cba03ee2d`, i.e. current origin/main)

Commits (newest first): 7ee2226da docs notes on card undo; bf65057fa docs how everyday cards are taken back; 1bee49b6c fix(api) card undo keeps later edits and works past midnight, weigh-ins corrected in place; c7a629a27 docs platform/me notes; 51c9dc0d0 docs everyday action cards; 79c530a28 test(boop) card words; 7591781c6 test(api) everyday cards green; 0efa01e2f feat(api) propose tools + planner rules + tests; 584be4403 feat(api) eight everyday card types; 4f1dbe3f5 fix(boop) menu card; e73a2a760 feat(boop) iOS cards + Kaja menu spike; 295ce1ce0 docs spec/plan.
Stat: `backend`+`api`: 48 files, +3472/-36. Whole branch incl. ios/docs: 80 files. **No `api/` file changed** (contract untouched: `type` is free text). **No `application.yml` change** (the branch does NOT add the 8 types to `mezo.companion.actions.types`; they will be OFF until that list is edited - whichever session merges second must watch this). **No Liquibase migration.**

### Files ADDED (backend/src/main, all `feature/chataction/service/` unless noted)
`CardWords`, `EntryChoice` (exception carrying options list), `EntryWords`, `FixActionHandler`, `FoodSettingsActionHandler`, `LoggedEntries`, `PantryActionHandler`, `RemoveActionHandler`, `SportActionHandler`, `SportEventActionHandler`, `SportNames`, `StackSlots`, `SupplementActionHandler`, `TickActionHandler`, `TickList`; plus `feature/meal/service/MealCorrectionService`.
Tests added: `chataction/service/ChatActionDailyIT.java` (590 lines), `EntryWordsTest.java`.

### Files MODIFIED (one line each)
- `chataction/service/ChatActionService.java` - new `EDIT_REFUSED` set (`CHAT_ACTION_SUPPLEMENT_THERE`, `CHAT_ACTION_NOTHING_CHANGES`): such 4xx on an *edited* confirm rethrow instead of expiring the card. **Shared framework class.**
- `chataction/tools/ActionDrafter.java` - `refusal()` appends "Ezek vannak: ..." when exception is `EntryChoice`. **Shared framework class.**
- `chataction/tools/ProposeTools.java` - +8 `@Tool` methods (+137 lines). **Shared.**
- `chataction/service/MealActionHandler.java` - extracts package-private `lines(owner,text)` and `requests(owner,lines)`, makes `kcal(line)` static package-private (used by Fix).
- `companion/service/ConversationTurnService.java` - answer-prompt rules: medication refusal wording, "Ezek vannak", supplement dose, sensitivity easing.
- `companion/service/TurnPlanner.java` - 2 lines in `PROPOSE_RULES` (propose_fix / propose_remove use; "Ezek vannak").
- `biometrics/weight/{repository/WeightLogRepository,service/WeightLogService}` - restore/in-place correction of weigh-ins (+39).
- `fuel/{repository/ProtocolItemRepository, repository/SupplementIntakeRepository, service/IntakeService, service/ProtocolService}` - supplement list/restore helpers (+49).
- `habit/service/HabitService.java` - `takeBack` (undo works past midnight backfill window), `putBack`, `reset` refactor.
- `journal/{repository/JournalEntryRepository, service/JournalService}` - restore/update helpers.
- `meal/{repository/MealItemRepository, MealRepository, WaterLogRepository, service/MealService (1 line), service/WaterLogService}` - `onDay`, `restore` for delete-undo.
- `pantry/{repository/PantryItemRepository, service/PantryQuickAddService}` - pantry add from a card (+60).
- `train/{repository/SportSessionRepository, service/SportService}` - restore/delete sport sessions, sport helpers.
- `resources/messages_en.properties`, `messages_hu.properties` - +12 lines each (new `CHAT_ACTION_*` keys).
- Tests modified: `AbstractChatActionIT` (types list now includes the 8 new), `ChatActionBigPlansIT` (+16), `ChatActionPlanIT` (2 lines), `ChatActionEvalIT` (+88 eval cases).
- iOS (outside backend/api scope but same session): `ChatAction.swift`, `ChatActionText.swift`, `ChatActionCard.swift`, new `ChatDailyCards.swift`, `ChatCardPreview.swift`, `Kaja/KajaPage.swift`, `Etel/EtelList.swift`, `Etel/EtelMenu.swift`, `Shell/*`, `RootView.swift`, `RitmusEnvironment.swift`, tests.
- Docs: `docs/features/companion.md` etc. (likely; not enumerated).

### NEW action types (8; do not re-implement)
`tick` (hand-ticked habit / taken supplement / bought item, `TickActionHandler`+`TickList`), `sport` (a sport already done, `SportActionHandler`), `sport_event` (a future one-off sport event), `pantry` (add a food to the pantry, `PantryActionHandler`), `supplement` (add/change/remove daily supplement; medicines explicitly NOT handled), `food_settings` (dietary settings; "weakening a sensitivity" is a double-confirm card, `weakens` flag), `fix` (correct ONE already-logged meal/weight/journal/sport; undo writes old content back), `remove` (delete ONE logged entry within about a week: meal/water/weight/journal/sport/supplement/habit-tick; undo restores, a photo cannot come back, warning in payload). Tools: `propose_tick|sport|sport_event|pantry|supplement|food_settings|fix|remove`. Note: the branch handlers are not `@Component`-listed in yml, see the types-list remark above.

### Shared type / interface changes
- `ChatActionHandler` interface: **unchanged**. `ChatActionPort`, `ChatActionDraft`, `ChatActionEntity`, `ChatActionStatus`, `ChatActionRepository`, OpenAPI contract: **unchanged**.
- Behavioural changes to shared classes: `ChatActionService.confirm` error classification (`EDIT_REFUSED`), `ActionDrafter.refusal` (`EntryChoice`), planner/answer prompt rules (`TurnPlanner.PROPOSE_RULES`, `ConversationTurnService`).
- => Files the plan work MUST NOT edit (or must merge carefully): `ProposeTools.java`, `ActionDrafter.java`, `ChatActionService.java`, `MealActionHandler.java`, `TurnPlanner.java`, `ConversationTurnService.java`, `AbstractChatActionIT.java`, `ChatActionEvalIT.java`, `ChatAction.swift`, `ChatActionText.swift`, `ChatActionCard.swift`, the `messages_*.properties` tail, and the domain services listed above (Weight/Water/Journal/Habit/Sport/Intake/Protocol/Pantry/Meal). Adding NEW files in `feature/chataction/` (new package/classes) does not collide.

## 7. Extension seam for a multi-step ActionPlan

### What can be reused as a "step"
- Each existing `ChatActionHandler` already is the step abstraction: `prepare` (validated args + preview), `execute` (domain write, returns undo data), `undo`, `line`. `ChatActionService.execute/undo` bodies can be called per step. `ChatActionErrors.changed()/stale()` give a uniform failure vocabulary. `ref` (card id) is the step-level idempotency key; for a plan use a derived key, e.g. UUID5(planId, stepIndex), because several services take `clientRef`.
- `ChatActionDraft`/`ToolCallAudit.proposals()` already collect an ordered list of proposals per turn; `ChatActionAdapter.store` already persists an ordered set (`position`) under one `message_id`.
- `ActionClaimCheck`, `contextBlock`, markers (`[KÁRTYA KÉSZ]` etc.) are reusable for honest narration.
- Client already has "confirm many" (`ChatStore2.confirm(_ cards:)`) and per-card problem display.

### What is missing
- Dependencies between steps (step B needs the id/result of step A; plan-time previews today are independent and computed against the CURRENT world, not the world after step A).
- Plan-level entity/state (no `chat_action_plan` table; no `planId`/`parentId`/`stepIndex`/`dependsOn` column on `chat_action`), plan-level confirm (one tap, all-or-ordered), plan-level undo (reverse order), plan-level `status` (running/partial/failed/rolled_back).
- Partial-failure semantics server-side: a failing step today expires only itself in a separate transaction; there is no "stop, keep earlier steps, offer undo" policy. Execution of N cards is N independent HTTP calls from the phone.
- Impact/risk/reversibility metadata (`reversible`, `impact`, `risk` on handlers/DTO). Not-undoable cases exist (rutin no-op, `open_screen`, photo deletion in the branch) but are implicit.
- Per-step execution result exposure (undo map is internal; DTO has only status).
- Client-supplied idempotency key (card id only).
- Deterministic ordering of proposals from the parallel planner (`ToolCallAudit.addProposal` arrival order) - needs an explicit `order`/`stepIndex` in tool args or a sort by plan step index.
- Health-limit policy layer (today inline per handler).

### Least invasive place to add it
1. **New sibling package/classes inside `feature/chataction/`** (e.g. `plan/`): `ChatActionPlanEntity` + table `chat_action_plan` (id, owner, conversation, message, status, undo-until) and nullable `plan_id` + `step_index` + `depends_on` columns on `chat_action` via ONE new Liquibase changeset (additive, nullable: existing rows/clients unaffected). New `ChatActionPlanService` that loops the existing handlers: lock plan row, then for each step `handlers.require(type).prepare/execute` in one transaction (all-or-nothing) OR step-wise with stop-on-failure; undo = reverse order calling `handler.undo`. Reuse `ChatActionService` by extracting the per-card body into a package-private method (small edit to a shared file; or call `handler.*` directly to avoid touching the other session's `ChatActionService.java`).
2. **Proposing**: a NEW tool `propose_action_plan` in a NEW tools class (not `ProposeTools`) taking a list of `{type, args}` steps, validating each with the handler's `prepare` in order, and adding ONE draft of a new plan type. This can be implemented as a new `ChatActionHandler` with `type()="plan"` (payload = steps array + dependencies) whose `prepare` delegates to child handlers' `prepare`, `execute` to child `execute`s (returns the list of child undo maps), `undo` reverse. That requires ZERO change to the framework or the interface and the client sees one card (old clients hide it; new client draws it). Limit: `type` varchar(24), payload jsonb, 24 h undo and one-row row-lock all fit. Caveat: children's `ref` must be derived, and each child's `slot()`/supersede logic is bypassed.
3. Contract: additive only: either keep `payload` free-form (zero contract change) or add optional `plan` object/`steps` to `ChatAction` in `companion.yml` (+ regenerate `api/openapi.yml` via `cd api/generate && npm run generate:api`) and Swift decoder; nullable additions are drift-safe for old clients.
4. Register the type in `mezo.companion.actions.types` (yml:945) - a merge hot-spot with the other session (they have NOT edited that line, but must).
5. Prompt: add a `PLAN`-like rule block in a NEW constant/class rather than editing `TurnPlanner.PROPOSE_RULES` (other session edits it).

Recommended: option 2 (composite handler) for v1; promote to dedicated plan table when plan-level state/history and partial-failure UI are needed.

## 8. Traps and tech debt

1. Feature gate: `mezo.companion.actions.enabled` is **false by default** (`application.yml:943`) and only on in prod via env (`k8s/backend/deployment.yaml:190`). New ITs need the `@TestPropertySource` incl. the `types` list. The switch name is `mezo.companion.actions.*`, not `mezo.feature.*` (`FeaturesConfiguration.CHAT_ACTIONS_SWITCH` constant `:411` only names it). All chataction beans are `@ChatActionsEnabled` (needs companion on too).
2. A type missing from `types` is silently inert (not offered, not executed, card rows hidden from prompt). The other session's 8 types are not in the list yet.
3. Confirm error classification: any 4xx other than 429 (and other than 400-on-edit) EXPIRES the card permanently with the exception message as `reason` (>64 chars -> `DAY_PASSED`). A plan step failing with e.g. 404 would silently expire. `reason` column is varchar(64).
4. 5xx on confirm leaves the card pending; no retry/backoff or `failed` state.
5. `type` is varchar(24), `status` has a DB check constraint: a new status (e.g. `partial`, `running`) needs a Liquibase change to `ck_chat_action_status` AND Swift `Status` enum (unknown status -> nil -> card not shown properly) AND OpenAPI description.
6. Undo data is an untyped Map in jsonb; handlers detect "changed since" by fingerprints of state; undo window is global (`undoWindow` 24 h), not per type.
7. `rutin` and `open_screen` return an empty (non-null) undo map: `ChatActionMapper.toDto:26` would show `undoUntil` on a DONE rutin card with a no-op undo (not verified that the phone ever confirms a rutin card; `open_screen` is never confirmed).
8. `ToolCallAudit.addProposal` order = completion order of parallel tool threads; positions are assigned by that order (`ChatActionAdapter.store` position = index after `distinct`, which uses a `LinkedHashMap` where the last draft of a slot REPLACES the earlier one but keeps the earlier insertion position). Multi-step plans need explicit step indices.
9. `propose_*` steps get a longer timeout (`proposeTimeoutMs`, `PlanExecutor.java:92`) and the recipe card's own model call is capped at 30 s (propose step 45 s); a plan with several heavy draft steps can exceed it.
10. Proposals are "sealed" after the look-up loop (`ConversationTurnService:186`): a draft finishing after the deadline never becomes a card.
11. Safety is mostly prompt-level (medication refusal, "only from the user's current message", file/photo text never causes a card) and range checks per handler; no central policy (weight change rate, kcal floor, daily water cap). Medication has no handler at all (good), tests exist for rutin pace and allergens only.
12. Staleness / docs:
    - `docs/features/companion.md:2176` says "Twelve `propose_<type>` tools" and the handler row lists 11 + open_screen; the code has 17 (plan cards in the next sub-section). Doc line "`ChatActionAdapter.OpenCards`" is stale: `OpenCards` is its own class (`service/OpenCards.java`).
    - `api/feature/companion/companion.yml:1841` (and `api/openapi.yml` mirror) `type` description lists only 12 types; plan types missing. Description is free text, no enum, so no drift failure, but documentation lies.
    - The 400 response description on `/undo` and `/dismiss` says "The edited content is not valid (confirm)" (copy-paste); undo/dismiss cannot 400.
    - `ChatActionHandler` Javadoc mentions `404/409/422` turning a card expired; actual rule is "any 4xx except 429 and except 400 on an edited payload".
13. Gates that apply to this terrain: ArchUnit `ArchitectureTest` (layer subpackages enforced; chataction must not depend on companion internals except the port; companion must not depend on chataction: ADR 0012 consumer-owned port), `node scripts/gen-codemap.mjs --check` (CODEMAP lists every class in block `chataction`, `docs/CODEMAP.md:332-382`; regenerate after adding classes), contract-drift gate (`api/openapi.yml` is generated from `api/feature/**` fragments; edit the fragment, run `cd api/generate && npm run generate:api`), Testcontainers for the ITs (`-Dmezo.test.use-testcontainers=true`), `node scripts/lint-docs.mjs` for feature-doc staleness.
14. Name collisions: `TurnPlanner`/`PlanExecutor`/`PlanValidator`/`TurnPlan`/`ValidatedPlan` (tool-call plan), `PlanDraft`/`PLAN_RULES`/"plan cards" (habit/recipe/menu/...), `TeamChatAction`. The generated DTO `ChatAction` and the Swift `ChatAction` already exist; do not reuse `ChatActionPlan` carelessly (it also collides with test class `ChatActionPlanIT`, which tests the "everyday" meal/move cards, not plans).
15. Idempotency: only the card id; if a plan is retried from the client after a network failure, `confirm` returns the stored result (safe). But there is no idempotency for *creating* the proposal (a re-sent user message makes new cards; supersede handles untapped duplicates only by slot).
16. Concurrency scope: lock is per card row. A plan touching several rows must lock the plan row first and always in `step_index` order; the supersede query (`findBy...AndStatus`) also takes PESSIMISTIC_WRITE on all pending cards of that type in the conversation (deadlock potential if a plan executor locks cards in another order).
