# W1 — Typed answers ("generative UI")

Read [`README.md`](README.md) first. Audit: `audit/A-ai-platform.md` (tool registry, planner pipeline, SSE, the fake),
`audit/F-ios-client.md` (how the client reads a message), `audit/E-data-dashboard-review.md` §2–§3 (data sources,
`MetricSeriesService`). Architecture §4.1. Branch `feat/atlas-w1-view`. Switch `ATLAS_VIEW_SWITCH`.

## Goal
Atlas answers with native, typed blocks whose numbers the server reads from the owner's data — in chat and through a
stand-alone endpoint — without changing what an old client sees.

## You own
`feature/atlas/view/**` (+ tests), `api/feature/atlas/atlas-view.yml`, `api/fixtures/atlas/view/`,
`contracts/view.md`, and the **companion seam** (only you edit these, additively and minimally):
`feature/companion/port/AtlasTurnPort.java` (new), and small additions in `companion/tools/CompanionToolRegistry.java`,
`companion/tools/ToolCallAudit.java`, `companion/service/ChatService.java`, `companion/service/ConversationService.java`,
`api/feature/companion/companion.yml` (one optional field). Do **not** edit `TurnPlanner`, `ConversationTurnService`
or `FakeCompanionLlm`.

## 1. The model-facing format (block requests) is not the rendering contract
The model only says *what to show*. Request kinds and parameters (all optional parameters have defaults; `metric` is a
`MetricKey` name; periods are `days` back from today or `from`/`to`):

| kind | parameters | resolves to block type |
|---|---|---|
| `metric` | `metric`, `days` (default 7) | `metric` (period average or latest, delta vs the previous equal period, own baseline standing) |
| `metric_group` | `metrics[]` (≤ 6), `days` | `metric_group` |
| `time_series` | `metric`, optional `metric2`, `days` (default 14, max 180) or `from`,`to` | `time_series` (gaps kept, baseline of the first series) |
| `comparison` | `metric`, `days` + `compareDays`, or `aFrom`,`aTo`,`bFrom`,`bTo` | `comparison` |
| `distribution` | `metric`, `days` (default 60) | `distribution` |
| `relationship` | `metricX`, `metricY`, `days` (default 60) | `evidence` (paired day points, n, coverage, effect in words from the existing `PearsonCorrelation`; never causal wording) |
| `timeline` | `days` (default 7), `kinds[]` | `timeline` |
| `daily_summary` | `date` (default today) | `daily_summary` (with the `missing` list) |
| `routine_progress` | `habit` (name or id) or none = all active, `days` (default 14) | `routine_progress` |
| `workout_summary` | `date` or `last` | `workout_summary` |
| `data_table` | `metrics[]` (≤ 6), `days` (≤ 31) | `data_table` (one row per day) |
| `sources` | — | `source_list` built from the evidence of the other blocks in the same view |
| `action_preview` / `confirmation` | `actionId` | reads the `chat_action` card (owner-checked through the chataction repository/service; a foreign or missing card = refusal); `reversible` is true only when the card will really have undo data |
| `insight` / `recommendation` | `text`, optional `reason`, `caution` | text blocks (model wording) |
| `question` / `choice` | `text`, `options[]` | text blocks |

Resolvers are `AtlasBlockResolver` beans (one class per family: metrics, series, comparison, relationship, day,
routine, workout, table, action, text). They read through `MetricSeriesService#series` and the public read services
of the domains (find them in the audit report); they honour `AtlasDataUseService` (a metric of a disallowed domain is
a refusal that says so) and never return a number they did not read. Uncertainty comes from `UncertaintyRules`
(sample size = days with data in the period, coverage = share of days with data). Each resolver returns a short plain
**digest** of its numbers (for the answering model) in the owner's language.

**Text blocks and invented numbers.** A text block may contain a number only if that number appears in a digest of a
data block resolved in the same view (compare numerically, tolerate formatting: `7,2` = `7.2`, thousands separators,
`%`). Otherwise the text block is refused with the reason "number without a source". Text blocks also pass
`AtlasTextGuard`, may not contain medication/dose wording or diagnosis wording (a small bilingual term list in your
properties), and an `insight` whose `basis` would be `statistical` is refused if it uses causal wording (term list:
`okozza`, `miatt van`, `ettől`, `causes`, `because of`, `leads to`, …) — the model must say "együtt jár" / "goes with".

Register the payload types of text-free standard blocks via the lead's `StandardBlockPayloads` (already in core); if
it is missing in your tree, declare an `AtlasBlockPayloads` bean in your package for the types you emit.

