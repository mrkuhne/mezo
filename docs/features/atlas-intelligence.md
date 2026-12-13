---
title: Atlas Intelligence (typed answers, living state, twin, discoveries, agent plans, vision, review)
type: feature-domain
status: mixed
updated: 2026-12-13
tags: [atlas, ai, backend, boop, companion, safety, phase-3]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/atlas
  - api/feature/atlas
  - backend/src/main/java/io/mrkuhne/mezo/feature/companion/port/AtlasTurnPort.java
  - backend/src/main/java/io/mrkuhne/mezo/techcore/configuration/FeaturesConfiguration.java
  - backend/src/main/resources/application.yml
  - docs/atlas-intelligence/ATLAS-INTELLIGENCE-ARCHITECTURE.md
related: [companion, boop-ios, capacity, _platform-api-backend, _platform-language, _platform-data-layer]
---

> Backend only — **not merged to `main`, not deployed, no iOS client yet, never run against a real model**. Lives on
> branch `feat/atlas-intelligence` (program bd `mezo-r36n9.420`). Backend ✅ on the branch (tests use the fake model),
> iOS ⛔ none, production ⛔ none.

# Atlas Intelligence — Feature Documentation

## 1. Summary

Atlas Intelligence is **one new backend feature slice, `io.mrkuhne.mezo.feature.atlas`**, that adds ten capabilities on
top of the existing app without a second chat pipeline, model client, action framework, statistics engine or memory
store: typed chat answers (blocks), a living-interface state, an adaptive dashboard decision, interaction contexts and an
event feed, a digital-twin read model, discoveries 2.0, a full experiment life cycle, multi-step agent plans with a
health-safety guard, document / image import and still-frame movement analysis, and a period review storyboard.

Hard facts about the slice:

- **It sits above every other feature slice and nothing outside imports it.** `feature/atlas` imports companion,
  chataction, capacity, boop and the domain slices; no class outside `feature/atlas` imports it (verified: zero
  `import io.mrkuhne.mezo.feature.atlas` outside the package, main and test). The one place another slice must call into
  it, the chat turn, goes through the **consumer-owned port** `companion/port/AtlasTurnPort`
  ([ADR 0012](../decisions/0012-consumer-owned-llm-ports.md)); atlas supplies the adapter (`view/service/AtlasTurnAdapter`).
  No adapter bean = the chat is exactly what it was.
- **Every capability has its own switch** (`mezo.feature.atlas-<capability>.enabled`, 14 constants in
  `FeaturesConfiguration`). Off by default: `atlas-import`, `atlas-movement`, `atlas-narration` (they make model calls
  or touch privacy); the other eleven are `true` in `application.yml`.
- **The model never supplies numbers.** It emits *block requests* (what to show); resolvers read the data through the
  existing services (e.g. `MetricSeriesService`) and the server composes and validates the typed block. Text-only blocks
  pass a text guard and must cite evidence the turn actually resolved; narration (discoveries, review) is checked
  against the computed fact sheet, falling back to deterministic captions.
- **Health safety is deterministic code.** `HealthSafetyGuard` (limits on weight jumps, water, meal / day energy,
  duration, dose changes, cut pace, recovery load, date window) and `HealthConcernScreen` (label worrying statements
  in a user message) are Java rules driven by `mezo.atlas.safety.*`, not model judgement. The concern screen only
  labels and writes guidance for the answering model; it never blocks the conversation and never diagnoses.
- **Status.** The work exists on branch `feat/atlas-intelligence` only. Per-capability status and the audit it rests on:
  [`ATLAS-INTELLIGENCE-STATUS.md`](../atlas-intelligence/ATLAS-INTELLIGENCE-STATUS.md); design:
  [`ATLAS-INTELLIGENCE-ARCHITECTURE.md`](../atlas-intelligence/ATLAS-INTELLIGENCE-ARCHITECTURE.md); brief:
  [`00-megbizas.md`](../atlas-intelligence/00-megbizas.md).

## 2. User-facing behavior

There is **no screen yet**: the iOS client does not consume any of this. What exists is the server contract the client
will render; every renderable element carries an `id` and a plain-text `fallbackText`, discriminators are plain strings
(never an OpenAPI enum), and `schemaVersion` lets an old client fall back to text. What the owner will be able to see:

