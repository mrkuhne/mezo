# Boop Étel — stable, fast, accurate AI meal logging — Implementation Plan

> **For agentic workers:** inline `superpowers:executing-plans` (repo rule, CLAUDE.md); steps use `- [ ]`. One session,
> one bd issue `mezo-r36n9.303`, run to the end after the plan OK (munkamenet §After the plan OK).

**Goal:** a meal capture never fails on a slow answer, is analysed in the background, and matches the owner's pantry
consistently, starting from his habits.

**Architecture:** stage 1 = one catalog-free LLM call that only *recognizes* (strict schema, downscaled photo, measured
reasoning effort); stage 2 = deterministic matching over his pantry/recipes (learned aliases → `PantryMatcher`
shortlist → habit weight → confidence + alternatives); amounts from what he said, else his median, else the estimate.
Wrapped in a server-side job (`meal_draft_job`) the phone submits and polls; ready → APNs push + in-app drawer +
local notification from the background window.

**Tech Stack:** Spring Boot / JPA / Liquibase / Spring AI OpenAI (backend), OpenAPI contract-first, SwiftUI +
swift-openapi-generator (Boop), `UserNotifications`, APNs token auth (HTTP/2, ES256 JWT).

**Spec:** `docs/superpowers/specs/2026-12-08-boop-etel-ai-naplozas-design.md` · spike `spike/boop-etel-ai-naplozas`
(`ios/Boop/Etel/EtelJobSpike.swift`, screenshots `docs/superpowers/specs/assets/2026-12-08-etel-ai/`).

## Global Constraints

- Live app = `ios/Boop` + `ios/BoopKit`; never edit `ios/Rpg*`.
- meal never imports companion (ArchUnit); LLM only through `MealDraftLlm`; layer subpackages
  `controller/service/repository/entity`.
- Worker threads bind the owner, `LlmCallContext("meal_draft", op, …)` and the budget gate themselves.
- Macros of a matched line come from the pantry/recipe row, never from the model.
- Copy (Hungarian, no emoji, never "Mezo"): toast „Köszi, elküldtem — szólok, ha kész.”; slow „A szerver most lassú —
  elküldtem, szólok, ha kész.”; offline „Nincs net — a telefonon van, elküldöm, amint lesz.”; drawer „Kész a
  naplózás — megnézed?” [Megnézem] [Később]; notification title „Kész a(z) <slot> naplózása”, body
  „<n> tétel, <kcal> kcal. Megnézed?”; uncertain pill „Nem vagyok biztos · koppints”; swap head „MELYIK VOLT?”,
  footer „Amit választasz, megjegyzem — legközelebb ezzel kezdek.”
- Ship criteria (replay): server p95 ≤ 12 s; same-photo pantry consistency ≥ 90 %; agreement with saved meals ≥ old.
- Personal data (photos, meals, replay output) stays in the scratchpad; never committed.
- Gates per merge: focused ITs + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`; `xcodebuild test`
  BoopKit + Boop for iOS; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0/0.

## Review Focus

1. **Text-only capture** („2 tojás, 1 szelet kenyér”) — same job flow, stated amounts win; test in Task 4 + Task 11.
2. **App killed mid-analysis, reopened hours later** — ready job still offered once, never twice after save/drop
   (`consume`); test in Task 7 + Task 12.
3. **Duplicate submit** (outbox retry after a lost 202) — one job per `clientRef`; test in Task 7.
4. **Empty pantry / nothing recognized** — draft with estimate lines or „Nem ismertem fel semmit”; no crash; test in
   Task 5.
5. **Push not delivered / not permitted** — job still ready, drawer on return; test in Task 9 (sender failure never
   fails the job) + Task 12.

---

## S1 — The new pipeline (server only; the installed app benefits at once)

### Task 1: Recognition call (catalog-free, strict, downscaled)

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/meal/service/MealRecognition.java` (prompt + parse)
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/meal/service/MealImageDownscaler.java`
- Create: `backend/src/main/resources/llm-schema/meal_draft.json`; register in `companion/llm/LlmResponseSchemas.java`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/meal/service/MealRecognitionTest.java`, `MealImageDownscalerTest.java`

