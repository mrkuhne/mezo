# Agent plans and the health safety guard — integration note (W5, mezo-r36n9.420)

Three contracts share this note: the **plan view**, the **plan retry** and the **safety check**. A plan is an ordinary
action card (`ChatAction.type = "agent_plan"`, companion contract) whose `payload` is
`{ title, steps: [{ index, type, args, dependsOn[], line, impact, reversible, confirmationRequired, safetyReasons? }] }`.
Confirm, undo and dismiss are the card's own endpoints (`POST /api/companion/actions/{id}/confirm|undo|dismiss`); the
server runs the steps and keeps a ledger; the plan view and retry live under `/api/atlas/action-plans`.

## Contract name
`AtlasActionPlan` (view and retry), `AtlasSafetyCheck` (safety check).

## Schema version
`schemaVersion: 1` on `AtlasActionPlan`. `AtlasSafetyCheck` is unversioned and additive only.

## Where it is served
- `GET /api/atlas/action-plans/{actionId}` (operation `getAtlasActionPlan`, tag AtlasAgent)
- `POST /api/atlas/action-plans/{actionId}/retry` (`retryAtlasActionPlan`)
- `POST /api/atlas/safety/check` (`checkAtlasSafety`, tag AtlasSafety)
- The card arrives in the chat like every card; the model proposes it with the tool `propose_agent_plan`.
Switches: `mezo.feature.atlas-agent-plan.enabled`, `mezo.feature.atlas-safety-guard.enabled`; the plan type also needs
`agent_plan` in `mezo.companion.actions.types`.

## Types
`AtlasActionPlan`, `AtlasActionPlanStep`, `AtlasSafetyCheckRequest`, `AtlasSafetyCheck`, `AtlasSafetyReason`
(`api/feature/atlas/atlas-agent.yml`).

## Example responses
`api/fixtures/atlas/agent/plan-proposed.json`, `plan-done.json`, `plan-partial-failure.json`, `plan-undone.json`,
`safety-check-refused.json`.

## Mock fixtures
The same files; a test deserialises each strictly into the generated DTOs.

## Loading state
Show the card from the chat message immediately; the typed view is fetched when the card is opened or after a tap.
While the confirm call is in flight nothing is known per step: show the proposed steps as `pending`.

## Error state
Every non-2xx is a `SystemMessageList`. Confirm of a plan never fails because one step failed: the card is `done` and the
view says `partial` or `failed`; the failed step carries `errorCode` (a message code to translate). A plan that no longer
fits the world (a step's validation fails again at the tap, or the health guard now refuses it) comes back `expired`
with a reason. Undo answers 409 when a step was changed meanwhile (`CHAT_ACTION_CHANGED`) or the window passed
(`CHAT_ACTION_UNDO_EXPIRED`); after a 409 read the view to see exactly which steps were and were not taken back.

## Empty state
A plan always has 2 to 8 steps; there is no empty plan. `safetyReasons` is absent when the step is unremarkable.

## Permission state
Owner-only: a card of another account, a missing card and a card that is not a plan are all `404`. Without a token `401`.

## Offline / fallback state
Plan cards are not confirmable offline: confirmation needs the server. Cache the last view; `fallbackText` is the whole
plan in one plain sentence, each step has its own `line`. An unknown `executionState`, `impact`, `reversibility` or step
state must be shown as plain text (the values are open strings).

## Compatibility rules
Additive only; discriminators are plain strings (never enums): `executionState` (not_started, running, done, partial,
failed, undone, partially_undone), step `executionState` (pending, done, failed, skipped, undone, undo_refused),
`impact` (adds_entry, changes_schedule, changes_plan, changes_state), `reversibility` (reversible, irreversible),
`AtlasSafetyReason.kind` (blocked, needs_confirmation). An old client that does not know `agent_plan` shows no card.
`confirmationRequired` on a plan is always true; on a step it flags a unusual value that the owner must confirm knowingly.

## Security requirements
Identity comes from the token, never from a request field. The plan view never executes anything; retry re-runs only
`failed` and `skipped` steps, each under its stored idempotency key, under the card's row lock, so double taps, parallel
taps and retries execute every step exactly once. A step can only be a card type the owner's own handlers accept;
`open_screen`, `rutin` and `agent_plan` itself never are. Every step passes its own validation and the central health
guard; the guard refuses only what would be harmful to do (an unsafe planned day, a dose change, a too-fast cut, more
load during recovery, a record dated in the future) and asks for explicit confirmation for unusual records. A model
never supplies a number, date or id the handlers did not validate.

## UX integration suggestion
Present one confirmation for the whole plan with the ordered step lines; mark a step that needs explicit confirmation
and show its reason; say plainly which steps can be taken back and which cannot before the tap. After the tap show each
step's state; for `partial` offer a retry of the failed steps and keep the done ones visible. Undo is one action; when
it answers 409 explain which steps stayed.

## Changed after the final review (2026-12-13)

- **Retry is validated again.** `POST /api/atlas/action-plans/{id}/retry` runs every step it is about to execute through
  its handler's `prepare` (the guarded proxy, so the health rules too) before `execute`. A refusal records the step as
  `failed` with the rule's code. A step that now needs explicit confirmation and did not at confirm time fails with
  `ATLAS_AGENT_STEP_NEEDS_CONFIRMATION`. The stored arguments are executed unchanged (ledger and undo stay consistent).
- **Retry has a time limit:** only inside the card's undo window (`mezo.companion.actions.undo-window`, 24 h); later it is
  `409 ATLAS_AGENT_RETRY_NOT_POSSIBLE`.
- Tests: `AgentPlanExecutionIT` (`testRetry_shouldNotRunAStepThatIsNoLongerAllowed_andRecordWhy`,
  `testRetry_shouldNotRunAStepThatNowNeedsItsOwnConfirmation_whenTheGuardAsksForOne`, `testRetry_shouldBeRefused_whenTheUndoWindowPassed`).
