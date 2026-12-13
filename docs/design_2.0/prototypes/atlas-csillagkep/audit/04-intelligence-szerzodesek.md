<!-- Recon report (subagent, 2026-12-13, baseline ebdd02570). Read-only inventory; anchors are path:line at the baseline. -->

# Atlas Intelligence: brief for the iOS skin (read-only; sources on `feat/atlas-intelligence`)

## 2. Status first
- **Server:** the backend is implemented on branch `feat/atlas-intelligence` only (bd `mezo-r36n9.420`). It is not merged to main, not deployed, and has never run against a real model (tests use a fake). Production does not have it.
- **iOS:** there is no client for any capability. `docs/features/atlas-intelligence.md` says "There is **no screen yet**". The contract is the hand-over.
- **Flags:** every capability has `mezo.feature.atlas-<x>.enabled`, 14 in total: `core, view, living, dashboard, interaction, twin, discovery, experiment, agent-plan, safety-guard, import, movement, review, narration`.
  - Off by default: `atlas-import`, `atlas-movement`, `atlas-narration`. The other eleven are on.
  - With a flag off, the endpoint does not exist (404). The client should read the build's flags before showing an entry point (vision doc).
  - The `agent_plan` card type also needs `agent_plan` in `mezo.companion.actions.types`.
  - There is no explicit "kill switch" beyond these flags. Personalisation opt-out is `PUT /api/atlas/dashboard-preference {personalised}`. Per-domain data-use is `GET/PUT /api/atlas/twin/data-use`. Domains: sleep, recovery, training, nutrition, body, mood, habits, journal, memory, people, documents.
- **Existing iOS pieces (audit F):**
  - Chat is `ChatStore2` with SSE streaming. `ChatMessage` has no `atlas` field yet. Adding one would need a new optional field on `ChatWireMessage`, mapped in `ChatMapping.message`, and an optional stored property for cache safety.
  - `ChatAction` cards exist: `Kind` enum (water, weight, journal, checkin, meal, recovery, habit, experiment, recipe, menu, rutin, day_close, move_workout, workout_time, skip_workout, skip_meal, open_screen). An unknown type is not drawn, and an unknown status draws nothing.
  - Confirm, undo and dismiss go through `POST /api/companion/actions/{id}/confirm|undo|dismiss`.
  - Szakértők typed-card precedent: `SzKind`. Unknown kinds are dropped via `LenientList`.
  - Tudás is the memory screen (facts). There is no twin-graph screen.
  - Évad and Szakértők experiments exist.
  - The Ma brief is a generated client call. The Ma section order is fixed in `ios/Boop/Ma/MaSections.swift`: `problem, boop, tanulas, napCarousel, szokasok, rutin, szakertok, timeline`.
  - Charts are hand-drawn SwiftUI, with no Swift Charts and no chart in chat. `GlowLine` / `VKGlowLine(values: [Double?], band:)` and `WeekBars(7 values, average)` map cleanly onto a time-series block of up to about 30 points and one series. Anything else needs a new component.
- **Client-side limits that shape the skin:**
  - Chat markdown has no tables, code fences, quotes or images.
  - `ChatJSON` throws on a bad date and fails the whole message list.
  - New chat content must ride inside the `done` SSE event's message object. A new SSE event name is silently dropped.
  - A new late-arriving field is not merged by the follow-up poll.
  - The Napkelte look (`BoopDesign/Napkelte`) has been superseded on the design branch `spike/boop-atlas-ma`. Design-owned folders: `ios/Boop/Ma`, `Naplo`, `EdzesFul`, `Test`, `Shell`, `BoopDesign/Atlasz`. `BoopChat` is not design-owned.

## 1. Capabilities