**Interfaces — Produces:**
- `record RecognizedItem(String name, List<String> searchTerms, BigDecimal amount, String unit, AmountSource amountSource, BigDecimal kcal, BigDecimal proteinG, BigDecimal carbsG, BigDecimal fatG, BigDecimal fiberG, BigDecimal sugarG, BigDecimal saltG, BigDecimal saturatedFatG)`; `enum AmountSource { STATED, ESTIMATED }`
- `record Recognition(String slot, String title, String note, List<RecognizedItem> items)`
- `MealRecognition.systemPrompt(): String` (no catalog), `MealRecognition.parse(String json): Recognition`
- `MealImageDownscaler.downscale(byte[] jpegOrHeic, int maxLongSide = 1024): byte[]` (JPEG out)

- [ ] Test `parse_readsStatedAndEstimated`: JSON with `"amountSource":"stated"` → `STATED`; missing searchTerms → empty list.
- [ ] Test `systemPrompt_hasNoCatalog`: prompt contains neither `CATALOG` nor `RECIPES`; contains the saturatedFat rule kept from today's prompt.
- [ ] Test `downscale_capsLongSide`: 3000×2000 input → long side 1024; small input unchanged size.
- [ ] Run → FAIL; implement (ImageIO; schema strict, `searchTerms` 0–4 strings); run → PASS.
- [ ] Commit `feat(meal): catalog-free recognition call with strict schema (mezo-r36n9.303)`.

### Task 2: Learned aliases

**Files:**
- Create: Liquibase `backend/src/main/resources/db/changelog/1.0.0/script/202612081200_mezo-r36n9.303_create_food_alias.sql` (+ `1.0.0_master.yml`)
- Create: `meal/entity/FoodAliasEntity.java`, `meal/repository/FoodAliasRepository.java`, `meal/service/FoodAliasService.java`
- Modify: meal create path (`MealService` save) + `api/feature/meal/meal.yml` meal-line request: optional `saidName` (string ≤ 120)
- Test: `meal/service/FoodAliasServiceIT.java`

**Interfaces — Produces:**
- table `food_alias(id, created_by, said_key text, pantry_item_id uuid null, recipe_id uuid null, uses int, last_used_at timestamptz, created_at, is_deleted)`, unique `(created_by, said_key, pantry_item_id, recipe_id)` where not deleted
- `FoodAliasService.saidKey(String said): String` (accent-free, lower, pack size stripped — reuse `PantryNameIndex` normalization)
- `FoodAliasService.learn(UUID owner, String saidName, UUID pantryItemId, UUID recipeId)` (upsert, `uses+1`)
- `FoodAliasService.lookup(UUID owner, String saidName): List<AliasHit(UUID pantryItemId, UUID recipeId, int uses, Instant lastUsedAt)>` sorted by uses desc

- [ ] IT `learn_thenLookup_countsUses`: learn("alma"→Idared) twice → lookup("Alma ") = one hit uses 2.
- [ ] IT `mealSave_withSaidName_learnsAlias`: POST meal with a pantry line `saidName:"kenyér"` → alias row exists.
- [ ] Run → FAIL; implement; run → PASS (`-Dmezo.test.use-testcontainers=true`).
- [ ] Commit `feat(meal): learned food aliases from saved drafts (mezo-r36n9.303)`.

### Task 3: Deterministic matcher with habits and confidence

**Files:**
- Create: `meal/service/MealLineMatcher.java` (pure), `meal/service/MealHabits.java` (reads `MealItemRepository`)
- Test: `meal/service/MealLineMatcherTest.java`

