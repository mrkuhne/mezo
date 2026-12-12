# Atlas Intelligence — architecture

> Program: bd `mezo-r36n9.420`, branch `feat/atlas-intelligence`. Brief: [`00-megbizas.md`](00-megbizas.md).
> Status of every capability: [`ATLAS-INTELLIGENCE-STATUS.md`](ATLAS-INTELLIGENCE-STATUS.md).
> This document is the design the workstreams build against. It is updated in place (git is the history).

## 1. The one rule: extend, do not duplicate

The audit (six code-level reports, 2026-12-12) found that most of the brief's foundations exist. The program therefore
adds **one new feature slice, `io.mrkuhne.mezo.feature.atlas`**, that sits **above** the existing slices and reuses
them. It adds no second chat pipeline, no second model client, no second action framework, no second statistics
engine and no second memory store.

| Need | Reused (existing) | Added by this program |
|---|---|---|
| Model calls, routing, cost log, budget gate | `CompanionLlm` port, `LlmModelRouter`, `LlmCallContext` slug, `llm_log_history`, 30-day budget gate | `AtlasInference` (one typed entry: task class → slug + tier, structured-output parse / validate / one repair lap, counters) |
| Chat turn (plan → read → answer), tools, SSE | `TurnPlanner`, `PlanExecutor`, `CompanionToolRegistry`, `RecordingToolCallback`, `ChatStreamService` | A consumer-owned port `AtlasTurnPort` in `companion/port` (same pattern as `ChatActionPort`, ADR 0012) through which atlas contributes tools and attaches a typed view to the answer |
| Per-day numbers for ~60 metrics | `MetricSeriesService#series(user, MetricKey, from, to)` | Nothing new for reading; block resolvers and statistics call it |
| Correlation / effect statistics | `PearsonCorrelation`, `EffectLinkCalculator` (Cliff's delta), `PatternGate`, tables `pattern` / `pattern_event`, nightly job | Shared descriptive statistics, multiple-comparison correction, confounder check, an evidence read model |
| Day state | `BoopScores`, `BoopRegeneracio`, `BoopTerheles`, `CapacityDayService`, `BoopDayAssembler`, `WorkoutWindowQueryService` | Deterministic living-interface state and dashboard decision on top |
| Agent actions | `feature/chataction`: `ChatActionHandler` (prepare / execute / undo), `chat_action` rows, confirm / undo / dismiss endpoints, 24 h undo | A composite multi-step handler with a per-step ledger, plus a central health-safety guard wrapped around every handler |
| Image / document / audio input | `CompanionLlm.complete(.., List<InlineImage>)`, `ChatFileReader` (PDFBox, POI), the per-feature draft pipelines | One persisted import proposal with provenance, units, duplicate check, correction, confirm, undo; a still-frame movement analysis |
| Weekly numbers and prose | `MeWeekService`, `WeeklyReviewGenerator`, `period_summary` | A period storyboard (week / month / year / custom) |
| Memory, facts, graph, portrait | the existing stores (see STATUS) | A read model that classifies every item by provenance and routes corrections to the owning service |

## 2. Layers (logical, one deployable)

```
E  Action & Safety        atlas/agent (multi-step plans, step ledger)   atlas/safety (health guard, untrusted content)
D  Experience             atlas/view (typed blocks)  atlas/living  atlas/dashboard  atlas/review  atlas/interaction
C  Reasoning              atlas/core (AtlasInference, routing, structured output)  + companion turn pipeline (reused)
B  Personal intelligence  atlas/twin  atlas/discovery  atlas/experiment  + companion memory / pattern engine (reused)
A  Personal data          existing feature slices (biometrics, train, meal, habit, ritual, journal, wearable, …)
```

Dependency direction is strictly downward. **Nothing outside `feature/atlas` may import it** (ArchUnit
`feature_slices_are_cycle_free`; atlas depends on companion, chataction, boop, capacity and the domain slices). Where an
existing slice must call into atlas (the chat turn), it owns a port in its own package and atlas supplies the adapter;
no bean = the old behaviour, unchanged.

## 3. Shared primitives (`feature/atlas/core`, contract `api/feature/atlas/atlas-common.yml`)

- **Evidence reference** `AtlasEvidenceRef`: `{ id, kind, label, entityId?, metric?, from?, to? }`. `id` is a stable
  string built by `EvidenceRefs` (`metric:<key>:<from>..<to>`, `pattern:<uuid>`, `experiment:<uuid>`,
  `memory:<uuid>`, `fact:<uuid>`, `review:<kind>:<from>..<to>`, `action:<uuid>`, `import:<uuid>`). The same id means the
  same thing in a block, a twin node, a discovery, a dashboard decision and a storyboard scene — this is what lets the
  features chain (brief §17).
- **Uncertainty** `AtlasUncertainty`: `{ level, reasons[], sampleSize?, coverage?, note? }`; `level` is
  `low | moderate | high | insufficient`. Always computed in Java, never taken from a model.
- **Provenance** `AtlasProvenance`: `{ source, origin?, createdAt, updatedAt?, validUntil?, confirmation, confidence? }`;
  `source` is one of `user_stated | measured | preference | computed | model_hypothesis | statistical |
  user_confirmed | retired`.
- **Wire rules** (from the client audit): additive optional fields only; discriminators are plain strings, never an
  OpenAPI `enum`, on every response; every renderable element has its own `id` and a plain-text `fallbackText`;
  `schemaVersion` is an integer and a client that sees a higher one renders the fallback; instants carry an offset;
  calendar days are `yyyy-MM-dd`.
- **Switches**: `mezo.feature.atlas.<capability>.enabled` (constants in `FeaturesConfiguration`), consumed at the bean
  boundary. Values: `mezo.atlas.*` in `AtlasProperties`.
- **Time**: `OwnerToday` / an injected `Clock`; never a bare `LocalDate.now()`.
- **Event log** `atlas_event`: semantic events (`workout_finished`, `discovery_new`, `experiment_closed`,
  `review_ready`, `import_confirmed`, `plan_executed`) written from the existing after-commit Spring events and by the
  atlas services. Read by the dashboard, the storyboard and the client (`GET /api/atlas/events`).
- **Preferences** `atlas_preference`: per-owner settings (dashboard personalisation on/off, data-use consent per domain).

## 4. Capabilities

### 4.1 Typed answers ("generative UI") — `atlas/view`
- The **rendering contract** is `AtlasResponse { responseId, schemaVersion, narrative?, blocks[], evidence[],
  suggestedActions[], uncertainty?, followUpQuestions[] }`; a block is `{ id, type, title?, fallbackText, payload,
  evidenceRefs[], uncertainty? }`. `payload` is typed per `type` (one named schema per type in the contract, one
  generated DTO class, one server validator); the server only emits types on its allowlist.
- The **model-facing format is different and smaller**: a *block request* (`{ kind, metric?, days?, compareDays?,
  … }`). The model chooses *what to show*; a server resolver fetches the numbers from `MetricSeriesService` and the
  domain services. A model can therefore not invent a chart value. Text-only blocks (insight, recommendation, question,
  choice) carry model text, pass the text guard (length, no markup, no executable content) and must cite evidence refs
  that the turn actually resolved.
- In chat: tool `show_view` (new tools class in atlas, offered through `AtlasTurnPort`) is a planner step like any
  read; resolved blocks are recorded on the turn audit, stored with the answer (`atlas_message_view`, in the answer's
  transaction) and returned as the optional `MessageResponse.atlas`. Old clients ignore the field; the prose answer stays
  complete on its own.
- Outside chat: `POST /api/atlas/views` composes a view from block requests with no model call (reports, graph →
  analysis hand-offs, fixtures).
- Streaming: prose deltas stream as today; blocks arrive complete with the `done` message and in the message list. A
  failed turn stores no blocks.
- An `action_preview` block only points at a `chat_action` card id; execution is always the confirm endpoint with its
  ownership check.

### 4.2 Living interface — `atlas/living`
`GET /api/atlas/living-state` → deterministic semantic state (`timeOfDay`, `recoveryState`, `loadState`,
`energyState`, `activityPhase`, `attentionLevel`, `primaryContext`, `visualMood`, `motionIntensity`, `progress`,
`nextEvent`, `confidence`, `evidenceRefs`, `updatedAt`, `validUntil`). No colours, no animation code, no model call.

### 4.3 Adaptive dashboard — `atlas/dashboard`
`GET /api/atlas/dashboard-decision` → `{ decisionVersion, personalised, visibleModules[], highlightedModules[],
sectionOrder[], primaryCta?, suggestedContext?, urgency, rationale[], evidenceRefs[], expiresAt }` over a fixed module
allowlist that mirrors the client's section ids. Rules: a core module is never hidden; order changes only at a phase
boundary or on a listed event (stability window); every change has a rationale code and text; personalisation can be
switched off (`PUT /api/atlas/dashboard-preference`) and the answer is then the stable default order.

### 4.4 Interaction contexts and events — `atlas/interaction`
`POST /api/atlas/interactions` turns "the user tapped X on surface Y with intent Z" into `{ interactionId, origin,
destination, opener { title, suggestedMessage, view }, evidenceRefs, expiresAt }`; `GET /api/atlas/events` lists the
semantic events since a cursor. The client owns every animation.

### 4.5 Digital twin — `atlas/twin`
A read model over the existing stores: `GET /api/atlas/twin` (nodes, edges, counts by provenance), `GET
/api/atlas/twin/nodes/{id}` (detail with where it came from), `POST …/confirm | reject | correct`, `DELETE …`, and `GET |
PUT /api/atlas/twin/data-use`. Mutations go to the owning service of the underlying item. It is presented as "what
Atlas knows and assumes", never as a simulation or a validated prediction model.

### 4.6 Discoveries 2.0 — `atlas/discovery`
Statistics stay in Java (`atlas/core/stats` + the existing calculators): variables, window, sample size, coverage,
direction, effect size with interval where the sample allows, multiple-comparison flag, confounder check, alternative
explanations (rule-based catalogue), chartable evidence points, feedback. The model only words a discovery from the
computed fact sheet. A correlation is never worded as a cause; a thin sample is labelled as such.

### 4.7 Experiments — `atlas/experiment`
Full life cycle on the existing experiment store: hypothesis, goal, baseline, metrics, window, daily observations,
data quality, confounders, evaluation, uncertainty, the user's decision, follow-up; user-started from text or
parameters; overlap, abort, outlier, adherence and too-little-data handling; a safety screen that refuses dangerous
protocols.

### 4.8 Agent plans — `atlas/agent` (+ `atlas/safety`)
A composite `ChatActionHandler` (`type = "agent_plan"`): payload = ordered steps `{ index, type, args, dependsOn[] }`
validated by each child handler's `prepare`; `execute` runs steps in dependency order, each in its own transaction with a
ledger row (`atlas_plan_step`: state, idempotency key = UUIDv5(card id, index), undo data, error); a failed step stops
its dependants only; `undo` runs in reverse over the reversible steps. `GET /api/atlas/action-plans/{actionId}` is the
typed `AtlasActionPlan` view; `POST …/retry` re-runs failed steps. Proposed by a new tool `propose_agent_plan`. A
`HealthSafetyGuard` is wrapped around **every** `ChatActionHandler.prepare` (bean post-processor), so the limits apply
to single cards, plans and types added by other work alike.

### 4.9 Vision — `atlas/vision`
`POST /api/atlas/imports` (multipart) → a persisted `import_proposal` (source name, type, size, SHA-256; kind; extracted
fields with original value + unit, normalised value + unit, measurement date, confidence from deterministic validators;
duplicate flags). `PUT …/fields` corrects, `POST …/confirm` writes through the domain services and records undo data,
`POST …/undo`, `POST …/discard`. Extracted text is fenced as data; the extraction call has no tools. Movement analysis:
`POST /api/atlas/movement-analyses` takes client-sampled stills (the video never leaves the phone), validates them and
returns phases + visible observations with confidence and explicit limits. Off by default.

### 4.10 Review storyboard — `atlas/review`
`GET /api/atlas/reviews/storyboard?kind=week|month|year|custom&from&to` → scenes (`opening_summary`, `key_metrics`,
`significant_events`, `milestones`, `trend_comparison`, `discoveries`, `experiment_results`, `routine_development`,
`reflection`, `upcoming_focus`, `next_actions`) built from computed facts; each scene carries typed blocks and
evidence refs. Narrative is model-written from the fact sheet when the switch is on, and every number in it must
exist in the fact sheet (else the deterministic caption is used). Nothing is narrated that is not in the data.

## 5. Model routing and cost (brief §18)
`AtlasTaskClass` (`EXTRACTION, CLASSIFICATION, INTENT_ROUTING, STRUCTURED_PARSING, SUMMARIZATION, MULTIMODAL,
COMPLEX_REASONING, AGENT_PLANNING, LONG_CONTEXT, PERSONAL_SYNTHESIS`) maps in `mezo.atlas.routing` to a feature slug and
a tier (`CHEAP` → `CompanionLlm.complete`, `SMART` → `completeSmart`). Model ids stay where they are
(`mezo.companion.llm.*`); atlas names none. Deterministic first: living state, dashboard, statistics, twin, plan
validation and the storyboard facts make no model call. Every atlas model call is logged by the existing
`llm_log_history` writer and counted by `AtlasInference` (schema-valid / repaired / failed).

## 6. Workstreams and file ownership

| # | Workstream | Owns (create / edit) | Must not touch |
|---|---|---|---|
| L | Lead / foundation | `feature/atlas/core/**`, `api/feature/atlas/*.yml`, `api/generate/merge.yml`, `api/openapi.yml`, `application.yml` (atlas block), `FeaturesConfiguration`, Liquibase master, `ResetDatabase`, `companion/port/AtlasTurnPort`, the four small companion call sites, docs | — |
| 1 | Typed answers | `feature/atlas/view/**` + its tests | everything else |
| 2 | Living + dashboard | `feature/atlas/living/**`, `feature/atlas/dashboard/**` | 〃 |
| 3 | Twin | `feature/atlas/twin/**` | 〃 |
| 4 | Discoveries + experiments | `feature/atlas/discovery/**`, `feature/atlas/experiment/**` | 〃 |
| 5 | Agent plans + safety | `feature/atlas/agent/**`, `feature/atlas/safety/**` | 〃, and the chat-cards session's files |
| 6 | Vision | `feature/atlas/vision/**` | 〃 |
| 7 | Review + interaction | `feature/atlas/review/**`, `feature/atlas/interaction/**` | 〃 |

Shared hot spots have one writer, the lead. A workstream that needs a line in one of them reports it instead of
editing it. Files owned by other live work are never edited: the design session's paths (bd `mezo-r36n9.419`) and the
chat-cards session's shared files (`ProposeTools`, `ChatActionService`, `ActionDrafter`, `TurnPlanner`,
`ConversationTurnService`, the domain services it changes; bd `mezo-r36n9.417`).

## 7. Testing and evaluation
Integration-first on the house framework (`AbstractIntegrationTest` / `ApiIntegrationTest`, populators, Testcontainers).
Model behaviour is tested with the `companion-fake` profile (scripted planner steps run the real executor, tools and
handlers); no test calls a paid model. Behavioural evaluations are deterministic cases over scripted model outputs
(hallucinated number, causal wording, injection text, malformed JSON, missing confirmation, unsafe protocol). Details
and results: [`ATLAS-INTELLIGENCE-EVALUATIONS.md`](ATLAS-INTELLIGENCE-EVALUATIONS.md).