Shared primitives:
- `AtlasResponse`: `schemaVersion` (int, currently 1), narrative, `blocks[]`, evidence, suggested actions, uncertainty, follow-ups.
- Every renderable element carries `id` and plain-text `fallbackText`.
- `AtlasEvidenceRef.id` is a string such as `metric:<key>:<from>..<to>`, `pattern:`, `experiment:`, `memory:`, `fact:`, `review:`, `action:`, `import:`, `event:`. These are stable across blocks, twin, discoveries and scenes.
- `AtlasUncertainty`: `level` (low | moderate | high | insufficient), `reasons[]`, `note`, plus sampleSize and coverage in the docs. It is computed in Java.
- `AtlasProvenance`: `confidence` is only ever a stored number. Person facts use `confidenceLevel` (a word).
- All discriminators are plain strings, never enums.

| Capability | User sees | Key payload | Client may / may not |
|---|---|---|---|
| **View / generative UI** | Native blocks under a chat answer. Also a stand-alone "Mutasd" sheet (`POST /api/atlas/views`). | `MessageResponse.atlas` (optional). Block types (19, listed in two groups below). Request: `AtlasViewRequest{blocks:1..12 × {kind, params}}`. | Render only block types it knows. Unknown type or higher `schemaVersion` → `fallbackText`. Show the uncertainty chip when level ≠ `high` (per the doc's UX note). `evidence` blocks must carry the "association, not a cause" statement. Sources sit behind a "Forrasok" disclosure. Ignore unknown fields. The model never supplies numbers. Text blocks have `basis = model_text`, and a number in them must appear in a data block of the same view. |
| **Living interface** | Mood/motion inputs for the skin. `GET /api/atlas/living-state?date=` | `AtlasLivingState` (below). | Unknown string → neutral (`unknown`, `steady`, `calm`, `gentle`, `none`). Below `confidence` ≈ 0.5 prefer the neutral look. Never show a raw state word. Re-read at `validUntil`, on foreground, after a check-in or a finished workout. |
| **Adaptive dashboard (Ma)** | Server-chosen module order, ≤2 highlights, one CTA, "Why am I seeing this?". `GET /api/atlas/dashboard-decision?date=` | `AtlasDashboardDecision`: `schemaVersion`, `decisionVersion`, `decisionId`, `expiresAt`, modules (`AtlasDashboardModule`), highlights, `AtlasDashboardCta`, `rationale[]{code,text}`. | Module ids are an allowlist. Unknown module, CTA kind or rule code is ignored. Never reorder because of a highlight. Core modules `problem, message, day, timeline` are never hidden. Animate only at a phase boundary and only if `decisionId` changed. The CTA offers an action and never performs one. Fallback is the default order. |
| **Cinematic navigation / interaction** | Tap a chart point, insight, workout summary or review scene and choose an intent; it opens chat, a view or an object. | `AtlasInteraction`, `AtlasInteractionOpener{title, suggestedMessage, view?}`, destination, `expiresAt` (24 h). | Failure or offline: build the message locally, open a plain chat, and don't send the marker. Unknown destination kind → chat. Strip the `[atlas-interaction:<uuid>]` marker before showing a message. |
| **Digital twin** | "What Atlas knows and assumes", by category, with provenance. `GET /api/atlas/twin` | `AtlasTwin{schemaVersion, disclaimer, nodes, categories summaries}`, `AtlasTwinNode{category, allowedActions, revocable, retiredReason?, provenance, uncertainty}`. | Show `disclaimer` wherever the twin is shown. Offer exactly `allowedActions`; others 409. Never present it as a simulation or prediction. Don't invent `confidence`, `coverage` or `updatedAt`. Withheld category: say which domain (`withheldDomains`) and link to data-use settings. Actions are online-only, never queued. A new owner gets `nodes: []`; don't show example nodes. |
| **Discoveries** | Statement + strength + honest limits + alternatives. `GET /api/atlas/discoveries` | `AtlasDiscovery{id, statement, status, variables[], effect, significance, uncertainty, confounders[], alternativeExplanations[], feedback, links, updatedAt}`; `AtlasDiscoveryDetail` adds typed blocks. | Show `statement`, `note` and `text` as given; never derive wording from numbers. `survivesCorrection:false` → label exploratory, never a finding. Show the alternatives (at least one always exists). Verdicts are a closed set. Show the day count. |
| **Experiments** | Draft → run (daily yes/no) → result → decision. | `AtlasExperimentDraft{safety.allowed, warnings, baselinePreview}`, `AtlasExperiment{status, source, editable, period.plannedDays, adherence}`, `AtlasExperimentResultView`. | Never offer to bypass `safety.allowed:false`. Show the safety verdict first. A verdict reads "in your own days this happened", never as a general truth. `editable:false` rows are read-only. Unknown `verdict`, `decision` or `reasons[].code` → neutral text. The draft may carry `no_baseline_data`/`thin_baseline`/`small_window` warnings; tell the owner the result will likely be `insufficient_data`. |
| **Agent plans/actions** | One card for 2–8 steps. Confirm runs it; per-step state; retry; undo. | `ChatAction.type="agent_plan"`, payload `{title, steps:[{index,type,args,dependsOn[],line,impact,reversible,confirmationRequired,safetyReasons?}]}`. `AtlasActionPlan.schemaVersion`. | One confirmation for the whole plan. Show the ordered `line`s, and say before the tap which steps are reversible. Mark steps with `confirmationRequired` and show their reasons. After the tap show per-step state; for `partial` offer retry. Undo 409 → read the view. Not confirmable offline. Unknown state → plain text. An old client that doesn't know `agent_plan` shows no card. |
| **Vision import** | Upload a document or image and get a proposal to review; confirm writes. | `AtlasImportProposal`: `status` draft/confirmed/undone/discarded/failed; `fields[]` (value, unit, `confidence`, `needsReview`, `problem`, `duplicateOf`, `include`, `writable`); `importable`; `expiresAt`. | Nothing is written before the separate `confirm` call. Mark `needsReview`/`problem`/`duplicateOf` fields so they can't be missed. Show original and normalised values together. Preview-only fields are explained, not hidden. Only `weight` is writable. No empty confirm button (`importable:false`). `status: failed` is not an error: offer retry or discard. Send JPEG, not HEIC. Online-only. |
| **Movement (stills)** | Plain observations tied to a phase. | `AtlasMovementAnalysis{supported, phases[].frameIndexes, observations[]{confidence low or moderate, basis visible}, limitations, disclaimer, unsupportedReasons}` | Show `limitations` and `disclaimer` next to the observations. Never as a score, grade or correction order. Show the consent text before the first send, then `consent=true`. 6–8 JPEG stills, long side about 768 px, location metadata stripped. Cap: 5/day. |
| **Review storyboard** | Vertical sequence of scenes. `GET /api/atlas/reviews/storyboard?kind=week\|month\|year\|custom` and `/reviews/periods` | `AtlasReviewStoryboard{schemaVersion, periodState, uncertainty, narrativeSource}`, scenes `{kind, emphasis lead\|normal\|quiet, narrative, blocks, narrativeSource computed\|model}` | Show `formatted` numbers. Skip an unknown scene kind but its `narrative` is readable text. Only `opening_summary` first and `next_actions` last are guaranteed. An empty period is valid and never an error. `narrativeSource: model` may get a quiet "reworded" marker; never hide the fallback text. |

**Block types (19).**
- Named in the view doc: metric, metric_group, time_series, comparison, distribution, evidence, timeline, daily_summary, routine_progress, workout_summary, data_table, source_list, action_preview, action_confirmation, insight, recommendation, question, choice, experiment_result.
- `experiment_result` and `source_list` are both named in the docs. Discovery is a view-kind, not a block type.
- Review scenes use: metric_group, comparison, time_series, timeline, data_table, insight, recommendation, experiment_result, routine_progress, choice.
- The exact total (19) is the docs' number; I counted 19 named across the docs.

**Living state fields.**
- `timeOfDay`: night, early_morning, morning, midday, afternoon, evening, late_evening.
- `dayPhase`: rise, day, wind_down.
- `recoveryState`: recovered, okay, strained, unknown, learning.
- `loadState`: light, balanced, heavy, overreaching, unknown.
- `energyState`: high, steady, low, unknown.
- `activityPhase`: idle, pre_workout, in_workout, post_workout, rest_day, recovery_mode.
- `attentionLevel`: none, low, medium, high.
- `primaryContext`: recovery_mode, workout_soon, workout_running, workout_done, checkin_due, data_missing, rest_day, wind_down, steady.
- `visualMood`: calm, focused, energised, restorative, alert.
- `motionIntensity`: still, gentle, lively.
- Plus `validUntil`, `confidence`, `uncertainty`, `evidenceRefs`, `progress{planned, share}` and `nextEvent{title}`.

**Dashboard details.**
- Module ids → today's client sections: `problem`→problem, `message`→boop, `learning`→tanulas, `day`→napCarousel, `habits`→szokasok, `routine`→rutin, `experts`→szakertok, `timeline`→timeline.
- CTA kinds: `start_workout, open_checkin, log_missing(signals sleep|meals), open_discovery, open_experiment, open_review (these three carry objectId), open_recovery`.
- Rule codes: `workout_soon, checkin_due, data_missing, routine_milestone, new_discovery, experiment_closed, review_ready, rest_day, wind_down, recovery_mode, problem, past_day, personalisation_off, default_order`.
- Default order: `problem, message, learning, day, habits, routine, experts, timeline`. Recovery mode hides `learning` and `experts`. A past date shows only `problem, message, day, timeline`. Opted out → default order, no highlights, no CTA except `open_recovery`.

**Interaction enums.**
- Origin `surface`: dashboard, chart, discovery, experiment, review, twin, workout, habit, chat.
- `objectKind`: metric, discovery, experiment, review_scene, twin_node, workout, habit, day, import, action_plan.
- `intent`: discuss, analyze, compare, explain_source, celebrate, plan_next.
- Destination `kind`: chat, view, review, experiment, discovery, twin_node.
- Event feed: `GET /api/atlas/events`, `POST /api/atlas/events/{id}/seen`. Types: `workout_finished, checkin_saved, discovery_new, experiment_started, experiment_closed, review_ready, import_confirmed, plan_executed`.

**Twin categories.** `stated_fact, measured, preference, computed, hypothesis, statistical_observation, confirmed_insight, retired`. Node kinds: `fact, pattern, memory, person, experiment, metric, claim, capacity, preference`. Node actions: confirm, reject, correct, delete. A reject reason may be dropped, so don't promise it is remembered.

**Discovery enums.**
- `status`: new, watching, confirmed.
- `effect.measure`: pearson_r, cliffs_delta. Treat any other value as "effect size without interval". `magnitude`: negligible, small, medium, large.
- Feedback verdicts: useful, obvious, wrong, not_now.
- Experiment `status`: running, completed, aborted. `verdict`: running, supported, not_supported, no_change, inconclusive, insufficient_data, not_followed, aborted. `decision`: keep, drop, extend, repeat.

**Agent states.**
- Plan `executionState`: not_started, running, done, partial, failed, undone, partially_undone.
- Step state: pending, done, failed, skipped, undone, undo_refused.
- `impact`: adds_entry, changes_schedule, changes_plan, changes_state. `reversibility`: reversible, irreversible.
- Safety reason `kind`: blocked, needs_confirmation.

**Review scene kinds, in order.** `opening_summary, key_metrics, significant_events, milestones, trend_comparison, discoveries, experiment_results, routine_development, reflection, upcoming_focus, next_actions`. The year review adds a moments scene.

## 3. Rules a visual design must respect
- **No invented numbers.**
  - Every number comes from the server and is shown as the typed value's `formatted` string.
  - Missing data is `formatted:"-"`, and a day without data is a gap (no `value`), never zero.
  - The model never supplies numbers, dates or ids.
  - Do not derive wording from numbers on the client.
  - `progress.share` of 0 with `planned` 0 means nothing to measure.
- **Uncertainty.**
  - It is always shown from the server's `AtlasUncertainty` (level, reasons, note). `insufficient` appears for empty data.
  - A thin sample is labelled thin. Exploratory discoveries (`survivesCorrection:false`) must look distinct from corrected ones.
  - A confounded discovery is at least `moderate`. One that fails the correction is at least `high`.
  - Do not read `unknown` states as bad news. A confidence below about 0.5 → neutral look.
- **Wording.**
  - An association is never a cause. Show the "association, not a cause" statement on `evidence` blocks.
  - An experiment verdict reads "in your own days". No diagnosis, no medication or dose, no treatment wording. A discovery is an observation, not medical advice.
- **Labelled as AI/derived.**
  - Text blocks carry `basis = model_text`.
  - Review scenes carry `narrativeSource: model` (optionally a quiet "reworded" marker). The twin shows provenance source and confirmation as plain words.
  - Twin, discovery and review narration is checked against a computed fact sheet and falls back to computed text. The docs do not mandate a visible "AI" label beyond these fields.
- **Fallbacks.**
  - Unknown block type or higher `schemaVersion` → block `fallbackText`.
  - Unknown scene kind → skip, but show its `narrative`.
  - Unknown enum or code → neutral or plain text, never a crash.
  - Missing living state → neutral `calm`/`gentle`. Missing dashboard decision → fixed default order. Keep the last state until `validUntil` or `expiresAt`.
  - Failed interaction → plain chat. Offline → cached reads.
  - Always keep the prose answer complete on its own. Never make `content` empty when blocks exist.
- **Safety.**
  - Health safety is server code. Never offer to bypass `safety.allowed:false` or a `blocked` safety reason.
  - A plan is confirmed once as a whole.
  - Only the owner's `confirm` call writes an import.
  - The model never sees raw rows in a discovery call.
  - Do not log or cache paired health values outside the app sandbox.
  - No emoji. Never the word "Mezo" in a visible string. Texts are Hungarian by account language.
- **Data-use.** A domain switched off hides its nodes, discoveries and metrics (`allowed:false`). The twin doc says switching a domain off does NOT yet remove it from older chat answers, so don't promise it does.
- **Where each feature surfaces (docs).**

| Feature | Surface named in the docs |
|---|---|
| Dashboard decision | Ma only (its modules map to the Ma sections above) |
| Living state | Global mood/motion input; no page named |
| Typed answers | Chat |
| Interaction | Any chart point, insight, workout summary or review scene; the origins are listed in the interaction enums above |
| Twin | Its own screen, with the data-use settings reachable from the twin header; no page named |
| Discoveries and experiments | Own screens, plus dashboard CTAs and events; Évad/Szakértők already hold two older experiment systems |
| Review | Own screen with a period picker from `/periods`; the `review_ready` event feeds the dashboard CTA |
| Import | Chat or `import` surface; a meal photo is not importable here (warning `use_meal_screen`, `screen:"food"`). Preview-only fields name the screen to save on via `screen`. |
| Movement | Training (exercise name + clip stills) |

The docs do not assign any feature to Napló, Edzés or Test as named pages; those assignments are not in the sources.

## 4. Bottom navigation, "Kérdezd Atlastól", page header
- **Not covered.** I searched all the files you named for "Kérdezd", "bottom", "tab bar", "header", "navigation", "cinematic" and "spine". Nothing about the bottom navigation, a "Kérdezd Atlastól" entry, or a page header appears in them.
- **"Cinematic navigation"** is not a named capability in these docs. It maps loosely to the interaction contract (tap anything, choose an intent, open its destination).
- The only navigation-related facts:
  - `open_screen` cards and block navigation targets use the closed screen keys `ma, naplo, edzes, test, etel, alvas, suly, testadatok, a_heted`. An unknown key falls back to Ma.
  - Interaction destination kinds (chat, view, review, experiment, discovery, twin_node) have no screen mapping.
- Everything about the chat entry, its header and the bottom bar sits on the design side (`Shell`, `BoopChat`); the Atlas docs are silent on it.

Source files: `git show feat/atlas-intelligence:docs/features/atlas-intelligence.md`, the ten `docs/atlas-intelligence/contracts/*.md` files, `docs/atlas-intelligence/workstreams/README.md` and `docs/atlas-intelligence/audit/F-ios-client.md`.