**Interfaces:**
- Consumes: `PantryMatcher.of(rows, shelfIds).shortlist(said, limit)`, `FoodAliasService.lookup`, `RecognizedItem`
- Produces: `record HabitStat(int logs, Instant lastLoggedAt, int logsInSlot)`;
  `MealHabits.forOwner(UUID owner, String slot): Map<UUID, HabitStat>` (pantry + recipe ids, last 90 days);
  `record MatchOption(UUID pantryItemId, UUID recipeId, String name, double score, HabitStat habit)`;
  `enum Confidence { HIGH, LOW, NONE }`;
  `record MatchResult(MatchOption pick, Confidence confidence, List<MatchOption> alternatives)`;
  `MealLineMatcher.match(RecognizedItem item, List<AliasHit> aliases, List<PantryMatcher.Candidate> shortlist, Map<UUID, HabitStat> habits, List<RecipeRef> recipes): MatchResult`

Rules (decided here): alias with `uses ≥ 2` and ≥ 2× the runner-up → pick, HIGH. Otherwise score = lexical
(`PantryMatcher` score over `name` ∪ `searchTerms`, best of) + 0.25·min(1, logs/10) + 0.10 if `logsInSlot>0`; HIGH when
top − second ≥ 0.20 and top ≥ 0.6; LOW when top ≥ 0.35 (pick top, alternatives = next ≤ 2 + the estimate option);
NONE below → estimate line. Constants live as named fields so §5 tuning changes one place.

- [ ] Tests from the measured failure shapes: `generic_alma_picksHabitualIdared` (HIGH), `kenyer_twoBreads_isLowWithAlternatives`
  (pick = more logged; 3 alternatives incl. estimate), `alias_beatsLexical`, `brandWordFromPackaging_matchesPaldy`
  (searchTerms ["protein müzli","Paldy"]), `nothingClose_isNone`.
- [ ] Run → FAIL; implement; run → PASS.
- [ ] Commit `feat(meal): deterministic pantry matching with habits and confidence (mezo-r36n9.303)`.

### Task 4: Amount prior

**Files:** Create `meal/service/MealAmountPrior.java`; Test `MealAmountPriorTest.java`

**Interfaces — Produces:** `enum AmountBasis { STATED, USUAL, ESTIMATED }`;
`MealAmountPrior.resolve(RecognizedItem item, List<BigDecimal> pastAmountsInItemUnit): ResolvedAmount(BigDecimal amount, String unit, AmountBasis basis)`
(STATED wins; ≥ 3 past → median, USUAL; else model estimate converted with existing `toBasisAmount`, ESTIMATED).

- [ ] Tests `stated_wins_over_usual`, `three_logs_gives_median`, `two_logs_falls_back_to_estimate`.
- [ ] Run → FAIL; implement (+ `MealItemRepository.pastAmounts(owner, pantryItemId, limit 20)`); run → PASS.
- [ ] Commit `feat(meal): amounts start from what he said, else his usual (mezo-r36n9.303)`.

### Task 5: Wire the pipeline into the draft + contract

**Files:**
- Modify: `meal/service/MealAiDraftService.java` (replace catalog prompt + `mapLine` path with Tasks 1–4; keep unit reconciliation, `ensureItem` auto-add, id validation; drop the catalog from `buildSystemPrompt`)
- Modify: `api/feature/meal/meal.yml` `MealAiDraftItem`: add `saidName` (string), `amountBasis` (`stated|usual|estimated`), `alternatives` (array ≤ 3 of `{pantryItemId?, recipeId?, name, amount, unit, kcal, proteinG, carbsG, fatG, per, basisUnit, timesLogged}`); `confidence` values stay, LOW ⇒ `needsReview=true`
- Modify: `application.yml` openai `request-timeouts."[meal_draft]": 45s`; `reasoning-effort.features."[meal_draft]"` = value from Task 6 (start `low`)
- Test: update `MealAiDraftApiIT`, `MealAiDraftServiceIT`, `MealAiDraftSwitchOffApiIT`, `MealAiLlmUnavailableApiIT`; add `draft_emptyPantry_givesEstimates`, `draft_nothingRecognized_givesEmptyItems`, `draft_uncertainLine_carriesAlternatives`

- [ ] Update/add ITs → FAIL; implement; run → PASS; `ArchitectureTest` green.
- [ ] Commit `feat(meal): recognize-then-match draft pipeline (mezo-r36n9.303)`.

