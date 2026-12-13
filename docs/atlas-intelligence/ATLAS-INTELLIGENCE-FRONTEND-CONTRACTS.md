# Atlas Intelligence — frontend contracts (handover for the iOS UI session)

Audience: the client developer who builds the Generative UI, Living Interface, Adaptive Dashboard, Digital Twin and
the other Atlas surfaces. The backend never dictates a look: every state below is semantic (a word, an id, a number),
and the Graphite & Living Forms design system decides colour, type, layout and motion.

## 1. Purpose, status, how to use this document

**Status (2026-12-13).**
- All Atlas backend work lives on branch `feat/atlas-intelligence` only. It is **not merged to main, not deployed**. No production endpoint answers these paths yet.
- **No iOS code, no assets and no design have been written** for any of it. Nothing here has been integrated by a client.
- Everything was verified against the committed contracts and fixtures, not against a live model (see §7).

**Sources of truth, in order of authority**
1. `api/openapi.yml` (merged) and the fragments `api/feature/atlas/atlas-{common,blocks,view,living,twin,discovery,agent,vision,review}.yml` (interaction and review share `atlas-review.yml`; experiment shares `atlas-discovery.yml`). Generate clients from these.
2. `api/fixtures/atlas/**` — synthetic JSON that the backend tests deserialise strictly into the generated types. Use them as mock responses; they cannot drift from the contract.
3. `docs/atlas-intelligence/contracts/*.md` — the per-capability notes this document condenses.
4. `api/feature/companion/companion.yml` — `MessageResponse.atlas` (optional typed answer on a chat message).

**How to use it.** Read §2 once (wire rules and shared types). Then build per capability from §3 — each section is
self-contained: endpoints, types, fixtures, the six states, compatibility and security rules, and a UX suggestion.
§4 shows how the capabilities chain, §5 lists the feature switches, §6 is the checklist, §7 the limits.

**Auth and errors for every endpoint.** Bearer token of the signed-in owner; no token is 401. Every non-2xx body is a
`SystemMessageList` (code + translated message, language from the account). Another owner's object is always **404,
never 403**. Calendar days are `yyyy-MM-dd`; instants carry an offset.

---

## 2. Global wire rules and common types

### 2.1 Wire rules (architecture §3, atlas-common.yml)
1. **Additive only.** New optional fields, new values, new block types and scene kinds can appear at any time. Ignore unknown fields; never fail on them.
2. **Discriminators are plain strings, never OpenAPI enums, on responses** (`type`, `kind`, `category`, `status`, `verdict`, `executionState`, ...). Request-side values are validated by pattern. Treat an unknown string as the neutral/generic case and show the element's own text.
3. **Every renderable element has an `id` and a plain-text `fallbackText`** (blocks) or equivalent readable text (scene `narrative`, node `label`, reason `text`). If you cannot draw it, show the text.
4. **`schemaVersion` is an integer.** A value higher than the client knows means: render every block's `fallbackText`.
5. **The model emits block *requests*; server code reads the numbers.** Every number in a block comes from the owner's data, formatted (`AtlasValue.formatted`) ready to show. Never recompute or reword numbers client-side.
6. **Uncertainty, provenance and evidence are computed in code, never taken from a model.**
7. Instants have an offset; days are `yyyy-MM-dd`; ids are UUIDs unless stated.

### 2.2 Evidence references — `AtlasEvidenceRef` `{ id, kind, label, entityId?, metric?, from?, to? }`
`id` is a stable string built only by the server (`EvidenceRefs`); the same id means the same thing in a block, a twin
node, a discovery, a dashboard decision and a storyboard scene. Store and compare ids as opaque strings.

| id format | `kind` | meaning |
|---|---|---|
| `metric:<KEY>:<from>..<to>` (KEY upper-case, e.g. `SLEEP_DURATION_H`) | `metric_series` | a day series of one metric over a range (`metric`, `from`, `to` set) |
| `measurement:<kind>:<uuid>` | `measurement` | one measurement record |
| `pattern:<uuid>` | `pattern` | a discovery (discovery id == pattern id) |
| `experiment:<uuid>` | `experiment` | a personal experiment |
| `memory:<uuid>` / `fact:<uuid>` / `person:<uuid>` | `memory` / `fact` / `person` | a stored memory, knowledge fact, person |
| `review:<kind>:<from>..<to>` | `review` | a period review (`week`, `month`, `year`, `custom`) |
| `action:<uuid>` | `action` | a chat action card |
| `import:<uuid>` | `import` | an import proposal |
| `event:<uuid>` | `event` | an atlas event |

