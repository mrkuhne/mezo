> Baseline inventory reused read-only from the sibling experiment branch `spike/atlas-tengerszem` (same baseline commit `ebdd02570`, written 2026-12-13). Paths/lines are valid for this branch too. Zúzmara-specific parity mapping lives in `../03-funkcioterkep.md`.

# 06 · Atlas Intelligence contracts, existing AI surfaces, asset audit, fal.ai pipeline

Read-only research for the five-page redesign ("Atlas Tengerszem"). Sources: `origin/feat/atlas-intelligence`
(`docs/atlas-intelligence/…`, read via `git show`), HEAD of this worktree (`spike/atlas-tengerszem`), and
`origin/spike/boop-atlas-ma` (creative-lab + Atlas Graphite). Nothing was built or run; no key file was opened.
Paths relative to the repo root unless stated. Section references "FC §x" = `ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md`.

---

## PART 1 — Atlas Intelligence (branch `origin/feat/atlas-intelligence`)

### 1.0 Global status (verbatim facts)

- Backend only. **Not merged to main (`git merge-base --is-ancestor` = no), not deployed.** No production endpoint answers
  `/api/atlas/*`. Diff vs main: 457 files, +79 779 / -21 392. `grep -i atlas` over `ios/Boop` and `ios/BoopKit/Sources` on HEAD: **0 hits**.
  The program wrote **no Swift, no assets, no animation** (FC §7; STATUS §7 "Needs client integration"). Verified only against
  fixtures/fake models, never a live model.
- Per-capability audited state (STATUS §1): all ten are "works, needs improvement" on the branch except Cinematic Navigation
  (`partial`: server half only) and Atlas Vision (`partial`; off by default). iOS client done: **none**.
- Sources of truth: `api/openapi.yml` + fragments `api/feature/atlas/atlas-{common,blocks,view,living,twin,discovery,agent,vision,review}.yml`;
  synthetic fixtures `api/fixtures/atlas/**` (use them as mock responses; strict-deserialised by backend tests); chat field
  `MessageResponse.atlas` in `api/feature/companion/companion.yml`.
- Auth/errors for every endpoint: bearer token; non-2xx = `SystemMessageList` (code + translated message). Another owner's
  object is always **404, never 403**. Days `yyyy-MM-dd`, instants with offset.
- iOS contract-safety rules (audit F §8, "what a new server contract must do"): additive only; discriminators are plain strings;
  lenient raw client (`RawJSONClient`, 4 MiB cap, 20 s timeout) preferred over strict generated client for evolving contracts
  (generator filter list `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml` + `ios/scripts/sync-openapi.sh`);
  gates `scripts/check-ios-contract.mjs`; structured chat content must ride in the `done` SSE message / `listMessages`
  (a new SSE event name would be silently dropped, `ChatStream.swift` map default → nil); late fields after `done` are not merged
  by `pollFollowUps` (only followUps, council, attribution/memories/facts); any new stored field on `ChatMessage` must be
  optional (chat cache `chat-cache.json`); a malformed date in any chat message field fails the whole list; nav keys limited to
  `ma, naplo, edzes, test, etel, alvas, suly, testadatok, a_heted` (unknown → Ma); charts: ≤ ~30 points, nulls for gaps, ready
  display strings; Markdown in content renders only headings/bullets/numbered/paragraph/bold/italic/code/links (tables → typed block).