### Task 6: Replay measurement → set effort → ship S1

**Files:** Create `backend/src/test/java/io/mrkuhne/mezo/feature/meal/replay/MealDraftReplayRunner.java`
(`@EnabledIfSystemProperty(named="mezo.replay.dir")`, real OpenAI key from env; never runs in CI)

- [ ] Export from prod to the scratchpad only: the last 30 days' `meal_draft` inputs (text + photo bytes via `stored_image`) and the saved meal lines (read-only SELECTs).
- [ ] Run old prompt vs new pipeline at effort `none|low|medium`, photos ×5 reruns; write CSV + summary to the scratchpad: p50/p95 latency, consistency, agreement, cost.
- [ ] Pick the cheapest effort meeting the ship criteria; set it in `application.yml`; tune Task 3 thresholds if agreement < old; summary numbers (no personal data) into the bd issue.
- [ ] Gates → `git pull --rebase` → `--no-ff` merge to main → push → watch `deploy` green and pod tag = release → prod check: next real `meal_draft` latency in `llm_log_history`.
- [ ] Release row `_kiadasok.json` (merge sha), `_jegyek.json` row, ÁLLAPOT.

## S2 — Background jobs + push (server)

### Task 7: Draft jobs

**Files:** Liquibase `…_create_meal_draft_job.sql`; `meal/entity/MealDraftJobEntity.java`, `meal/repository/MealDraftJobRepository.java`,
`meal/service/MealDraftJobService.java`, `meal/service/MealDraftJobRetentionJob.java`; Test `MealDraftJobServiceIT.java`

**Interfaces — Produces:**
- table `meal_draft_job(id, created_by, client_ref uuid, status text check in (pending,ready,failed,consumed), meal_date date, input_text text, photo_id uuid → stored_image, draft jsonb, error_code text, created_at, finished_at, is_deleted)`, unique `(created_by, client_ref)`
- `MealDraftJobService.submit(UUID owner, UUID clientRef, LocalDate date, String text, byte[] photo, String mime): MealDraftJob` (idempotent: existing clientRef → same job)
- `get(UUID owner, UUID id)`, `listReady(UUID owner)`, `consume(UUID owner, UUID id)`
- worker: `applicationTaskExecutor`, binds owner + `LlmCallContext("meal_draft", photo?"photo":"text")`, runs Task 5's pipeline, stores `MealAiDraftResponse` JSON, `ready|failed(error_code)`; publishes `MealDraftReady(UUID owner, UUID jobId, String slot, int items, int kcal)`
- retention: daily, deletes jobs older than 7 days

- [ ] ITs `submit_twiceSameClientRef_oneJob`, `worker_ready_storesDraft`, `worker_llmDown_failedWithCode`, `consume_hidesFromReady`, `retention_drops8DayOld`.
- [ ] FAIL → implement → PASS. Commit `feat(meal): background draft jobs (mezo-r36n9.303)`.

### Task 8: Job API

**Files:** `api/feature/meal/meal.yml` (+ merge): `POST /api/meal/ai-draft-jobs` (multipart date, text?, photo?, clientRef) → 202 `MealDraftJob{id,status,createdAt,draft?,errorCode?}`;
`GET /api/meal/ai-draft-jobs/{id}`; `GET /api/meal/ai-draft-jobs?status=ready`; `POST /api/meal/ai-draft-jobs/{id}/consume` → 204.
`meal/controller/MealDraftJobController.java` (switch-gated like `MealAiDraftController`). Test `MealDraftJobApiIT.java` (202, 404 other owner, ready list, consume).

- [ ] FAIL → implement → PASS; codemap. Commit `feat(api): meal draft job endpoints (mezo-r36n9.303)`.

### Task 9: APNs sender + ready push

