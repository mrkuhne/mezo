# Boop Étel — stable, fast, accurate AI meal logging

Date: 2026-12-08 · Issue: `mezo-r36n9.303` (epic `mezo-r36n9`) · Status: **draft, waiting for the owner's spec OK**

## Összefoglaló (a tulajdonosnak)

Ma többször „Nincs net” üzenet jött ételnaplózáskor, pedig volt net: a fotós felismerés 15–43 másodpercig tartott,
az app 20 másodperc után feladta. Közben a kamrás párosítás gyakran tévedett (65 javaslatból 42-t javítani kellett,
ugyanarra a fotóra más-más választ adott). Az új megoldás:

1. **Háttérben elemez.** Beküldöd (fotóval vagy anélkül) → „Köszi, elküldtem, szólok, ha kész” → a naplózó lap
   eltűnik → ha kész: felugró lap „Kész a naplózás — megnézed?” → *Megnézem* → visszajön a naplózó lap kitöltve →
   *Mehet*. Ha közben kiléptél: értesítés a telefonon, és visszatéréskor is felugrik.
2. **Az MI csak felismer, a párosítás kiszámítható.** Az MI megmondja, mi van a képen és mennyi; a kamrádból a szerver
   választ, a szokásaid alapján. Ahol nem biztos, jelöli, és egy koppintással 2–3 másikra cserélheted. A cseréidből
   tanul („nálad az alma = Idared alma”).
3. **Az adag a szokásodból indul**, hacsak nem mondod meg; ritka ételnél a fotóból becsül.
4. **Gyors**: célként 12 másodperc alatt a legtöbb elemzés, és mérésekkel bizonyítjuk, hogy a párosítás jobb lett.

Owner decisions (2026-12-08): uncertain match → *okos tipp + csere*; app left before ready → *értesítés is +
visszatéréskor jelez*; default amount → *szokásod + amit mondasz*.

## Problem (evidence)

- Phone transport (`ios/BoopKit/Sources/BoopCore/APIClient.swift:19-25`): 20 s request / 40 s resource limit;
  `isNetworkFailure` maps every `URLError` (incl. `.timedOut`) to `.offline` → "Nincs net".
- `llm_log_history` `meal_draft/photo` on `gpt-5.6-luna`: n=36, avg 25.5 s, max 43 s (Gemini Flash before: avg
  14.5 s, max 25 s). Cause: OpenAI cheap tier runs at `reasoning-effort chat: high` for every caller, set "by default
  rather than by evidence"; 1000–2800 reasoning tokens per photo. The 17k-token prompt is ~100 % cached.
- Matching: `ai_draft_outcome` 23 accepted / 42 edited. The single call sees the whole 340-row catalog and must pick
  ids: the same photo drafted 16× matched the owner's rye bread 3/16, his turkey ham 1/16, his butter 1/16; generic
  names (alma, granola, protein müzli, vanília fehérje) not mapped to his own items unless typed; amounts edited
  most of the time.

## Prior art (researcher)

- Recognize → retrieve → confirm is the norm: MyFitnessPal Meal Scan (Passio recognizer, then DB link, alternatives
  shown before save); SnappyMeal (arXiv 2511.03907: retrieval of candidates into a Flash-class prompt; 20.7 % of logs
  edited). Open-KNEAD / DietGlance: hybrid retrieval + LLM over a small candidate set, auditable item → food mapping.
- OpenAI Structured Outputs (strict JSON schema, enums) stop invented ids; latency guide: lower reasoning effort for
  extraction, cache the stable prefix, fewer output tokens.
- Portions: chat follow-ups did not improve accuracy (SnappyMeal ablation); the user's own typical amount is the
  stronger prior (inference, standard recommender practice).
- Async on iOS: submit → dismiss → server job → poll on foreground + notification when ready; pending row in the day.

## Codebase terrain (investigator)

- Draft today: `backend/.../meal/service/MealAiDraftService.java:142` (one `@Transactional` call across the LLM, full
  catalog in `buildSystemPrompt` `:197`, `mapLine` `:254`, `matchByNameOrEstimate` `:291` via `PantryNameIndex`,
  unit reconciliation `toBasisAmount` `:310`); port `MealDraftLlm` + `companion/llm/MealDraftLlmAdapter`;
  contract `api/feature/meal/meal.yml:60` (`draftMealFromAi`).