`kind` may gain values: show `label` for any you do not know. A block's `evidenceRefs` are ids of entries in the
enclosing `AtlasResponse.evidence` (or the enclosing object's own evidence list). Never rely on list order.

### 2.3 Uncertainty — `AtlasUncertainty` `{ level, reasons[], sampleSize?, coverage?, note? }`
`level`: `low` | `moderate` | `high` | `insufficient` (too little data to say anything; `low` uncertainty = solid).
`reasons` known values: `small_sample`, `low_coverage`, `missing_days`, `noisy_signal`, `single_source`,
`self_reported`, `recent_change`, `confounded`, `model_text`, `outliers`, `not_followed`, `overlapping`. `coverage` is
0..1, `note` is one plain sentence for the owner. Always show the note, not a derived sentence. Show a chip when the
level is not `low` (suggestion; the design system decides).

### 2.4 Provenance — `AtlasProvenance` `{ source, origin?, createdAt, updatedAt?, validUntil?, confirmation, confidence? }`
`source`: `user_stated`, `measured`, `preference`, `computed`, `statistical`, `model_hypothesis`, `user_confirmed`,
`retired`. `confirmation`: `unconfirmed`, `confirmed`, `corrected`, `rejected`. `confidence` (0..1) and `validUntil`
are absent when the store keeps none — never invent them.

### 2.5 Value and delta — `AtlasValue`, `AtlasDelta` (atlas-blocks.yml)
`AtlasValue { value?, unit?, formatted }`: `value` absent when there is no data, `formatted` is then a dash. Show
`formatted`. `AtlasDelta { value?, percent?, formatted, direction (up|down|flat), comparedTo }`.
Gaps stay gaps: a series point without `value` is a day without data and the gap must stay visible.

### 2.6 Response and block — `AtlasResponse`, `AtlasBlock`
`AtlasResponse { responseId, schemaVersion (1), narrative?, blocks[<=12], evidence[], suggestedActions[<=4],
uncertainty?, followUpQuestions[<=4], generatedAt }`. `AtlasBlock { id, type, title?, fallbackText, payload, evidenceRefs[],
uncertainty? }`; `payload` is an open object typed by `type`. `AtlasSuggestedAction { id, kind (chat|card|navigate),
label, message?, actionId?, destination? }` — an offer only: `chat` puts `message` into the composer, `card` points at
an existing action card (still needs the owner's tap on that card's confirm endpoint), `navigate` names a screen.

The 19 block types and their payload schemas (decode leniently; fall back to `fallbackText`):

| `type` | payload schema | notes |
|---|---|---|
| `metric` | `AtlasMetricPayload` | headline `value`, `delta?`, `baseline?`, `standing` (above/within/below/unknown) |
| `metric_group` | `AtlasMetricGroupPayload` | 1..8 `AtlasMetricPayload` |
| `time_series` | `AtlasTimeSeriesPayload` | 1..2 `AtlasSeries`, optional `baseline`, `annotations` |
| `comparison` | `AtlasComparisonPayload` | two `AtlasComparisonSide` (`a`,`b`), `difference?` |
| `distribution` | `AtlasDistributionPayload` | `buckets`, `median?` |
| `timeline` | `AtlasTimelinePayload` | items `{date,time?,kind,title,detail?}` |
| `daily_summary` | `AtlasDailySummaryPayload` | items with `state` good/okay/low/missing, `missing[]` |
| `insight` | `AtlasInsightPayload` | `text`, `basis`: `measured`, `statistical`, `model_text`, `stated` |
| `evidence` | `AtlasEvidencePayload` | an association between two things; `points`, `effect`; never a cause |
| `recommendation` | `AtlasRecommendationPayload` | `text`, `reason?`, `caution?`; never a diagnosis or dose |
| `experiment_result` | `AtlasExperimentResultPayload` | verdict, adherence, per-metric baseline vs during |
| `routine_progress` | `AtlasRoutineProgressPayload` | done/planned days, `streak`, per-day state |
| `workout_summary` | `AtlasWorkoutSummaryPayload` | one session |
| `action_preview` | `AtlasActionPreviewPayload` | shows an existing action card; authorises nothing; `reversible` false => no undo |
| `confirmation` | `AtlasConfirmationPayload` | yes/no on a pending card; tap calls that card's confirm/dismiss |
| `question` | `AtlasQuestionPayload` | `answerKind` free_text/yes_no |
| `choice` | `AtlasChoicePayload` | 2..6 options `{id,label,message}`; choosing sends `message` to the chat |
| `data_table` | `AtlasDataTablePayload` | columns + rows of ready-to-show text |
| `source_list` | `AtlasSourceListPayload` | `{evidenceId,label,detail?}` per source |

Text blocks (`insight`, `recommendation`, `question`, `choice`) exist only in chat answers; the stand-alone view endpoint
refuses them. A block never contains markup or code.

---

## 3. Capabilities

Switch names are in §5. Where a section says "state", it is the client's behaviour, not a server field.

### 3.1 Generative UI — typed answers and views

- **Contract name:** `AtlasView` (tag `AtlasView`, `atlas-view.yml`; chat field `MessageResponse.atlas`).
- **Schema version:** `AtlasResponse.schemaVersion = 1`; adds no new block type beyond the 19 above.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| chat: `MessageResponse.atlas` (optional) | — | the typed answer under an assistant message, on the send-message answer and on the message list; stored per answer |
| `POST /api/atlas/views` | `createAtlasView` | `AtlasResponse` from `AtlasViewRequest { blocks: 1..12 × { kind, params } }`, data kinds only |
| `GET /api/atlas/views/kinds` | `listAtlasViewKinds` | the catalog: the 18 view kinds plus the kinds of the other capabilities that are switched on (`discovery`, `experiment_result`, `review_summary`, `twin_node`, `import_preview`); per kind the block type, whether it reads data, and its params |
| `GET /api/atlas/views/metrics` | `listAtlasViewMetrics` | askable metrics `{ key, label, unit, domain, allowed }` (`allowed` = the data-use switch) |

- **Kind → block** (catalog): `metric`→metric; `metric_group`→metric_group (max 6 metrics); `time_series`→time_series (max 2 series, 180 days); `comparison`→comparison; `distribution`→distribution; `relationship`→`evidence`; `timeline`→timeline; `daily_summary`→daily_summary; `routine_progress`; `workout_summary`; `data_table`; `sources`→source_list; `action_preview`/`confirmation` (read the owner's own action card); text kinds `insight`, `recommendation`, `question`, `choice` (chat only). More kinds are served by other capabilities' resolvers (§4.3): `discovery`, `experiment_result`, `review_summary`, `import_preview`, `import_preview_sources`, `twin_node`. They compose through the same engine (the experiment note states `experiment_result` works via `POST /api/atlas/views`), but are **not listed** by `GET /views/kinds`.
- **Fixtures** `api/fixtures/atlas/view/`: `sleep-trend-comparison`, `load-vs-recovery`, `two-training-weeks`, `daily-summary`, `habit-progress`, `action-approval`, `uncertain-incomplete`, `experiment-result`.
- **Loading:** in chat the blocks arrive with the final message (no partial blocks); show the text as it streams and the blocks when the message completes. Stand-alone: skeletons until the POST returns (no model call).
- **Error:** `400 ATLAS_VIEW_TEXT_KIND` (text kind on the stand-alone endpoint) or bean validation (0 or >12 blocks, bad kind pattern); `409 ATLAS_VIEW_UNAVAILABLE` (companion data source off); `404 RESOURCE_NOT_FOUND` (an action card that is not the caller's). Any other refusal (unknown metric, bad period, text with an unsourced number, causal/dose/diagnosis wording, markup) removes that one block and is explained in `narrative`; the other blocks stay.
- **Empty:** no data in the period still returns the block with `uncertainty.level = insufficient`, `sampleSize 0`, value `formatted` a dash. Show `fallbackText`.
- **Permission:** a metric whose data-use domain is off is refused ("ki van kapcsolva"); `GET /metrics` marks it `allowed: false` (hide or grey such metrics in any picker). Owner-scoped reads; 401 without a token.
- **Offline/fallback:** the stored view comes with the message, so a cached message list renders offline. Unknown block `type` or higher `schemaVersion` → `fallbackText`.
- **Compatibility:** additive; new kinds/params may appear; `MessageResponse.atlas` is absent when the turn showed nothing or the view switch is off; the stored view is read leniently.
- **Security:** the model supplies kind and params, never numbers. A text block may contain a number only if it appears in a data block of the same view. Text is guarded against markup/script/data-URLs/code fences, medication/dose/diagnosis terms and causal wording. Action cards are owner-checked; nothing here writes data. The marker `[NÉZET KÉSZ]` never reaches the stored answer.
- **UX suggestion:** draw blocks under the answer text in order, each with its title; uncertainty chip when not `low`; `evidence` blocks carry an "association, not a cause" statement; hide the source list behind a disclosure; for a `choice` block tapping an option sends its `message`; for `action_preview`/`confirmation` call the companion card endpoints (`/api/companion/actions/{actionId}/confirm|undo|dismiss`). Stand-alone: a "show me" sheet posting a few data kinds (for example today's summary).

### 3.2 Living Interface

- **Contract name:** `AtlasLivingState` (tag `AtlasLiving`, `atlas-living.yml`). Deterministic, no model call, nothing stored.
- **Schema version:** `schemaVersion: 1`.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/living-state?date=yyyy-MM-dd` (optional, default today in the owner's zone) | `getAtlasLivingState` | `AtlasLivingState` |

- **Types:** `AtlasLivingState`, `AtlasLivingProgress`, `AtlasLivingNextEvent` + shared `AtlasUncertainty`, `AtlasEvidenceRef`. Fields: `timeOfDay`, `dayPhase`, `recoveryState`, `loadState`, `energyState`, `activityPhase`, `attentionLevel`, `primaryContext`, `visualMood`, `motionIntensity`, `progress`, `nextEvent`, `confidence`, `uncertainty`, `evidenceRefs`, `updatedAt`, `validUntil`.

| field | known values (all plain strings; unknown → neutral) |
|---|---|
| timeOfDay | night, early_morning, morning, midday, afternoon, evening, late_evening |
| dayPhase | rise, day, wind_down (04–10, 10–18, 18–04 by default; configurable) |
| recoveryState | recovered, okay, strained, unknown, learning |
| loadState | light, balanced, heavy, overreaching, unknown |
| energyState | high, steady, low, unknown |
| activityPhase | idle, pre_workout, in_workout, post_workout, rest_day, recovery_mode |
| attentionLevel | none, low, medium, high |
| primaryContext | recovery_mode, workout_soon, workout_running, workout_done, checkin_due, data_missing, rest_day, wind_down, steady |
| visualMood | calm, focused, energised, restorative, alert |
| motionIntensity | still, gentle, lively |

  `visualMood` rule (first match): recovery mode → restorative; attention high → alert; in or before a workout → focused; after a workout → calm; night/late evening/wind-down → restorative; recovered and high energy → energised; strained recovery or overreaching load → restorative; else calm. `motionIntensity`: still in recovery mode and at night; lively in a workout or when mood is energised; else gentle.
- **Fixtures** `api/fixtures/atlas/living/` (living state): `morning-recovered`, `pre-workout`, `rest-day-evening`, `recovery-mode`, `data-missing-low-confidence`. (Dashboard fixtures live in the same folder, §3.3.)
- **Loading:** show the last state you hold; re-read when `validUntil` passes, on app foreground, and after a saved check-in or a finished workout. With no state yet, render the neutral `calm`/`gentle` look.
- **Error:** non-2xx is a `SystemMessageList`; 400 malformed or future date (`VALIDATION_INVALID_VALUE`), 401 no token. On any failure keep the last state, else fall back to the client's own time-of-day rule. No `ATLAS_*` code is used here.
- **Empty:** no empty response. With no data every state is `unknown`, `progress.planned` may be 0 (`share` 0 — nothing to measure), `confidence` low, `uncertainty.level = insufficient`. Do not read `unknown` as bad news.
- **Permission:** a data domain the owner switched off is not used and not counted as missing: recovery off → `recoveryState` unknown; training off → `loadState` unknown, `activityPhase` idle; mood off → check-ins ignored, `energyState` from recovery only.
- **Offline/fallback:** nothing changes by time alone before `validUntil`; offline keep the last state until then, then fall back to the client's three-phase rule and the neutral look.
- **Compatibility:** additive; unknown strings neutral (`unknown`, `steady`, `calm`, `gentle`, `none`); a higher `schemaVersion` is treated as neutral. A past `date` returns the state at the end of that day (`night`, `wind_down`, `idle`, no `nextEvent`).
- **Security:** the signed-in owner's own state; contains no free text from the owner; `nextEvent.title` is a workout label or the word Check-in.
- **UX suggestion:** feed `visualMood` and `motionIntensity` into the design system's mood/motion tokens; `primaryContext` as the reason to surface one contextual affordance; `attentionLevel` as how loudly; soften when `confidence` is below ~0.5; `progress.share` can drive a quiet day-completion indicator. Never show a raw state word.

### 3.3 Adaptive Dashboard

- **Contract name:** `AtlasDashboardDecision`, `AtlasDashboardPreference` (tag `AtlasDashboard`, in `atlas-living.yml`). The server decides which home (Ma) modules show, their order, at most two highlights and one call to action, and explains each choice. No layout code, no model call.
- **Schema version:** `schemaVersion: 1`; `decisionVersion: 1` is the rule-set version.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/dashboard-decision?date=` | `getAtlasDashboardDecision` | `AtlasDashboardDecision` |
| `GET /api/atlas/dashboard-preference` | `getAtlasDashboardPreference` | `AtlasDashboardPreference` |
| `PUT /api/atlas/dashboard-preference` `{ "personalised": true\|false }` | `putAtlasDashboardPreference` | the stored preference (default true) |

- **Types:** `AtlasDashboardDecision` (`decisionId`, `date`, `personalised`, `modules`, `sectionOrder`, `highlightedModules`, `primaryCta`, `suggestedContext`, `urgency`, `rationale`, `evidenceRefs`, `computedAt`, `expiresAt`), `AtlasDashboardModule` `{ id, visible, core, reason? }`, `AtlasDashboardCta { id, kind, label, moduleId?, objectId?, signals? }`, `AtlasDashboardRationale`, `AtlasDashboardPreference`. Module ids (allowlist) and today's client sections: `problem` [problem], `message` [boop], `learning` [tanulas], `day` [napCarousel], `habits` [szokasok], `routine` [rutinCard / rutinScene], `experts` [szakertok], `timeline` [timeline]. Core modules `problem`, `message`, `day`, `timeline` are never hidden. `problem` is always listed: the client skips it if it has nothing to show; the server raises it only when the recovery score carries a warning (rationale code `problem`, whose text is then the sentence to show). Rule codes (`rationale[].code`): `workout_soon`, `checkin_due`, `data_missing`, `routine_milestone`, `new_discovery`, `experiment_closed`, `review_ready`, `rest_day`, `wind_down`, `recovery_mode`, `problem`, `past_day`, `personalisation_off`, `default_order`. CTA kinds: `start_workout`, `open_checkin`, `log_missing` (with `signals`: sleep, meals), `open_discovery`, `open_experiment`, `open_review` (these three carry `objectId`), `open_recovery`. Order: default `problem, message, learning, day, habits, routine, experts, timeline`; recovery mode (calm, `learning` and `experts` hidden) → evening wind-down (routine first) → rest day (recovery first) → default; a past date shows only `problem, message, day, timeline`. CTA priority: safety, workout soon, check-in due, discovery, experiment, review, missing data; `routine_milestone` only highlights.
- **Fixtures** `api/fixtures/atlas/living/`: `default`, `workout-soon`, `new-discovery`, `rest-day`, `past-day`, `personalisation-off`.
- **Loading:** render the fixed default order until the first decision arrives; keep the last decision while a new one loads. Re-read at `expiresAt`, on foreground, and after a saved check-in or a seen event.
- **Error:** 400 future/malformed date, 401. On failure keep the last decision, else the default order.
- **Empty:** a day with nothing to adapt → default order, no highlights, no CTA, rationale `default_order`.
- **Permission:** `personalised: false` (owner opt-out, or a past date) → default order, no highlights, no CTA except the safety one (`open_recovery`).
- **Offline/fallback:** use the last decision until `expiresAt`, then the default order. `decisionId` is a hash of what the decision says: same id means same layout, skip the re-layout.
- **Compatibility:** additive; ignore unknown module ids, CTA kinds and rule codes (never render them); the order of known modules is the server's; never reorder because of a highlight.
- **Security:** per owner; evidence refs point at the owner's own data (`event:`, `metric:`). The CTA offers an action, never performs one; open `objectId` through the normal owner-checked screens.
- **UX suggestion:** animate order changes only at a phase boundary and only when `decisionId` changed; a highlight is a quiet emphasis of the named module; the CTA is one prominent affordance; put `rationale` texts behind a "Why am I seeing this?" disclosure with the opt-out (Settings) beside it.

### 3.4 Digital Twin (incl. data-use switches)

- **Contract name:** `AtlasTwin` (tag `AtlasTwin`, `atlas-twin.yml`) — the owner's transparent view of what Atlas knows and assumes. A read model over existing stores (facts, person facts, people, patterns, experiments, memories, measured baselines, character claims, capacity patterns, settings texts). Never a simulation or validated prediction; every response carries a `disclaimer` that must be shown where the twin is shown. No model call.
- **Schema version:** `schemaVersion: 1`.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/twin?category=&q=&limit=&offset=` (`limit` 1..200 default 50, `q` ≤100) | `listAtlasTwin` | `AtlasTwin`: `summary[]` per category, `nodes[]`, `edges[]`, `total`, `disclaimer` |
| `GET /api/atlas/twin/nodes/{kind}/{id}` | `getAtlasTwinNode` | `AtlasTwinNodeDetail` (node, evidence, usage, history, related) |
| `DELETE /api/atlas/twin/nodes/{kind}/{id}` | `deleteAtlasTwinNode` | 204 |
| `POST /api/atlas/twin/nodes/{kind}/{id}/confirm` | `confirmAtlasTwinNode` | the node as its store now holds it |
| `POST /api/atlas/twin/nodes/{kind}/{id}/reject` (optional `{reason}`) | `rejectAtlasTwinNode` | same |
| `POST /api/atlas/twin/nodes/{kind}/{id}/correct` (`{text}`) | `correctAtlasTwinNode` | same |
| `GET /api/atlas/twin/data-use` | `getAtlasTwinDataUse` | `AtlasTwinDataUse` (domains with `allowed`, `affects`) |
| `PUT /api/atlas/twin/data-use` | `putAtlasTwinDataUse` | all domains with new flags; changes only the named ones |

  `{kind}` is the text before the colon of a node id: `fact`, `pattern`, `memory`, `person`, `experiment`, `metric`, `claim`, `capacity`, `preference`; `{id}` the rest. Node ids are stable and may be stored as references.
- **Types:** `AtlasTwin`, `AtlasTwinCategorySummary`, `AtlasTwinNode`, `AtlasTwinEdge`, `AtlasTwinNodeDetail`, `AtlasTwinEvidenceItem`, `AtlasTwinUsage`, `AtlasTwinHistoryItem`, `AtlasTwinRelated`, `AtlasTwinRejectRequest`, `AtlasTwinCorrectRequest`, `AtlasTwinDataUse`, `AtlasTwinDataUseDomain`, `AtlasTwinDataUseUpdate`; shared `AtlasProvenance`, `AtlasUncertainty`, `AtlasEvidenceRef`.
  - Node required fields: `id, kind, category, label, provenance, evidenceRefs, revocable, allowedActions, sourceStore`; optional `detail, status, retiredReason, confidenceLevel (low|medium|high, only where a store keeps a word), uncertainty, domain, updatedAt`.
  - **Exactly one `category` per node:** `stated_fact`, `measured`, `preference`, `computed`, `hypothesis`, `statistical_observation`, `confirmed_insight`, `retired`. A retired node carries the stored `retiredReason` (never invented).
  - `allowedActions` lists exactly the actions that will succeed; any other answers `409 ATLAS_TWIN_ACTION_UNSUPPORTED`. `revocable` is true when the node can be deleted or rejected. Absent data stays absent (no made-up `confidence`, `coverage`, `validUntil`, `updatedAt`).
  - **Preference classifier:** a fact is `preference` when its text states a taste (hu/en markers like "szereti", "kedveli", "imád", "likes", "prefers", "favourite"); everything else the owner stated is `stated_fact`. Deterministic text-marker matching (`PreferenceClassifier`); person facts of kind preference are preferences too.
  - **Reject reason:** no store keeps a free-text reject reason. `reason` is validated (≤300 chars, else `400 ATLAS_TWIN_TEXT_INVALID`) and passed on only where a store takes one, otherwise dropped. Do not promise the owner it is remembered.
  - **Personal experiments as nodes (read-only):** each experiment of the Atlas experiment store appears as node `experiment:<uuid>` (kind `experiment`, store `atlas_experiment`): running → `hypothesis`; completed → `statistical_observation`; completed with decision `keep` → `confirmed_insight`; aborted, or decision `drop` → `retired` (`retiredReason` `aborted` or `dropped`). Evidence refs point at the experiment and, when it came from a discovery, at `pattern:<uuid>`. Every action on it belongs to the experiment screen (§3.6); do not offer twin edits for it unless `allowedActions` says so.
  - **Data-use domains:** `sleep, recovery, training, nutrition, body, mood, habits, journal, memory, people, documents`; each `{ domain, label, allowed, affects[] }` where `affects` names the Atlas capabilities that read it. A switched-off domain hides its nodes: not listed, not counted, a direct read is 404. The summary says so per category: `withheld: true` + `withheldDomains`. Unknown domain: `400 ATLAS_DATA_USE_DOMAIN_UNKNOWN`, nothing changes (the whole request is rejected).
  - **Known limitation:** the switches reach the twin and the Atlas features built on the core service. They do **not** yet reach the older companion chat-context assembly (deliberately left untouched). Never tell the owner that switching a domain off removes it from every chat answer.
- **Fixtures** `api/fixtures/atlas/twin/`: `twin-overview`, `node-detail-hypothesis`, `node-detail-measured`, `node-detail-retired`, `data-use`, `twin-domain-withheld`. Their text is marked "például" (invented).
- **Loading:** show the last cached overview at once and refresh behind it. A node detail loads on open; evidence and usage may be empty lists while it loads.
- **Error:** 401; `404 ATLAS_TWIN_NODE_NOT_FOUND` (node absent for this owner, or its domain is switched off); `409 ATLAS_TWIN_ACTION_UNSUPPORTED`; 400 for an unknown kind, invalid category/paging, `ATLAS_TWIN_TEXT_INVALID`, `ATLAS_DATA_USE_DOMAIN_UNKNOWN`.
- **Empty:** a new owner gets `nodes: []`, `total: 0` and eight summary entries with count 0. Show what Atlas learns from and invite logging; never show example nodes as if they were his.
- **Permission:** `withheld: true` on a category → say which domain (`withheldDomains`) and link to the data-use settings. A withheld node cannot be opened. Another owner's node: 404.
- **Offline/fallback:** read-only from cache. The four node actions and the data-use change need the network; do not queue them silently, the node may have changed meanwhile.
- **Compatibility:** unknown `category`, `kind`, `origin`, `relation`, `sourceStore` values are shown generically, not crashed on. New categories and fields are additive.
- **Security:** per owner; actions go through the owning feature's service and keep its rules (a forgotten fact is also vetoed so it is not learned again). No model call; no personal values in logs.
- **UX suggestion:** group by category with the summary as tabs; provenance source and confirmation as plain words; uncertainty as a level with its reasons; retired items in a separate quiet list with their reason; offer exactly the actions in `allowedActions`; make the data-use list reachable from the twin header and show the `disclaimer`.

### 3.5 Discoveries

- **Contract name:** `AtlasDiscovery` (tag `AtlasDiscovery`, `atlas-discovery.yml`). A discovery id is the id of the pattern row it reads (`id == patternId`).
- **Schema version:** list/detail have no own version; the typed view inside a detail carries `AtlasResponse.schemaVersion` (1). New fields are optional and added at the end.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/discoveries?status=new\|watching\|confirmed&limit=1..50` | `listAtlasDiscoveries` | `AtlasDiscoveryList` `{ discoveries[] }`, strongest and most certain first |
| `GET /api/atlas/discoveries/{id}` | `getAtlasDiscovery` | `AtlasDiscoveryDetail`: the discovery + a typed view (blocks `insight`, `evidence`, `time_series`) |
| `POST /api/atlas/discoveries/{id}/feedback` | `sendAtlasDiscoveryFeedback` | the discovery; verdict `useful`, `obvious`, `wrong`, `not_now` (+ optional note) |
| `POST /api/atlas/discoveries/{id}/experiment-draft` | `draftAtlasExperimentFromDiscovery` | `AtlasExperimentDraft` (§3.6); 409 `ATLAS_DISCOVERY_NO_TEMPLATE` when no experiment can be offered, also while personal experiments are switched off |

- **Types:** `AtlasDiscovery`, `AtlasDiscoveryVariable`, `AtlasDiscoveryEffect`, `AtlasDiscoverySignificance`, `AtlasDiscoveryConfounder`, `AtlasDiscoveryAlternative`, `AtlasDiscoveryFeedback`, `AtlasDiscoveryLinks`, `AtlasDiscoveryList`, `AtlasDiscoveryDetail`, `AtlasDiscoveryFeedbackRequest`, `AtlasPeriod`; shared `AtlasUncertainty`, `AtlasResponse`, `AtlasEvidenceRef`.
  - `variables[]`: first (`role x`) and second (`role y`); y is read `lagDays` days after x.
  - `effect`: Pearson r for two numeric series (`measure pearson_r`, `intervalLow/High` at `intervalLevel`) or Cliff's delta when x is a yes/no day marker (`cliffs_delta`, no interval). `magnitude`: negligible, small, medium, large.
  - `significance.survivesCorrection` false → show as **exploratory, never as a finding** (`testedTogether` = every pair examined together, including the ones too weak to be listed; `pValue` is the raw value).
  - `uncertainty` is computed by code: a discovery not surviving the correction is at least `high`; a confounded one at least `moderate`. `confounders[].weakens` true when holding it constant shrinks or flips the association. `alternativeExplanations[]` always has ≥1 entry.
  - `statement` is associative by construction ("együtt jár"/"goes with"), never causal. With the narration switch on a model may reword it, accepted only without a causal term and without a number outside the computed fact sheet; otherwise the computed template is shown.
  - `feedback.state` is `none` or the latest verdict; `links.experimentId` points to the newest Atlas experiment testing it; `status`: `new`, `watching`, `confirmed`.
- **Fixtures** `api/fixtures/atlas/discovery/`: `sleep-vs-next-day-energy` (medium, 1-day lag, survives correction), `exploratory-weak` (small, does not survive, high uncertainty), `confounded-by-load`. Each is an `AtlasDiscoveryDetail`; the list is `{ "discoveries": [ ... ] }`. Plus `api/fixtures/atlas/experiment/draft-valid.json` for the draft call.
- **Loading:** the list is one read, no model call: skeleton list. The detail may ask the model for wording once (cached after) and be slower: show the list item's `statement` first and replace it only if the detail differs.
- **Error:** `400 VALIDATION_INVALID_VALUE` (bad `status`, `limit`, `verdict`); 401; `404 ATLAS_DISCOVERY_NOT_FOUND` (unknown, another owner's, forgotten, hidden by the owner's verdict, or no longer computable); `409 ATLAS_DISCOVERY_NO_TEMPLATE` (no safe experiment template for this pair).
- **Empty:** `discoveries: []` is normal (too few days, trivial pairs, domains off, everything waved away). Explain what makes discoveries appear (more logged days); not an error.
- **Permission:** only series whose data domain is allowed are used (sleep, recovery, training, nutrition, body, mood, habits, journal, people); switching one off hides every discovery that reads it on the next call. Days inside a "learning paused" interval are left out of every number.
- **Offline/fallback:** cache list and detail with `updatedAt`. Feedback is a write: queue and send later; safe to repeat (latest verdict wins). Without a cached view render each block's `fallbackText`.
- **Compatibility:** ignore unknown `alternativeExplanations[].code` / `uncertainty.reasons[]` (render `text`/`note`); never derive wording from numbers client-side; any `measure` other than `pearson_r` = "effect size without interval"; the verdict set is closed, a new verdict means a new contract version.
- **Security:** bearer token; 404 for another owner's id. The detail carries paired day values of the owner's own series — do not log or cache outside the app sandbox. The model never sees raw rows. A discovery is an observation, not medical advice: add no causal or treatment wording.
- **UX suggestion:** a statement with its strength as a word, the uncertainty level and note beside it, the number of days behind it, alternative explanations one tap away; the four verdicts as plain choices; the experiment draft as the natural next step for a watched discovery; mark exploratory discoveries distinctly from corrected ones.

### 3.6 Personal Experiments

- **Contract name:** `AtlasExperiment` (tag `AtlasExperiment`, in `atlas-discovery.yml`).
- **Schema version:** no own number; the result view embeds an `AtlasResponse` (`schemaVersion` 1). New fields optional.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `POST /api/atlas/experiments/drafts` | `draftAtlasExperiment` | `AtlasExperimentDraft` — validates and screens a typed draft; stores nothing |
| `POST /api/atlas/experiments/drafts/from-text` | `draftAtlasExperimentFromText` | same, from free text; **needs the model** |
| `POST /api/atlas/experiments` | `startAtlasExperiment` | 201 `AtlasExperiment` |
| `GET /api/atlas/experiments?status=` | `listAtlasExperiments` | `AtlasExperimentList` — the owner's Atlas experiments plus read-only rows of other features |
| `GET /api/atlas/experiments/{id}` | `getAtlasExperiment` | `AtlasExperiment` |
| `PUT /api/atlas/experiments/{id}/observations/{date}` | `putAtlasExperimentObservation` | the day's answer (`followed`, optional note); idempotent |
| `POST /api/atlas/experiments/{id}/abort` | `abortAtlasExperiment` | stops early (optional `reason`) |
| `GET /api/atlas/experiments/{id}/result` | `getAtlasExperimentResult` | `AtlasExperimentResultView` (verdict + typed view) |
| `POST /api/atlas/experiments/{id}/decision` | `decideAtlasExperiment` | `AtlasExperimentDecisionResponse`; `keep`, `drop`, `extend` (+`extraDays`), `repeat` (returns `nextDraft`). `extend` answers 409 `ATLAS_EXPERIMENT_EXTEND_TOO_LONG` when the whole window would pass the safety limit (28 days) |

  Block request `experiment_result { experimentId }` also composes through `POST /api/atlas/views` and chat.
- **Types:** `AtlasExperimentDraftRequest`, `AtlasExperimentTextRequest`, `AtlasExperimentMetricInput`, `AtlasExperimentDraft`, `AtlasExperimentMetric`, `AtlasExperimentReason`, `AtlasExperimentSafety`, `AtlasExperimentOverlap`, `AtlasExperimentBaselinePreview`, `AtlasExperiment`, `AtlasExperimentAdherence`, `AtlasExperimentList`, `AtlasExperimentObservationRequest`, `AtlasExperimentAbortRequest`, `AtlasExperimentDecisionRequest`, `AtlasExperimentDecisionResponse`, `AtlasExperimentResultView`, and the block payload `AtlasExperimentResultPayload`.
  - A draft names one hypothesis, a protocol, 1–4 metrics (exactly one primary) and the expected direction of the primary (`up` or `down`), `plannedDays` (3–90 in the contract; the safety screen refuses more than the configured maximum), `baselineDays`.
  - `status`: `running`, `completed` (derived: running and the window passed), `aborted`. `verdict`: `running`, `supported`, `not_supported`, `no_change`, `inconclusive`, `insufficient_data`, `not_followed`, `aborted` — decided by code from the primary metric (Cliff's delta baseline vs experiment days, mean difference as sign check, adherence, minimum days per side). `supported` and `not_supported` are said only when a rank-sum test also finds the difference unlikely to be chance (p below 0.05); a visible but uncertain difference is `inconclusive`, so expect `inconclusive` often with few days. With the metric's data category switched off the result is `insufficient_data` and shows no values. A verdict is "what happened in your own days", never proof of a cause.
  - A day without an answer counts as not followed; below 70 % followed the verdict is `not_followed`. Outliers are reported (`dataQuality.reasons` holds `outliers` when removing them would change the verdict). Named confounders: days of an open or ended recovery period, overlapping experiments, a big training-load change inside the window.
  - The decision writes back to the discovery it tested through the pattern engine's event path (supported = a confirmation, not supported = a doubt, others neutral; nothing while learning is paused). Starting records the atlas event `experiment_started`; closing (abort or decision) records `experiment_closed` once per experiment.
  - `source` is `atlas` for this feature's experiments (editable); `season`, `council`, `proactive` rows belong to other features: listed with `editable: false`, every write answers `409 ATLAS_EXPERIMENT_READ_ONLY`.
  - The twin also lists these experiments as read-only `experiment:<uuid>` nodes (§3.4), and the review scene `experiment_results` includes personal experiments that **ended inside the period** (§3.9).
- **Fixtures** `api/fixtures/atlas/experiment/`: `draft-valid`, `draft-refused-unsafe` (`AtlasExperimentDraft`); `result-supported`, `result-insufficient-data`, `result-not-followed`, `result-outliers`, `result-aborted` (`AtlasExperimentResultView`). `api/fixtures/atlas/view/experiment-result.json` is the `AtlasResponse` of the supported result.
- **Loading:** draft and start are quick (no model), except `from-text`: show progress and allow cancel. The result is computed on read.
- **Error:** 400 `VALIDATION_INVALID_VALUE` (field named), a date outside the window or in the future, `ATLAS_EXPERIMENT_PARSE_INVALID` (`from-text` answer cannot become a valid draft); 401; `404 ATLAS_EXPERIMENT_NOT_FOUND` (also another owner's), `404 ATLAS_DISCOVERY_NOT_FOUND` (foreign `sourceDiscoveryId`); `409`: `ATLAS_EXPERIMENT_UNSAFE` (a refused draft cannot start; the draft call itself answers 200 with `safety.allowed: false`), `ATLAS_EXPERIMENT_OVERLAP` (acknowledge with `acknowledgeOverlap: true`), `ATLAS_EXPERIMENT_NOT_RUNNING`, `ATLAS_EXPERIMENT_NOT_ENDED`, `ATLAS_EXPERIMENT_ALREADY_DECIDED`, `ATLAS_EXPERIMENT_READ_ONLY`; `503 ATLAS_EXPERIMENT_PARSE_UNAVAILABLE` (`from-text`, no model answered: offer the typed form).
- **Empty:** `experiments: []` before the first start. A draft with a thin or missing baseline answers 200 with `warnings` (`no_baseline_data`, `thin_baseline`, `small_window`) and a `baselinePreview` per metric: let the owner start anyway, but say the result will likely be `insufficient_data`.
- **Permission:** metrics of a switched-off data domain are refused (400); days in a learning-paused interval are left out of baseline and result; another owner's experiment 404.
- **Offline/fallback:** cache list and last result. Daily observations are idempotent (same date overwrites): queue offline and replay; the server enforces the window on replay, so a queued answer for a day outside it is rejected. Render a result from the block's `fallbackText` if its payload type is unknown.
- **Compatibility:** `source`, `status`, `verdict`, `decision`, `reasons[].code` may gain values — render text, treat unknown codes as neutral. Start accepts exactly the draft request shape; do not modify a draft the server marked unsafe. `period.plannedDays` can grow after `extend` (never shrinks).
- **Security:** health rules are server code, not wording: medication changes, long fasting, very low intake, fast weight change, sleep restriction, big training jumps, substance use, training through pain, more load during a recovery period and over-long plans are refused in Hungarian and English. **A client must never offer to bypass `safety.allowed: false`.** `from-text` treats the owner's text as data (fenced, no tools). No medical advice: the safe alternative is a gentler experiment.
- **UX suggestion:** the draft as a plain plan (what changes, how long, what is measured, what is expected) with the safety verdict first; a refused draft explains the reason and offers the safe alternative as the only way forward; during the run one daily yes/no question and the day count; the result leads with the verdict word and the honest data-quality note, then the owner picks keep/drop/extend/repeat. Word it "in your own days this happened", never as a general truth.

### 3.7 Agent plans and the health safety check

- **Contract name:** `AtlasActionPlan` (view and retry) and `AtlasSafetyCheck` (tags `AtlasAgent`, `AtlasSafety`, `atlas-agent.yml`). A plan is an ordinary chat action card: `ChatAction.type = "agent_plan"` (companion contract) whose `payload` is `{ title, steps: [{ index, type, args, dependsOn[], line, impact, reversible, confirmationRequired, safetyReasons? }] }`. The model proposes it with the chat tool `propose_agent_plan` (offered to the chat turn only while the plan card type is enabled, through the typed-answer port). Confirm, undo, dismiss are the card's own companion endpoints; the server runs the steps and keeps a ledger.
- **Schema version:** `schemaVersion: 1` on `AtlasActionPlan`; `AtlasSafetyCheck` is unversioned and additive.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/action-plans/{actionId}` | `getAtlasActionPlan` | `AtlasActionPlan` — the typed view of a plan card; executes nothing |
| `POST /api/atlas/action-plans/{actionId}/retry` | `retryAtlasActionPlan` | re-runs only `failed` and `skipped` steps, each validated and safety-checked again first; 409 (`ATLAS_AGENT_RETRY_NOT_POSSIBLE`) when the card is not executed, already taken back, or its undo window (24 h) has passed |
| `POST /api/atlas/safety/check` `{ actionType, payload }` | `checkAtlasSafety` | `AtlasSafetyCheck { allowed, confirmationRequired, reasons[] }` — runs the guard on a manual entry, writes nothing |
| `POST /api/companion/actions/{actionId}/confirm`, `/undo`, `/dismiss` | (companion) | the card's own lifecycle |

- **Types:** `AtlasActionPlan`, `AtlasActionPlanStep`, `AtlasSafetyCheckRequest`, `AtlasSafetyCheck`, `AtlasSafetyReason { code, kind (blocked|needs_confirmation), message, field? }`.
- **Fixtures** `api/fixtures/atlas/agent/`: `plan-proposed`, `plan-done`, `plan-partial-failure`, `plan-undone`, `safety-check-refused`.
- **Loading:** show the card from the chat message immediately; fetch the typed view when the card opens or after a tap. While confirm is in flight nothing is known per step: show the proposed steps as `pending`.
- **Error:** non-2xx is a `SystemMessageList`. Confirm never fails because one step failed: the card is `done` and the view says `partial` or `failed`; the failed step carries `errorCode` (a message code to translate, e.g. `ATLAS_AGENT_STEP_FAILED`, `ATLAS_AGENT_STEP_SKIPPED`). A plan that no longer fits the world (a step's validation fails at the tap, or the guard now refuses it) comes back `expired` with a reason. Undo: `409 CHAT_ACTION_CHANGED` (a step changed meanwhile) or `409 CHAT_ACTION_UNDO_EXPIRED` (window passed) — read the view afterwards to see which steps were and were not taken back. Plan size: `ATLAS_AGENT_PLAN_STEP_COUNT`; retry refused: `ATLAS_AGENT_RETRY_NOT_POSSIBLE` (not executed, taken back, or past the undo window). A step that a rule refuses at retry stays `failed` with that rule's code; `ATLAS_AGENT_STEP_NEEDS_CONFIRMATION` means it would now need the owner's own yes, so offer a new plan and not another retry. Guard reason codes (`AtlasSafetyReason.code`): `ATLAS_SAFETY_WEIGHT_JUMP`, `_WATER_DAILY_CAP`, `_MEAL_ENERGY_HIGH`, `_DAY_ENERGY_LOW`, `_DAY_ENERGY_HIGH`, `_DURATION_CAP`, `_DOSE_CHANGE`, `_LOAD_DURING_RECOVERY`, `_CUT_PACE`, `_DATE_FUTURE`, `_DATE_TOO_OLD`.
- **Empty:** a plan always has 2–8 steps; there is no empty plan. `safetyReasons` is absent when a step is unremarkable.
- **Permission:** owner-only; a card of another account, a missing card and a card that is not a plan are all 404. No token 401.
- **Offline/fallback:** plan cards are not confirmable offline. Cache the last view; `fallbackText` is the whole plan in one plain sentence, each step has its own `line`. Show unknown `executionState`, `impact`, `reversibility` or step state as plain text (open strings).
- **Compatibility:** discriminators are plain strings: `executionState` (not_started, running, done, partial, failed, undone, partially_undone), step state (pending, done, failed, skipped, undone, undo_refused), `impact` (adds_entry, changes_schedule, changes_plan, changes_state), `reversibility` (reversible, irreversible), reason `kind`. An old client that does not know `agent_plan` shows no card. `confirmationRequired` on a plan is always true; on a step it flags an unusual value the owner must confirm knowingly.
- **Security:** identity from the token only. The plan view never executes anything; retry re-runs only `failed`/`skipped` steps, each under its stored idempotency key, under the card's row lock, so double taps, parallel taps and retries execute each step exactly once. A step can only be a card type the owner's handlers accept; `open_screen`, `rutin` and `agent_plan` itself never are. Every step passes its own validation and the central health guard, which refuses only what would be harmful (an unsafe planned day, a dose change, a too-fast cut, more load during recovery, a record dated in the future) and asks explicit confirmation for unusual records. A model never supplies a number, date or id the handlers did not validate.
- **Prerequisite for any plan card to appear:** the existing action-card switch `mezo.companion.actions.enabled`. Its default in `application.yml` is **false**; the production deployment sets it to true (`k8s/backend/deployment.yaml`, `MEZO_COMPANION_ACTIONS_ENABLED`). `agent_plan` is in `mezo.companion.actions.types`. See §5.
- **UX suggestion:** one confirmation for the whole plan with the ordered step lines; mark a step that needs explicit confirmation and show its reason; say plainly which steps can be taken back and which cannot before the tap; after the tap show each step's state; for `partial` offer a retry of failed steps and keep done ones visible; undo is one action — on 409 explain which steps stayed. `safety/check` can pre-check a manual entry before the owner submits it.

### 3.8 Vision — import proposals and movement analysis

Both are **off by default** and make model calls; with a switch off the endpoints do not exist (404), so ask the feature flags of
the build before showing the entry point.

#### Import proposal
- **Contract name:** `AtlasImportProposal` (tag `AtlasImport`, `atlas-vision.yml`). **Schema version:** `schemaVersion: 1`.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `POST /api/atlas/imports` (multipart `file`, optional `hint`, `note`) | `createAtlasImport` | 201, a persisted proposal; reads the document synchronously |
| `GET /api/atlas/imports?status=` | `listAtlasImports` | `AtlasImportList` |
| `GET /api/atlas/imports/{id}` | `getAtlasImport` | `AtlasImportProposal` |
| `PUT /api/atlas/imports/{id}/fields` (array of `{id, originalValue?, originalUnit?, measuredOn?, include?}`) | `correctAtlasImportFields` | the owner's corrections |
| `POST /api/atlas/imports/{id}/confirm` | `confirmAtlasImport` | `AtlasImportResult` — the **only** call that writes; idempotent |
| `POST /api/atlas/imports/{id}/undo` | `undoAtlasImport` | takes back what confirm wrote, where unchanged |
| `POST /api/atlas/imports/{id}/discard` | `discardAtlasImport` | throws a draft or failed proposal away |
| block kinds `import_preview`, `import_preview_sources` (`{id}`) | — | the fields as `data_table`, the sources as `source_list` |

  Event `import_confirmed` is recorded on confirm (payload `{kind, written}`, no values).
- **Types:** `AtlasImportProposal`, `AtlasImportField`, `AtlasImportFieldPatch`, `AtlasImportSource`, `AtlasImportDuplicate`, `AtlasImportWarning`, `AtlasImportList`, `AtlasImportResult`, `AtlasImportOutcome` (+ `AtlasUncertainty`, `AtlasEvidenceRef`). Kinds: `measurement_table`, `meal_photo`, `nutrition_label`, `recipe`, `sleep_screenshot`, `unsupported`. Statuses: `draft`, `confirmed`, `undone`, `discarded`, `failed`. Every discriminator (`kind`, `status`, `target`, field `key`, `problem`, warning `code`, outcome) is a plain string.
  - **Writable in this version (`field.writable`): only the metric key `weight`** (body weight, written to the weigh-in log in kg). Everything else is **preview-only**: read, normalised, shown, never written (`body_fat_pct`, `resting_hr`, `steps`, `energy_kcal`, `sleep_h`, `waist_cm`, every `other:<label>` key, every `draft:*` key of nutrition label / recipe / sleep screenshot). `meal_photo` produces no fields: warning `use_meal_screen` with `screen: "food"`. Preview-only fields carry warning `preview_only` with `screen` naming the screen to save on.
  - A field is written only when `include && writable && problem == null && measuredOn != null`.
  - Units normalised in code (kg/lb/st/g/oz, cm/in/m/mm, kcal/kJ, ml/l/dl/cl/fl oz, bpm, %, hours/minutes, steps); original value and unit are always kept; unknown unit for a known metric → `problem: unknown_unit`. Dates: ISO, `yyyy.MM.dd.`, `dd.MM.yyyy`, `dd/MM/yyyy`, `MM/dd/yyyy` (only when unambiguous; ambiguous slash dates read day-first, warning `ambiguous_date`), month names hu/en. Future date → `problem: future_date`; undated → `problem: undated`; neither is written until fixed.
  - Confidence is computed by code (parsed table 0.9, model-read 0.6, lowered for out-of-range, inferred unit, ambiguous date). `needsReview` when confidence ≤ 0.6 or a `problem` is set. An owner-edited field has `confidenceSource: owner`, confidence 1.0.
  - Duplicates: same SHA-256 already confirmed → `duplicates[].kind = same_source`, every field `include: false`; a live weigh-in of the same day within 0.1 kg → `duplicateOf` and `include: false`.
  - Accepted files: JPEG, PNG, HEIC, PDF, XLSX, CSV, TXT. **HEIC passes validation but the model provider may not accept it — send JPEG** (iOS converts on pick). Limits: images/scans 5 MB, XLSX/CSV/TXT 10 MB, PDF 20 MB.
- **Fixtures** `api/fixtures/atlas/vision/`: `weight-table-csv-proposal`, `scale-app-screenshot-proposal`, `mixed-units-proposal`, `duplicate-source-proposal`, `lab-report-preview-only`, `confirmed`, `undone-partially`.
- **Loading:** a table is instant, an image takes one model call (seconds): indeterminate progress with the file name; the response is the whole proposal; no polling.
- **Error:** `400` unreadable/empty file (`ATLAS_IMPORT_FILE_EMPTY`), bad hint, unknown field (`ATLAS_IMPORT_FIELD_UNKNOWN`); `403 ATLAS_IMPORT_DATA_USE_OFF`; `404 ATLAS_IMPORT_NOT_FOUND` (foreign or missing); `409` `ATLAS_IMPORT_EXPIRED`, `ATLAS_IMPORT_NOT_EDITABLE`, `ATLAS_IMPORT_NOT_CONFIRMABLE`, `ATLAS_IMPORT_NOTHING_TO_WRITE`, `ATLAS_IMPORT_NOT_UNDOABLE`, `ATLAS_IMPORT_NOT_DISCARDABLE`; `413 ATLAS_IMPORT_FILE_TOO_LARGE`; `415 ATLAS_IMPORT_TYPE_NOT_ALLOWED`; `429` model budget. A document that could not be read is **not** an error: it is a proposal with `status: failed` and a warning (`model_unavailable`, `model_answer_invalid`) — offer "try again" / "discard".
- **Empty:** `status: draft` with `fields: []` and warning `nothing_found` or `unsupported_file`; say so and offer discard; never show an empty confirm button (`importable` is false).
- **Permission:** `403 ATLAS_IMPORT_DATA_USE_OFF` (domain `documents` off): explain and link to the data-use settings (`PUT /api/atlas/twin/data-use`, domain `documents`).
- **Offline/fallback:** nothing is queued: upload needs the network. A loaded proposal stays readable from cache; confirm/undo/ discard need the network and are idempotent, so a retry after a timeout is safe. A draft expires (`expiresAt`, 7 days): `409 ATLAS_IMPORT_EXPIRED` on edit and confirm, `importable: false`.
- **Compatibility:** additive; unknown strings render by their text; `include` and `writable` are separate.
- **Security:** document content is data; the reading call has no tools and its answer schema has no action field. **Nothing is written before the owner's separate authenticated `confirm`**; upload only creates a draft. File bytes are never stored (only SHA-256, name, type, size and read fields). Confirm runs under a row lock and a write ledger (second confirm writes nothing). Known limitation: imported weigh-ins are stored as ordinary manual rows (note "Imported entry"), not marked as imported in the weight table; undo removes a row only if it is still unchanged (a corrected row or one owned by Apple Health is kept and reported `kept_changed`).
- **UX suggestion:** a review list of fields grouped by date; original and normalised value together; mark `needsReview`, `problem` and `duplicateOf`; let the owner edit value, unit, date and toggle `include`; one explicit "write these" action calls confirm and then offers undo using per-field outcomes; explain preview-only fields rather than hiding them.

#### Movement analysis (stills)
- **Contract name:** `AtlasMovementAnalysis` (tag `AtlasMovement`). **Schema version:** `schemaVersion: 1`.
- **Endpoint:** `POST /api/atlas/movement-analyses` · `createAtlasMovementAnalysis` — multipart: `frames` (3–12 JPEG parts, in order), `exercise` (text ≤80 chars), `consent` (must be `true`), optional `frameTimesMs` (comma-separated, strictly increasing, one per frame) and `view` (`front`, `side`, `back`). Returns `AtlasMovementAnalysis`. Stateless: nothing stored.
- **Types:** `AtlasMovementAnalysis`, `AtlasMovementPhase`, `AtlasMovementObservation`.
- **Fixtures:** `api/fixtures/atlas/vision/movement-supported.json`, `movement-unsupported.json`.
- **Loading:** one model call (seconds); progress; no polling.
- **Error:** `400 ATLAS_MOVEMENT_CONSENT_REQUIRED` (field `consent`), `400 ATLAS_MOVEMENT_FRAME_INVALID` (not a JPEG, empty, too big); 401; `403 ATLAS_MOVEMENT_DATA_USE_OFF` (training data use off); `429 ATLAS_MOVEMENT_DAILY_CAP` (5 per owner per day, counted in memory, resets on restart) or the model budget.
- **Empty:** `supported: false` with `unsupportedReasons` (`too_few_frames`, `too_many_frames`, `unknown_exercise`, `frame_times_mismatch`, `frame_times_not_increasing`, `model_unavailable`, `model_answer_invalid`, `no_usable_observation`); a request unsupported by validation makes no model call and does not count against the cap. `limitations` and `disclaimer` are always present.
- **Permission:** explicit `consent=true` per request plus the training data-use switch.
- **Offline/fallback:** not available offline; keep the sampled stills until the call succeeds, then drop them.
- **Compatibility:** `observations[].confidence` is only `low` or `moderate`; `basis` is `visible`; `phases[].frameIndexes` are zero-based indexes into the frames sent; `limitations` always include: stills cannot show speed, load or pain; not a biomechanical measurement; not a medical opinion.
- **Security:** the video never leaves the phone. Frames and exercise name are data (no tools). Code drops every observation that states a joint angle, force, load number, injury, pain or diagnosis term; clamps confidence; discards phase indexes outside the sent frames. Logged without payload.
- **Client sampling the server needs:** 6–8 stills (min 3, max 12) as JPEG, long side about 768 px, each under 2 MB, in order: one just before the movement starts, the lowest/end-range point, the top/lock-out, and 2–3 evenly spaced between. Send `frameTimesMs` when known. Strip location metadata. Show the consent text before the first send; send `consent=true` only after the owner agreed.
- **UX suggestion:** plain statements tied to their phase with limitations and disclaimer beside them; never a score, grade or correction order.

### 3.9 Review storyboard

- **Contract name:** `AtlasReview` (tag `AtlasReview`, `atlas-review.yml`) — a period (week, month, year, custom) told as a short sequence of scenes.
- **Schema version:** `AtlasReviewStoryboard.schemaVersion = 1`; additive only.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/reviews/storyboard?kind=week\|month\|year\|custom&from=&to=` | `getAtlasReviewStoryboard` | `AtlasReviewStoryboard`. week/month/year = the calendar period (week starts Monday) containing `from`; without `from` the last completed one; `custom` needs both dates, 3–366 days; a period starting after today is 400 |
| `POST /api/atlas/reviews/storyboard/refresh` | `refreshAtlasReviewStoryboard` | same query; recomputes and stores again |
| `GET /api/atlas/reviews/periods` | `listAtlasReviewPeriods` | `AtlasReviewPeriodList`: weeks, months and last year with enough days of data, newest first |
| block kind `review_summary` `{ kind, from }` | — | the key-metrics block of that period (chat block composer) |

  Event `review_ready` is recorded once when the storyboard of a completed week/month/year is first built (dedupe key `review:<kind>:<from>..<to>`).
- **Types:** `AtlasReviewStoryboard`, `AtlasReviewScene`, `AtlasReviewDateRange`, `AtlasReviewPeriodList`, `AtlasReviewPeriodOption`. Scene blocks are standard `AtlasBlock` types (metric_group, comparison, time_series, timeline, data_table, insight, recommendation, experiment_result, routine_progress, choice). Scene kinds in order, each present only when the data has something to say: `opening_summary`, `key_metrics`, `significant_events`, `milestones`, `trend_comparison`, `discoveries`, `experiment_results`, `routine_development`, `reflection`, `upcoming_focus`, `next_actions`. Scene `emphasis`: `lead`, `normal`, `quiet`. `narrativeSource`: `computed` or `model` (per scene and storyboard). Storyboard fields also include `periodState`, `comparedWith`, `uncertainty`, `evidence`, `suggestedActions`.
  - The `experiment_results` scene also includes **personal experiments that ended inside the period** (the same numbers the experiment screen shows); its verdict vocabulary includes `not_followed` ("the protocol was followed on too few days, so there is no result").
- **Fixtures** `api/fixtures/atlas/review/`: `week-training-heavy`, `week-rest-and-recovery`, `week-sparse-data`, `month`, `year`, `custom-range`. Real service output over synthetic data; scene sets differ on purpose (a sparse week has only the opening and the next-steps scene, the year adds a moments scene).
- **Loading:** show the period title from the request and a placeholder per expected scene; a completed period is usually served from the stored copy at once, a running period or a first build computes on the call.
- **Error:** 400 `VALIDATION_INVALID_VALUE` (field `kind`, `from` or `to`: unknown kind, custom range outside 3–366 days, period in the future); 401. No `ATLAS_*` code.
- **Empty:** a period without data is still a valid storyboard: `opening_summary` says nothing is recorded, `next_actions` suggests what to log, `uncertainty` is `high`. Never an error screen.
- **Permission:** per owner. A data domain switched off (sleep, recovery, training, nutrition, mood, habits, journal, memory) contributes nothing and `uncertainty.note` names what was left out; days under a learning pause are left out and counted in the note.
- **Offline/fallback:** cache the last storyboard per period (short for a running period; a completed one changes only when logs are added or edited). Every block has `fallbackText`.
- **Compatibility:** additive; new scene kinds, block types and `periodState` values can appear — skip a scene kind you do not know (its `narrative` is still text), never fail. Show `formatted` numbers. Rely only on `opening_summary` first and `next_actions` last.
- **Security:** no endpoint takes another owner's id. Free text from the owner's notes appears only as a quoted `reflection` item. With the narration switch on a model may only reword a scene's narrative, accepted only when numbers/names occur in that scene's facts and the text/causal/drama/medical guards pass; otherwise the computed text stays. No diagnosis, no causal claim.
- **UX suggestion:** a vertical sequence of scenes, one idea each, lead first, quiet last; a period picker from `/periods`; let each scene open an interaction (§3.10, origin `review_scene`); show `narrativeSource: model` as a quiet "reworded" marker if the design wants; never hide the fallback text.

### 3.10 Interaction contexts (cinematic / contextual entry points)

- **Contract name:** `AtlasInteraction` (tag `AtlasInteraction`, in `atlas-review.yml`) — what the owner tapped (a chart, a discovery, a workout, a review scene) and what they want to do with it, turned into a destination, a suggested first message and evidence.
- **Schema version:** `1`; additive only.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `POST /api/atlas/interactions` | `createAtlasInteraction` | `AtlasInteraction` (`interactionId`, `origin`, `intent`, `destination`, `opener`, `contextRefs`, `expiresAt`) |
| `GET /api/atlas/interactions/{interactionId}` | `getAtlasInteraction` | the same |
| chat marker: first user message of a conversation may begin with `[atlas-interaction:<uuid>]` | — | gives the answering turn a short guidance paragraph; unknown/expired/foreign id, or a marker not at the start, is ignored without error. **Strip the marker before showing the message.** |

- **Types:** `AtlasInteractionRequest`, `AtlasInteractionOrigin`, `AtlasInteraction`, `AtlasInteractionDestination`, `AtlasInteractionOpener { title, suggestedMessage, view? }` (`view` = optional deterministic `AtlasResponse`). Origin `surface`: dashboard, chart, discovery, experiment, review, twin, workout, habit, chat. Origin `objectKind`: metric, discovery, experiment, review_scene, twin_node, workout, habit, day, import, action_plan. `intent`: discuss, analyze, compare, explain_source, celebrate, plan_next. Destination `kind`: chat, view, review, experiment, discovery, twin_node. Request fields are validated by pattern; responses use plain strings and may gain values.
  - Object rules: `metric` needs `metric` (a metric key; unknown 404), optional `from`/`to` (default last 14 days); `day` needs `from` (not in the future); `review_scene` needs `sceneId`, `from`, `to` (and `reviewKind`, default custom); `workout`, `habit`, `discovery`, `experiment`, `twin_node` (a knowledge fact, a person or a discovery), `import` (a confirmed import) and `action_plan` need `objectId` of an object the owner has; missing or foreign object is 404.
  - Destination: `explain_source` on a discovery, experiment, twin node or review scene goes to that object's own place; `analyze` or `compare` on a metric, day, workout or habit goes to `view`; everything else opens `chat`. Lives 24 h (`expiresAt`).
- **Fixtures** `api/fixtures/atlas/interaction/`: `chart-to-analysis`, `discovery-to-chat`, `workout-finished-celebrate`, `review-scene-explain`.
- **Loading:** one small read, no model call; show the tapped element pressed and open the destination when the response arrives.
- **Error:** 400 `VALIDATION_INVALID_VALUE` (missing or future date, bad range); `404 ATLAS_INTERACTION_OBJECT_NOT_FOUND` (object missing/foreign, metric unknown, or the object's data category — training, habits, memory, people — is switched off); `404 ATLAS_INTERACTION_NOT_FOUND` (interaction missing, foreign or expired); 401. A failed create falls back to opening a plain chat.
- **Empty:** none; the response always has an opener, a destination and one context reference.
- **Permission:** per owner; a foreign object answers exactly like a missing one.
- **Offline/fallback:** build the suggested message locally from what was tapped and open a plain chat; **do not send the marker** (the interaction does not exist on the server).
- **Compatibility:** additive; unknown destination kinds open chat; unknown intents/surfaces are rejected on request but a client must not fail on unknown values in a response.
- **Security:** request fields are patterns and ids; the object is looked up under the session's owner. The stored title may come from the owner's own text and reaches the model only fenced as untrusted content. The marker is honoured only at the start of the message and only for the owner who created it.
- **UX suggestion:** make any chart point, insight, workout summary or review scene tappable with a small labelled choice of intents; after create, either open the destination or open the chat with `suggestedMessage` prefilled (marker added on send); show `opener.view` above the composer as context when present. Entry points per atlas event: §4.2.

### 3.11 Atlas core — events and inference stats

- **Contract name:** `AtlasCore` (tag `AtlasCore`, `atlas-common.yml`). The semantic event log the client polls, plus an owner-only diagnostic.
- **Schema version:** none (additive); embedded `AtlasResponse` is version 1.
- **Endpoints**

| Method · path | operationId | Returns |
|---|---|---|
| `GET /api/atlas/events?after=&limit=` (`limit` 1..100, default 50) | `listAtlasEvents` | `AtlasEventPage { events[], nextAfter? }`, oldest first; pass `nextAfter` as `after`; omit `after` to read from the beginning |
| `POST /api/atlas/events/{eventId}/seen` | `markAtlasEventSeen` | 204, idempotent; `404 ATLAS_EVENT_NOT_FOUND` for an unknown or another owner's event |
| `GET /api/atlas/inference-stats` | `getAtlasInferenceStats` | `AtlasInferenceStatsView`: per task class counters `{valid, repaired, invalid, unavailable}` + `repairLaps`; in-memory since server start; **owner only (403 for another account)**; a diagnostic, not a UI feature |

- **Types:** `AtlasEvent { id, type, objectKind?, objectId?, occurredAt, payload?, seenAt? }`, `AtlasEventPage`, `AtlasInferenceCounter`, `AtlasInferenceStatsView`. `type` known values: the eight in §4.2; **ignore unknown types**. `payload` is small and holds no personal health values beyond what the type names.
- **Fixtures:** none for events/stats (no files under `api/fixtures/atlas/` for the core) — build mocks from §4.2.
- **Loading:** poll on foreground and after known writes (check-in, workout finish); keep the last cursor.
- **Error:** `400` limit out of range; 401; `ATLAS_EVENT_NOT_FOUND`. Related code: `ATLAS_PREFERENCE_INVALID` (invalid atlas preference).
- **Empty:** an empty page has no `nextAfter`; that is normal.
- **Permission:** per owner only.
- **Offline/fallback:** events are optional hints; the app must work without them (the dashboard decision already folds unseen discovery/experiment/review events into its highlights/CTA).
- **Compatibility:** unknown event types are ignored; `objectKind` values are open strings.
- **Security:** built only by the server; no values beyond the type's payload.
- **UX suggestion:** use events as quiet "something new" cues (badge, a dashboard highlight) and mark them seen when shown.

---

## 4. Cross-feature map

### 4.1 Shared ids
`pattern:<uuid>` is the discovery id (and the id inside twin pattern nodes and experiment evidence); `experiment:<uuid>` ties the
experiment, its twin node, its result block and the review scene; `metric:<KEY>:<from>..<to>` ties blocks, discoveries, dashboard
and storyboard evidence; `review:<kind>:<from>..<to>` is the review and its event key; `action:<uuid>` is the chat action card (a plan
is such a card; also `action_preview`/`confirmation` blocks); `import:<uuid>` is the import proposal. Twin node ids are
`<kind>:<id>` with kinds `fact, pattern, memory, person, experiment, metric, claim, capacity, preference`.

### 4.2 Atlas events (`AtlasEventService`) — who records, who reads

| `type` | recorded by | `objectKind` / objectId | read by (server) | suggested interaction origin · intent |
|---|---|---|---|---|
| `workout_finished` | after-commit listener on a finished workout (`AtlasEventListener`) | `workout` / session id | client poll | `workout`/`workout` · `celebrate` or `analyze` |
| `checkin_saved` | after-commit listener on a saved check-in; one per day (dedupe `checkin_saved:<date>`), payload `{date}` | `check_in` / none | client poll | `dashboard`/`day` · `discuss` (objectId none; pass the date as `from`) |
| `discovery_new` | `DiscoveryService` when a discovery is first listed | `discovery` / pattern id | dashboard signals (unseen), review facts (`discoveries` scene) | `discovery`/`discovery` · `discuss` or `explain_source` |
| `experiment_started` | `ExperimentLifecycleService.start` | `experiment` / experiment id | client poll | `experiment`/`experiment` · `plan_next` |
| `experiment_closed` | `ExperimentLifecycleService` on abort or on decision (one event per experiment, dedupe `experiment_closed:<id>`) | `experiment` / experiment id | dashboard signals (unseen) | `experiment`/`experiment` · `analyze` |
| `review_ready` | `AtlasReviewService` when a completed week/month/year storyboard is first built | `review` / stored storyboard id | dashboard signals (unseen) | `review`/`review_scene` (scene `opening_summary`, period from the payload) · `discuss` |
| `import_confirmed` | `ImportProposalService` on confirm, payload `{kind, written}` | `import` / proposal id | interaction service (validates an `import` origin) | `chat`/`import` · `discuss` |
| `plan_executed` | `AgentPlanExecutor` after a plan ran | `action` / card id | client poll | `chat`/`action_plan` · `discuss` (objectId is the card id) |

### 4.3 Block request kind → resolver → block type(s)
Block requests are the model's (or `POST /api/atlas/views`') way to ask; the server resolver reads the data.

| request kind | resolver class | block type(s) |
|---|---|---|
| `metric`, `metric_group` | `MetricResolver` | metric, metric_group |
| `time_series`, `distribution` | `SeriesResolver` | time_series, distribution |
| `comparison` | `ComparisonResolver` | comparison |
| `relationship` | `RelationshipResolver` | evidence |
| `daily_summary`, `timeline` | `DayResolver` | daily_summary, timeline |
| `routine_progress` | `RoutineResolver` | routine_progress |
| `workout_summary` | `WorkoutResolver` | workout_summary |
| `data_table` | `TableResolver` | data_table |
| `sources` | `SourceResolver` | source_list |
| `action_preview`, `confirmation` | `ActionResolver` | action_preview, confirmation |
| `insight`, `recommendation`, `question`, `choice` | `TextResolver` (chat only) | insight, recommendation, question, choice |
| `discovery` `{id}` | `DiscoveryBlockResolver` (via `DiscoveryViewService`) | insight, evidence, time_series |
| `experiment_result` `{experimentId}` | `ExperimentBlockResolver` | experiment_result |
| `review_summary` `{kind, from}` | `ReviewSummaryBlockResolver` | the key-metrics block of the period (a `metric_group`) |
| `import_preview`, `import_preview_sources` `{id}` | `ImportPreviewResolver` | data_table, source_list |
| `twin_node` `{kind, id}` | `TwinNodeBlockResolver` | one `insight` |

**`twin_node` details.** One `insight` block built from a digital-twin node, in the store's own words, with the node's evidence refs
and uncertainty; no model involved. `basis` comes from provenance: `measured`/`computed` → `measured`; `statistical` → `statistical`;
`model_hypothesis` → `model_text`; everything else (user stated/confirmed, preference, unknown) → **`stated`** (new insight basis
value: the owner said or confirmed it). Refusals (the block is dropped and the reason goes in `narrative`/tool result):
`missing_reference` (no `kind` or `id`), `not_found` (unknown, another owner's, **or its data-use domain is switched off**),
`retired` (a retired node is never shown as current), `no_data` (no label).

### 4.4 The integrated flow: discovery → twin → experiment → result → review
1. A **discovery** appears (`discovery_new` event; `pattern:<uuid>`). The owner reads the detail (§3.5), gives a verdict, or asks for an experiment draft.
2. The same pattern is a **twin** node (`pattern:<uuid>`, category `hypothesis`/`statistical_observation`/`confirmed_insight` depending on its state); `AtlasDiscoveryLinks.twinNodeId` and `experimentId` point across.
3. The draft (`experiment-draft`) is screened by the safety rules; start (`experiment_started`). The experiment now also appears in the twin as read-only `experiment:<uuid>` (running → `hypothesis`); evidence includes `pattern:<uuid>` of the source discovery.
4. The owner answers daily; at the end the **result** (`experiment_result` block, verdict by code) and a decision (keep/drop/extend/repeat) → `experiment_closed`; the decision is written back to the discovery (confirmation or doubt) and changes the twin node (completed → `statistical_observation`; keep → `confirmed_insight`; drop/aborted → `retired`).
5. The **review** of the period containing the end date includes the experiment in the `experiment_results` scene (verdicts including `not_followed`), the new discoveries in the `discoveries` scene; `review_ready` raises a dashboard CTA (`open_review`). Any element can open an **interaction** (§3.10) that lands in chat, a view or the object's own screen.

---

## 5. Feature switches

All are `mezo.feature.<name>.enabled` in `backend/src/main/resources/application.yml`, constants in `FeaturesConfiguration`.
A switch off means the beans and endpoints do not exist (404); response fields stay absent.

| Switch (`mezo.feature.…`) | Default | When off |
|---|---|---|
| `atlas-core` | true | no `GET /api/atlas/events`, `POST …/seen`, `GET /api/atlas/inference-stats`, and the event listener (workout/check-in events are not recorded) |
| `atlas-view` | true | no `/api/atlas/views*`, no typed answers in chat (`MessageResponse.atlas` absent), the view tools and resolvers are gone |
| `atlas-living` | true | no `GET /api/atlas/living-state`; also disables the dashboard (needs this one too) |
| `atlas-dashboard` | true | no dashboard decision/preference (needs `atlas-living` as well) |
| `atlas-interaction` | true | no `/api/atlas/interactions*`; the `[atlas-interaction:…]` marker is ignored |
| `atlas-twin` | true | no `/api/atlas/twin*` (including `data-use`) and no `twin_node` block kind; twin also needs `mezo.feature.companion.enabled` (default true) |
| `atlas-discovery` | true | no `/api/atlas/discoveries*`, no `discovery` block kind; needs `companion` (default true) |
| `atlas-experiment` | true | no `/api/atlas/experiments*`, no `experiment_result` kind, no personal experiments in twin or review; needs `companion` |
| `atlas-agent-plan` | true | plan view/retry and the `propose_agent_plan` tool are gone; also needs `mezo.feature.companion.enabled` and `mezo.companion.actions.enabled` |
| `atlas-safety-guard` | true | no `POST /api/atlas/safety/check`, and the central health guard around action handlers is off |
| `atlas-import` | **false** | no `/api/atlas/imports*`, no `import_preview*` kinds |
| `atlas-movement` | **false** | no `POST /api/atlas/movement-analyses` (the multipart config is off too) |
| `atlas-review` | true | no `/api/atlas/reviews*`, no `review_summary` kind |
| `atlas-narration` | **false** | model wording of discovery statements and review narratives is off: only computed text is returned |

Related, outside the atlas namespace (not Atlas switches, but they decide what the client sees):
- `mezo.feature.companion.enabled` — default true; twin, discovery and experiment controllers require it.
- `mezo.companion.actions.enabled` — **default false** in `application.yml`, set to true by the production deployment (`k8s/backend/deployment.yaml`); with it off no action card (so no `agent_plan` card, no `action_preview`/`confirmation` target) exists. The enabled type list `mezo.companion.actions.types` already contains `agent_plan`.

---

## 6. Integration checklist for the UI session

**Wire / decoding**
- [ ] Generate or hand-write models from `api/openapi.yml`; decode every discriminator as a plain string, never a closed enum.
- [ ] Ignore unknown fields everywhere; skip unknown scene kinds, module ids, CTA kinds, rule codes, event types.
- [ ] Render an unknown block `type`, or any block when `schemaVersion` is higher than known, by its `fallbackText`.
- [ ] Show `formatted` values and server-written `statement`/`note`/`text`; never recompute a number or reword a statement.
- [ ] Keep gaps visible: a series point without `value` is a missing day; a dash is not zero.
- [ ] Dispatch each block on `type`; decode `payload` leniently and fall back to `fallbackText` on any decode error.

**Generative UI (§3.1)**
- [ ] Read `MessageResponse.atlas` from both the send-message answer and the message list; absent = plain message.
- [ ] Draw blocks in order below the answer text; uncertainty chip when `uncertainty.level` is not `low`.
- [ ] `evidence` blocks: show the "association, not a cause" framing; `choice` options send their `message`.
- [ ] `action_preview` / `confirmation`: act only through the companion card endpoints; offer undo only when `reversible` is not false.
- [ ] Respect `allowed: false` from `GET /api/atlas/views/metrics` in any metric picker.

**Living / dashboard (§3.2–3.3)**
- [ ] Keep the last state/decision; refresh at `validUntil`/`expiresAt`, on foreground, after check-in or workout finish.
- [ ] Map `visualMood`, `motionIntensity` to design tokens; unknown values mean the neutral look.
- [ ] Render the default module order until a decision arrives; reorder only at a phase boundary and only if `decisionId` changed.
- [ ] Never hide `problem`-type core modules by client logic; never render an unknown module id.
- [ ] Offer the personalisation opt-out (`PUT /api/atlas/dashboard-preference`) next to the "why am I seeing this" disclosure.

**Twin (§3.4)**
- [ ] Show the `disclaimer` wherever the twin is shown.
- [ ] Offer exactly the actions in `allowedActions`; handle `409 ATLAS_TWIN_ACTION_UNSUPPORTED` gracefully.
- [ ] Do not promise a reject reason is remembered.
- [ ] Show withheld categories with `withheldDomains` and a link to the data-use screen; treat 404 on a node as gone or withheld.
- [ ] Do not queue node actions or data-use changes offline.
- [ ] Do not claim a data-use switch removes data from every chat answer.
- [ ] Treat `experiment:<uuid>` nodes of source `atlas_experiment` as read-only.

**Discoveries and experiments (§3.5–3.6)**
- [ ] Mark `significance.survivesCorrection == false` discoveries as exploratory.
- [ ] Show `alternativeExplanations` one tap away; never add causal wording.
- [ ] Queue discovery feedback offline (idempotent); do not queue other writes except daily observations.
- [ ] Never offer a way around `safety.allowed: false` on a draft.
- [ ] Handle the start flow: `409 ATLAS_EXPERIMENT_OVERLAP` → ask, resend with `acknowledgeOverlap: true`.
- [ ] Show `warnings` (`no_baseline_data`, `thin_baseline`, `small_window`) before start.
- [ ] `from-text`: show progress and cancel; on `503 ATLAS_EXPERIMENT_PARSE_UNAVAILABLE` fall back to the typed form.
- [ ] Present a verdict as "in your own days"; show `not_followed` and `insufficient_data` honestly.

**Agent plans (§3.7)**
- [ ] Do not show a plan card as confirmable offline; show the steps as pending while confirm is in flight.
- [ ] Show each step `line`, which steps are reversible, and `safetyReasons`; mark steps needing explicit confirmation.
- [ ] After confirm, re-read the plan view; for `partial`/`failed` offer retry of failed steps; on undo `409` re-read to explain.
- [ ] Translate step `errorCode` message codes; show unknown state strings as plain text.

**Vision (§3.8)** (only when the build's feature flags enable it)
- [ ] Hide the entry point when the switch is off (the endpoints 404).
- [ ] Send JPEG, not HEIC; respect the size limits; indeterminate progress during upload.
- [ ] Review list: original + normalised value, `needsReview`, `problem`, `duplicateOf`; only `weight` is writable, explain preview-only fields.
- [ ] One explicit confirm; then undo from per-field outcomes; handle `status: failed` as try-again/discard.
- [ ] Movement: show consent text first, `consent=true` only after agreement; sample 6–8 JPEG stills; show `limitations` and `disclaimer`; treat `supported: false` as a normal result.

**Review and interaction (§3.9–3.10)**
- [ ] Render scenes in server order; skip unknown scene kinds; never show an error for an empty period.
- [ ] Use `/api/atlas/reviews/periods` for the picker; keep a short cache for a running period.
- [ ] Create an interaction on tap; open its destination or chat with `suggestedMessage`; strip the `[atlas-interaction:<uuid>]` marker before displaying a message.
- [ ] Offline: build a local suggested message and open a plain chat without the marker.

**Core (§3.11) and states**
- [ ] Poll `GET /api/atlas/events` with the cursor; ignore unknown types; mark seen with `POST …/seen`.
- [ ] Implement loading, error, empty, permission and offline states per section; 401 → sign-in flow; 404 never reveals another owner's object.
- [ ] Never log or cache outside the app sandbox the paired day values of a discovery detail or any health values.
- [ ] Never use emoji or the word "Mezo" in a visible string (project rule); the companion is Boop.

---

## 7. Known limits and what is NOT provided

**Limits a client must know**
- Branch-only: nothing here is on main or deployed; any real-server call needs the branch built and run locally with the switches of §5.
- `atlas-import`, `atlas-movement` and `atlas-narration` default to **false**; the companion action cards default to **off** in `application.yml` (`mezo.companion.actions.enabled: false`) and are on in the production deployment, so a local or test server shows agent plan cards only with that switch on.
- Data-use switches reach the twin and the Atlas features, **not** the older companion chat-context path.
- Twin node reject reasons are not stored by any store.
- Imports write **only `weight`**; imported weigh-ins are not marked as imported in the weight table.
- Movement analysis works on still frames only (no video upload, no speed/load/pain/angle); max 5 analyses per owner per day, counted in memory and reset on server restart. True video input needs a verified video-capable model, server-side decoding, retention and consent work — none exists.
- `GET /api/atlas/views/kinds` lists a capability's kinds only while that capability is switched on; `import_preview_sources` is composable but not listed (it accompanies `import_preview`).
- The inference-stats counters are in-memory and owner-only; they are a diagnostic, not a product surface.
- `HEIC` uploads may be rejected by the model provider; send JPEG.
- Text produced by a model (view text blocks, narration) is guarded in code but is never verified against a real model in this work (see below); computed text is the always-available fallback.

**Explicitly not provided**
- **No iOS/Swift code**, no view models, no networking layer, no generated client.
- **No assets, icons, colours, fonts, layouts or motion specs** — the Graphite & Living Forms design system owns all of it.
- **No verification against a real model.** Backend tests use fakes/synthetic data; live behaviour of wording, extraction and vision (including provider acceptance of image types) is not verified here.
- No production data, no deployment, no migration run against production, no merge to main.
- No fixtures for the core events/inference-stats endpoints and none for the `twin_node` block (see §4.3 for its refusals).