**Files:** `notification/service/ApnsSender.java` (JWT ES256 from `.p8`, cached 50 min; `java.net.http` HTTP/2 to
`api.push.apple.com` / `api.sandbox.push.apple.com`), `notification/config/ApnsProperties.java`
(`mezo.apns.{enabled,key-id,team-id,topic=io.mrkuhne.boop,environment,key-pem}` from env/secret),
`meal/service/MealDraftReadyNotifier.java` port + `notification/...MealDraftReadyPushAdapter.java` listening to
`MealDraftReady`; payload `{aps:{alert:{title,body},sound:"default"}, jobId}`. Test `ApnsSenderTest` (JWT header/claims,
request path `/3/device/<token>`, `apns-topic`, `apns-push-type: alert`) with a stub `HttpClient`;
`MealDraftReadyPushIT` (sender throws → job stays ready).

- [ ] FAIL → implement → PASS. Commit `feat(notification): APNs sender, draft-ready push (mezo-r36n9.303)`.
- [ ] Gates → merge → push → deploy green → `kubectl` secret `mezo-apns` from the owner's key (see permissions) → `mezo.apns.enabled=true` → one test push to his device token.

## S3 — The app

### Task 10: Slow is not offline

**Files:** `ios/BoopKit/Sources/BoopCore/APIClient.swift` (`enum NetworkFailure { offline, slow }`, `networkFailure(_:) -> NetworkFailure?`: `.timedOut` → slow, connection/DNS codes → offline); `Etel/FoodModels.swift` `FoodFetchError.slow`; messages in `Boop/Etel/*` that switch on `.offline` get the slow copy. Test `BoopKit/Tests/.../NetworkFailureTests.swift`.

- [ ] Tests `timedOut_isSlow`, `notConnected_isOffline`, `cannotFindHost_isOffline`. FAIL → implement → PASS. Commit.

### Task 11: Job client + outbox submit/poll

**Files:** `BoopCore/Etel/FoodClient.swift` (`submitDraftJob(clientRef:date:text:photo:) async throws -> DraftJob`, `draftJob(id:)`, `readyDraftJobs()`, `consumeDraftJob(id:)`); `BoopCore/Etel/FoodOutbox.swift` `MealDraftSender` → submit then poll (1.5 s, then 3 s, max 60 s; on timeout leaves the job pending for on-return); `BoopAPI/openapi-generator-config.yaml` + `ios/scripts/sync-openapi.sh`. Tests in `BoopKit/Tests/.../MealDraftSenderTests.swift`: `submit_thenReady_writesReadyFile`, `lost202_retrySameClientRef`, `slowPoll_staysPendingNoOfflineError`, `textOnly_capture_goesThroughJob`.

- [ ] FAIL → implement → PASS. Commit.

### Task 12: Kaja page card, drawer, background notification, on-return, push tap

**Files:** `ios/Boop/Kaja/KajaJobCards.swift` (from the spike: Elemzi / Kész / Nem sikerült + the offline-queued cards, on `KajaPage` under the hero), `ios/Boop/Kaja/KajaReadyDrawer.swift`, `ios/Boop/Etel/MealJobWatcher.swift` (`@Observable`; foreground poll; `scenePhase` background → `beginBackgroundTask` ≤ 25 s poll → local notification; active → `readyDraftJobs()` → drawer once per job), `App/BoopAppDelegate.swift` notification tap (`jobId`) → open composer at draft; `Composer.swift` toast on submit + dismiss.
Delete `ios/Boop/Etel/EtelJobSpike.swift` and its hook.

- [ ] Unit tests (BoopTests) `watcher_readyInForeground_showsDrawerOnce`, `watcher_onReturn_offersReadyNotConsumed`, `watcher_consumedJob_neverOffered`.
- [ ] Simulator check of every spike state, smallest iPhone, largest Dynamic Type, VoiceOver labels, reduced motion (still progress line). Commit.

### Task 13: Uncertain line + swap + learning

**Files:** `Boop/Etel/Composer.swift` line view: LOW line → `EtelPill(.warn)` „Nem vagyok biztos · koppints” → `Boop/Etel/DraftSwapSheet.swift` (alternatives + „becslés”, times logged); USUAL basis → pill „nálad szokásos <amount>”; save sends `saidName` per line; `BoopCore` model fields (`alternatives`, `amountBasis`, `saidName`). Tests: `DraftSwapTests.swap_replacesLineKeepsSaidName`, `save_sendsSaidName`.

