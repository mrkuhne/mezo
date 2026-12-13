# Audit 06 — Atlas Intelligence programme (contracts the redesign must fit)

Read-only audit of `feat/atlas-intelligence` (bd `mezo-r36n9.420`; client issue `mezo-r36n9.422`). Date 2026-12-13.
Source of truth on the branch: `docs/atlas-intelligence/ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md` (634 lines, the handover
for exactly this UI work), `api/feature/atlas/atlas-*.yml`, fixtures `api/fixtures/atlas/**`. Read them with
`git show feat/atlas-intelligence:<path>`. Nothing below is on `origin/main`. No fixtures contain real data (text marked "például").

## 1. Where things are

| What | Path on `feat/atlas-intelligence` |
|---|---|
| Owner brief (verbatim) | `docs/atlas-intelligence/00-megbizas.md` |
| Architecture (shared primitives §3, capabilities §4, routing §5, file ownership §6) | `docs/atlas-intelligence/ATLAS-INTELLIGENCE-ARCHITECTURE.md` |
| Status matrix, final report, migration notes, limits | `.../ATLAS-INTELLIGENCE-STATUS.md` (§7 final report, §9 limits) |
| **Frontend contracts (read first)** | `.../ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md` (§2 wire rules, §3 per capability, §4 cross-map + events, §5 switches, §6 checklist, §7 limits) |
| Per-capability notes | `.../contracts/{view,living,dashboard,twin,discovery,experiment,agent,vision,review,interaction}.md` |
| Evaluations / Security | `.../ATLAS-INTELLIGENCE-EVALUATIONS.md`, `.../ATLAS-INTELLIGENCE-SECURITY.md`; feature doc `docs/features/atlas-intelligence.md` |
| iOS audit of the old client (what exists in Swift) | `.../audit/F-ios-client.md` |
| OpenAPI fragments | `api/feature/atlas/atlas-{common,blocks,view,living,twin,discovery,agent,vision,review}.yml` (experiment is inside `atlas-discovery.yml`; interaction inside `atlas-review.yml`), merged in `api/openapi.yml` |
| Mock fixtures | `api/fixtures/atlas/{view,living,twin,discovery,experiment,agent,vision,review,interaction}/*.json` (strictly deserialised by backend tests, so they cannot drift) |
| Backend | `backend/src/main/java/io/mrkuhne/mezo/feature/atlas/**` (+ ITs under `src/test/.../feature/atlas/**`) |