- Matching assets: `pantry/service/PantryMatcher.java` (deterministic Hungarian prefix shortlist, used by
  `RecipeCookedService:115` as *shortlist → AI pick → owner confirm*); `GET /api/fuel/usuals`;
  `MealItemRepository` recent-id queries (`:87`, `:94`).
- Effort/timeout levers: `LlmModelRouter.reasoningEffortFor` `:79` (per-feature map), `requestTimeoutFor` `:96`.
- Async precedent: recipe prose (executor + pending flag + iOS `RecipeProsePoll`); no job table exists.
- iOS scaffold: `BoopCore/Etel/FoodOutbox.swift` `MealDraftSender` already drafts later and writes `ready-<id>.json`;
  `Boop/Etel/PendingMeals.swift` shows queued/ready cards; `Composer.swift` stages `working/draft/queued`.
- Push: `PUT /api/devices/apns` registration exists, **no sender**; `Boop-Paid.entitlements` has `aps-environment`;
  follow-up `mezo-r36n9.19` (paid team, APNs on device) is open. Local notifications exist (`WallNotifier`).
- Traps: ArchUnit layers / no meal→companion edge (ports only); worker threads must bind user + `LlmCallContext`;
  Liquibase changeset in `1.0.0_master.yml`, no bare `?` in jsonb SQL; regenerate CODEMAP; the `ios/Rpg*` tree is a
  stale duplicate — never edit it.

## Design

### 1. Server: recognition (stage 1)

- New prompt without any catalog: the model returns, per food seen or said, `name` (Hungarian), `searchTerms`
  (1–4 synonyms / generic + brand words read from packaging), `amount` + `unit` + `amountSource`
  (`stated` | `estimated`), and its own macro estimate (fallback only). Strict JSON schema (`LlmResponseSchemas`).
- The photo is downscaled on the server to ≤ 1024 px long side before the call.
- `reasoning-effort.features[meal_draft]` and the model are set **from the measurement** (§5), starting at `low`.
- `request-timeouts[meal_draft]` 45 s, one retry.

### 2. Server: matching (stage 2, deterministic)

For each recognized item, over the owner's pantry shelf + catalog rows already on his shelf, and his recipes:
- **Learned aliases first**: table `food_alias(created_by, said_key, pantry_item_id | recipe_id, uses, last_used_at)`.
  Written when a meal saved from a draft keeps or changes a line: the draft line's normalized said-name → the final
  item. An alias with a clear winner picks directly (high confidence).
- **Shortlist** with `PantryMatcher` on `name` + `searchTerms`, then a **habit weight**: how often and how recently he
  logged each candidate (`meal_item` history), boosted for the same meal slot.
- **Confidence**: `high` when the winner leads clearly (score margin threshold, tuned in §5) → picked, no mark;
  `low` → still picks the top one, marks the line `uncertain` and returns up to 3 `alternatives` (other candidates +
  "becslés"). No match → the AI estimate line, as today.
- Macros of a matched line come from the pantry/recipe row (never from the model); unit reconciliation stays
  (`toBasisAmount`).
- An optional small LLM rerank among ≤ 5 candidates is **not** built unless §5 shows the deterministic pick misses.

### 3. Server: amounts