- [ ] FAIL → implement → PASS; simulator walk of review + swap. Commit.
- [ ] Gates (`xcodebuild test` BoopKit + Boop) → merge → push → install on the phone (`ios/README.md`) → live walk: photo capture, leave app (notification), return (drawer), swap, save; next draft picks the swapped item.

### Task 14: Docs, handbook, close

- [ ] `docs/features/fuel.md` (AI draft + jobs contract, matching, aliases), `docs/features/boop-ios.md` (B4 write path), `docs/features/_platform-notifications.md` (APNs sender exists), dated milestone, feature-index row; Boop handbook page under `docs/boop-handbook/` Étel; `_funkciok.json`, `_dontesek.json` (three owner decisions), `_kiadasok.json`.
- [ ] File a follow-up bd issue to retire the synchronous `POST /api/meal/ai-draft` once the new app is the only client.
- [ ] `gen-codemap`, `lint-docs` 0/0; Notion once via `boop-notion-sync`; `check-beads-backup --fix`; push; `bd close mezo-r36n9.303`; delete simulator `Boop · mezo-r36n9.303`; Hungarian report.

## Kész, ha…

- [ ] Replay: p95 ≤ 12 s, consistency ≥ 90 %, agreement ≥ old — numbers in the issue; production `llm_log_history` after deploy confirms latency.
- [ ] No „Nincs net” while the net works: timeout path shows the slow copy (test + simulator).
- [ ] Photo, text and both go through a job; sheet closes with the toast; card Elemzi → Kész; drawer in app; local notification when backgrounded; push when the app is gone; drawer on return; each tap opens the filled composer; a consumed job never comes back.
- [ ] Offline-queued captures are visible on the Kaja page.
- [ ] Uncertain line: mark + ≤ 3 alternatives + becslés; a swap is remembered and the next draft picks it.
- [ ] Stated amount wins; frequent items start from his median (pill shows it).
- [ ] UX bar: largest Dynamic Type, VoiceOver labels on drawer/card/swap, reduced motion, smallest iPhone; no emoji / „Mezo”.
- [ ] Gates green; docs + handbook + Notion; merged, deployed (pod tag = release), installed on the phone and walked through.

## Amire most adsz engedélyt

1. **Három beolvasztás a fő ágba és két szerverfrissítés** (S1 után, S2 után), majd **telepítés a telefonodra** (S3 után).
2. **Két új adattábla az éles adatbázisban** (megjegyzett elnevezések, háttér-elemzések) — a szokásos frissítő mechanizmussal, a meglévő adatokhoz nem nyúl. Visszaállítás: a táblák eldobhatók, más nem függ tőlük.
3. **Mérés a valódi régi ételeiddel:** a fotóidat és ételeidet csak olvasom, és csak ezen a gépen dolgozom fel (nem kerülnek a kódba). Kb. 600 MI-hívás, **kb. 2–4 dollár** egyszeri költség.
4. **Az értesítési kulcs elhelyezése a szerveren** (egy titkos beállítás az éles rendszerben), miután te létrehoztad.

**Amit neked kell megcsinálnod (kb. 5 perc, amikor S2-höz érek, szólok):** az Apple fejlesztői oldalán
Certificates, Identifiers & Profiles → Keys → „+” → név: „Boop push”, pipa: Apple Push Notifications service →
Continue → Register → **Download** (egy `.p8` fájl), és küldd el a fájl helyét + a mellette látszó **Key ID**-t.
A telefon telepítéskor legyen feloldva.

**Kockázat, amit előre jelzek:** ha a telefonon lévő app még nem a fizetős Apple-fiókkal van aláírva, a szerveroldali
értesítés nem érkezik meg. Ilyenkor a háttérből küldött értesítés és a visszatéréskori jelzés akkor is működik, a
szerveres értesítést pedig a fizetős fiók beállításával (meglévő jegy) kapcsoljuk be.