**State of work packages:** all seven `feat/atlas-w1-view … w7-review` branches are ancestors of `feat/atlas-intelligence`
(0 unmerged commits each) = all BUILT and integrated on the programme branch. Spec/plan side is complete (status doc §7 "Final
report"). Not merged to main, not deployed, no production endpoint answers `/api/atlas/**` yet. Verified only against fakes and synthetic
data, never a real model or device. Tracker: `.420` IN_PROGRESS (backend + contracts); `.422` (iOS client integration) OPEN, label
`allapot:var-rad` — it "needs the owner's scope decision first" and is owned by the design/UI work (`.419`). Its acceptance:
a Swift decoder per contract tested against `api/fixtures/atlas/**`; every block type renders or falls back; FRONTEND-CONTRACTS §6 ticked.
**No Swift, assets, colours, layouts or motion specs were written by the programme** — the design system owns all of it.

## 2. Wire rules that apply to every capability

1. Additive only; ignore unknown fields. All discriminators (`type`, `kind`, `category`, `status`, `verdict`, `executionState`…) are plain strings, never closed enums; unknown value = neutral/generic, show the element's own text.
2. Every block has `id` + plain-text `fallbackText`; `schemaVersion` (int, now 1) higher than known => render every block's `fallbackText`.
3. Server code reads all numbers; models only request blocks. Show `AtlasValue.formatted` (a dash = no data). Never recompute or reword.
4. Uncertainty, provenance, evidence are computed in code. Evidence ids are opaque server strings (`metric:SLEEP_DURATION_H:2026-12-01..2026-12-14`, `pattern:<uuid>`, `experiment:<uuid>`, `review:<kind>:<from>..<to>`, `action:<uuid>`, `import:<uuid>`, `event:<uuid>`, `memory|fact|person:<uuid>`, `measurement:<kind>:<uuid>`).
5. `AtlasUncertainty { level: low|moderate|high|insufficient, reasons[], sampleSize?, coverage? 0..1, note? }` (low = solid). Chip when level != low; show `note`, never a derived sentence.
6. `AtlasProvenance { source: user_stated|measured|preference|computed|statistical|model_hypothesis|user_confirmed|retired, confirmation: unconfirmed|confirmed|corrected|rejected, confidence?, validUntil?, createdAt }`; absent stays absent.
7. Auth: bearer; 401 no token; another owner's object is 404, never 403; errors are `SystemMessageList` (code + translated message). Decode with the existing lenient `RawJSONClient` style (F audit §1) — the generated strict client would break on new enum values.
8. Feature off => endpoints 404 and fields absent (ask the build's flags before showing an entry point).

## 3. Capabilities: endpoints, shapes, flags, guarantees, implied UI

Switches are `mezo.feature.<name>.enabled`. Defaults true unless noted.

### 3.1 Generative UI — `AtlasResponse` / `AtlasBlock` (flag `atlas-view`)
- Chat: optional `MessageResponse.atlas` on the send-message answer and message list (blocks arrive with the final message, no partial blocks). Stand-alone: `POST /api/atlas/views {blocks:[{kind,params}] 1..12}` (data kinds only, no model call), `GET /api/atlas/views/kinds` (catalog), `GET /api/atlas/views/metrics` (`{key,label,unit,domain,allowed}`; grey out `allowed:false`).
- `AtlasResponse { responseId, schemaVersion:1, narrative?, blocks[<=12], evidence[], suggestedActions[<=4], uncertainty?, followUpQuestions[<=4], generatedAt }`.
- `AtlasBlock { id, type, title?, fallbackText, payload (open object typed by type), evidenceRefs[], uncertainty? }`.
- `AtlasSuggestedAction { id, kind: chat|card|navigate, label, message?, actionId?, destination? }` — an offer only.
- **Closed component vocabulary (19 block types) and props:**
  - `metric`: metric, label, value{value?,unit?,formatted}, delta?{value?,percent?,formatted,direction up|down|flat,comparedTo}, baseline?, standing above|within|below|unknown, from,to, sampleSize.
  - `metric_group`: metrics[1..8] of metric payloads (max 6 via view kind).
  - `time_series`: from,to, series[1..2]{metric,label,unit,points[{date,value?}]} (missing value = gap that must stay visible), baseline?, annotations[{date,label}].
  - `comparison`: metric,label, a,b {label,from,to,value,sampleSize}, difference?, series?.
  - `distribution`: metric,label,unit, sampleSize, median?, buckets[{label,from,to,count}].
  - `timeline`: items[{date,time?,kind(workout|sport|meal|checkin|journal|habit|sleep|experiment|discovery…),title,detail?}].
  - `daily_summary`: date, items[{key,label,value,state good|okay|low|missing}], missing[].
  - `insight`: text (<=600), basis measured|statistical|model_text|stated. (chat only)
  - `evidence`: statement, sampleSize, coverage?, x,y labels, points[{date,x,y}], effect (words + number). An association, never a cause.
  - `recommendation`: text, reason?, caution?. (chat only; never diagnosis/dose)
  - `experiment_result`: experimentId,title,hypothesis,from,to, verdict, adherence 0..1, metrics[{metric,label,baseline,during,difference,effectSize,magnitude,outliers}], confounders[], decision.
  - `routine_progress`: done/planned days, streak, per-day state. `workout_summary`: one session.
  - `action_preview` (shows an existing action card; `reversible:false` => no undo; authorises nothing), `confirmation` (yes/no on a pending card; tap = companion confirm/dismiss endpoints).
  - `question` (`answerKind` free_text|yes_no, chat only), `choice` (2..6 options `{id,label,message}`; tap sends `message` to chat, chat only).
  - `data_table` (columns + rows of ready text), `source_list` (`{evidenceId,label,detail?}`).
- View kinds -> blocks: metric, metric_group, time_series, comparison, distribution, relationship(->evidence), timeline, daily_summary, routine_progress, workout_summary, data_table, sources, action_preview/confirmation, plus when their flag is on: discovery, experiment_result, review_summary, twin_node(->one insight), import_preview. Server guarantees: text blocks may contain a number only if it is in a data block of the same view; text guarded against markup, dose/diagnosis terms, causal wording; refused kind removes just that block. No-data period still returns the block with `uncertainty.level=insufficient`, `formatted` dash.
- **UI implied:** under an assistant chat message, an ordered list of typed blocks (each with title, optional uncertainty chip, collapsed source list); also a stand-alone "view" destination (analysis opened from a chart tap).

### 3.2 Living Interface — `AtlasLivingState` (flags `atlas-living`)
- `GET /api/atlas/living-state?date=` (deterministic, no model, nothing stored). Fields: `timeOfDay` (night, early_morning, morning, midday, afternoon, evening, late_evening), `dayPhase` (rise|day|wind_down), `recoveryState` (recovered|okay|strained|unknown|learning), `loadState` (light|balanced|heavy|overreaching|unknown), `energyState` (high|steady|low|unknown), `activityPhase` (idle|pre_workout|in_workout|post_workout|rest_day|recovery_mode), `attentionLevel` (none|low|medium|high), `primaryContext` (recovery_mode, workout_soon, workout_running, workout_done, checkin_due, data_missing, rest_day, wind_down, steady), **`visualMood` (calm|focused|energised|restorative|alert)**, **`motionIntensity` (still|gentle|lively)**, `progress{done,planned,share}`, `nextEvent{kind,title,startsAt,minutesUntil}`, `confidence`, `uncertainty`, `evidenceRefs`, `updatedAt`, `validUntil`.
- Guarantees: `unknown` is never bad news; still motion in recovery mode and at night; unknown strings => neutral look (`calm`/`gentle`); re-read at `validUntil`, on foreground, after check-in/workout finish; offline keep last state until `validUntil`, then the client's own three-phase rule.
- **UI implied:** NOT a widget — two tokens (mood, motion) feeding the whole app's atmosphere/sky and orb animation; `primaryContext` picks one contextual affordance, `attentionLevel` its loudness; `progress.share` a quiet day-completion indicator; soften below confidence ~0.5. Never show a raw state word.

### 3.3 Adaptive Dashboard — `AtlasDashboardDecision` (flag `atlas-dashboard`, needs `atlas-living`)
- `GET /api/atlas/dashboard-decision?date=`; `GET|PUT /api/atlas/dashboard-preference {personalised:bool}` (default true, opt-out).
- Decision: `decisionId` (hash; same id = same layout, skip relayout), `date`, `personalised`, `modules[{id,visible,core,reason?}]`, `sectionOrder[]`, `highlightedModules[<=2]`, `primaryCta{id,kind,label,moduleId?,objectId?,signals?}`, `suggestedContext`, `urgency`, `rationale[{code,text}]`, `evidenceRefs`, `computedAt`, `expiresAt`, `decisionVersion:1`.
- **Module ids (allowlist -> today's Ma sections):** `problem`[problem], `message`[boop], `learning`[tanulas], `day`[napCarousel], `habits`[szokasok], `routine`[rutinCard/rutinScene], `experts`[szakertok], `timeline`[timeline]. Core, never hidden: problem, message, day, timeline. Default order: problem, message, learning, day, habits, routine, experts, timeline. Recovery mode hides learning+experts; evening wind-down puts routine first; rest day puts recovery first; a past date shows only problem, message, day, timeline.
- CTA kinds: start_workout, open_checkin, log_missing(signals sleep|meals), open_discovery|open_experiment|open_review (carry `objectId`), open_recovery (safety, survives opt-out). Rule codes: workout_soon, checkin_due, data_missing, routine_milestone, new_discovery, experiment_closed, review_ready, rest_day, wind_down, recovery_mode, problem, past_day, personalisation_off, default_order.
- Rules: reorder only at a phase boundary and only if `decisionId` changed; ignore unknown module ids/CTA kinds/codes; highlight never reorders; render default order until first decision.
- **UI implied (Ma):** a reorderable section stack keyed by module id (each existing Ma section must stay an independently placeable block), a "quiet emphasis" state for <=2 modules, ONE prominent CTA slot, and a "Why am I seeing this?" disclosure (rationale texts) with the personalisation opt-out beside it.

### 3.4 Digital Twin (flag `atlas-twin`, needs `companion`)
- `GET /api/atlas/twin?category=&q=&limit<=200&offset=` -> `{summary[] per category (count, withheld, withheldDomains), nodes[], edges[], total, disclaimer}`; `GET|DELETE /api/atlas/twin/nodes/{kind}/{id}`; `POST .../confirm|reject({reason?})|correct({text})`; `GET|PUT /api/atlas/twin/data-use`.
- Node: `id (kind:id), kind (fact|pattern|memory|person|experiment|metric|claim|capacity|preference), category, label, detail?, status?, provenance, evidenceRefs, revocable, allowedActions[], sourceStore, confidenceLevel? low|medium|high, uncertainty?, domain?, retiredReason?, updatedAt?`. `category` (exactly one): stated_fact, measured, preference, computed, hypothesis, statistical_observation, confirmed_insight, retired.
- Detail: node + evidence + usage + history + related. Data-use domains: sleep, recovery, training, nutrition, body, mood, habits, journal, memory, people, documents; `{domain,label,allowed,affects[]}`. A switched-off domain hides its nodes (list, count, direct read = 404).
- Guarantees: `allowedActions` lists exactly what succeeds (else 409 `ATLAS_TWIN_ACTION_UNSUPPORTED`); `disclaimer` must be shown; reject reason is NOT stored by any store (do not promise it); data-use switches do NOT yet reach the old chat-context path (never say it removes data from every answer); experiment nodes are read-only.
- **UI implied:** a "what Atlas knows/assumes about me" screen (Tudas replacement/extension): category tabs with counts, node rows (label, plain-word provenance, uncertainty level + reasons), node detail sheet with evidence/usage/history and exactly the allowed action buttons, a quiet separate "retired" list, withheld-category notice with link to a data-use settings list, disclaimer footer. No graph screen exists today; edges are optional visual material.

### 3.5 Discoveries (flag `atlas-discovery`, needs `companion`)
- `GET /api/atlas/discoveries?status=new|watching|confirmed&limit<=50` -> `{discoveries[]}`; `GET .../{id}` -> `AtlasDiscoveryDetail` (discovery + typed `view` with insight/evidence/time_series blocks); `POST .../{id}/feedback {verdict: useful|obvious|wrong|not_now, note?}`; `POST .../{id}/experiment-draft` (409 `ATLAS_DISCOVERY_NO_TEMPLATE`). Discovery id == pattern id.
- `AtlasDiscovery`: `statement` (associative, "együtt jár"), `variables[]` (role x/y, `lagDays`), `effect{measure pearson_r|cliffs_delta, value, intervalLow/High, magnitude negligible|small|medium|large}`, `significance{survivesCorrection, testedTogether, pValue}`, `confounders[{…,weakens}]`, `alternativeExplanations[>=1]{code,text}`, `uncertainty`, `feedback.state`, `links{experimentId, twinNodeId}`, `status`, `updatedAt`.
- Rules: `survivesCorrection:false` => show as EXPLORATORY, never as a finding; alternatives one tap away; no causal wording; paired day values are sensitive (no logging, sandbox only); feedback is idempotent and may be queued offline.
- **UI implied:** discovery card (statement, strength word, uncertainty chip+note, "N days behind it", exploratory marker), detail with evidence scatter/time series, 4 verdict choices, "try as experiment" next step; list slot on Ma (via CTA/highlight) and in the review.

### 3.6 Personal Experiments (flag `atlas-experiment`)
- `POST /api/atlas/experiments/drafts` (+`/from-text`, needs model, 503 `ATLAS_EXPERIMENT_PARSE_UNAVAILABLE`), `POST /api/atlas/experiments` (201), `GET /api/atlas/experiments?status=`, `GET .../{id}`, `PUT .../{id}/observations/{date} {followed, note?}` (idempotent, queue-able offline), `POST .../{id}/abort`, `GET .../{id}/result` -> `{verdict + typed view}`, `POST .../{id}/decision {keep|drop|extend(+extraDays)|repeat}`.
- Draft: one hypothesis, protocol, 1–4 metrics (one primary), expected direction up|down, `plannedDays` 3–90 (safety limit, extend max 28 d), `baselineDays`, `safety{allowed,reasons}`, `warnings` (no_baseline_data, thin_baseline, small_window), `baselinePreview`, overlap -> 409 `ATLAS_EXPERIMENT_OVERLAP` => resend `acknowledgeOverlap:true`.
- Status running|completed|aborted; verdict running, supported, not_supported, no_change, inconclusive, insufficient_data, not_followed (<70 % days followed), aborted — decided by code. Rows of other features (`source` season/council/proactive) are read-only (409 `ATLAS_EXPERIMENT_READ_ONLY`).
- Rules: never offer a way around `safety.allowed:false`; present verdict "in your own days"; show not_followed/insufficient_data honestly.
- **UI implied:** plan card (what changes, how long, what is measured, expected direction) led by the safety verdict; during the run a daily yes/no prompt + day counter; result view (verdict word, adherence, per-metric baseline vs during) = `experiment_result` block; decision buttons.

### 3.7 Agent plans + safety (flags `atlas-agent-plan`, `atlas-safety-guard`; prerequisite `mezo.companion.actions.enabled`, default FALSE in application.yml, true in prod k8s)
- A plan is an ordinary chat action card: `ChatAction.type = "agent_plan"`, payload `{title, steps[{index,type,args,dependsOn,line,impact,reversible,confirmationRequired,safetyReasons?}]}`, 2–8 steps. Typed view: `GET /api/atlas/action-plans/{actionId}` -> `AtlasActionPlan {schemaVersion, planId, title, status, executionState (not_started|running|done|partial|failed|undone|partially_undone), steps[], confirmationRequired, fallbackText}`; step `{index, actionType, validatedArguments, dependencies[], line, impact (adds_entry|changes_schedule|changes_plan|changes_state), confirmationRequired, reversibility (reversible|irreversible), executionState (pending|done|failed|skipped|undone|undo_refused), executedAt, errorCode?, safetyReasons[{code,kind blocked|needs_confirmation,message,field?}]}`. Retry: `POST .../retry` (failed/skipped only; 409 `ATLAS_AGENT_RETRY_NOT_POSSIBLE`). Safety: `POST /api/atlas/safety/check {actionType,payload}` -> `{allowed, confirmationRequired, reasons[]}`. Confirm/undo/dismiss = existing companion endpoints.
- Rules: ONE confirmation for the whole plan with ordered step lines; say before the tap which steps cannot be taken back; mark steps needing explicit confirmation + reason; after the tap show per-step state; `partial` offers retry; not confirmable offline; undo window 24 h.
- **UI implied (chat):** "agent plan" card: title, ordered step list (line, impact, reversible mark, safety reason), one confirm button, per-step state after, retry/undo. Today's chat has plan cards only for habit/experiment/recipe/menu/rutin (`ChatPlanCards.swift`); unknown types currently fall to a generic path.

### 3.8 Vision (flags `atlas-import` and `atlas-movement`, BOTH DEFAULT FALSE; model calls)
- Import: `POST /api/atlas/imports` (multipart `file` JPEG/PNG/HEIC/PDF/XLSX/CSV/TXT, limits 5/10/20 MB; send JPEG not HEIC; optional hint, note) -> `AtlasImportProposal {status draft|…, kind, fields[], sources[], duplicates[], warnings[], importable, expiresAt (7 d), schemaVersion:1}`; `PUT .../{id}/fields` (corrections), `POST .../confirm` (the ONLY write, idempotent), `.../undo`, `.../discard`, list/get. Field: original value+unit, normalised value, `measuredOn`, `include`, `writable`, `needsReview`, `problem`, `duplicateOf`, confidence (computed; owner edit = 1.0). **Only metric `weight` is writable in this version**; everything else is preview-only. Write only when `include && writable && problem==null && measuredOn!=null`. 403 `ATLAS_IMPORT_DATA_USE_OFF` (documents domain).
- Movement: `POST /api/atlas/movement-analyses` multipart 3–12 JPEG `frames` (client samples 6–8 stills, ~768 px long side, <2 MB each, strip location), `exercise`, `consent=true` (required), optional `frameTimesMs`, `view`. Returns `AtlasMovementAnalysis {supported, unsupportedReasons[], phases[{…, frameIndexes}], observations[{…, confidence low|moderate, basis visible}], limitations[], disclaimer}`. 5/day/owner. Never a score, grade or angle; video never leaves the phone.
- **UI implied:** an import flow (pick -> progress -> grouped field review list with original+normalised value, needsReview/problem/duplicate marks, editable value/unit/date, include toggle -> one explicit "write these" -> undo); a movement-notes flow (consent text first, still sampling, plain statements tied to phases with limitations/disclaimer beside them). Hide entry points unless the build enables the flag.

### 3.9 Review storyboard (flag `atlas-review`; narration flag `atlas-narration` default false)
- `GET /api/atlas/reviews/storyboard?kind=week|month|year|custom&from=&to=` (custom 3–366 days), `POST .../storyboard/refresh`, `GET /api/atlas/reviews/periods` (picker, newest first).
- `AtlasReviewStoryboard {schemaVersion:1, kind, range, periodState, comparedWith, scenes[], uncertainty, evidence[], suggestedActions[], narrativeSource computed|model}`; scene `{id, kind, emphasis lead|normal|quiet, narrative, narrativeSource, blocks[standard AtlasBlock], evidenceRefs}`. Scene kinds in order (each only if data says something): opening_summary, key_metrics, significant_events, milestones, trend_comparison, discoveries, experiment_results, routine_development, reflection (quoted owner note only), upcoming_focus, next_actions. Rely only on opening_summary first and next_actions last; skip unknown kinds (narrative still text). Empty period is a valid storyboard, never an error.
- **UI implied:** a vertical "story" of scenes, one idea each, lead first and quiet last, period picker, each scene tappable into an interaction (origin `review_scene`); cinematic scene transitions are the client's design; `narrativeSource: model` may get a quiet "reworded" marker; always keep `fallbackText` reachable.

### 3.10 Interaction contexts = the Cinematic Navigation server side (flag `atlas-interaction`)
- `POST /api/atlas/interactions {origin{surface,objectKind,objectId?,metric?,from?,to?,sceneId?,reviewKind?}, intent}` -> `{interactionId, origin, intent, destination{kind}, opener{title, suggestedMessage, view?(AtlasResponse)}, contextRefs, expiresAt (24 h)}`; `GET .../{id}`. surface: dashboard, chart, discovery, experiment, review, twin, workout, habit, chat. objectKind: metric, discovery, experiment, review_scene, twin_node, workout, habit, day, import, action_plan. intent: discuss, analyze, compare, explain_source, celebrate, plan_next. Destination kind: chat, view, review, experiment, discovery, twin_node (unknown => open chat).
- Chat marker: first user message may begin with `[atlas-interaction:<uuid>]`; strip it before display; offline = build the message locally, open plain chat WITHOUT the marker.
- **UI implied:** any chart point, insight, workout summary, review scene, discovery or twin node is a tappable "ask about this" source with a small labelled intent choice; navigation transition lands in chat (prefilled composer + optional `opener.view` as context above it), a view, or the object's own screen. Server provides no animation/transition spec — pure client concern.

### 3.11 Core events (flag `atlas-core`)
- `GET /api/atlas/events?after=&limit<=100` -> `{events[{id,type,objectKind?,objectId?,occurredAt,payload?,seenAt?}], nextAfter?}`; `POST .../events/{id}/seen` (204). Types: workout_finished, checkin_saved, discovery_new, experiment_started, experiment_closed, review_ready, import_confirmed, plan_executed (ignore unknown). Use as quiet "something new" cues (badge, highlight); app must work without them. `GET /api/atlas/inference-stats` is an owner-only diagnostic, not a UI feature.

## 4. Rules for a redesign (from the spec)

- Visual slots, not logic: the backend never dictates a look; "Graphite & Living Forms" is named as the design system that owns colour, type, layout, motion (§1/§7 of the contracts). The design owns the mapping of `visualMood`/`motionIntensity` to tokens. Never display raw state words (`restorative`, `strained`).
- No invented metrics, numbers or confidence: show only `formatted`, `statement`, `note`, `text` from the server; a series gap or dash is a gap, not zero; absent `confidence/coverage/validUntil` stay absent; never reword numbers or derive sentences from them; never add causal, diagnostic, dose or treatment wording (the server refuses it, the client must not add it).
- Provenance / "miért?": every element has evidence refs; keep a disclosure for sources (`source_list`), dashboard `rationale` ("Why am I seeing this?"), twin provenance+usage, discovery alternatives. Provenance sources and confirmation state shown as plain words.
- Confidence display: uncertainty chip when level != low; insufficient = say so honestly; discoveries not surviving correction are marked exploratory; experiment verdicts honest (`not_followed`, `insufficient_data`); `evidence` blocks carry an "association, not a cause" framing; twin shows its `disclaimer`.
- Mock-vs-real marking: fixture text is marked "például" (invented); never show example nodes as if the owner's own (twin empty state invites logging instead). A redesign preview built on fixtures must be visibly flagged as sample data and must not look like real recommendations.
- Privacy: health values/paired day values never logged or cached outside the sandbox; no personal health values in Notion/tracker; document bytes never stored server-side; data-use switches must be reachable from the twin; owner-only 404 for foreign ids.
- Safety/agency: nothing writes without the owner's own tap on the existing confirm endpoints (action_preview/confirmation/plan/import); the CTA offers, never performs; undo only where `reversible`; never a way around `safety.allowed:false`.
- Motion: motion token from the server (`still` in recovery mode and at night); animate dashboard reorder only at a phase boundary and only when `decisionId` changed; reduced-motion must be honoured (repo rule: "reduced motion", Dynamic Type at largest sizes, VoiceOver labels on every touched control).
- States for each surface: loading (cached first), error (keep last good), empty, permission (switched-off domain), offline (cache read-only; writes needing network not queued except discovery feedback and experiment daily observations).
- Repo rules the contracts repeat: never emoji, never "Mezo" in visible strings (companion is Boop/ATLAS); unknown block => `fallbackText`.
- Decoding: use the lenient raw-JSON client style (plain-string discriminators, every field optional but `id`), as `ios/BoopKit/.../PlanTransport.swift` does; a strict generated enum would fail on the first new value.

## 5. On `origin/main` today vs only on the branch

- **On origin/main: nothing of Atlas Intelligence.** `git grep "api/atlas"` over `api`, `backend`, `ios` returns no hits; no `agent_plan` in `api/` or `ios/`. Only unrelated Atlas design research exists (`docs/superpowers/research/atlas-inspiracio/`).
- **On main today (client baseline, from audit F):** chat renders `ChatMessage` with Markdown text + action cards (`ChatAction`, free-form payload, kinds water…open_screen; plan cards habit/experiment/recipe/menu/rutin); Ma sections `rutinCard, problem, boop, szakertok, szokasok, tanulas, rutinScene, napCarousel, timeline` in a fixed client order (`ios/Boop/Ma/MaSections.swift`); a client-only 3-phase rule (`MaPhases.swift`); Tudas (facts list, no graph); A Heted (weekly review + patterns); Évad experiments + Szakértők experiments; no discovery/twin/review-storyboard/import/movement/generative screens.
- **Only on `feat/atlas-intelligence` (all the endpoints above):** every `/api/atlas/**` path, `MessageResponse.atlas`, the `agent_plan` card type + `propose_agent_plan`, the health guard around existing action handlers, 14 flags. Must therefore be MOCK-ONLY previews in the redesign: drive them from `api/fixtures/atlas/**` behind a clearly named local flag, with a real-vs-sample marker, and never hit a real server until the branch is merged and deployed. Real-server defaults: `atlas-import`, `atlas-movement`, `atlas-narration` false; `mezo.companion.actions.enabled` false locally (true in prod k8s).
- **Collision traps:** `.422` says the design session (`.419`) owns `ios/Boop/{Ma,Naplo,EdzesFul,Test,Shell}/**`, `BoopDesign/Atlasz/**`, assets, `docs/superpowers/research/boop-arculat/**`; the owner's scope decision on client integration is still pending (`allapot:var-rad`). The redesign should expose slots and fixture-driven previews, not wire real endpoints, until that decision.

## 6. Slot checklist for the redesign (quick reference)

| Slot | Screen | Shape |
|---|---|---|
| Atmosphere tokens (mood, motion) | whole app / sky + orb | 5 moods x 3 motion levels, neutral = calm/gentle |
| Reorderable Ma section stack + highlight state + 1 CTA + "why" disclosure | Ma | 8 module ids, <=2 highlights |
| Typed-block renderer (19 types, fallbackText) + uncertainty chip + sources disclosure | chat, view destination, review scenes, discovery detail | ordered list <=12 |
| Insight/discovery card (statement, strength word, uncertainty, days, alternatives, 4 verdicts) | Ma, review, twin | |
| Twin screen (category tabs, node rows, detail, allowed actions, withheld notice, disclaimer, data-use list) | Tudas / settings | |
| Experiment plan/run/result | Ma/Napló + chat | daily yes/no, verdict word |
| Agent plan card (steps, per-step state, 1 confirm, retry, undo) | chat | 2–8 steps |
| Import review list / movement notes | Test, Étel, Edzés, chat | flag-gated |
| Review storyboard scenes + period picker | Napló / A Heted | up to 11 scene kinds |
| "Ask about this" intent chooser + transition into chat/view | every chart/insight/scene | 6 intents |
| "Something new" cue from events | Ma, tab badges | 8 event types |

## Open uncertainties

- Whether `feat/atlas-intelligence` HEAD (fe6a84fa7) is final; the client issue `.422` awaits an owner scope decision, so the iOS integration shape may still change.
- `ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md` names the design system "Graphite & Living Forms"; the redesign here is named ATLAS/menta; mapping between them was not verified.
- Exact props of a few payloads (`routine_progress`, `workout_summary`, `action_preview`, `confirmation`, review scene fields, discovery sub-schemas) were summarised from the contract prose, not from the schema fragments; read `api/feature/atlas/*.yml` before building decoders.
- Nothing was verified against a real model or device by the programme itself.