`amountSource=stated` wins. Otherwise, a matched item with ≥ 3 past logs starts at the **median of his past amounts**
(in that item's unit). Otherwise the model's estimate.

### 4. Server: async draft jobs + notifications

- Table `meal_draft_job(id, created_by, client_ref unique per owner, status pending|ready|failed|consumed,
  meal_date, input_text, photo_id → stored_image, draft jsonb, error_code, created_at, finished_at)`; 7-day retention.
- `POST /api/meal/ai-draft-jobs` (multipart date/text/photo/clientRef) → `202 {jobId, status}`; idempotent on
  `clientRef`. `GET /api/meal/ai-draft-jobs/{id}`; `GET /api/meal/ai-draft-jobs?status=ready` (on-return list);
  `POST .../{id}/consume` when he saved or dropped it.
- Worker on the application executor binds the owner, `LlmCallContext("meal_draft", …)` and the budget gate; the draft
  keeps its `draftId` so `ai_draft_outcome` keeps working.
- On `ready`: **APNs push** "Kész a naplózás — megnézed?" to his registered devices (new sender: token-based `.p8`
  auth, key + team id + key id as a Kubernetes secret; production/sandbox environment by build). Failure to push never
  fails the job.
- The old synchronous `POST /api/meal/ai-draft` stays (now on the new pipeline, so the currently installed app gets
  faster at once) and is retired after the new app is on the phone.

### 5. Measurement (gate before the switch)

Offline replay of the last 30 days of real drafts (photos from `stored_image`, texts from `llm_log_history`) through
old and new pipelines, results kept local (personal data never committed):
- pantry agreement with what he finally saved, consistency over 5 reruns of the same photo, latency p50/p95,
  reasoning tokens, cost;
- effort `none/low/medium` for stage 1.
Ship criteria: p95 ≤ 12 s server time, consistency ≥ 90 % same pantry pick, agreement with saved meals ≥ old.

### 6. iOS (Boop)

- Every capture (photo, text, both) goes to a job through the existing outbox path (`MealDraftSender` → submit + poll
  instead of one long request). The sheet closes with a toast „Köszi, elküldtem — szólok, ha kész.”
- Étel page: the pending card shows *Elemzi…* / *Kész — megnézed?* / *Nem sikerült — újra*.
- **Ready while in the app**: a bottom drawer „Kész a naplózás — megnézed?” [*Megnézem*] [*Később*] → *Megnézem* opens
  the composer at the draft stage; *Mehet* saves as today.
- **Left the app**: a background task keeps polling up to ~25 s and posts a local notification when ready; beyond that
  the server push arrives. Tapping either opens the draft. **On return** the app fetches ready jobs and shows the drawer.
- Review: an `uncertain` line carries a small mark; a tap opens 2–3 alternatives + „becslés”; the choice is saved and
  feeds `food_alias`.
- Errors: `.timedOut` is no longer "offline": „A szerver most lassú — elküldtem, szólok, ha kész.” vs real offline
  „Nincs net — a telefonon van, elküldöm, amint lesz.”
- Never emoji, never "Mezo"; VoiceOver labels; Dynamic Type; reduced motion for the drawer.

### Not in scope

Barcode flow (already deterministic), recipe import, chat follow-up questions, other APNs uses (reminders, Boop
messages) beyond the sender itself, the stale `ios/Rpg*` tree.

## Slices

1. **S1 — Pipeline + measurement (server only, invisible):** stage 1 + 2 + amounts + aliases behind the existing
   sync endpoint; replay measurement; effort/model set from it. Ships the speed and matching gain to the installed app.
2. **S2 — Jobs + push (server):** job table + API + worker + APNs sender (needs the owner's `.p8` key).
3. **S3 — iOS async flow:** submit/poll, toast, drawer, background local notification, on-return, uncertain swap,
   timeout message. Simulator spike first (owner OK), then build, install, live check.

## Kész, ha… (draft — final list goes into the plan)

- p95 server time of a photo draft ≤ 12 s in the replay and on production after deploy (`llm_log_history`).
- Replay: same-photo consistency ≥ 90 %, agreement with saved meals ≥ old pipeline; numbers in the issue.
- A capture never shows „Nincs net” while the net works (timeout path tested).
- Submit → sheet closes → drawer when ready (in app), local notification (backgrounded), push (app killed), drawer on
  return; tapping each opens the filled composer.
- Uncertain line: mark + 2–3 alternatives; a swap is remembered and the next draft picks it.
- Stated amount wins; frequent items start from his median.
- Gates: backend focused ITs + `ArchitectureTest` (Testcontainers), `xcodebuild test` BoopKit + Boop,
  `gen-codemap`, `lint-docs` 0/0; docs `fuel.md`, `boop-ios.md`, handbook page, milestone; Notion once at the end.
- Shipped: merged, deployed, version live, app installed and walked through.