| Capability | Behaviour (server side) |
|---|---|
| Typed answers | Under a chat answer, optional `MessageResponse.atlas` (`AtlasResponse`: narrative, blocks, evidence, suggested actions, uncertainty, follow-ups). The prose answer stays complete on its own; a failed turn stores no blocks. |
| Living state | `GET /api/atlas/living-state`: deterministic semantic state (time of day, recovery, load, energy, phase, attention, mood, motion intensity, next event). No colours, no animation, no model call. |
| Dashboard | `GET /api/atlas/dashboard-decision` over a fixed module allowlist; a core module is never hidden; order changes only at a phase boundary or listed event; personalisation can be switched off (`PUT /api/atlas/dashboard-preference`). |
| Interaction | `POST /api/atlas/interactions` turns "tapped X on surface Y with intent Z" into an opener (title, suggested message, view); `GET /api/atlas/events` lists semantic events since a cursor. |
| Twin | `GET /api/atlas/twin`: what Atlas knows and assumes, each node with its provenance; confirm / reject / correct / delete route to the owning service; per-domain data-use consent. Never presented as a simulation or validated prediction. |
| Discoveries 2.0 | List, detail with chartable evidence, feedback, and a draft experiment from a discovery. A correlation is never worded as a cause; a thin sample is labelled thin. |
| Experiments | Draft (from parameters or free text), start, daily observations, abort, result, decision; a safety screen refuses dangerous protocols. "Supported" / "not supported" need a rank-sum test (p < 0.05) on top of the effect size, otherwise the result is "inconclusive". |
| Agent plans | One card for 2–8 related steps; confirm runs it step by step with a ledger; retry failed steps (each validated and safety-checked again, only inside the undo window); undo in reverse. |
| Import / movement | Upload a document or image to get a persisted proposal (correct, confirm, undo, discard); still-frame movement analysis. Both off by default; the file is never kept, only confirmed fields. |
| Review | `GET /api/atlas/reviews/storyboard` (week / month / year / custom): scenes with blocks and evidence. |

Hungarian texts are `ATLAS_*` keys in `messages_hu.properties` / `messages_en.properties` (54 each); server-written
scene, discovery and dashboard sentences render in the account language (`core/service/AtlasLanguage`).

## 3. Architecture & data flow

Logical layers, one deployable (full diagram in the architecture doc §2):

```
E Action & safety   atlas/agent   atlas/safety
D Experience        atlas/view  living  dashboard  review  interaction
C Reasoning         atlas/core (AtlasInference, routing, structured output) + companion turn pipeline (reused)
B Personal intell.  atlas/twin  discovery  experiment  + companion memory / pattern engine (reused)
A Personal data     existing slices
```

Dependency direction is strictly downward; the ArchUnit slice-cycle rule keeps `atlas` a leaf.

**Chat turn.** `CompanionToolRegistry` adds `AtlasTurnPort.tools()` (the `show_view` tool in `view/tools/AtlasViewTools`
and `propose_agent_plan` in `agent/tools/AgentPlanTools`, plus the others in `core/turn`); `ChatService` adds
`turnGuidance` to the volatile context only (never the cached prefix), the planner runs the tool like any read, resolved
blocks are recorded on `ToolCallAudit`, saved with the answer in the same transaction (`atlas_message_view`) and
returned as `MessageResponse.atlas`; `ConversationService` re-attaches them when listing messages.

**Model calls.** Everything that calls a model goes through `core/service/AtlasInference`: task class
(`AtlasTaskClass`) → tier from `mezo.atlas.routing.tiers` (`CHEAP` = `complete`, `SMART` = `completeSmart`), one
structured-output parse / validate / repair lap (`mezo.atlas.inference.max-repair-attempts`), counted in
`AtlasInferenceStats` (`GET /api/atlas/inference-stats`). Model ids stay under `mezo.companion.llm.*`; atlas names none.
Deterministic first: living state, dashboard, statistics, twin, plan validation and the review facts make no model call.

**Shared primitives (`atlas/core`).** Evidence references (`EvidenceRefs`: `metric:<key>:<from>..<to>`, `pattern:…`,
`experiment:…`, `memory:…`, `fact:…`, `review:…`, `action:…`, `import:…`), uncertainty computed in Java
(`UncertaintyRules`, never from a model), provenance, block composer / validator (`AtlasBlockComposer`,
`AtlasBlockValidator`), descriptive statistics (`AtlasStats`), event log and preferences.

**Agent plans.** `agent_plan` is a composite `ChatActionHandler`: steps `{index, type, args, dependsOn[]}` validated by
each child handler's `prepare`; `AgentPlanExecutor` runs them in dependency order, one transaction and one
`atlas_plan_step` ledger row each (idempotency key derived from card id and index); a failed step stops its dependants
only. `safety/config/GuardedHandlerPostProcessor` wraps `HealthSafetyGuard` around **every** `ChatActionHandler.prepare`,
so single cards and other work's types are covered too.

## 4. Data model & API

**Contract** — `api/feature/atlas/`: `atlas-common.yml` (evidence, uncertainty, provenance), `atlas-blocks.yml` (typed
payload per block type), `atlas-view.yml`, `atlas-living.yml`, `atlas-twin.yml`, `atlas-discovery.yml`,
`atlas-agent.yml`, `atlas-vision.yml`, `atlas-review.yml`; all registered in `api/generate/merge.yml`. Per-capability
contracts: [`docs/atlas-intelligence/contracts/`](../atlas-intelligence/contracts/view.md) (`view`, `living`, `dashboard`,
`twin`, `discovery`, `experiment`, `agent`, `vision`, `review`, `interaction`).

