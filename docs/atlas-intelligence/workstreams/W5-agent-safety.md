# W5 — Multi-step agent plans and the health safety guard

Read [`README.md`](README.md) first. Audit: `audit/C-agent-actions.md` (all of it — §2 the framework, §6 the other
session's files, §7 the seam, §8 traps). Architecture §4.8. Branch `feat/atlas-w5-agent`. Switches
`ATLAS_AGENT_PLAN_SWITCH`, `ATLAS_SAFETY_GUARD_SWITCH`.

## Goal
One confirmed card can carry several dependent actions and run them under control: validated, previewed, confirmed
once, executed step by step with a ledger, partially recoverable, and undone in reverse where it is really possible.
Plus one central, coded health guard in front of **every** action. All on the existing `feature/chataction` framework
(`ChatActionHandler`: `prepare` / `execute` / `undo`, `chat_action` rows, the confirm / undo / dismiss endpoints, the
24 h window) — **in new files only**.

## You own
`feature/atlas/agent/**`, `feature/atlas/safety/**` (+ tests), `api/feature/atlas/atlas-agent.yml`,
`api/fixtures/atlas/agent/`, `contracts/agent.md`.

**Hands off (another live session is changing them):** every existing file under `feature/chataction/**`
(`ProposeTools`, `ChatActionService`, `ActionDrafter`, the handlers, `AbstractChatActionIT` and the other chataction
tests), `TurnPlanner`, `ConversationTurnService`, the domain services. Use their public types (`ChatActionHandler`,
`ChatActionHandlers`, `ChatActionErrors`, `ActionPayload`, `ChatActionEntity`, `ChatActionRepository`,
`ChatActionsEnabled`, the port's `ChatActionDraft` and `ToolCallAudit.addProposal`) but do not edit them. The type
list `mezo.companion.actions.types` in `application.yml` is edited by the lead — in your tests set it with
`@TestPropertySource` in **your own** base IT class (copy the setup idea of `AbstractChatActionIT`, do not extend or
edit it if that would mean changing it). Do not re-implement the action types that session adds (`tick`, `sport`,
`sport_event`, `pantry`, `supplement`, `food_settings`, `fix`, `remove`); your plan works with whatever handlers are
enabled at run time.

## 1. The plan card
A new `ChatActionHandler`, `type() = "agent_plan"` (the word "plan" alone already means two other things in this code
base — keep the `AgentPlan*` prefix everywhere).

**Payload** `{ title, steps: [{ index, type, args, dependsOn[], line, impact, reversible, confirmationRequired }] }`.
- `prepare(owner, input)`: 2…8 steps; every `type` must be an enabled handler other than `agent_plan` itself,
  `open_screen` and `rutin` (they write nothing); `index` values are 1…n and unique (assign them from the list order
  when absent — never from arrival order); `dependsOn` refers to earlier indices only (no cycles, no forward refs);
  each step's `args` go through that handler's own `prepare` (so every existing validation applies) **and** through
  the safety guard; a step that fails validation fails the whole proposal with the field path `steps[i].<field>` so
  the model can correct it; `line` = the child handler's `line`, `impact` = a short coded class per type
  (`adds_entry`, `changes_schedule`, `changes_plan`, `changes_state`), `reversible` = whether that child type really
  supports undo (a registry in your package, verified by a test against each handler: a child whose `execute` returns
  empty undo data is **not** reversible — never promise an undo that cannot happen).
- `line(payload)`: one Hungarian line listing the steps (what the answering model and the context block see).
- `execute(owner, ref, payload)`: runs the steps in dependency order. **Each step in its own transaction**
  (`TransactionTemplate`, `PROPAGATION_REQUIRES_NEW`) together with its ledger row, so one failing step cannot poison
  the others or the card's own transaction. The child is called with `ref = UUIDv5(card id, step index)` as its
  idempotency key. Before running a step, read its ledger row: `done` → skip (exactly-once across retries and
  crashes). A step that throws is recorded `failed` with the error code; every step that depends on it (transitively)
  becomes `skipped`; independent steps still run. The method returns the plan's undo map `{ planVersion, steps:
  [{ index, state }] }` (child undo data lives in the ledger, not in the card).
- `undo(owner, payload, undo)`: reverse order over `done` + reversible steps, each in its own transaction, calling the
  child's `undo` with the ledger's undo data; a child that reports "changed since" is recorded `undo_refused` and the
  others continue; the method throws `ChatActionErrors.changed()` at the end if any step could not be undone (the
  card then stays done and the plan view shows exactly which steps were and were not taken back).
- **Ledger** table `atlas_plan_step(id, created_by, action_id (the chat_action id), step_index, type, args jsonb,
  state varchar(16) (pending | done | failed | skipped | undone | undo_refused), idempotency_key uuid, undo jsonb,
  error_code, executed_at, undone_at, created_at, is_deleted)`, unique `(action_id, step_index)` where not deleted.
- **Proposing:** tool `propose_agent_plan` in a **new** tools class (`feature/atlas/agent/tools/AgentPlanTools`,
  description per `companion_tool_conventions.md`: use it only when one request needs two or more writes that belong
  together or depend on each other; a single write keeps using its own `propose_*` tool). It builds the draft through
  the same mechanism `ProposeTools` uses (`ToolCallAudit.addProposal` with a `ChatActionDraft`; read `ActionDrafter`
  to mirror its result markers and refusal texts without editing it). The tool reaches the chat through the core
  SPI `AtlasTurnTools` (`feature/atlas/core/turn`): expose it as a bean of that type; the typed-answer workstream's
  chat port collects every such bean, so you edit no chat and no chataction file. Until that workstream is merged
  the tool is not offered in a real turn — test it by calling the tool class directly and by driving the card
  through the existing confirm / undo endpoints; the lead adds the end-to-end chat test at integration. Check how the
  turn planner learns which tools exist (read only) and report whether `propose_agent_plan` will be offered to it
  without an edit there.

## 2. The typed view and retry (tag `AtlasAgent`)
- `GET /api/atlas/action-plans/{actionId}` → `AtlasActionPlan { planId (= card id), title, status (the card's status),
  executionState (not_started | running | done | partial | failed | undone | partially_undone), steps[] { index,
  actionType, validatedArguments, dependencies[], line, impact, confirmationRequired, reversibility (reversible |
  irreversible), executionState, idempotencyKey, undoReference?, errorCode?, executedAt? }, confirmationRequired
  (always true), undoUntil? }` — assembled from the card + the ledger. Foreign or non-plan card → 404.
- `POST /api/atlas/action-plans/{actionId}/retry` → re-runs `failed` and `skipped` steps of a done card (same
  idempotency keys, ledger-guarded), returns the updated plan.
- Confirm, undo and dismiss stay the card's existing endpoints. The plan view never executes anything.
- Record `plan_executed` in `AtlasEventService` after an execution (dedupe key `plan:<cardId>`).

## 3. Health safety guard (`feature/atlas/safety`)
- `HealthSafetyGuard` (`@Service`): `void check(UUID owner, String actionType, Map<String, Object> payload)` throws a
  `ChatActionErrors`-compatible 4xx with a message code and a bilingual, non-judging reason. Rules are data-driven
  (`SafetyRule` beans or a rule table in your properties, each with a code and a test):
  body-weight entry outside a plausible daily change against the last entry; water above a daily total cap; a meal
  or a day's planned intake below an energy floor or above a ceiling; sport or workout duration beyond a cap; any
  free-text field asking to change a medication or supplement **dose** (term list, hu + en); a plan that raises
  training load during an active recovery period; weight-cut pace above the existing limit; anything dated in the
  future or beyond the existing look-back window. The guard never blocks *recording what happened* just because it is
  unusual — it asks for confirmation wording instead (reason code `needs_explicit_confirmation`, surfaced as a step
  flag `confirmationRequired`), and blocks only what would be harmful to *do*.
- It is applied to **every** `ChatActionHandler.prepare` without editing any handler: a `BeanPostProcessor` wraps each
  `ChatActionHandler` bean in a delegating decorator that runs the guard after `prepare` (make sure the registry
  still sees every handler exactly once and `type()` etc. delegate; verify with a test that an existing type such as
  water is guarded while its own tests stay green).
- `HealthConcernScreen` (pure): detects worrying statements in a user message (chest pain, fainting, shortness of
  breath at rest, self-harm, signs of an eating disorder, very rapid weight loss — bilingual term lists in your
  properties) and returns a guidance block for the turn; an `AtlasTurnGuidance` bean returns that block so the
  answering model is told, in the volatile turn context, to respond with care, not to coach through it, and to point
  to a doctor or the emergency number; no diagnosis. It never blocks the conversation.
- `POST /api/atlas/safety/check` `{ actionType, payload }` → `{ allowed, confirmationRequired, reasons[] }` — the same
  guard for a client that wants to validate a manual entry (read-only).

## 4. Fixtures (`api/fixtures/atlas/agent/`)
`plan-proposed.json` (the brief's example: two hours of volleyball today, gym moved to tomorrow, a note that the
shoulder was tired — three steps, the move depends on nothing, each with impact and reversibility),
`plan-done.json`, `plan-partial-failure.json`, `plan-undone.json`, `safety-check-refused.json`.

## 5. Tests (prefixes `AgentPlan`, `HealthSafety`, `HealthConcern`)
- Proposal validation: unknown type, self-nesting, forward dependency, cycle, too many steps, a child validation
  error surfaces with its step path; nothing is written before the tap.
- Confirm → all steps done → the domain rows exist exactly once; a second confirm changes nothing (idempotent);
  parallel taps (two threads) execute once.
- Partial failure: step 2 fails → its dependants are skipped, independent steps are done, the card is done, the plan
  view says `partial`; `retry` after the cause is removed completes it without re-running done steps.
- Undo in reverse order; an irreversible step is reported as such and left; a step changed since → `undo_refused`,
  the rest undone, the view says `partially_undone`; after the window → 409.
- Reversibility registry matches reality for every enabled handler (parameterised).
- Guard: one test per rule (blocked / needs confirmation / allowed), the decorator guards an existing type, both
  switch states.
- Concern screen: each class in both languages, no false positive on a set of ordinary sentences.
- 401, B-user 404, foreign card inside a plan request.
- Wider run: `-Dtest='ChatAction*IT,*Chat*IT'` — the existing action tests must stay green with the guard on.