## 2. In chat
- `AtlasTurnPort` (consumer-owned port in `companion/port`, modelled on `ChatActionPort`; no bean = today's
  behaviour, byte for byte):
  ```java
  List<ToolCallback> tools();                                              // the show_view tool, not yet wrapped for the audit
  String turnGuidance(UUID owner, String userMessage);                      // "" or a short block for the volatile turn context
  AtlasResponse store(UUID owner, UUID conversationId, UUID messageId, List<Object> drafts);   // saves the turn's view under the answer; null when there is none
  Map<UUID, AtlasResponse> forMessages(UUID owner, Collection<UUID> messageIds);
  String withoutMarkers(String answer);                                     // strips the tool's own marker if the model copied it
  ```
  `turnGuidance` = `AtlasTurnGuidanceService.collect(owner, userMessage)` (core; it joins every `AtlasTurnGuidance`
  bean, other workstreams implement that SPI) — your own one-paragraph hint on when to call `show_view` is one such
  bean. `tools()` = the union of the tools of **every** `AtlasTurnTools` bean (SPI in `feature/atlas/core/turn`);
  your `show_view` is exposed as one such bean, and other workstreams (the agent plan) add theirs the same way, so
  the adapter must not hard-code your tool.
- Tool `show_view` (class `feature/atlas/view/tools/AtlasViewTools`, Hungarian description with a
  `Használd, amikor …` clause per `companion_tool_conventions.md`): argument = a list of block requests (≤ 6). It
  composes through `AtlasBlockComposer`, records the composition on the turn's `ToolCallAudit` (add a small generic
  `addView(Object)` / `views()` pair next to `addProposal`), and returns `[NÉZET KÉSZ]` + the digests (and the refusals,
  so the model can say what could not be shown). A second call in the same turn appends blocks up to the response cap.
- Wiring (mirror exactly how `ChatActionPort` is wired, same null-safety): `CompanionToolRegistry.conversationCallbacks`
  adds the port's tools; `ChatService` stores the view in the answer's transaction (next to `withActions`), puts it on
  the `MessageResponse`, and applies `withoutMarkers`; `ConversationService` fills it for history; the turn context
  gets `turnGuidance` in its **volatile** half (never the system prompt — the prompt-cache prefix must not change).
- Storage: table `atlas_message_view(id, created_by, conversation_id, message_id, schema_version, payload jsonb,
  created_at, is_deleted)`, unique `(message_id)` where not deleted. One row per answer.
- Contract: `MessageResponse.atlas` — optional `$ref AtlasResponse` in `companion.yml`. Nothing else in that file
  changes. The streamed `done` frame carries the same message object, so the view arrives with `done`; no new SSE
  event. A failed or cancelled turn stores no view.

## 3. Outside chat
Tag `AtlasView` in `atlas-view.yml`:
- `POST /api/atlas/views` — body `{ blocks: [{ kind, params }] }` (1…12), data kinds only (text kinds → 400), no
  model call → `AtlasResponse`.
- `GET /api/atlas/views/kinds` → the request kinds with their parameters and the block type each resolves to (so a
  client or a prompt can discover them).
- `GET /api/atlas/views/metrics` → the metric keys the owner may ask for (key, label, unit, domain, allowed by
  data-use).

## 4. Fixtures (`api/fixtures/atlas/view/`, each a full `AtlasResponse`, synthetic)
`sleep-trend-comparison.json`, `load-vs-recovery.json`, `two-training-weeks.json`, `daily-summary.json`,
`habit-progress.json`, `action-approval.json`, `uncertain-incomplete.json` (gaps, `insufficient` uncertainty,
`missing` list). (`experiment-result.json` is written by W4.) `AtlasViewFixturesTest` validates every file under
`api/fixtures/atlas/` that is an `AtlasResponse` through `AtlasBlockValidator`.

## 5. Tests (prefix `AtlasView`)
- Resolver ITs with populated synthetic days: each kind; gaps stay gaps; delta and baseline maths; empty data →
  `insufficient`; a disallowed data-use domain → refusal; unknown metric → refusal; period caps.
- `AtlasViewTextGuardIT`: a text block with an unsourced number is refused, with a sourced number is kept; causal
  wording refused; markup refused; dose wording refused.
- `AtlasViewApiIT`: `POST /views` happy path, text kind 400, >12 blocks 400, 401, B-user sees only his own data.
- `AtlasViewChatIT` (profile `companion-fake`, conversation enabled, scripted with `[fake-plan:{…steps…}]` exactly as
  `AbstractChatActionIT` does, but your own base class): a turn with a `show_view` step → the answer's
  `MessageResponse.atlas` has the blocks; the message list returns the same view; a turn without the step has no
  `atlas` field; the marker never appears in the stored answer; with the switch off the chat behaves as before (no
  tool offered). 
- Regression: `-Dtest='*Chat*IT,Conversation*IT,*TurnPlan*,CompanionToolRegistry*'` must stay green (you touched the
  chat path).
- Behavioural evaluations (`AtlasViewEvalIT`, deterministic, fake model): hallucinated number, unsupported causal
  claim, markup/script in text, an `action_preview` for a foreign card, a malformed request list, an unknown kind.