**Endpoints** (all under `/api/atlas`, each controller behind its capability switch):

| Area | Operations |
|---|---|
| core | `GET /events`, `POST /events/{eventId}/seen`, `GET /inference-stats` |
| view | `POST /views`, `GET /views/kinds`, `GET /views/metrics` |
| living / dashboard | `GET /living-state`, `GET /dashboard-decision`, `GET`/`PUT /dashboard-preference` |
| interaction | `POST /interactions`, `GET /interactions/{interactionId}` |
| twin | `GET /twin`, `GET`/`DELETE /twin/nodes/{kind}/{id}`, `POST …/confirm\|reject\|correct`, `GET`/`PUT /twin/data-use` |
| discovery | `GET /discoveries`, `GET /discoveries/{id}`, `POST …/feedback`, `POST …/experiment-draft` |
| experiment | `POST /experiments/drafts`, `…/drafts/from-text`, `GET`/`POST /experiments`, `GET /experiments/{id}`, `PUT …/observations/{date}`, `POST …/abort`, `GET …/result`, `POST …/decision` |
| agent / safety | `GET /action-plans/{actionId}`, `POST …/retry`, `POST /safety/check` |
| vision | `POST`/`GET /imports`, `GET /imports/{id}`, `PUT …/fields`, `POST …/confirm\|undo\|discard`, `POST /movement-analyses` |
| review | `GET /reviews/storyboard`, `POST …/refresh`, `GET /reviews/periods` |

Chat adds the optional `MessageResponse.atlas` (`api/feature/companion/companion.yml`).

**Tables** (Liquibase `1.1.0/script/*mezo-r36n9.420*`): `atlas_event`, `atlas_preference`, `atlas_experiment`,
`atlas_experiment_day`, `atlas_plan_step`, `atlas_message_view`, `atlas_import_proposal`, `atlas_review_storyboard`,
`atlas_interaction`. The twin and discoveries add no table of their own: they read the existing memory, fact, graph,
pattern and experiment stores.

**Configuration.** `mezo.feature.atlas-{core,view,living,dashboard,interaction,twin,discovery,experiment,agent-plan,
safety-guard,import,movement,review,narration}.enabled`; the `mezo.atlas` block (`routing`, `inference`, `uncertainty`,
`blocks`, `events`, and per capability `view`, `living`, `dashboard`, `interaction`, `twin`, `discovery`, `experiment`,
`agent`, `safety`, `vision`, `review`, bound by `AtlasProperties` and the per-package `*Properties`); `agent_plan` in
`mezo.companion.actions.types`. Three payload-free `LlmCallContext` slugs keep uploaded documents and training stills out
of the call log: `atlas_import_classify`, `atlas_import_extract`, `atlas_movement_analysis`.

## 5. Integrations

| Seam | Crossing contract |
|---|---|
| Chat turn | `companion/port/AtlasTurnPort` (consumer-owned); `CompanionToolRegistry`, `ChatService`, `ConversationService`, `ToolCallAudit` are the four call sites. See [`companion.md`](companion.md). |
| Action cards | atlas implements one `ChatActionHandler` (`agent_plan`) and wraps all handlers with the guard; the existing confirm / undo endpoints stay the only way to execute. See [`companion.md`](companion.md) §Action cards. |
| Numbers | `MetricSeriesService` and the domain services (read only); the pattern engine and `EffectLinkCalculator` for discoveries. |
| Memory | The twin's removal by id calls the public `MemoryItemFeedbackService.suppress(userId, memoryItemId)`. |
| Day state | Living state and dashboard read capacity / Boop day services ([`capacity.md`](capacity.md)). |
| Model log | Atlas calls ride the existing `LlmCallContext` / `llm_log_history` writer and budget gate. |
| Events | `core/listener/AtlasEventListener` turns existing after-commit Spring events into `atlas_event` rows. |
| iOS | None yet ([`boop-ios.md`](boop-ios.md)); the contract is the hand-over. |

## 6. How to use it (consume)

Backend consumers use the generated `api.dto` types and the endpoints above; never import `feature.atlas` from another
slice. A slice that needs to call atlas defines its own port in its own package (ADR 0012) and atlas adapts it. A
client reads `MessageResponse.atlas`, renders each block by `type` (fallback to `fallbackText` on an unknown type or a
higher `schemaVersion`), and treats `evidenceRefs[].id` as stable across blocks, twin nodes, discoveries and scenes.

## 7. How to extend it