- The Atlas design branch `spike/boop-atlas-ma` already declared the Ma/Naplo/EdzesFul/Test/Shell paths "design-owned"; the
  adaptive-dashboard wiring point is `ios/Boop/Ma/MaSections.swift` (STATUS §5.2, F §4). Sibling chat-cards branch
  `feat/boop-chat-tobbi` (8 new action types: tick, sport, sport_event, pantry, supplement, food_settings, fix, remove — already
  in HEAD's `ChatAction.Kind`) must not be re-implemented.

### 1.1 Wire rules every renderer must honour (FC §2)

1. Additive only; ignore unknown fields. 2. Discriminators are plain strings (unknown ⇒ neutral/generic, show the element's own text).
3. Every renderable has `id` + plain-text `fallbackText` (blocks) or readable text. 4. `schemaVersion` (int) higher than known ⇒ render every
block's `fallbackText`. 5. **Numbers come from the server, already formatted (`AtlasValue.formatted`); never recompute or reword.**
6. Uncertainty, provenance, evidence computed in code, never from a model. 7. Gaps stay gaps (a point without `value` = day without data;
a dash is not zero).

Shared types:
- `AtlasEvidenceRef { id, kind, label, entityId?, metric?, from?, to? }`. Id grammar: `metric:<KEY>:<from>..<to>` (kind `metric_series`),
  `measurement:<kind>:<uuid>`, `pattern:<uuid>` (= discovery id), `experiment:<uuid>`, `memory:|fact:|person:<uuid>`,
  `review:<kind>:<from>..<to>`, `action:<uuid>`, `import:<uuid>`, `event:<uuid>`. Opaque strings; same id = same thing everywhere.
  Block `evidenceRefs` point into the enclosing `AtlasResponse.evidence`.
- `AtlasUncertainty { level: low|moderate|high|insufficient, reasons[], sampleSize?, coverage? (0..1), note? }`. Reasons: `small_sample, low_coverage,
  missing_days, noisy_signal, single_source, self_reported, recent_change, confounded, model_text, outliers, not_followed, overlapping`.
  Always show `note`; show a chip when level != `low` (`low` = solid).
- `AtlasProvenance { source: user_stated|measured|preference|computed|statistical|model_hypothesis|user_confirmed|retired, origin?, createdAt,
  updatedAt?, validUntil?, confirmation: unconfirmed|confirmed|corrected|rejected, confidence? (0..1) }`. Never invent absent confidence/validUntil.
- `AtlasValue { value?, unit?, formatted }`, `AtlasDelta { value?, percent?, formatted, direction: up|down|flat, comparedTo }`.
- `AtlasResponse { responseId, schemaVersion=1, narrative?, blocks[<=12], evidence[], suggestedActions[<=4], uncertainty?, followUpQuestions[<=4], generatedAt }`.
  `AtlasBlock { id, type, title?, fallbackText, payload (open, typed by type), evidenceRefs[], uncertainty? }`.
  `AtlasSuggestedAction { id, kind: chat|card|navigate, label, message?, actionId?, destination? }` — an offer only.

### 1.2 THE VIEW-KIND / BLOCK-TYPE VOCABULARY a generative-UI renderer must support

**19 block `type`s** (payload schema in parentheses, all `Atlas…Payload`):

| type | payload | notes |
|---|---|---|
| `metric` | Metric | headline `value`, `delta?`, `baseline?`, `standing` above/within/below/unknown |
| `metric_group` | MetricGroup | 1..8 metrics |
| `time_series` | TimeSeries | 1..2 `AtlasSeries`, optional `baseline`, `annotations` |
| `comparison` | Comparison | sides `a`,`b`, `difference?` |
| `distribution` | Distribution | `buckets`, `median?` |
| `timeline` | Timeline | items `{date,time?,kind,title,detail?}` |
| `daily_summary` | DailySummary | items with `state` good/okay/low/missing, `missing[]` |
| `insight` | Insight | `text`, `basis`: measured/statistical/model_text/stated |
| `evidence` | Evidence | association between two things; `points`, `effect`; must carry "association, not a cause" framing |
| `recommendation` | Recommendation | `text`, `reason?`, `caution?`; never diagnosis/dose |
| `experiment_result` | ExperimentResult | verdict, adherence, per-metric baseline vs during |
| `routine_progress` | RoutineProgress | done/planned days, `streak`, per-day state |
| `workout_summary` | WorkoutSummary | one session |
| `action_preview` | ActionPreview | shows an existing action card; authorises nothing; `reversible:false` ⇒ no undo |
| `confirmation` | Confirmation | yes/no on a pending card → that card's confirm/dismiss endpoints |
| `question` | Question | `answerKind` free_text/yes_no |
| `choice` | Choice | 2..6 options `{id,label,message}`; tap sends `message` to the chat |
| `data_table` | DataTable | columns + rows of ready-to-show text |
| `source_list` | SourceList | `{evidenceId,label,detail?}` per source — hide behind a disclosure |

Text blocks (`insight`, `recommendation`, `question`, `choice`) exist **only in chat answers**; the stand-alone endpoint refuses them (400 `ATLAS_VIEW_TEXT_KIND`).
Blocks never contain markup/code.

**View request kinds** (`POST /api/atlas/views`, `AtlasViewRequest { blocks: 1..12 × {kind, params} }`; catalog at `GET /api/atlas/views/kinds`):
`metric`, `metric_group` (≤6 metrics), `time_series` (≤2 series, 180 days), `comparison`, `distribution`, `relationship`→block `evidence`,
`timeline`, `daily_summary`, `routine_progress`, `workout_summary`, `data_table`, `sources`→`source_list`, `action_preview`, `confirmation`
(+ chat-only `insight`, `recommendation`, `question`, `choice`) = the **18 view kinds**. Plus composable-but-partly-unlisted kinds from other
capabilities: `discovery {id}` (→ insight+evidence+time_series), `experiment_result {experimentId}`, `review_summary {kind,from}` (→ metric_group),
`twin_node {kind,id}` (→ one `insight`, basis `stated` for user-stated/confirmed), `import_preview`, `import_preview_sources` {id} (→ data_table, source_list).
Resolver map: FC §4.3. `GET /api/atlas/views/metrics` → `{ key, label, unit, domain, allowed }` (grey/hide `allowed:false`).

Rules: in chat blocks arrive **with the final message** (no partial blocks; text streams, blocks appear on completion). Stored per answer, so a cached
message list renders offline. Empty data still returns the block with `uncertainty.level=insufficient`, `sampleSize 0`, `formatted` = dash → show `fallbackText`.
A refused block (unknown metric, bad period, unsourced number in text, causal/dose/diagnosis wording, markup) is dropped and explained in `narrative`.
Errors: 409 `ATLAS_VIEW_UNAVAILABLE` (companion data source off), 404 for a foreign action card. The `[NÉZET KÉSZ]` marker never reaches stored answers.

### 1.3 Per-capability report

For each: endpoint · payload · ordering/priority · confidence/evidence · switches · status · slot to reserve.
Status for ALL ten: backend built + tested on branch, **iOS client 0 %, not on main, not deployed**.

#### (1) Generative UI — `AtlasView`
- Endpoints: chat `MessageResponse.atlas` (optional, on send-message answer + message list); `POST /api/atlas/views` (`createAtlasView`); `GET /api/atlas/views/kinds`; `GET /api/atlas/views/metrics`.
- Shape/vocabulary: §1.2. Ordering: blocks in array order under the answer text, each with its title. Confidence: per-block + response `uncertainty`; chip when != low.
- Switch: `mezo.feature.atlas-view.enabled` (true). Absent `atlas` ⇒ plain message.
- Hard rules: model supplies kind+params, never numbers; text block may contain a number only if it appears in a data block of the same view; `evidence` blocks always "association, not a cause"; `choice` tap sends `message`; `action_preview`/`confirmation` act only via `/api/companion/actions/{id}/confirm|undo|dismiss` (offer undo only if `reversible != false`); hide `allowed:false` metrics in pickers.
- Slot: **chat** answer renderer (extend `ChatWireMessage`/`ChatMapping.message`, optional stored prop on `ChatMessage`, render in `ChatAnswerView`/`BoopTabView`); plus a stand-alone **"Mutasd meg" sheet** (skeleton → POST views, no model call) reachable from Ma/Napló/Test (e.g. "today's summary"). A generic block renderer component (`AtlasBlockView` dispatching on `type`) should be a reusable kit element — the same renderer serves discovery detail, review scenes, experiment result, import preview.

#### (2) Living Interface — `AtlasLivingState` (deterministic, no model, nothing stored)
- Endpoint: `GET /api/atlas/living-state?date=` (default today, owner zone). `schemaVersion 1`.
- Fields: `timeOfDay` (night, early_morning, morning, midday, afternoon, evening, late_evening), `dayPhase` (rise 04–10, day 10–18, wind_down 18–04), `recoveryState` (recovered, okay, strained, unknown, learning), `loadState` (light, balanced, heavy, overreaching, unknown), `energyState` (high, steady, low, unknown), `activityPhase` (idle, pre_workout, in_workout, post_workout, rest_day, recovery_mode), `attentionLevel` (none, low, medium, high), `primaryContext` (recovery_mode, workout_soon, workout_running, workout_done, checkin_due, data_missing, rest_day, wind_down, steady), **`visualMood`** (calm, focused, energised, restorative, alert), **`motionIntensity`** (still, gentle, lively), `progress {planned, share…}`, `nextEvent {title…}`, `confidence`, `uncertainty`, `evidenceRefs`, `updatedAt`, `validUntil`.
- `visualMood` first-match rule: recovery mode→restorative; attention high→alert; in/before workout→focused; after workout→calm; night/late evening/wind-down→restorative; recovered+high energy→energised; strained recovery/overreaching→restorative; else calm. `motionIntensity`: still in recovery mode and at night; lively in a workout or mood energised; else gentle.
- Behaviour: keep last state; re-read at `validUntil`, on foreground, after saved check-in / finished workout. No state yet ⇒ neutral `calm`/`gentle`. Unknown strings ⇒ neutral. `unknown` is not bad news. Soften when `confidence` < ~0.5. Offline: last state until `validUntil`, then client's own 3-phase rule (`ios/Boop/Nap/MaPhases.swift:19`). Never show a raw state word.
- Switch: `atlas-living` (true). Domain switches off ⇒ that part `unknown`, not counted missing.
- Slot: **global design-token input** (mood/motion → sky/orb/background tint & animation tempo) on all five pages + `primaryContext` as the one contextual affordance on **Ma**; `progress.share` = quiet day-completion indicator (Ma hero).

#### (3) Adaptive Dashboard — `AtlasDashboardDecision` / `AtlasDashboardPreference`
- Endpoints: `GET /api/atlas/dashboard-decision?date=`; `GET|PUT /api/atlas/dashboard-preference` (`{personalised: bool}`, default true).
- `AtlasDashboardDecision { decisionId (hash of content: same id = same layout, skip re-layout), date, personalised, modules[{id,visible,core,reason?}], sectionOrder, highlightedModules (≤2), primaryCta {id,kind,label,moduleId?,objectId?,signals?}, suggestedContext, urgency, rationale[{code,text}], evidenceRefs, computedAt, expiresAt }`, `decisionVersion 1`, `schemaVersion 1`.
- **Module ids → client sections:** `problem`, `message` (Boop's message scene), `learning` (Heti tanulás / tanulas card), `day` (napCarousel "A mai napod"), `habits` (szokasok), `routine` (rutinCard / rutinScene), `experts` (szakertok), `timeline`. **Core, never hidden:** `problem`, `message`, `day`, `timeline`. `problem` always listed; client skips it when it has nothing; server raises it only for a recovery warning (rationale code `problem`, its text is the sentence to show).
- Default order: problem, message, learning, day, habits, routine, experts, timeline. Overrides: recovery mode (calm; learning+experts hidden) → evening wind-down (routine first) → rest day (recovery first) → default; a past date shows only problem, message, day, timeline.
- Rationale codes: `workout_soon, checkin_due, data_missing, routine_milestone, new_discovery, experiment_closed, review_ready, rest_day, wind_down, recovery_mode, problem, past_day, personalisation_off, default_order`. CTA kinds: `start_workout, open_checkin, log_missing (signals: sleep, meals), open_discovery, open_experiment, open_review (objectId), open_recovery`. CTA priority: safety, workout soon, check-in due, discovery, experiment, review, missing data; `routine_milestone` only highlights.
- Hard rules: ignore unknown module ids/CTA kinds/rule codes (never render them); order of known modules is the server's; never reorder because of a highlight; animate order change only at a phase boundary and only if `decisionId` changed; render default order until first decision arrives; keep last decision until `expiresAt`; CTA offers, never performs; **"Why am I seeing this?" disclosure (rationale texts) with the personalisation opt-out beside it**; `personalised:false` ⇒ default order, no highlights, no CTA except safety `open_recovery`.
- Switches: `atlas-dashboard` (true) **and** `atlas-living`. Event cues: `discovery_new`, `experiment_closed`, `review_ready` (unseen) feed highlights/CTA.
- Slot: **Ma only** — the section list in `ios/Boop/Ma/MaSections.swift` (`maSections(...)`, enum `MaSection`) must be able to take an order + visibility + highlight + one CTA slot; a "Miért ezt látom?" info affordance on Ma; opt-out toggle in Settings (Shell/AccountSheet area). Design must therefore treat Ma blocks as **reorderable, individually hideable modules** (except the 4 core ones) with a "quiet emphasis" state and a single prominent CTA position.

#### (4) Cinematic Navigation — `AtlasInteraction` + events
- Endpoints: `POST /api/atlas/interactions` (`createAtlasInteraction`), `GET /api/atlas/interactions/{interactionId}`; chat marker: first user message of a conversation may begin `[atlas-interaction:<uuid>]` (**strip before display**; ignored if unknown/expired/foreign/not at start). Events: `GET /api/atlas/events?after=&limit=` (1..100), `POST /api/atlas/events/{id}/seen` (204, idempotent). `GET /api/atlas/inference-stats` is a diagnostic, owner-only, not UI.
- Request: `AtlasInteractionRequest { origin {surface, objectKind, objectId?, metric?, from?, to?, sceneId?, reviewKind?…}, intent }`. `surface`: dashboard, chart, discovery, experiment, review, twin, workout, habit, chat. `objectKind`: metric, discovery, experiment, review_scene, twin_node, workout, habit, day, import, action_plan. `intent`: discuss, analyze, compare, explain_source, celebrate, plan_next.
- Response `AtlasInteraction { interactionId, origin, intent, destination {kind: chat|view|review|experiment|discovery|twin_node …}, opener {title, suggestedMessage, view? (AtlasResponse)}, contextRefs, expiresAt (24 h) }`. Routing: explain_source on discovery/experiment/twin node/review scene → that object's own place; analyze/compare on metric/day/workout/habit → `view`; else `chat`. Unknown destination kinds open chat.
- Events (`AtlasEvent {id, type, objectKind?, objectId?, occurredAt, payload?, seenAt?}`): `workout_finished`, `checkin_saved`, `discovery_new`, `experiment_started`, `experiment_closed`, `review_ready`, `import_confirmed`, `plan_executed`; ignore unknown. Poll on foreground and after known writes; keep cursor; mark seen when shown. Optional hints only — app works without them.
- Offline: build `suggestedMessage` locally from what was tapped, open plain chat, **do not send the marker**. Create failure ⇒ plain chat.
- Switches: `atlas-interaction` (true), `atlas-core` (true). **Server half only; every transition/animation is client work** (STATUS §1).
- Slot: **every page**: make charts points, insights, workout summaries, habit rows, review scenes tappable with a small labelled intent choice ("Beszéljük meg / Elemezd / Hasonlítsd / Miért?"), pressed-state during the one small read; an "unseen event" quiet dot/cue (Ma highlight, tab badge).

#### (5) Digital Twin — `AtlasTwin` ("what Atlas knows and assumes"; read model, not a simulation)
- Endpoints: `GET /api/atlas/twin?category=&q=&limit(1..200,50)&offset=` → `AtlasTwin { summary[] (per category, incl. `withheld`, `withheldDomains`), nodes[], edges[], total, disclaimer }`; `GET|DELETE /api/atlas/twin/nodes/{kind}/{id}`; `POST …/confirm`, `…/reject {reason?≤300}`, `…/correct {text}`; `GET|PUT /api/atlas/twin/data-use`.
- `AtlasTwinNode` required: `id, kind, category, label, provenance, evidenceRefs, revocable, allowedActions, sourceStore`; optional `detail, status, retiredReason, confidenceLevel (low|medium|high), uncertainty, domain, updatedAt`. **Exactly one `category`**: `stated_fact, measured, preference, computed, hypothesis, statistical_observation, confirmed_insight, retired`. Node `kind` (id prefix): fact, pattern, memory, person, experiment, metric, claim, capacity, preference. Node detail: node + evidence + usage + history + related.
- `allowedActions` lists **exactly** what will succeed (else 409 `ATLAS_TWIN_ACTION_UNSUPPORTED`) — offer only those. Experiments appear as read-only `experiment:<uuid>` nodes (running→hypothesis, completed→statistical_observation, keep→confirmed_insight, aborted/drop→retired).
- **Data-use switches (`AtlasTwinDataUse`)**: domains `sleep, recovery, training, nutrition, body, mood, habits, journal, memory, people, documents`, each `{domain,label,allowed,affects[]}`; `PUT` changes only named ones; unknown domain ⇒ 400 `ATLAS_DATA_USE_DOMAIN_UNKNOWN`, nothing changes. Off ⇒ nodes hidden (not listed/counted; direct read 404), summary `withheld:true`.
- Hard rules: **show the `disclaimer` wherever the twin is shown**; do not queue node actions or data-use changes offline; do not promise a reject reason is remembered (no store keeps one); do **not** say a switch removes data from every chat answer (known limitation: switches don't reach the older companion chat-context path); new owner ⇒ `nodes:[]`, 8 summaries count 0 — invite logging, never show example nodes as his; retired items in a quiet separate list with their reason; unknown category/kind shown generically. Example text in fixtures is marked "például".
- Switch: `atlas-twin` (true; also needs `companion`).
- Slot: replaces/extends **Tudás** ("Mit tud rólam Boop"): entry rows currently `TudasEntryRow` in `AccountSheet` (`ios/Boop/Shell/AccountSheet.swift:22`) and `ChatSettingsSheet.swift:37`. Reserve a twin entry (category tabs, node detail with "miért?"/evidence, 4 actions) and a **data-use settings screen** reachable from the twin header and from any "withheld" hint.

#### (6) Discoveries — `AtlasDiscovery` (id == pattern id)
- Endpoints: `GET /api/atlas/discoveries?status=new|watching|confirmed&limit=1..50` → `{discoveries[]}` strongest+most certain first (no model call); `GET …/{id}` → `AtlasDiscoveryDetail` (discovery + typed `AtlasResponse` view: insight, evidence, time_series; may ask model for wording once, slower); `POST …/{id}/feedback` (verdict `useful|obvious|wrong|not_now`, +note; idempotent, queue offline); `POST …/{id}/experiment-draft` (409 `ATLAS_DISCOVERY_NO_TEMPLATE`).
- `AtlasDiscovery`: `variables[]` (role x, y; y read `lagDays` after x), `effect {measure: pearson_r|cliffs_delta, intervalLow/High, intervalLevel, magnitude: negligible|small|medium|large}`, `significance {survivesCorrection, testedTogether, pValue}`, `confounders[{weakens}]`, `alternativeExplanations[≥1]`, `uncertainty`, `statement` (associative, "együtt jár"), `feedback.state` (none or latest verdict), `links {experimentId, twinNodeId}`, `status` new/watching/confirmed, `updatedAt`.
- Hard rules: **`survivesCorrection:false` ⇒ shown as "exploratory", never as a finding**; show strength as a word, uncertainty level+note, days behind it; alternatives one tap away; no causal/treatment wording; never derive wording from numbers client-side; verdict set is closed; do not log/cache paired day values outside the sandbox; empty list is normal (explain "more logged days").
- Switch: `atlas-discovery` (true); narration `atlas-narration` **false**. Domain switches hide discoveries that read them.
- Slot: **Ma** (CTA `open_discovery`, highlight `new_discovery`, "Boop észrevette"-style card) → Discovery list/detail page (pushed `ShellPage`, e.g. alongside `.aHeted`/`.testadatok`); also referenced from **Napló** (weekly review `discoveries` scene) and **Test** (metric charts → "Összefüggés" entry).

#### (7) Personal Experiments — `AtlasExperiment` (store `atlas_experiment`)
- Endpoints: `POST /experiments/drafts`, `POST /experiments/drafts/from-text` (needs model; 503 `ATLAS_EXPERIMENT_PARSE_UNAVAILABLE` ⇒ typed form), `POST /experiments` (201; 409 overlap → resend with `acknowledgeOverlap:true`), `GET /experiments?status=`, `GET /experiments/{id}`, `PUT /experiments/{id}/observations/{date}` (`followed`, note; idempotent, queue offline), `POST …/abort`, `GET …/result` (`AtlasExperimentResultView`), `POST …/decision` (`keep|drop|extend(+extraDays, ≤28 d total)|repeat(→nextDraft)`).
- Draft: one hypothesis, protocol, 1–4 metrics (exactly one primary), expected direction `up|down`, `plannedDays` (3–90, safety screen lower), `baselineDays`, `safety {allowed,…}`, `warnings` (`no_baseline_data, thin_baseline, small_window`), `baselinePreview`. `status`: running|completed|aborted. **`verdict`**: `running, supported, not_supported, no_change, inconclusive, insufficient_data, not_followed, aborted` (by code; supported/not_supported only if p<0.05; <70 % followed ⇒ not_followed; outliers reported in `dataQuality.reasons`). `source`: `atlas` editable; `season|council|proactive` read-only (409 `ATLAS_EXPERIMENT_READ_ONLY`).
- Hard rules: **never offer to bypass `safety.allowed:false`** (refused draft: explain, offer the gentler alternative only); show safety verdict first; present verdict as "in your own days"; show `not_followed`/`insufficient_data` honestly; unknown codes neutral; one daily yes/no during the run.
- Switch: `atlas-experiment` (true; needs companion). Block `experiment_result {experimentId}` composable in chat/views.
- Slot: a **running-experiment strip** on **Ma** (CTA `open_experiment`, daily yes/no), an experiment page (draft → run → result → decision), and result block in chat/review.

#### (8) Agent-based actions — `AtlasActionPlan` / `AtlasSafetyCheck`
- A plan is an ordinary chat action card: `ChatAction.type = "agent_plan"` with `payload { title, steps[{index,type,args,dependsOn[],line,impact,reversible,confirmationRequired,safetyReasons?}] }` (2–8 steps). Endpoints: `GET /api/atlas/action-plans/{actionId}` (typed view, executes nothing), `POST …/retry` (failed+skipped steps only; 409 `ATLAS_AGENT_RETRY_NOT_POSSIBLE`), `POST /api/atlas/safety/check {actionType,payload}` → `{allowed, confirmationRequired, reasons[{code,kind: blocked|needs_confirmation,message,field?}]}`; confirm/undo/dismiss on `/api/companion/actions/{id}/…` (undo window 24 h).
- Strings: `executionState` not_started, running, done, partial, failed, undone, partially_undone; step state pending, done, failed, skipped, undone, undo_refused; `impact` adds_entry, changes_schedule, changes_plan, changes_state; `reversibility` reversible|irreversible. Guard codes `ATLAS_SAFETY_WEIGHT_JUMP, _WATER_DAILY_CAP, _MEAL_ENERGY_HIGH, _DAY_ENERGY_LOW/_HIGH, _DURATION_CAP, _DOSE_CHANGE, _LOAD_DURING_RECOVERY, _CUT_PACE, _DATE_FUTURE, _DATE_TOO_OLD`.
- **Hard rule: nothing changes without the user's tap** — plan card needs one explicit confirmation of the whole ordered plan; show each step `line`, reversible vs not **before** the tap, `safetyReasons`, steps needing explicit confirmation; not confirmable offline; show steps `pending` while confirm is in flight; after confirm re-read view; `partial` ⇒ retry failed steps, keep done visible; undo 409 ⇒ re-read and explain what stayed; translate step `errorCode`; unknown states shown as plain text; old client with unknown `agent_plan` shows no card.
- Switch: `atlas-agent-plan` (true), `atlas-safety-guard` (true), prerequisite `mezo.companion.actions.enabled` (**false in application.yml, true in prod k8s**). HEAD already has a `ChatPlanCard` family for habit/experiment/recipe/menu/rutin (`ios/Boop/BoopChat/ChatPlanCards.swift:23`) — `agent_plan` is a new `Kind` + view.
- Slot: **chat** (plan card, step list, undo) — design a multi-step plan card variant of `ChatActionCards`; optionally "pre-check" hints on manual entry forms (Étel/Test/Edzés) via `safety/check`.

#### (9) Vision — import proposals + still-frame movement analysis (**both off by default**; endpoints 404 when off ⇒ hide entry points)
- Import (`atlas-import`=false): `POST /api/atlas/imports` multipart `file`, `hint?`, `note?` → 201 `AtlasImportProposal`; `GET /imports?status=`, `GET /imports/{id}`, `PUT /imports/{id}/fields` (corrections `{id, originalValue?, originalUnit?, measuredOn?, include?}`), **`POST /imports/{id}/confirm` is the only write (idempotent)**, `…/undo`, `…/discard`. Kinds `measurement_table, meal_photo, nutrition_label, recipe, sleep_screenshot, unsupported`; status `draft, confirmed, undone, discarded, failed`. Field `{include, writable, problem?, needsReview, confidence, confidenceSource, duplicateOf?, originalValue/Unit, normalised…}`; **only metric `weight` is writable** this version, everything else preview-only (warning `preview_only` + `screen`); `meal_photo` ⇒ warning `use_meal_screen` (`screen:"food"`). Draft expires in 7 days. Files: JPEG (send JPEG, not HEIC), PNG, PDF, XLSX, CSV, TXT; limits 5/10/20 MB. Failure to read ⇒ `status:failed` proposal (try again / discard), not an HTTP error. 403 `ATLAS_IMPORT_DATA_USE_OFF` (domain `documents`) ⇒ link to data-use settings.
- Movement (`atlas-movement`=false): `POST /api/atlas/movement-analyses` multipart `frames` (3–12 JPEG, 6–8 recommended, long side ≈768 px, <2 MB each, strip location), `exercise` (≤80), **`consent=true` (explicit per request, show consent text first)**, `frameTimesMs?`, `view?` front|side|back. Stateless. Returns `{supported, unsupportedReasons[], phases[{frameIndexes}], observations[{confidence: low|moderate, basis: visible}], limitations, disclaimer}`. 5/day cap (429). Never a score/grade/correction order; video never leaves the phone.
- Slot: import review list on **Test** (body measurements; weight only writable) and **Étel** (label/recipe preview); movement-analysis entry on **Edzés** (workout/exercise detail). Both need hidden-by-flag entry points.

#### (10) Intelligent Review — `AtlasReviewStoryboard` (+ periods)
- Endpoints: `GET /api/atlas/reviews/storyboard?kind=week|month|year|custom&from=&to=` (custom 3–366 d; week starts Monday; no `from` ⇒ last completed), `POST …/refresh`, `GET /api/atlas/reviews/periods` (weeks, months, last year with enough data, newest first); block kind `review_summary`.
- `AtlasReviewStoryboard { schemaVersion 1, periodState, comparedWith, scenes[], uncertainty, evidence, suggestedActions, narrativeSource: computed|model }`; scene `{kind, emphasis: lead|normal|quiet, narrative, narrativeSource, blocks[standard AtlasBlock types]}`. Scene kinds in order (each only when there is something to say): `opening_summary, key_metrics, significant_events, milestones, trend_comparison, discoveries, experiment_results, routine_development, reflection, upcoming_focus, next_actions`. Rely only on `opening_summary` first and `next_actions` last; **skip unknown scene kinds** (narrative still text); year adds a moments scene.
- Hard rules: empty/sparse period is a valid storyboard (never an error screen); show `formatted` numbers + fallbackText; `reflection` shows owner note text only as a quote; model narration (`atlas-narration` false) may be shown as a quiet "reworded" marker; each scene can open an interaction (origin `review_scene`); cache last storyboard per period; `review_ready` event → dashboard CTA `open_review`.
- Switch: `atlas-review` (true).
- Slot: **Napló** (review of day/week/month/year: period picker + vertical scene sequence, lead first, quiet last) with a Ma entry (CTA `open_review`). The existing Edzés `WeekReviewDeck` and Ma "Boop a tegnapodról" row are the nearest HEAD analogues.

### 1.4 Cross-feature flow (FC §4.4) — design must allow this chain to be navigable
discovery (`pattern:<uuid>`) → same pattern as twin node → experiment draft (safety screen) → started (`experiment_started`) → daily yes/no → result block + decision (`experiment_closed`, written back to the discovery) → review scene `experiment_results`/`discoveries` (`review_ready` → Ma CTA) → any element opens an interaction → chat/view/object page. IDs shared: `pattern:`, `experiment:`, `metric:`, `review:`, `action:`, `import:`.

### 1.5 Feature switches (FC §5, `mezo.feature.<name>.enabled`; off ⇒ endpoints 404, fields absent)
true: `atlas-core, atlas-view, atlas-living, atlas-dashboard (needs living), atlas-interaction, atlas-twin, atlas-discovery, atlas-experiment, atlas-agent-plan, atlas-safety-guard, atlas-review`. **false:** `atlas-import, atlas-movement, atlas-narration`. Outside namespace: `mezo.feature.companion.enabled` (true), `mezo.companion.actions.enabled` (false in yml, true in prod). Client needs a capability probe/feature-flag read before showing Vision entry points (contract gives no endpoint for flags — probe by 404; flagged as an open question).

### 1.6 Cross-cutting HARD RULES the client must honour
- **Nothing changes without the user's tap:** agent plans (one explicit confirm), action cards, import `confirm` is the only write (upload only creates a draft), dashboard CTA offers but never performs, interaction/suggested actions are offers, twin actions only those in `allowedActions`.
- **Evidence / "Miért?" reachable:** every block has `evidenceRefs` → `source_list` behind a disclosure; dashboard `rationale[]` behind "Why am I seeing this?"; twin node detail (evidence, usage, history); discovery alternative explanations one tap away; uncertainty `note` always shown; chip when level != low.
- **Fallback when the AI is unavailable:** every block has `fallbackText`; unknown block/scene/module ⇒ neutral/text; living state and dashboard are deterministic (no model) — keep last, then client default order / 3-phase rule / neutral calm+gentle; computed text always exists when narration is off; `from-text` experiment 503 ⇒ typed form; import `status:failed` ⇒ retry/discard; cached message list renders stored `atlas` blocks offline; writes (node actions, data-use, import confirm, plan confirm) are NOT queued offline except discovery feedback and daily experiment observations (idempotent).
- **Honest numbers:** never recompute/reword server numbers; gaps stay gaps; `insufficient` uncertainty shown honestly; "association not cause"; "in your own days"; exploratory ≠ finding; no diagnosis/dose/causal wording; never offer a way around safety refusals.
- **Mock data must be labelled:** fixtures/example nodes are marked "például" (invented); twin empty state must never show example nodes as the owner's; (project rule, CLAUDE.md) examples marked „például"; never emoji; never "Mezo" in a visible string (companion = Boop/Atlas).
- **Privacy:** never log or cache paired day values/health values outside the app sandbox; data-use switches reach the twin + Atlas features but **not** the older chat-context path (don't over-promise); no personal health values in tracker/Notion.

### 1.7 What a redesign must reserve (summary by page)

| Page | Slots to reserve (component) |
|---|---|
| **Ma** | reorderable/hideable module list with `core` flags (`MaSection`); highlight state; **one primary CTA slot**; "Miért ezt látom?" disclosure + opt-out; living mood/motion tokens driving sky/orb; day-completion `progress.share`; new-discovery card; running-experiment strip; review-ready entry; unseen-event cue |
| **Napló** | review storyboard (period picker + scene sequence, lead/normal/quiet emphasis); tappable entries → interaction chooser; check-in saved → celebrate |
| **Edzés** | workout summary tappable (celebrate/analyze); movement-analysis entry (flag-gated, consent sheet); safety-check hints; agent-plan results |
| **Test** | tappable metric charts → "analyze / compare / explain"; discoveries linked to metrics; import review (weight writable only; flag/domain gated); data-use link |
| **Étel (room)** | import preview for label/recipe; `meal_photo` → "use the food screen"; manual-entry safety hints |
| **Chat** | generic block renderer (19 types) under answers; plan card (`agent_plan`); `choice` buttons; interaction marker handling; confirmation/action_preview blocks |
| **Settings/Tudás** | twin (categories, node detail, 4 actions), data-use switches (11 domains), personalisation toggle, learning pause (already `Tudas/TudasPause.swift`) |

---

## PART 2 — AI surfaces already on HEAD (`spike/atlas-tengerszem`)

Shell: `ios/Boop/Shell/ShellView.swift:136-137` shows `VilagosShell()` (four tabs Ma · Napló · Edzés · Test + "+"; the orb-ring `KezdolapView` is "unreferenced"). Tab pages (`VilagosShell.swift:80-100`): `MaPage`, `NaploPage`, `edzesTab` (`EdzesFulView`), `TestTab`. Pushed pages (`ShellPage`, `VilagosShell.swift:227-232`): `.room(RoomEntry)` (Étel/Súly/Alvás…; `NapView` rooms), `.score(ScoreKind)`, `.chat`, `.testadatok(TDLayerStart)`, `.aHeted`. Chat opens by `open(.chat)` → `BoopTabView(onBack:onScreen:)` (`VilagosShell.swift:117`); other pages reach it via `openDestination(.chat)` (`BoopDestination.swift`). Typed `open_screen` keys: `VilagosShell.swift:142-152`.

### 2.1 Chat (`ios/Boop/BoopChat`, model/wire `ios/BoopKit/Sources/BoopCore/Chat`)
- `BoopTabView` (BoopChat/BoopTabView.swift) — the conversation; `ChatAnswerView:9` answer bubble (sources, memories, facts, council lines); `ChatComposer`, `ChatDrawer`, `ChatDetailSheet` (source/memory detail pages), `MemoryGistView:7`, `MemoryGroupsView`, `ChatSettingsSheet` (contains `TudasEntryRow`), `ChatRichText`. Follow-up chips `followUps` (≤3) in composer (`BoopTabView.swift:178`).
- Message model `ChatMessage` (`ChatModels.swift:55-130`): text(Markdown), sources, memories, facts/factTopics, councilLines, followUps, reaction, degraded, photoIds, file, attribution, `actionCards: [ChatAction]?`. Wire `ChatWireMessage` `ChatModels.swift:156` (lenient). **No `atlas` field** on HEAD.
- Action cards (the only typed AI blocks today): `ChatAction` (`ChatAction.swift:40`), `Kind` enum `ChatAction.swift:44-50`: `water, weight, journal, checkin, meal, recovery, habit, experiment, recipe, menu, rutin, tick, sport, pantry, supplement, fix, remove, sport_event, food_settings, day_close, move_workout, workout_time, skip_workout, skip_meal, open_screen`. Statuses via `Status` (pending/closed…); unknown type ⇒ filtered (`ChatModels.swift:105`), unknown status ⇒ draws nothing.
  Views: `ChatActionCards:8` (container; >1 open everyday cards merge), `ChatCardFrame:143`, `ChatSingleCard:227`, `ChatMultiCard:584`, `ChatClosedCard:674`, `ChatOpenCard:747`, `ChatActionHero:261`, `ChatActionEditor:483`; plan cards `ChatPlanCard` (`ChatPlanCards.swift:23`, faces Habit/Experiment/Recipe/Menu/Rutin); daily cards `ChatDailyCard` (`ChatDailyCards.swift:14`, TickFace, SupplementFace, DailyWarning); preview fixtures `ChatCardPreview.swift`.
- Stream: SSE `delta/tool/phase/done/error` (`ChatStream.swift`), poll `+3,4,6,8 s` for late fields; outbox for offline text questions.

### 2.2 AI surfaces per main page (HEAD)
| Page | Surface (type name, file:line) | What it is |
|---|---|---|
| **Ma** (`Ma/MaPage.swift`) | `MaBoopScene` (`Ma/MaScenes.swift:9`) fed by `boopScene(_:)` (`MaPage.swift:~274`) — Boop's daily message scene, tap opens chat (`onChat`) | the headline AI voice |
| Ma | `VKBoopCardRow` "Boop a tegnapodról" (`MaPage.swift:277`) → `DayReview` sheet (`yesterdayOpen`) | yesterday's evaluation |
| Ma | `.problem` section → `problemCard(note)` (`MaPage.swift:~238`, `problemNote` ~`:292`) | not-refreshed/offline note (also the slot the Intelligence `problem` module maps to) |
| Ma | `MaTanulasScene` (`MaScenes.swift:216`) / `AHetedMaScene` (`AHeted/AHetedEntry.swift:32`) — the weekly learning card → `AHetedPage` (`.aHeted`) / `TestadatokStore.card` (`.testadatok(.het)`) | "Heti tanulás" weekly analysis |
| Ma | `SzakertokRow` (`Szakertok/SzakertokRow.swift:7`) → `SzakertokMaCard:39`, page `SzakertokPage:10` | expert cards today (`SzCardData`, kinds `TICK, EXPERIMENT_RESULT, PREDICTION_RESULT, EXPERIMENT_OFFER, PREDICTION_NEW, CONFIRM, RECORD, WAITING`; `SzExpertKey`: edzo, szomnologus, taplalkozo, pszichologus, doki, drill, antropologus, boop, `SzakertokWire.swift:16-30`); a **personal-experiment-like surface already exists here** (EXPERIMENT_OFFER/RESULT, PREDICTION) |
| Ma | `SzokasokMaCard` (`Szokasok/SzokasokMaCard.swift:7`), `MaRutinScene` (`MaScenes.swift:100`), `MaNapCarousel` (`Ma/MaNapCarousel.swift:6`, slides Kaja/Sport/Health; learning text `:275`) | habit/routine/day cards with AI-derived state |
| Ma | `ScoreDetailPage` (`Ma/ScoreDetailPage.swift:8`; `.score(kind)`) — "Boop olvasata" `Reading` (`ScoreDetailContent.swift:73,92`), "Miért nincs adat?" card (`:47,107`), `onChat` | per-score reading + why |
| Ma section order | `maSections(...)` / `enum MaSection` (`Ma/MaSections.swift:6-30`): problem, boop, tanulas, napCarousel, szokasok, rutin(scene|card), szakertok, timeline — FIXED order, owner decision 2026-12-11; no server input | the adaptive-dashboard wiring point |
| **Napló** | `NaploPage` (`Naplo/NaploPage.swift:10`) + `NapokTab:9` — past-day `NapErtekelesCard` (`Napertekeles/NapErtekelesViews.swift:42`, used at `NapokTab.swift:169`, `NaploPage.swift:218`) from `DayReviewStore` (`BoopCore/Napertekeles/DayReview.swift:110`; `DayReview {date, good, next?, chips[Chip{label,tone good|watch|neutral}]}`) | AI day evaluation ("Atlas a napról" in the Graphite branch); `NaploCatchUp.swift` (catch-up flow; Boop text lines) |
| **Edzés** | `EdzesFulView` (`EdzesFul/EdzesFulView.swift:14`) — no direct AI call; related AI in `Edzes/WorkoutBriefing.swift:19` (engine-written briefing, says explicitly "az edzésmotor írta, nem Boop"), `EdzesTerv/WeekReviewDeck.swift:9` (week review), `EdzesTerv/MuscleWhySheet.swift:9` ("miért" for a muscle), `Sport/VKSportParts.swift:306 SportWhyPage`, `Sport/Test/SportTest.swift:210 SportWhySheet`, `Edzes/Mezociklus/*` | plan reasoning (rule engine), not chat; action cards in chat (`skip_workout`, `move_workout`, `workout_time`, `sport`, `sport_event`) |
| **Test** | `TestTab` (`Test/TestPage.swift:7`) reads `Brief` + vitals; no chat/insight widget; links `onTestadatok` → `Testadatok` pages (profile: Nem/sex, guided setup `TDWizard`, Heti `.het` layer) | AI only via brief-derived inputs and `ScoreDetailPage` |
| **Étel** (room `.room(RoomEntry(.fuel))`; `Kaja/KajaPage.swift`, `Etel/EtelRoom.swift`, `EtelMa.swift`) | `NKAskRow` "Kérdezd meg Boopot az étkezésedről" (`EtelMa.swift:62`) → `openDestination(.chat)` (`EtelRoom.swift:1162,1169`); `KajaJobCards` (`Kaja/KajaJobCards.swift:8`, AI meal analysis jobs, polled 2 s/15 s, `KajaPage.swift:274`); Boop's written verdicts on meal pages `etel.loadWords` (`KajaPage.swift:212`); `KajaFactorPage`/`KVFactorCopy` (`KajaSubpages.swift:141,280`; fixed explanatory copy "Mit mér és miért") | meal AI + score explanations |
| Knowledge | `TudasEntryRow` (`Tudas/TudasPage.swift:37`, shown in `Shell/AccountSheet.swift:22` and `ChatSettingsSheet.swift:37`) → `TudasScreen:70`, `TudasDeck` (`TudasFactPage.swift:9`), `TudasFactPage:80`, `TudasReview:8` (review queue; candidate facts with evidence, `TudasWire.swift:85`), `TudasPause.swift` (learning pause `TODAY/UNTIL_MORNING/UNTIL_RESUMED`, `LearningPause.swift:8`) | owner-curated facts/people/patterns; closest HEAD analogue of the Digital Twin |
| Legacy "Nap" rooms (reachable via `NapView`, rooms from `.room`) | `ObservationStack` (`Nap/ObservationStack.swift:35`, "Boop észrevette": ≤3 stacked observations, swipe right = Igaz / left = Nem rólam szól, `Brief.Observation`), `ProposalCards` (`Nap/ProposalDesk.swift:88`) + `ProposalWhySheet:112` ("miért" sheet), `MaWall` (`Nap/MaWall.swift:11`) + `WallSources/Wall` (`BoopCore/Morning/Wall*.swift`; roles expires/improves/happened), `KapProposalList` / `ProposalCard` (`Kapacitas/`; `KapacitasProposal`/`KapacitasPattern` `KapacitasWire.swift:185,236`), `AtrendezesPage` (Napi átrendezés), `Penz/PenzProposalViews.swift` (`NKProposalCard`, `PenzProposalWhySheet:355`) | not reachable from the four-tab Ma (MaPage doesn't use them); do not build on them without verifying (audit F §4) |
| Other "why" | `Szokasok/SzokasWizardParts.swift:112 SzWhy`, `EdzesTerv/UjBlokk/UjBlokkFlow.swift:175 UjBlokkWhyLine` | wizard rationale lines |

Existing precedents the redesign should map the Intelligence slots onto: **Boop message** = Intelligence `message` module; **A mai napod / NapCarousel** = `day`; **Heti tanulás** = `learning` + review; **Szakértők** = `experts` (+ experiments); **ObservationStack/Szakertok CONFIRM** = discovery confirmation UX; **Tudás** = Twin; **DayReview** = review storyboard seed.

---

## PART 3 — Asset audit on HEAD

### 3.1 Catalogs and resource folders
`find ios -name "*.xcassets" -maxdepth 5` (HEAD): `ios/Boop/Assets.xcassets`, `ios/Boop/Etel/EtelArt.xcassets`, `ios/BoopKit/Sources/BoopDesign/Resources/{Glyphs,Photos}.xcassets`, plus `ios/Rpg/Assets.xcassets`, `ios/Rpg/Etel/EtelArt.xcassets`, `ios/RpgKit/Sources/RpgDesign/Resources/{Glyphs,Photos}.xcassets` (a forked "Rpg" copy; `tools/rpg-fork.sh` — ignore). `ios/BoopKit/Sources/BoopDesign/Resources/` also holds two fonts. **No HEIC, no PNG art, no JPG besides 2 photos, no `Atlasz/` or `Grafit/` folder on HEAD** (those exist only on `spike/boop-atlas-ma`, Part 4).

| Catalog | Imagesets | Files | Format | Size | Family / style |
|---|---|---|---|---|---|
| `ios/Boop/Assets.xcassets` | 93 (+ AppIcon) | 186 SVG + 3 PNG (AppIcon `icon.png`, `icon-dark.png`, `icon-tinted.png`) | SVG vector, each imageset = **light + dark variant** pair (`ikon-ball.svg` dark, `ikon-ball-light.svg` light) | 2.5 MB | **Glossy "Kaja-minta" icons, 120×120 viewBox, radial/linear gradients + gloss**: folder `Edzes/` 17 (`kaja-edzes-` barbell blocks bolt calendar check dumbbell flame medal note play run skip spark star swap timer trophy), `Ikon/` 42 (`kaja-ikon-` ball barcode bed bell body-fat caffeine chat checkin cycling deep-sleep ecg evening experts facts file gallery gear heart-rate hike hrv journal load memory mic morning photo question react-bad/good/neutral recovery search sleep sleep-time steps supplements swim target text trend weight yoga), `Kaja/` 34 (`kaja-` alcohol fiber fried glucose-spike late-eating legumes macro-balance macro-carbs/fat/kcal meal-breakfast/drink/main/snack micros omega3 plants post-workout processed-meat protein protein-spread regularity salt satfat search-pantry/recipe/usual sensitivity sugar unprocessed upf veg-fruit water wholegrain). |
| `…/BoopDesign/Resources/Glyphs.xcassets` | 56 `g-<name>-<palette>` | 56 SVG | vector, single (no dark variant; palette suffix = colour) | 452 KB | "Lágy" glyph family: names back ball bell bolt book bowl camera chart chat check clock drop dumbbell fish flame heart honey leaf link medal moon pen person plate plus repeat scale search shoe spark star sun; palettes `cream, sun, ink, peach, sage, deep, sky, berry` |
| `…/BoopDesign/Resources/Photos.xcassets` | 2 | 2 JPG (`p-hegy` mountain, `p-konyha` kitchen) | raster photo | 208 KB | stock photos (legacy Lágy) |
| `ios/Boop/Etel/EtelArt.xcassets` | 21 `food-*` | 42 SVG (light + dark per set: `food-csirke.svg`, `food-csirke-light.svg`) | vector | 256 KB | drawn-food art (below) |

### 3.2 Fonts
`ios/BoopKit/Sources/BoopDesign/Resources/Outfit.ttf` (110 884 B, variable) and `Manrope.ttf` (164 700 B, variable). Registered at runtime by `Lagy.registerFonts()` (`BoopDesign/Lagy.swift:34-41`, `CTFontManagerRegisterFontsForURL`, `.process`; **not** via `UIAppFonts` — none in `Boop-Info.plist`); family names `Lagy.outfitFamily = "Outfit"`, `Lagy.manropeFamily = "Manrope"` (`Lagy.swift:30-31`). Used by name only at `Etel/EtelFaces.swift:21` (`Font.custom(Lagy.outfitFamily, fixedSize:)`). The rest of the app uses system fonts through helpers: `nkFont(size, weight, design:)` (`Napkelte/Tokens`/`VKTokens.swift:163-183`: `.serif` for headlines and Boop's voice, `.monospaced` labels, default body). (The Graphite branch used a rounded heading face + separate numerals font, `GRTokens` — not on HEAD.)

### 3.3 Icon system (`ios/BoopKit/Sources/BoopDesign/Glyph.swift`)
`Glyph(name, pal, size)` = `Image("g-<name>-<pal>", bundle:.module)` of the 56 **SVG imagesets above** (generated from the prototype `G()` table by `ios/tools/genglyphs.mjs`) — vector assets, not code-drawn Paths; `Glyph.catalog` lists the 21 combos actually used (sun-sun, sun-ink, moon-sky, bowl-sage, dumbbell-berry, plate-deep, spark-deep, spark-sage, person-sage, check-sage, check-deep, bell-cream, scale-sage, scale-ink, star-sun, clock-sky, book-sage, heart-berry, repeat-peach, plus-ink, chat-ink). Other icon layers: the glossy `kaja-*` imagesets (used through `VKGlossCardHead(art: "ikon-question")` etc.), SF Symbols (`symbol:`), `VKGlyphDisc`, `VKMuscleMark` (75 lines). Napkelte drawn marks: `Napkelte/Ritmus.swift`, `NKPath.swift` (SVG-path → SwiftUI `Path`), `Area*.swift`, Etel `EtelMarks.swift`.

### 3.4 Drawn-food art (`ios/Boop/Etel/EtelArt.swift` + `EtelArt.xcassets`)
21 vector drawings written by `ios/tools/genfood.py`: csirke, csoki, fuszer, gabona, gyumolcs, hal, huvelyes, ital, kasa, kenyer, leves, magvak, olaj, palacsinta, sajt, salata, tanyer, tejtermek, teszta, tojas, zoldseg (name stem; light + dark svg each). Picker `etelFoodArt(_ name:, slot:)` (`EtelArt.swift:~17-40`) matches Hungarian word stems in the dish name (first match wins, nouns before adjectives; defaults by slot: breakfast→kasa, lunch→csirke, dinner→salata, snack→gyumolcs, else tanyer; drink→ital); `EtelDish` view (`:~46`) shows the dish's photo or its drawing on a `EtelTone` tile. `EtelLookTests` checks every name has a drawing. Owner decision #187: Étel is the one page allowed colour tinting.

### 3.5 Body / muscle / anatomy drawings on HEAD
- **Vector Shapes (code), single unisex body, front + back, NO male/female variants.** `ios/BoopKit/Sources/BoopDesign/Napkelte/BodyGeometry.gen.swift` (300 lines, generated by `scripts/gen-body-geometry-swift.mjs` from MuscleMap, MIT, melihcolpan; `NKBodyView { front, back }`; SVG path strings per muscle: upper-chest, chest, lower-chest, upper-back, lower-back, trapezius, front-deltoid, deltoids, biceps, triceps, quadriceps/inner/outer, hamstring, gluteal, calves, abs/upper-abs/lower-abs/obliques …); `NKBodyMap.swift` (`NKBodyMapShapes` table app-muscle-key → (side, shape-name), `NKBodyHeat`, `NKBodyMap` view with `Views: auto|front|back|both`, `NKBodyMark` single-muscle mark); `Vilagos/VKMuscleMark.swift`.
- Used by: `Edzes/EdzesRoom.swift`, `EdzesBlokk.swift`, `Edzes/Mezociklus/MezoHomeParts.swift`, `Edzes/Kereso/{FinderRow,FinderDetail}.swift`, `Edzes/NapiMozgas/NapiMozgasPage.swift`, `Edzes/WorkoutCeremonyDetails.swift`, `EdzesTerv/WeekReviewDeck.swift`, `EdzesTerv/MuscleCard.swift`, `EdzesMuscleBars.swift`. No raster anatomy exists on HEAD. (Muscle keys in the app's own taxonomy: chest-upper/mid/lower, back-wide/mid/lower, traps, shoulder-front/side/rear, biceps-*, triceps-*, quad, ham, glute, calf, core, lats…)

### 3.6 Profile sex / gender field
- Model: `ios/BoopKit/Sources/BoopCore/Testadatok/TestadatokWire.swift:12` `struct TDProfile` → **`var sex: String?`** (`:13`, doc comment "`M` · `F`"); edit struct `TDProfileEdit.sex: String?` (`:70`); decoded leniently (`try? decodeIfPresent`, `:45`). Onboarding: `OnboardingModel.saveProfile(sex: String, …)` (`BoopCore/OnboardingModel.swift:42`), builds `Components.Schemas.BiometricProfileUpsertRequest(sex:…)` (`:45`); `guard … .sex != nil else { step = .profile }` (`:31`).
- **Possible values: `"M"` or `"F"` only (or nil = not set).** OpenAPI `api/openapi.yml` ~29090 (response enum `[M, F]`, nullable) and ~29130 (request `pattern ^(M|F)$`, required with heightCm, birthDate). No "other / prefer not to say" value exists in the contract.
- UI: `Boop/Testadatok/TestadatokSheets.swift:10,14,62,77,131` (sheet "Nem": `male = p?.sex != "F"` ⇒ a nil sex defaults to male in the editor — note), `Testadatok/TDWizard.swift:100`, `TestadatokCards.swift:43`, `Rutin/RutinSteps.swift:459` ("Nem": Nő/Férfi), `Rutin/RutinFoodModel.swift:119`, `Rutin/RutinModel.swift:53` (`profileComplete`). A completeness check requires sex before the server can compute (`TestadatokStore.swift:190`, `TestadatokLogic.swift:17`).
- No `gender` / `biologicalSex` anywhere in Swift. The Graphite branch's `GRBodyChoice.resolve(_, profileSex:)` already tolerates "M"/"F"/"male"/"female"/"férfi"/"nő" and falls back to neutral for nil/unknown (Part 4).

---

## PART 4 — fal.ai generation infrastructure (branch `origin/spike/boop-atlas-ma`; NOT on HEAD)

Root: `docs/superpowers/research/boop-arculat/creative-lab/` (hereafter `CL/`). Workflow docs in `docs/superpowers/research/boop-arculat/`: `16-atlas-graphite-megbizas.md` (owner's brief, verbatim), `17-atlas-graphite-terv.md` (plan, rules, family list), `18-atlas-graphite-atadas.md` (handover; §4 illustrations, §12 where in code). Earlier rounds: `05-nulladik-kor.md` (round 0), `06-elso-kor.md`, `07-design-lab.md`.

Files (non-image): `CL/scripts/{fal.mjs, build-batch.mjs, atlas7-batches.py, atlas7-export.py, atlas7-musclemap.py, atlas7-nev.py, kor2-batches.py, ink-export.py, ink-export-kor2.py, comps.py, motion-frames.py, frames.swift}`, `CL/prompts/{kor-0-*,kor-1-*,kor-2-*,kor-7-{s,f,x1}}.batch.json`, `CL/prompts/library.json`, `CL/manifest/{ledger.json, assets.json, kor-7-assetek.md, kor-7-export.json}`, `CL/optimized/{index.json, index-kor-2.json}`.

### 4.1 The script: `CL/scripts/fal.mjs` (255 lines, Node ESM, no deps)
```
FAL_KEY=… node CL/scripts/fal.mjs plan   <batch.json>                 # NO paid call: prices, totals, "FITS"/"DOES NOT FIT"
FAL_KEY=… node CL/scripts/fal.mjs run    <batch.json> [--only id,id]  # submits jobs, 4 workers in parallel
          node CL/scripts/fal.mjs ledger                              # what is committed (per status and per round), no key needed
FAL_KEY=… node CL/scripts/fal.mjs balance                             # read-only credit balance
```
- **Key:** env var **`FAL_KEY`** only ("never written or printed"); used as `authorization: Key $FAL_KEY`. Missing ⇒ throws `FAL_KEY is not set`. Doc 05 says the key was originally taken from a sibling local project ("AdForge") — it is loaded into the environment by the operator; I did **not** open any key file. The key may not read billing; the balance endpoint (`GET https://rest.alpha.fal.ai/billing/user_balance`) works and is used.
- Endpoints: submit `POST https://queue.fal.run/<endpoint>`; poll `status_url` every 2 s (timeout 6 min image / 15 min video); fetch `response_url`; media `result.images[0]` (or `result.video`); header `x-fal-billable-units`. Price check API `POST https://api.fal.ai/v1/models/pricing/estimate` (advisory; higher of list price and estimate is booked).
- **Batch file format** (`CL/prompts/kor-7-f.batch.json`): `{ "round": "kor-7", "round_cap_usd": 3.0, "jobs": [ { id, kind: image|video, family, concepts[], screens[], purpose, endpoint, unit_price_usd, price_usd, price_source, estimate?: bool, input {…model input…}, out: "raw-generations/kor-7/<id>.jpg", files?: {inputField: relPathOfOwnReferenceImage} } ] }`. Reference images (our own artwork only) are inlined as `data:image/jpeg;base64,…` into the named input field; nothing else is uploaded.
- **Budget gate:** constants `TOTAL_CAP = 9.0` (ceiling) and `TOTAL_TARGET = 8.5`; each batch carries `round_cap_usd`. Before each paid call, atomically under a serial lock: refuse if id already in ledger (`duplicate`), if `committed(round) + job.cost > round_cap_usd` (`round cap`), or `committed(all) + cost > 8.5` (`total cap`); the ledger entry (status `submitted`) is written **before** the call. Statuses `submitted/completed/failed/unknown` all count as committed (nothing retried automatically; `rejected` HTTP 4xx = 0 cost, 5xx = `unknown` counted). Each `run` records `balance_before/after/deducted_usd/booked_usd` in `ledger.balance_checks`. Completed entries get `billed_usd = billable_units × unit_price_usd`.
- Output: writes the downloaded file to `CL/<job.out>` and appends to `CL/manifest/assets.json`.
- Seeds: `input.seed` (int) is passed through and echoed (`result.seed`). Reference images: `files` map (img2img / image-to-video endpoint field names are job-specific; `minimax/h3-max-turbo/image-to-video` used with one).

### 4.2 Models, prices, sizes (as booked in the ledger)
| Endpoint | Unit price | Images in ledger | Input shape |
|---|---|---|---|
| `blackforestlabs/flux-3/klein/text-to-image` ("Klein") | **$0.009** per image at ≤1 MP (list: $0.009 per megapixel; size kept <1.0 MP) | 141 | `{prompt, image_size:{width,height}, num_images:1, seed, enable_prompt_expansion:false, output_format:"jpeg"}`; sizes used: 992×992 (1:1), 1152×864 (4:3), 864×1152 (3:4), 704×1408 (1:2 tall) |
| `blackforestlabs/flux-3.1/fast/text-to-image` ("f31fast") — **the kor-7 production model** | **$0.015** per image (1K) | 80 | `{prompt, resolution:"1k", aspect_ratio:"1:1|4:3|3:4|1:2", seed, output_format:"jpeg"}` |
| `blackforestlabs/flux-3.1/text-to-image` ("f31") | **$0.03** per image (1K) | 6 | same as above |
| `fal-ai/flux-2` | $0.012 | 1 | model trial |
| `minimax/h3-max-turbo/image-to-video` | ≈$0.025/s (4 clips ≈ $0.74 booked, 5 s low-res, image reference) | 4 | motion tests (kor-0/1) |
Output sizes after the model: roughly 540–700 px on the long side for f31fast 1K squares (e.g. 665×700, 536×540; tall plates 704-wide).
Model choice rationale (doc 18 §4): tried three models on the same six drawings, the middle-priced f31fast won on quality.

### 4.3 Ledger (`CL/manifest/ledger.json`)
Format: `{ entries[], summary, balance_checks[], summary_kor1 }`. Entry: `{ id, round, endpoint, kind, cost_usd, price_source, estimate_usd, status, submitted_at, request_id, completed_at, billable_units, unit_price_usd, billed_by_units_usd | billed_usd, (http, note on failure) }`. **232 entries, all `completed`, 0 failed/unknown.**

| Round | Requests | Booked (USD) | Round cap |
|---|---|---|---|
| kor-0 (model trial + first sketches, Graphite/Bioform concept test) | 34 | 0.476 (billed by units 0.458) | 0.50 |
| kor-1 (families + 3 video clips) | 66 | 1.191 (balance deduction matched to the cent) | 1.60 |
| kor-2 (chalk/engraving objects, washes) | 46 | 0.426 | — |
| kor-7 (Atlas Graphite family, 86 images) | 86 | 1.335 | 3.00 |
| **Total booked** | **232** | **≈ $3.43** | ceiling 9.00 / target 8.50 |
Balance checks: account balance went 9.362 → 6.410 across the rounds (consistent with ≈$2.95 real deduction; the video booking is a conservative 0.684 vs 0.6 deducted). Remaining headroom against the script constants: ≈ $5.07 to the $8.50 target (ceiling $9.00) — but a new program must set its own `round_cap_usd`; constants `TOTAL_CAP/TOTAL_TARGET` are hard-coded in `fal.mjs` and are cumulative over **this ledger file**, so a fresh experiment either continues this ledger or changes those constants.

### 4.4 Asset manifest (`CL/manifest/assets.json`, 232 entries)
Entry: `{ id, round, family, concepts[], screens[], purpose, kind, endpoint, prompt, input{…}, seed, request_id, generated_at, cost_usd, billable_units, width, height, file, bytes, references[], reference_fields{}, status: "candidate", licence: 'fal.ai endpoint marked "commercial" in the model registry on the generation date' }`.
`CL/manifest/kor-7-assetek.md` (104 KB, machine-written Hungarian table): per app name → raw file, model, price, seed, size, **full prompt**; sections Objects/living forms, Anatomy pairs, etc. `CL/manifest/kor-7-export.json`: `{ quality: 60, total_bytes: 16 874 356, assets[65]: { name, raw, width, height, bytes_light, bytes_dark, family } }`. `CL/optimized/index.json`/`index-kor-2.json`: ink-* assets `{ name, source (round/jobid), family, use, pixels, bytes, source_bytes }`.

### 4.5 Prompt recipe and the male/female anatomy production (`CL/scripts/atlas7-batches.py`)
- Commands: `python3 atlas7-batches.py style` (5 subjects × 3 models test → `prompts/kor-7-s.batch.json`), `… family <klein|f31fast|f31>` (whole family → `kor-7-f.batch.json`), `… fix <model> id[:seed],id… [n]` (re-rolls → `kor-7-x<n>.batch.json`, ids get `-x<n>` suffix). Then `fal.mjs plan` → `run`.
- Prompt = **MASTER style sentence** (verbatim owner brief: "Contemporary scientific atlas illustration, extremely refined graphite engraving, intricate fine-line cross-hatching … restrained deep forest green and ocean blue pigment … no text, no labels, no border, no UI elements, no photorealism … Visually consistent with an entire family …") + ` Subject: <desc>. ` + pigment rule (`touch` / `none` = strictly monochrome / `flow`) + `Composition: <comp>, on a perfectly flat, plain, uniform off-white background that fills the whole frame edge to edge, with a generous even margin on every side, nothing cropped, no cast shadow, no ground line, no vignette.` (flat ground is what the cut-out step needs). **No product, person name or health data ever goes into a prompt** (brief rule).
- Seeds: objects from 7201 upward (+1 each), anatomy pairs share one seed per plate so M and F are the same pose/composition (7391 for the "-2" second takes of the 4 full-body plates), style test 7101+, re-rolls 76xx.
- **Anatomy, male + female:** `FIGURE` template "a medical anatomy atlas plate of the superficial muscles of an adult {sex} human figure, {extent}, {view} view, {pose}; muscle groups clearly delineated by engraved contour lines and fine hatching; natural, healthy, average adult {sex} proportions, neither a bodybuilder nor an idealised body; the head is a simple neutral form with no facial features and no hair; no genital detail (a smooth neutral pelvis as in a classical ecorche study)[female: , the chest drawn as in medical muscle atlases: the pectoral muscle with a simple modest breast contour, no nipples]; clinical, dignified, non-sexualised". The dict `ANATOMY` (11 plates: full-front, full-back, upper-front, upper-back, shoulder-back, chest-torso, arm, lower, thigh-glute, composition (side profile), monitor) each generated for `("male","m"),("female","f")` as ids `a7-anat-<plate>-m` / `-f` (+ `-2` second takes for full-front/back, `-x1` re-rolls). Brief §5 (doc 16) mandates male/female pairs with same perspective, scale, style, detail, composition slot; female a fully independent plate (not a modified male); organs (heart, lungs, brain …) common; "no bodybuilder/sexualised".
- Result: 22 anatomy plates (11 × m/f) + 4 silhouette masks.

### 4.6 Post-processing (`CL/scripts/atlas7-export.py`; Pillow only + macOS `sips`)
`python3 atlas7-export.py [--quality 60] [--scale 1.0] [--only name,name]` reads `raw-generations/kor-7/<raw>.jpg` and writes `ios/BoopKit/Sources/BoopDesign/Resources/Grafit/gr-<name>.heic` (light) and `gr-<name>-d.heic` (dark) + `manifest/kor-7-export.json` + contact sheets. Per image: paper colour = median of a 24 px border; ink density from linear luminance with a soft knee (grain vanishes); paper un-mixed to read true pixel colour; **hue decides pigment weight** (green 70–165° → forest/jade, blue 195–260° → ocean/sky, 165–195° blend, else graphite) ⇒ **alpha cut-out of the ink on transparent background**; light = graphite `#202725` → forest `#145A42`/ocean `#216A83`; **dark "chalk" recolour** = chalk `#ECEFEA` → jade `#74CDA3`/sky `#74BAD9` with alpha d^1.15 ×0.92 (a recolour of the same drawing, not a negative); crop to ink (3 % margin), LANCZOS resize (big set 700 px: dumbbell nautilus moon kettlebell shoe bowl heart lungs muscle bust ginkgo-sprig sunrise sun sun-cloud; others ~540), HEIC via `sips -s format heic -s formatOptions 60`. Anatomy pairs share one canvas; the four full-body plates share centre line + baseline; cut plates fade (`CUT`: chest-torso 0.74, upper-front 0.80). `atlas7-musclemap.py` derives 4 silhouette masks (`gr-anat-full-{front,back}-{m,f}-mask.heic`) and the overlay check sheet — region polygons for muscles are hand-authored per plate in Swift (`GRMuscleRegions`), the generator never draws data.
Earlier rounds (kor-1/kor-2): `ink-export.py`, `ink-export-kor2.py` (alpha ink cut-outs `ink-*`), `kor2-batches.py` ("eng"/"line"/"hyb" engraving, "chalk" dark variants, "wash" backgrounds).

### 4.7 Typed asset resolver in Swift (on the branch)
`ios/BoopKit/Sources/BoopDesign/Grafit/GRArt.swift`: `GRArtStore.image(name, dark:)` (`gr-<name>[-d].heic` lookup in `Bundle.module`, decode once with `preparingForDisplay`, cache; dark falls back to light), `GRArt("<name>")` SwiftUI view (decorative, `accessibilityHidden`, picks dark by `colorScheme`), **`GRAnatomy`** enum (`fullBodyFront "full-front"`, `fullBodyBack`, `upperBodyFront`, `upperBodyBack`, `shoulderBack`, `chestTorso`, `arm`, `lowerBody "lower"`, `thighGlute`, `composition`, `monitor`) with `.asset(_ variant: GRBodyVariant) -> String?` (female → `anat-<raw>-f`, male → `-m`, **neutral → nil** for figure plates, or a common organ/muscle study for shoulderBack/chestTorso/arm/thighGlute→`muscle`, monitor→`heart`); `GRBodyVariant { female, male, neutral }`; **`GRBodyChoice { auto, female, male, neutral }`** (storage key `atlas.bodyFigure`, Hungarian labels "A profilom szerint / Női / Férfi / Semleges") with `resolve(choice, profileSex:)` (accepts "female/f/woman/no/nő", "male/m/man/ferfi/férfi", else neutral; rule: display only, never reaches calculations/server, never inferred from name/photo/behaviour); `EnvironmentValues.grBody`. Muscle map: `Grafit/GRMuscleMap.swift` (regions clipped to the plate's alpha, load tinted). Other kit: `GRTokens, GRKit, GRInstruments, GRCharts`; earlier look `BoopDesign/Atlasz/AT*.swift` (12 files; `ATInk`, `ATPlate`, `ATScenery`, …).

### 4.8 Which old-round assets exist as files on the branch (reusable)
- `ios/BoopKit/Sources/BoopDesign/Resources/Grafit/`: **134 HEIC, 16.9 MB** = 65 drawings × (light + `-d` dark) + 4 `…-mask.heic`. Names (65): general `nautilus armillary bust ginkgo ginkgo-sprig sunrise sun sun-cloud moon flow-morning flow-day flow-evening fern feather`; food `bowl glass cup capsules wine pomegranate`; training/sport `dumbbell kettlebell shoe volleyball basketball football tennis bicycle goggles boot rings stopwatch whistle`; health/organs `heart brain lungs muscle knee stomach scale thermometer stethoscope handaxe`; **anatomy pairs ×2 sexes = 22** `anat-{full-front,full-back,upper-front,upper-back,shoulder-back,chest-torso,arm,lower,thigh-glute,composition,monitor}-{m,f}`; masks `anat-full-{front,back}-{m,f}-mask`. Style: engraved graphite + forest/ocean touches, transparent, light + chalk-dark.
- `ios/BoopKit/Sources/BoopDesign/Resources/Atlasz/`: **75 HEIC, 7.7 MB** (the earlier "ink" look): `ink-bioform(-2), ink-brayer, ink-celebration(-2,-rise), ink-contour(-core), ink-empty, ink-eng-{back,bowl,compass,dumbbell,evening,fern,heart,loupe,moon,shoe,spyglass,stones,sunrise,terrain,volleyball}(-chalk), ink-food-{bowl,seeds,three}, ink-force-{arc,arc-2,burst,smear,tall}, ink-halftone, ink-mesh, ink-offline, ink-origin(-2), ink-ring(-2), ink-rub, ink-sleep-{crescent,drift,strata,tall}, ink-sport-{laps,ridge,route,wind}, ink-state-{balanced,calm,charged}, ink-still-{horizon,rings,tall,wave}, ink-trace, ink-wash-{bands,bloom,ridge,ring,sweep}, ink-week-{piles,rings}, tex-paper` — abstract/engraving/wash forms; `-chalk` = dark variants.
- Raw generations (JPG, source for re-export) under `CL/raw-generations/`: kor-0 33, kor-1 63, kor-2 46, kor-7 86 (≈228 files); `CL/optimized/kor-2/` 43 HEIC; contact sheets/previews/motion mp4 (kor-1: origin, ignition, completion clips).
- Everything is in the **Graphite engraving + forest/ocean** register; reuse for Tengerszem only if the new look accepts that style (otherwise generate a new consistent family; the pipeline in 4.1–4.6 is reusable as-is with a new MASTER sentence). The anatomy plates are the part with no HEAD equivalent (HEAD has only a unisex vector body map, 3.5).

### 4.9 Recipe for a NEW consistent family with male/female variants (derived from the above)
1. Write a new `MASTER` style sentence + `PIG` pigment rules + `GROUND` (flat plain ground for cut-out); keep "no text/labels/UI", no product/person/health data in prompts.
2. Copy `atlas7-batches.py` → new round id (e.g. `kor-8`), set `ROUND`/`CAP`, objects table, `ANATOMY` table (one seed per plate shared by `-m`/`-f`); `python3 … family f31fast` → `prompts/kor-8-f.batch.json` (price 0.015 each ⇒ 22 anatomy + N objects).
3. `FAL_KEY=… node fal.mjs plan prompts/kor-8-f.batch.json` (must print FITS) → `run` (optionally `--only`); re-roll weak ones with `… fix f31fast id:seed`.
4. Adapt `atlas7-export.py` colours (GRAPHITE/CHALK/FOREST/OCEAN/JADE/SKY, `BIGSET`, `ANAT` raw map, `CUT`) → `.heic` light + `-d` dark, shared canvas for pairs; add resolver (`GRAnatomy`-style enum + `GRBodyChoice` default `auto` from `TDProfile.sex` "M"/"F", neutral fallback).
5. Budget reality: 86 images ≈ $1.34 at $0.015; the whole old programme ≈ $3.43.

---

## Open questions / flagged uncertainties
- No endpoint exposes which Atlas switches are on (Vision/narration off by default); the client must probe (404). Confirm with the Intelligence owner whether a capability endpoint is planned.
- HEAD has no `atlas` field in chat wire/cache; adding it is allowed only as optional (cache compat). Two sibling branches (`feat/boop-chat-tobbi`, `spike/boop-atlas-ma`) already touch `ChatAction*.swift`, `Ma/`, `Naplo/`, `EdzesFul/`, `Test/`, `Shell/` — merge risk for a redesign of the same pages.
- `TDProfile.sex` offers only M/F (no neutral); a sex-neutral figure must be a UI choice (`GRBodyChoice.neutral`), not a profile value.
- Legacy `Nap/` surfaces (`ObservationStack`, `ProposalCards`, `MaWall`) are unreferenced from the four-tab Ma; confirm before reusing as the Discoveries/observations pattern.
- Kor-7 prices are the ledger's `pricing API 2026-12-12` values; re-check with `plan` (estimate API) before spending.