1. **Contract first:** edit the fragment under `api/feature/atlas/`, regenerate (`api/generate`), additive optional fields only.
2. **New block type:** add the typed payload to `atlas-blocks.yml`, a resolver under `view/resolver` (reads data, never
   takes numbers from the model), and register the kind with the validator (`core/service/AtlasBlockValidator`).
3. **New capability:** a sub-package with its own `*Properties`, a `FeaturesConfiguration.ATLAS_*_SWITCH` constant, a
   `mezo.feature.atlas-<name>.enabled` entry in `application.yml`, `@ConditionalOnProperty` on controller and services.
4. **New model call:** go through `AtlasInference` with a task class; if the prompt carries a user document or stills,
   add a payload-free slug to `LlmCallContext` and its `keepsPayload()` exclusion.
5. **New safety limit:** a `SafetyRule` under `safety/service` with its limit in `mezo.atlas.safety`.
6. Add `ATLAS_*` keys to both message bundles, update `docs/CODEMAP.md` (`node scripts/gen-codemap.mjs`), then this doc.

## 8. Testing

84 test files under `backend/src/test/java/.../feature/atlas`, integration-first on the house framework
(`AbstractIntegrationTest` / `ApiIntegrationTest`, Testcontainers) with the `companion-fake` profile. No test calls a
paid model. Representative: `AtlasInferenceIT`, `AtlasBlockComposerIT`, `AtlasViewChatIT`, `AtlasViewEvalIT` (hallucinated
number, causal wording, injection, malformed JSON), `AtlasViewChatSwitchOffIT`, `HealthSafetyGuardIT`,
`HealthSafetyGuardOffIT`, `HealthConcernScreenIT`, `AgentPlanExecutionIT`, `AtlasImportApiIT`, `AtlasImportSwitchOffIT`,
`AtlasDiscoveryNarrationIT`, `AtlasReviewNarrationIT`, and the cross-capability chains `AtlasChainTwinToViewIT`,
`AtlasChainAgentThroughChatIT`, `AtlasChainDiscoveryToReviewIT`, `AtlasChainReviewToDashboardIT`. Model output is
scripted through `FakeCompanionLlm` (`[fake-atlas:…]`, `[fake-atlas-seq:a||b]`, `scriptAtlas(marker, answers…)`;
see [`companion.md`](companion.md)). Run focused ITs with `-Dmezo.test.use-testcontainers=true`.

## 9. Decisions, gotchas & deferred

- **Extend, do not duplicate** — the audit (six reports, `docs/atlas-intelligence/audit/`) found most foundations
  present; atlas is a thin layer above them. Workstream ownership and the shared hot spots:
  [`workstreams/README.md`](../atlas-intelligence/workstreams/README.md).
- **Untrusted content** is fenced as data (`core/text/UntrustedContent`, `AtlasTextGuard`); the extraction call has no tools.
- **Data-use switches are checked in the shared readers** (`ExperimentSeriesReader.series`, `LivingInputReader`,
  `InteractionService.requireDomain`), not in each caller: the final review found five callers that had skipped the check.
- **Optional neighbours:** atlas beans that need a bean of another switch (`HabitCatalogService`, `ExperimentDraftService`)
  take an `ObjectProvider` and degrade; a direct injection breaks start-up when that switch is off alone
  (`AtlasViewHabitOffIT`, `AtlasDiscoveryExperimentOffIT`).
- **Not live:** switches default as listed in §1, but nothing is deployed and no client reads the contract. Merging needs
  the owner's go and the usual gates; the first real-model run has not happened, so prompt quality and cost are unmeasured.
- **Deferred / open:** the iOS client for every capability; narration, import and movement stay off until a
  real-model evaluation; further status in the status doc.

## 10. Key files

- Backend: `backend/src/main/java/io/mrkuhne/mezo/feature/atlas/{core,view,living,dashboard,twin,discovery,experiment,agent,safety,vision,review,interaction}`;
  port `backend/src/main/java/io/mrkuhne/mezo/feature/companion/port/AtlasTurnPort.java`; adapter `feature/atlas/view/service/AtlasTurnAdapter.java`;
  switches `backend/src/main/java/io/mrkuhne/mezo/techcore/configuration/FeaturesConfiguration.java`.
- Contract: `api/feature/atlas/*.yml`, `api/generate/merge.yml`.
- Config and data: `backend/src/main/resources/application.yml` (`mezo.atlas`, `mezo.feature.atlas-*`),
  `backend/src/main/resources/db/changelog/1.1.0/script/*mezo-r36n9.420*`, `messages_hu.properties`, `messages_en.properties`.
- Tests: `backend/src/test/java/io/mrkuhne/mezo/feature/atlas/**`.
- Docs: [`docs/atlas-intelligence/`](../atlas-intelligence/ATLAS-INTELLIGENCE-ARCHITECTURE.md) (architecture, status, contracts, workstreams, audit).
