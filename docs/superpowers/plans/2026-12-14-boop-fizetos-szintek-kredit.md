# Boop paid tiers + Boop credit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the invisible 30 USD/month AI cap with visible tiers (Free / Plus / Pro) and one Boop credit balance:
allowances per tier, credits that buy more, credits earned silently for logging, a header counter that rolls up, and
the smart-model mark in the chat.

**Architecture:** A new backend feature `credit` owns the tier resolution, an append-only credit ledger, monthly
allowance counters and the tier policy; it listens to the logging events (never called by the loggers) and is called
by the AI features as a gate. The 30 USD cap stays as a per-tier fuse. iOS gets a `CreditStore`, the approved counter
in the Ma and Napló heads, Keretem, the unlock sheet and (slice 4) StoreKit 2 purchases verified by the server.
Six slices, each merged and shipped on its own, in order 0 → 5.

**Tech Stack:** Spring Boot 4 / JPA / Liquibase / Spring Events; SwiftUI iOS 26, StoreKit 2; App Store Server Library
(Java) for JWS verification.

**Spec:** `docs/superpowers/specs/2026-12-14-boop-fizetos-szintek-kredit-design.md` (owner OK 2026-12-14 „Igen,
jöhet”), spike `spike/fizetos-szintek` 6c203c270 (owner OK „Jó, jöhet a terv”). Driving issue `mezo-r36n9.458`.
The spike's `ios/Boop/FizetosSpike/*.swift` is the visual reference for every iOS task (counter, glyphs, Keretem,
unlock sheet, tier chooser, Free doors); read it from that branch, never merge it.

## Global Constraints

- Credits are **integer tenths** everywhere (DB, API, Swift): `124` = „12,4”; shown with one decimal and a Hungarian comma.
- Tier policy values (spec §4.1, §4.3, §4.4) live only in `mezo.credit.*` config; the app reads them from the API, nothing is hard-coded on the phone.
- Nothing expires; the monthly grant is capped by the ceiling (`grant = min(grant, max(0, ceiling − balance))`); earned and bought credits always add in full.
- Spending never takes the balance below zero; checked in the same transaction under a per-user row lock.
- Background features never spend credits on their own; a credit is spent only on a user's tap of a priced action.
- Denied = HTTP `402` with body `CreditDenial {reason: ALLOWANCE_USED|NOT_ENOUGH_CREDIT|TIER_REQUIRED, feature, priceTenths, balanceTenths}`; never a silent failure, never a hidden feature.
- The credit package never imports companion/meal/train/biometrics/journal **services**; it may import their event records and read-only repositories. ArchUnit `feature_slices_are_cycle_free` stays green.
- `@Transactional` on methods only (ArchUnit `no_class_level_transactional`); `@Validated` properties, no `@Value`.
- New owned tables go into `support/ResetDatabase.java` in the same change. Liquibase scripts `1.1.0/script/yyyyMMddHHmm_mezo-r36n9.458_<slug>.sql`, registered at the end of `1.1.0_master.yml` with a rollback.
- Visible strings: Hungarian business language (English via the app's existing language switch, the same way the neighbouring Ma strings do it), never emoji, never „Mezo”; no SF Symbols except chevrons/arrows (the glyphs are drawn, as in the spike).
- Privacy: no personal data in config, tests, logs, docs or Notion; test users and amounts are invented.
- `gating-enabled` is **false** until Task 9; while false every gate answers "allowed", nothing is spent, usage is still counted.
- Until Task 12 goes live every account resolves to **Pro** (D6, `mezo.credit.default-tier: PRO`).

## Review Focus

1. **Two taps at once on a priced action** (double tap, retry after a lost response) — exactly one spend; pinned by the idempotency `source_key` on `SPEND` rows (Task 3, `doubleSpendIsOneRow`).
2. **The balance is 0,9 and the price 1,0** — 402 `NOT_ENOUGH_CREDIT`, balance unchanged, no model call (Task 4, `deepenWithoutCreditIsRefusedBeforeTheModel`).
3. **A meal edited three times** — earns once (dedupe by meal id), and a HealthKit night never earns (Task 8, `editDoesNotReEarn`, `wearableSleepDoesNotEarn`).
4. **Gating switched off in production** (the state for weeks) — no 402 anywhere, chat answers exactly as today, counters still move (Task 3, `gatingOffNeverDenies`; Task 4 `gatingOffKeepsTodaysChat`).
5. **Offline phone** — the counter shows the last cached balance, Keretem opens from cache with a staleness line, no spinner forever (Task 6, `CreditStoreTests.offlineShowsCached`).

---

## Slice 0 — the smart-model mark in the chat (ships alone, first)

### Task 1: Chat answers carry „served by the smart model”

**Files:**
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/202612141400_mezo-r36n9.458_ai_message_served_smart.sql` (`alter table ai_message add column served_smart boolean`; rollback drops it) + register in `1.1.0_master.yml`
- Modify: `backend/.../feature/companion/entity/AiMessageEntity.java` (field `Boolean servedSmart`)
- Modify: `backend/.../feature/companion/service/ChatService.java` `finishAnswer(...)` (~:698)
- Modify: `backend/.../feature/companion/mapper/CompanionMapper.java` `toMessageResponse` (~:60-72)
- Modify: `api/feature/companion/companion.yml` `MessageResponse` (~:1765) + re-bundle `api/openapi.yml` the way the repo does it (`api/generate/merge.yml`)
- Modify: `ios/BoopKit/Sources/BoopCore/Chat/ChatModels.swift` (`ChatWireMessage`, `ChatMessage`, `message(_:)` ~:156-236)
- Create: `ios/BoopKit/Sources/BoopDesign/Vilagos/VKCreditGlyphs.swift` (`VKSmartGlyph`, `VKCreditGlyph` — ported from the spike's `FSmartGlyph`/`FCreditGlyph`)
- Modify: `ios/Boop/BoopChat/ChatAnswerView.swift` (`pills`, ~:86)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/ChatSmartModelIT.java`, `ios/BoopKit/Tests/BoopCoreTests/ChatSmartModelTests.swift`

**Interfaces:**
- Produces (API): `MessageResponse.smartModel: boolean` (required, default false). Rule: `servedSmart != null ? servedSmart : (answerMode != null && !"fast".equals(answerMode))` for assistant rows; always false for the user's rows. No backfill of old rows.
- Produces (server): `finishAnswer` sets `servedSmart = mode != AnswerMode.FAST && llmCallContextHolder.budgetLevel().atLeast(DEGRADED) == false` (a degraded turn ran on the cheap model).
- Produces (iOS): `ChatMessage.smartModel: Bool` (decode missing as false); `VKSmartGlyph(color:size:)`, `VKCreditGlyph(color:size:glow:)` public in BoopDesign.

- [ ] **Step 1: Failing tests** — `ChatSmartModelIT`: `adaptiveTurnIsSmart` (stub LLM, ADAPTIVE → `smartModel == true`), `fastTurnIsNotSmart` (classifier forced FAST → false), `degradedTurnIsNotSmart` (budget level DEGRADED → false), `legacyRowFallsBackToMode` (row with `served_smart` null, `answer_mode='thinking'` → true; `'fast'` → false). `ChatSmartModelTests`: wire JSON with `"smartModel": true` → `message.smartModel`; JSON without the key → false.
- [ ] **Step 2: Run, expect FAIL** — `cd backend && ./mvnw -q test -Dtest=ChatSmartModelIT -Dmezo.test.use-testcontainers=true`; `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -only-testing:BoopCoreTests/ChatSmartModelTests …` (destination per `ios/README.md`).
- [ ] **Step 3: Implement** the column, the stamp in `finishAnswer`, the mapper rule, the contract field, the Swift field and the glyphs.
- [ ] **Step 4: The mark** — in `ChatAnswerView.pills`, when `message.smartModel`, lead the row with `VKSmartGlyph(color: VK.ink2, size: 13)` in a 22×30 frame, `accessibilityLabel("Okos modell")`; nothing for a quick answer (spike screenshot `fizetos-7`).
- [ ] **Step 5: Run, expect PASS** (both commands above) + `ArchitectureTest`.
- [ ] **Step 6: Commit** — `feat(chat): the smart model's mark on deep answers (mezo-r36n9.458)`
- [ ] **Step 7: Ship slice 0** — gates (Task 14 Step 1 list, restricted to what changed), merge, deploy, install on the phone, live check: one deep and one simple question in the real app → the mark on the deep one only; `select served_smart, answer_mode from ai_message order by created_at desc limit 4` matches. `_kiadasok.json` row.

---

## Slice 1 — tiers and the ledger on the server (gating off)

### Task 2: Schema, tier on the account, policy

**Files:**
- Create: `…/1.1.0/script/202612141410_mezo-r36n9.458_credit.sql` + master registration (rollback drops the three tables and the columns)
- Modify: `backend/.../feature/auth/entity/AppUserEntity.java` (tier fields)
- Create: `backend/.../feature/credit/entity/{Tier.java, CreditKind.java, CreditFeature.java, CreditLedgerEntity.java, CreditBalanceEntity.java, FeatureUsageEntity.java}`
- Create: `backend/.../feature/credit/repository/{CreditLedgerRepository, CreditBalanceRepository, FeatureUsageRepository}.java`
- Create: `backend/.../feature/credit/config/CreditProperties.java`; Modify: `backend/src/main/resources/application.yml` (+ test profile)
- Modify: `backend/src/test/java/io/mrkuhne/mezo/support/ResetDatabase.java`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/credit/config/CreditPropertiesTest.java`

**Interfaces:**
- SQL: `app_user` + `tier varchar(8) not null default 'PRO'`, `tier_comped boolean not null default true`, `tier_since date`, `subscription_product varchar(64)`, `subscription_expires_at timestamptz`, `apple_original_transaction_id varchar(64)`; data line `update app_user set tier='PRO', tier_comped=true, tier_since=current_date` (the named production write, §Amire). `credit_ledger(id uuid pk, created_by uuid not null, created_at timestamptz, deleted boolean, amount_tenths int not null, kind varchar(16) not null, feature varchar(32), source_key varchar(128) not null, unique(created_by, source_key))`; `credit_balance(user_id uuid pk, balance_tenths int not null default 0, debt_tenths int not null default 0, updated_at timestamptz)`; `feature_usage(id uuid pk, created_by uuid, feature varchar(32), period_start date, used int not null default 0, extra int not null default 0, unique(created_by, feature, period_start))`.
- `enum Tier { FREE, PLUS, PRO }` · `enum CreditKind { GRANT, EARN, BUY, SPEND, WITHHOLD, REFUND, ADJUST }`.
- `enum CreditFeature { DEEP_ANSWER, QUICK_ANSWER, BASE_AI, MA_REFRESH, COUNCIL, NIGHT_SEARCH, WEEKLY_REVIEW, FACT_MERGE, PREDICTION, MAIL_ITEM }`, each with `Period period()` (`MONTH` = subscription cycle, `WEEK` = ISO Monday Europe/Budapest, `DAY`).
- `@ConfigurationProperties("mezo.credit") record CreditProperties(boolean gatingEnabled, Tier defaultTier, boolean storeEnabled, Map<Tier, TierRule> tiers, Map<CreditFeature, Integer> priceTenths, Earn earn, Map<Tier, BigDecimal> fuseUsd)`; `TierRule(int priceHuf, int grantTenths, int ceilingTenths, Map<CreditFeature, Integer> allowance /* -1 = unlimited, absent = 0 */, Set<DayOfWeek> councilDays, Set<DayOfWeek> nightSearchDays, String factMergeCadence /* WEEKLY|BIWEEKLY|MONTHLY */, Map<CreditFeature, Period> periodOverride)`; `Earn(Map<String, Integer> tenths, Map<String, Integer> maxPerDay, int dailyCeilingTenths)`.
- yml values = spec §4.1/§4.3/§4.4 verbatim: Plus 6990 Ft, grant 150, ceiling 300, DEEP_ANSWER 60, MA_REFRESH 3, COUNCIL days WED+SUN, NIGHT_SEARCH SUN, MAIL_ITEM 40, WEEKLY_REVIEW unlimited, BIWEEKLY; Pro 16990 Ft, 500/1000, DEEP_ANSWER 250, MA_REFRESH 6, COUNCIL every day, NIGHT_SEARCH every day, MAIL_ITEM 100, PREDICTION unlimited, WEEKLY; Free 0/0, MA_REFRESH 1 with `periodOverride {MA_REFRESH: WEEK}` (the weekly Ma evaluation), WEEKLY_REVIEW short only, MONTHLY; QUICK_ANSWER and BASE_AI unlimited for Plus/Pro, 0 for Free. Prices: DEEP_ANSWER 10, QUICK_ANSWER 2, BASE_AI 2, MA_REFRESH 2, COUNCIL 5, NIGHT_SEARCH 10, WEEKLY_REVIEW 15. Earn: meal 2 (max 4), workout_or_sport 3 (max 1), sleep 1, checkin 1, journal_or_gratitude 1, chain 1 (max 2); ceiling 10. Fuse: FREE 5, PLUS 25, PRO 60. `gating-enabled: false`, `default-tier: PRO`, `store-enabled: false`.

- [ ] **Step 1: Failing test** — `CreditPropertiesTest` binds `application.yml` and asserts: Plus grant 150 / ceiling 300 / DEEP_ANSWER 60; Pro DEEP_ANSWER 250; `priceTenths[DEEP_ANSWER] == 10`; earn ceiling 10; `gatingEnabled == false`; `defaultTier == PRO`.
- [ ] **Step 2: Run, expect FAIL.** `./mvnw -q test -Dtest=CreditPropertiesTest`
- [ ] **Step 3: Implement** the script, entities (ledger/usage extend `OwnedEntity`; balance keyed by user id), repositories (`CreditBalanceRepository.lockFor(UUID)` with `@Lock(PESSIMISTIC_WRITE)`, inserting a zero row if missing), properties, yml, ResetDatabase.
- [ ] **Step 4: Run, expect PASS** + the Liquibase context loads in any IT.
- [ ] **Step 5: Commit** — `feat(credit): tiers, ledger and policy schema (mezo-r36n9.458)`

### Task 3: The ledger, tier resolution and the gate

**Files:**
- Create: `backend/.../feature/credit/service/{TierService.java, CreditLedgerService.java, AllowanceService.java, CreditGate.java, CreditDenial.java, CreditRequiredException.java}`
- Modify: `backend/.../techcore/exception/GlobalExceptionHandler.java` (402 handler)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/credit/service/{CreditLedgerServiceIT, AllowanceServiceTest, CreditGateIT}.java`

**Interfaces:**
- `TierService.Tier tierOf(UUID userId)` — `subscription_expires_at > now` → stored tier; else `tier_comped` → stored tier; else `FREE`. `LocalDate cycleStart(UUID userId, LocalDate today)` — the last day-of-month of `tier_since` on or before today (clamped to month length).
- `CreditLedgerService`: `int balance(UUID userId)`; `int post(UUID userId, CreditKind kind, int amountTenths, CreditFeature feature, String sourceKey)` → new balance, idempotent on `(user, sourceKey)` (a repeat returns the current balance, writes nothing); SPEND throws `CreditRequiredException(NOT_ENOUGH_CREDIT, …)` when `balance < amount`; positive posts first pay `debt_tenths`.
- `AllowanceService`: `Allowance status(UUID userId, CreditFeature f, LocalDate today)` → `record Allowance(int used, int total /* -1 unlimited */, LocalDate resetsOn)`; `boolean tryConsume(UUID userId, CreditFeature f, LocalDate today)` (increments `used` when `used < total` or unlimited).
- `CreditGate` (the only class other features call):
  - `Use use(UUID userId, CreditFeature f, boolean pay, String sourceKey)` → `enum Use { ALLOWANCE, CREDIT, FREE_PASS }`. Order: gating off → count usage, return `FREE_PASS`; allowance left → `ALLOWANCE`; `pay` and a price → SPEND, return `CREDIT`; tier has no price for it → throw `TIER_REQUIRED`; else throw `ALLOWANCE_USED` with price and balance.
  - `boolean allowsBackground(UUID userId, CreditFeature f, LocalDate day)` — gating off → true; else tier rule (council/night days, fact-merge cadence, PREDICTION only where allowance ≠ 0) or a bought extra for that day (`feature_usage.extra > 0` for `period_start = day`).
- `record CreditDenial(String reason, String feature, int priceTenths, int balanceTenths)`; `GlobalExceptionHandler` maps `CreditRequiredException` → 402 + `CreditDenial` JSON (not the `List<SystemMessage>` array).

- [ ] **Step 1: Failing tests**
  - `CreditLedgerServiceIT`: `grantThenSpend` (post GRANT 150, SPEND 10 → 140); `doubleSpendIsOneRow` (same sourceKey twice → one row, balance 140); `spendBelowZeroRefused` (balance 9, SPEND 10 → `NOT_ENOUGH_CREDIT`, balance 9, no row); `debtIsPaidFirst` (debt 30, EARN 10 → balance 0, debt 20); `concurrentSpendsNeverGoNegative` (two threads SPEND 10 on balance 15 → one succeeds).
  - `AllowanceServiceTest` (pure, fixed clock): Plus DEEP_ANSWER 60/month resets on the cycle day; cycle anchor 31 → resets on Feb 28; FREE MA_REFRESH 1/week resets Monday.
  - `CreditGateIT`: `gatingOffNeverDenies` (FREE user, exhausted, gating off → `FREE_PASS`, usage +1, balance unchanged); `allowanceFirst`; `payWhenUsedUp` (allowance 0, pay true, balance 20 → `CREDIT`, balance 10); `usedUpWithoutPayIs402` (→ `ALLOWANCE_USED`, price 10, balance 20); `freeHasNoCouncil` (`allowsBackground(FREE, COUNCIL)` false, with a bought extra for today true); handler test: the 402 body is `{"reason":"ALLOWANCE_USED","feature":"DEEP_ANSWER","priceTenths":10,"balanceTenths":20}`.
- [ ] **Step 2: Run, expect FAIL.** `./mvnw -q test -Dtest='CreditLedgerServiceIT,AllowanceServiceTest,CreditGateIT' -Dmezo.test.use-testcontainers=true`
- [ ] **Step 3: Implement.** Ledger writes and the balance update in one `@Transactional` method under `lockFor(userId)`.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** — `feat(credit): ledger, allowances and the gate (mezo-r36n9.458)`

### Task 4: The gates in the AI features + the API

**Files:**
- Create: `api/feature/credit/credit.yml` (+ bundle), `backend/.../feature/credit/controller/CreditController.java`, `backend/.../feature/credit/service/{CreditOverviewService.java, MonthlyGrantJob.java}`
- Modify: `ChatService.java` (`modeFor` ~:407, `sendMessage` ~:416; new `deepen`), the companion controller that serves send (+ contract `SendMessageRequest` ~:1925 and a new `deepen` operation), `MessageResponse` (+ `deeperPriceTenths`)
- Modify: `backend/.../feature/auth/service/UserFanOut.java` (replace `forEachPremiumUser`) and its 5 callers (`CharacterConferenceJob:39`, `CharacterCouncilJob:40`, `CharacterMonthlyJob:51`, `CharacterObservationJob:36`, `szakertok/SzakertokDailyJob:47`), `SzakertokFeedService.java:245-248` (availability from the tier, not `premium`)
- Modify: `ReflectionJob.run`, `WeeklyReviewJob.run` (+ `WeeklyReviewService` short variant), `FactMergeJob.run`, `PredictionJob`, `BoopBriefService.regenerate` (:143), `MealAiDraftController` (:44, :51), `DayReviewService.assemble` (:168) — each through `CreditGate`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/credit/{CreditApiIT, ChatAllowanceIT, BackgroundTierIT}.java`; update `UserFanOutIT`

**Interfaces:**
- `GET /api/credit/me` → `CreditOverview {tier, comped, renewsOn, balanceTenths, nextGrantTenths, ceilingTenths, gatingEnabled, storeEnabled, allowances: [{feature, used, total, resetsOn}], prices: [{feature, priceTenths}], tiers: [{tier, priceHuf, grantTenths, ceilingTenths, allowance: {feature: total}}]}` — `tiers` feeds the chooser (3.1.2(c)).
- `POST /api/credit/extras {feature: COUNCIL|NIGHT_SEARCH, date}` → spends the price (`sourceKey = "extra:{feature}:{date}"`), sets `feature_usage.extra = 1` for that day, returns `CreditOverview`.
- `UserFanOut.forEachUserAllowed(String jobName, CreditFeature f, LocalDate day, Consumer<AppUserEntity> body)` (filter = `creditGate.allowsBackground`); `forEachPremiumUser` is deleted. The `premium` column stays in the DB (unused; a later cleanup issue).
- Chat: in `modeFor`, after the effective mode — `FAST` → `use(QUICK_ANSWER, pay=request.payWithCredit)`; not FAST → if `use(DEEP_ANSWER, pay=false)` is denied with `ALLOWANCE_USED`, downgrade the turn to `FAST` and stamp `deeperPriceTenths = price` on the answer (never a 402 for a deep→quick fallback). `SendMessageRequest.payWithCredit: boolean` (default false). `deepen`: `POST /api/companion/conversations/{conversationId}/messages/{messageId}/deepen` → `CreditGate.use(DEEP_ANSWER, pay=true, sourceKey="deepen:{messageId}")`, then re-answers the same turn's user message with `AnswerMode.THINKING`, no new user row, a new assistant row with `smartModel=true`; same response type as send; 402 before any model call.
- `MonthlyGrantJob` `@Scheduled(cron = "${mezo.credit.grant-cron:0 10 4 * * *}")`: for every user with a paid tier whose `cycleStart == today`, post GRANT `min(grant, max(0, ceiling − balance))` with `sourceKey="grant:{yyyy-MM-dd}"`. Runs with gating off too (balances fill for D6 Pro).
- Background mapping: council/conference/observation/Szakértők daily → `COUNCIL`; monthly character → `COUNCIL` on the 1st; reflection/hypothesis → `NIGHT_SEARCH`; weekly review → `WEEKLY_REVIEW` (FREE gets the short variant: same service, `Variant.SHORT` = cheap tier + "legfeljebb 5 mondat" instruction); fact merge → `FACT_MERGE`; prediction → `PREDICTION`. Lazy: brief regenerate → `MA_REFRESH` (`pay` query param); meal AI draft → `BASE_AI` (`pay` param); day review → `BASE_AI` for FREE only; mail classification (`MailDigestService`, per item) → `MAIL_ITEM` (over the day's allowance the rest stays unclassified, as the existing per-day USD cap already does).

- [ ] **Step 1: Failing tests**
  - `CreditApiIT`: `meShowsProForEveryoneByDefault` (new user → tier PRO, comped, allowances list with DEEP_ANSWER total 250); `extrasSpendOnceAndMarkTheDay`; `grantRespectsCeiling` (balance 950, Pro → +50 → 1000; balance 1000 → +0) and `grantIsOncePerCycleDay`.
  - `ChatAllowanceIT` (stub LLM, gating on in the test): `deepUsesAllowance` (Plus, 60 left → smart answer, used 1); `usedUpFallsBackToQuickWithOffer` (allowance 0 → answer `smartModel=false`, `deeperPriceTenths=10`, no 402); `deepenSpendsOneCredit` (balance 20 → new smart answer, balance 10, the conversation has one user row); `deepenWithoutCreditIsRefusedBeforeTheModel` (balance 9 → 402 NOT_ENOUGH_CREDIT, stub LLM never called); `freeQuickNeedsPay` (FREE, `payWithCredit=false` → 402 ALLOWANCE_USED price 2; `true` → answer, balance −2); `gatingOffKeepsTodaysChat` (gating off, FREE → answers as today, nothing spent).
  - `BackgroundTierIT`: Plus council runs on Wednesday, not Thursday; Pro every day; Free never, except a bought extra; reflection for Plus only on Sunday; fact merge cadences; `UserFanOutIT` adapted.
- [ ] **Step 2: Run, expect FAIL.** `./mvnw -q test -Dtest='CreditApiIT,ChatAllowanceIT,BackgroundTierIT,UserFanOutIT' -Dmezo.test.use-testcontainers=true`
- [ ] **Step 3: Implement** the contract (contract first, `_platform-api-backend.md` §7), controller, overview, grant job, chat gate + deepen, fan-out, the job and lazy gates.
- [ ] **Step 4: Run, expect PASS** + `ArchitectureTest`.
- [ ] **Step 5: Commit** — `feat(credit): tier gates in chat, jobs and lazy AI; credit API (mezo-r36n9.458)`

### Task 5: The 30 USD cap becomes a per-tier fuse

**Files:**
- Modify: `backend/.../feature/llmlog/config/LlmLogProperties.java` (`Budget`, :49), `LlmBudgetService.java` (`levelFor` :57), `application.yml` (:745)
- Create: `backend/.../feature/llmlog/service/ActorTierLookup.java` (port), `backend/.../feature/credit/service/CreditTierLookup.java` (adapter)
- Modify: `ios/BoopKit/Sources/BoopCore/Chat/ChatStore2.swift` (or the chat store that maps errors) — the 429 `LLM_BUDGET_EXHAUSTED` text
- Test: `LlmBudgetServiceTest` (extend), `ios/BoopKit/Tests/BoopCoreTests/ChatBudgetMessageTests.swift`

**Interfaces:**
- `Budget` gains `boolean degradeEnabled` (prod `false`: no silent model swap) and the cap comes from `ActorTierLookup.fuseUsd(UUID actor)` → `CreditProperties.fuseUsd[tierOf(actor)]` (fallback `hardCapUsd`). `interface ActorTierLookup { Optional<BigDecimal> fuseUsd(UUID actorId); }` lives in llmlog (no llmlog → credit import).
- When the fuse stops a call: existing 429 `LLM_BUDGET_EXHAUSTED`, plus a Micrometer counter `mezo_llm_fuse_tripped_total{tier}` and a vmalert rule next to the existing `mezo_penz_provider_fail_streak` rule (owner alert).
- iOS shows „Ma túl sok volt; holnap újra megy.” for that code in the chat (never a generic error).

- [ ] **Step 1: Failing tests** — `fuseFollowsTier` (PRO actor spent 59 → OK, 61 → STOPPED; FREE spent 5,1 → STOPPED); `noDegradeWhenDisabled` (at 80 % → OK, not DEGRADED); `ChatBudgetMessageTests` maps the 429 body to the copy above.
- [ ] **Step 2: Run, expect FAIL.** **Step 3: Implement.** **Step 4: Run, expect PASS** (+ `LlmModelRouterTest`).
- [ ] **Step 5: Commit** — `feat(llmlog): per-tier fuse instead of the silent 30 USD cap (mezo-r36n9.458)`
- [ ] **Step 6: Ship slice 1** — gates, merge, deploy (gating still off), live check: `select tier, tier_comped from app_user` → 3 rows PRO/true; `select feature, used from feature_usage` grows after one chat question (the API itself is checked on the phone in Task 8 Step 7); the council job still ran for the owner the next morning (`character_*` rows). Release row.

---

## Slice 2 — iOS: counter, Keretem, unlock

### Task 6: `CreditStore` and the counter component

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Credit/{CreditModels.swift, CreditClient.swift, CreditStore.swift}`
- Create: `ios/BoopKit/Sources/BoopDesign/Vilagos/VKCreditCounter.swift` (from the spike's `FCreditCounter`, VK header look)
- Test: `ios/BoopKit/Tests/BoopCoreTests/CreditStoreTests.swift`, `CreditFormatTests.swift`

**Interfaces:**
- `public func creditText(_ tenths: Int) -> String` → `124 → "12,4"`, `0 → "0,0"`, `-5 → "−0,5"`.
- `struct CreditOverview: Codable, Sendable` mirrors the API (Task 4); `struct CreditDenial: Codable, Sendable, Error`.
- `CreditClient(raw: RawJSONClient)`: `func overview() async throws -> CreditOverview` (`GET /api/credit/me`, op `getCreditOverview`); `func buyExtra(_ feature: String, date: String) async throws -> CreditOverview`; a 402 response decodes to `CreditDenial` and is thrown.
- `@MainActor @Observable final class CreditStore`: `overview: CreditOverview?`, `balanceTenths: Int` (cached when offline), `stale: Bool`; `func refresh() async` (ServerCache endpoint `"credit/me"`, date `"current"`, maxAge 12 h for the offline fallback); `func didSpend(_ denialOrNewBalance: Int)`; refresh triggers: app foreground, after any gated action returns, after a capture is saved (Task 8 wires the save hook).
- `public struct VKCreditCounter: View` — `init(tenths: Int, still: Bool = false, action: @escaping () -> Void)`; rises tenth by tenth with `.contentTransition(.numericText(value:))`, step interval `min(0.22, max(0.07, 3.0 / steps))` s, coin glow up during the climb and down over 1,1 s after; a drop or reduced motion → one 0,45 s cross-fade; `accessibilityLabel("Kredit: 12,4")`, hint „Megnyitja a Keretemet”, button trait; glass capsule `.glassEffect(.regular.interactive(), in: .capsule)`, min height 44.

- [ ] **Step 1: Failing tests** — `CreditFormatTests` (the three values above); `CreditStoreTests` with `StubTransport`: `refreshDecodesOverview`, `offlineShowsCached` (first refresh OK, second throws → `balanceTenths` kept, `stale == true`), `denialDecodes402` (402 body → `CreditDenial.reason == "NOT_ENOUGH_CREDIT"`).
- [ ] **Step 2: Run, expect FAIL.** `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -only-testing:BoopCoreTests/CreditStoreTests -only-testing:BoopCoreTests/CreditFormatTests …`
- [ ] **Step 3: Implement.** The store is created where `PenzStore` is (RootView environment) and injected the same way.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** — `feat(ios): credit store and the header counter (mezo-r36n9.458)`

### Task 7: The counter in the heads, Keretem, the unlock sheet, „Mélyebben”

**Files:**
- Modify: `ios/Boop/Ma/MaPage.swift` `header` (:161-187: counter between `Spacer()` and the Fiók button; the Keretem sheet hung on the page next to the existing `.sheet`s at :112/:119)
- Modify: `ios/Boop/Naplo/NaploPage.swift` (inline head :180-188: counter after `Spacer(minLength: 0)`; tap → Keretem sheet on the Napló page)
- Create: `ios/Boop/Kredit/{KeretemPage.swift, CreditUnlockSheet.swift, KeretemLabels.swift}`
- Modify: `ios/Boop/BoopChat/ChatAnswerView.swift` („Mélyebben · 1” under a quick answer that has `deeperPriceTenths`), the chat page (`BoopTabView.swift`) for the unlock sheet at page level, `ChatModels.swift` (`deeperPriceTenths: Int?`), the chat store (`deepen(messageId:)`)
- Modify: `ios/Boop/Shell/*` preview fixtures (`PreviewTransport`) so `-preview shell` serves `/api/credit/me`
- Test: `ios/BoopKit/Tests/BoopCoreTests/ChatDeepenTests.swift`, `KeretemLabelsTests` (in BoopCoreTests if the label map lives in BoopCore, else a pure function test in the app target's test bundle)

**Interfaces:**
- `KeretemLabels.label(for feature: String) -> String` (Hungarian, spike copy: „Mély válasz”, „Szakértők estéje”, „Éjszakai felismerés”, „Ma-értékelés frissítése”, „Heti áttekintés”, „Gyors válasz”, „Alap AI-funkció”, „Levelek osztályozása”; unknown → the key never shows: row hidden).
- `KeretemPage(store: CreditStore)` — spike `FKeretem` layout: hero (balance ring vs ceiling with the next grant dashed, coin + number, „<hó> <nap>-én +x · plafon y”, „Megújul …”), the 80 % note (once per cycle, stored in `@AppStorage("keretem.warned.<cycleStart>")`) for DEEP_ANSWER, „Ami még maradt” meter cards (`NKLevelBar`), council/night cards show „+1 este · 0,5” / „+1 éjszaka · 1,0” when used up (→ `buyExtra`), „Mit ér egy kredit” price card, bottom actions „Szint váltása” (Task 12; until `storeEnabled` it opens a calm „Hamarosan” line) and „Kredit vásárlása · 40 kredit 1 990 Ft” (same rule). States: loading skeleton, offline (cached + „Utoljára frissítve …”), error with retry.
- `CreditUnlockSheet(denial: CreditDenial, what: String, why: String, onUnlock: () -> Void)` — spike `FUnlockSheet`, detent height 360, one primary button; on `NOT_ENOUGH_CREDIT` the button becomes „Kredit vásárlása” (store-gated as above).
- The 80 % note also appears once in the chat: under the newest answer, one quiet line „A havi mély válaszaid 80 %-át elhasználtad.” when `CreditStore` shows DEEP_ANSWER at ≥ 80 % used; the same `@AppStorage` key as Keretem, so it shows once per cycle in total; never a push.
- Chat: `ChatMessage.deeperPriceTenths: Int?`; `ChatStore.deepen(messageId:) async throws` replaces the quick answer under the same question with the new answer; a `CreditDenial` raises the unlock sheet.

- [ ] **Step 1: Failing tests** — `ChatDeepenTests` (StubTransport): `deepenReplacesTheAnswer` (one question row, the answer swapped, `smartModel == true`), `deepenDenialSurfaces` (402 → the store publishes the denial, the quick answer stays); `KeretemLabelsTests.knownAndUnknown`.
- [ ] **Step 2: Run, expect FAIL.** **Step 3: Implement** (layout and copy from the spike files; the spike's yellow bar and flags are not ported).
- [ ] **Step 4: Run, expect PASS**; `xcodebuild test` for BoopKit and the Boop scheme.
- [ ] **Step 5: Simulator round** on the session's own device with `-preview shell`: screenshots of Ma head, Napló head, Keretem (Pro, Plus with the 80 % note), unlock sheet, chat with the mark and „Mélyebben · 1”, the largest Dynamic Type, reduced motion, iPhone SE width, offline — compared by eye with spike shots `fizetos-1…8`.
- [ ] **Step 6: Commit** — `feat(ios): credit counter in the heads, Keretem, unlock sheet, deepen (mezo-r36n9.458)`

---

## Slice 3 — earning

### Task 8: Silent credits for logging + the roll-up after a save

**Files:**
- Create: `backend/.../feature/credit/service/CreditEarnListener.java`
- Modify: `backend/.../feature/biometrics/sleep/service/SleepLogSavedEvent.java` (+ `boolean manual`), its publishers `SleepLogService.java:46` (`true`) and `feature/wearable/service/WearableSleepService.java:80` (`false`), and every other constructor call the compiler finds
- Modify (iOS): the capture success paths that already refresh their own stores after a save (meal, workout finish, sport log, sleep, check-in, journal) → `creditStore.refresh()` (one shared hook where the B3 `Outbox` flush reports success, `RitmusEnvironment`)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/credit/CreditEarnIT.java`

**Interfaces:**
- `@TransactionalEventListener(phase = AFTER_COMMIT)` + `@Transactional(propagation = REQUIRES_NEW)` methods, one per event: `MealSavedEvent(userId, mealId)` → kind `meal`, `sourceKey="earn:meal:{mealId}"`; `WorkoutFinishedEvent(createdBy, workoutSessionId)` → `workout_or_sport`, `"earn:workout:{id}"`; `SportSessionLoggedEvent(userId, date)` → `workout_or_sport`, `"earn:sport:{date}"`; `SleepLogSavedEvent` with `manual` only → `sleep`, `"earn:sleep:{date}"`; `CheckInSavedEvent(userId, date)` → `checkin`, `"earn:checkin:{date}"`; `JournalEntrySavedEvent(entryId)` / `GratitudeEntrySavedEvent(entryId)` → owner via the journal repositories (read-only), `journal_or_gratitude`, `"earn:journal:{date}"`.
- Per-day caps: count of today's EARN rows of that kind (Europe/Budapest) < `maxPerDay`, and today's EARN sum + amount ≤ `dailyCeilingTenths` (a partial amount up to the ceiling is posted). Earning runs whatever `gating-enabled` is.
- **Decided deviations from spec §4.4 (small):** the morning/evening chain reward waits for `mezo-r36n9.380`, which will own `feature/habit/**` — a follow-up issue under the epic carries it; withholding the reward of a log deleted within 24 h is a follow-up too (no delete events exist; the daily ceiling of 1,0 bounds abuse meanwhile).

- [ ] **Step 1: Failing tests** — `CreditEarnIT`: `mealEarnsTwoTenths`; `editDoesNotReEarn` (same mealId published 3× → one row); `fifthMealEarnsNothing`; `wearableSleepDoesNotEarn` (`manual=false` → no row); `dailyCeilingCapsAtTen` (meals 4×2 + workout 3 → total 10, the workout posts 2); `earningIgnoresGatingSwitch`.
- [ ] **Step 2: Run, expect FAIL.** **Step 3: Implement.** **Step 4: Run, expect PASS** + `ArchitectureTest` (credit imports only event records and repositories).
- [ ] **Step 5: iOS hook + simulator check** — on the preview, a saved meal → the head counter climbs from x to x+0,2 tenth by tenth (screen recording kept with the issue evidence).
- [ ] **Step 6: Commit** — `feat(credit): silent credits for logging, the counter rolls up after a save (mezo-r36n9.458)`
- [ ] **Step 7: Ship slices 2+3** — gates, merge, deploy, install on the phone, live walk-through: the counter in both heads, Keretem opens, a real meal saved → +0,2 rolls up, `select kind, amount_tenths, source_key from credit_ledger where created_by = <owner> order by created_at desc limit 5` matches, no personal values copied anywhere. Release row.

### Task 9: Switch the gates on (production)

- [ ] **Step 1** — after Task 8 Step 7 is green, set `MEZO_CREDIT_GATING_ENABLED=true` in the production deploy config (the place the other `mezo.*` switches are set; see `docs/infrastructure/deployment-k3s-argocd.md`), push, wait for the rollout (env lands before image: check the pod picked it up).
- [ ] **Step 2: Live check** — every account is Pro (comped): a deep question uses one of 250 (Keretem shows 249 / 250), the council ran for every account the next morning, no 402 seen in the app, `llm_log_history` shows no new STOPPED rows. Record in the issue.

---

## Slice 4 — StoreKit: buying Plus, Pro and credit packs

### Task 10: Purchases on the server

**Files:**
- Modify: `backend/pom.xml` (`com.apple.itunes.storekit:app-store-server-library`, latest 3.x)
- Create: `backend/.../feature/credit/service/apple/{AppleVerifier.java, ApplePurchaseService.java}`, `backend/.../feature/credit/controller/AppleController.java`, `backend/src/main/resources/apple/AppleRootCA-G3.cer` (public Apple root, from apple.com/certificateauthority)
- Modify: `CreditProperties` (+ `Apple(String bundleId, Long appAppleId, String environment /* Sandbox|Production|Xcode */, boolean acceptXcode)`), `api/feature/credit/credit.yml`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/credit/apple/ApplePurchaseServiceIT.java` (signed fixtures built with a test key; `AppleVerifier` behind an interface so tests inject a fake verifier)

**Interfaces:**
- `POST /api/credit/apple/transactions {signedTransaction}` (authenticated; the app posts each verified transaction) and `POST /api/credit/apple/notifications {signedPayload}` (unauthenticated, ASSN V2, verified by the library's `SignedDataVerifier`; anything unverifiable → 400 and nothing changes).
- Products: `boop.plus.monthly`, `boop.pro.monthly` (one subscription group), `boop.credit.40` (consumable, BUY 400 tenths). `appAccountToken` must equal the user id; a mismatch is ignored and logged.
- `ApplePurchaseService.apply(Decoded d)`: SUBSCRIBED / DID_RENEW → tier + `subscription_expires_at` + `apple_original_transaction_id`, `tier_comped` unchanged; upgrade → immediate tier and a GRANT (`sourceKey="grant:upgrade:{transactionId}"`), downgrade → takes effect at the renewal (`DID_CHANGE_RENEWAL_PREF` stored, applied on DID_RENEW); EXPIRED → tier falls to FREE unless comped (balance kept); consumable → BUY 400 `sourceKey="buy:{transactionId}"` (app post and notification dedupe); REFUND of a pack → REFUND up to the balance, the rest into `debt_tenths`.
- Trial: the 7-day free trial is the subscription's introductory offer in App Store Connect; the server treats the trial period as Plus.

- [ ] **Step 1: Failing tests** — `packIsCreditedOnce` (app post + notification, same transaction → one BUY); `subscribeSetsTierAndGrants`; `expiredFallsToFreeKeepsBalance`; `comppedSurvivesExpiry`; `refundBeyondBalanceBecomesDebt`; `foreignAccountTokenIgnored`; `unverifiedNotificationRejected`.
- [ ] **Step 2: Run, expect FAIL.** **Step 3: Implement.** **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** — `feat(credit): App Store purchases verified on the server (mezo-r36n9.458)`

### Task 11: Purchases in the app + the tier chooser + Free doors

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Credit/StorePurchaser.swift`, `ios/Boop/Kredit/{SzintValaszto.swift, CreditPackSheet.swift}`, `ios/Boop/Boop.storekit` (local StoreKit configuration with the three products and the Plus intro offer)
- Modify: `ios/Boop.xcodeproj/**` only to attach `Boop.storekit` to the Run scheme (shared hot spot: check no other open issue owns it; else agree with that session)
- Modify: the Free AI doors (price on the button when the tier is FREE and the action has a price): meal photo/text recognition (Étel capture), the chat composer send („· 0,2”), Ma evaluation refresh, the weekly review card — each passes `pay=true` once tapped; a 402 opens `CreditUnlockSheet`
- Test: `ios/BoopKit/Tests/BoopCoreTests/StorePurchaserTests.swift` (protocol-wrapped StoreKit, fake products)

**Interfaces:**
- `protocol StoreBackend { func products(_ ids: [String]) async throws -> [StoreProduct]; func purchase(_ id: String, accountToken: UUID) async throws -> String? /* JWS */; func restore() async throws }` with a StoreKit 2 implementation (`Product.products(for:)`, `purchase(options: [.appAccountToken(userId)])`, `Transaction.updates` listener started at app launch without blocking it, `AppStore.sync()` for restore); every verified transaction is posted to `/api/credit/apple/transactions`, then `transaction.finish()`, then `CreditStore.refresh()`.
- `SzintValaszto` — spike `FSzintek`: carousel of three glass cards (opens on Plus; never inside a card, dots under it), the real localised prices from `Product.displayPrice`, the lines from `CreditOverview.tiers`, „7 nap ingyen” on Plus when the intro offer is eligible, „A tiéd” / comped line on the current tier, the renewal text, „Felhasználási feltételek”, „Adatkezelés” (URLs from config), „Vásárlások visszaállítása”.
- Everything here is hidden behind `CreditOverview.storeEnabled` (false until Task 12).

- [ ] **Step 1: Failing tests** — `purchasePostsAndRefreshes`, `cancelledPurchaseChangesNothing`, `restoreCallsSync`.
- [ ] **Step 2: Run, expect FAIL.** **Step 3: Implement.** **Step 4: Run, expect PASS.**
- [ ] **Step 5: Simulator purchase round** with `Boop.storekit` and the dev server accepting `environment=Xcode` (`acceptXcode` true only in the dev profile): buy Plus (trial), switch to Pro, buy a pack, restore, refund a pack from the StoreKit transaction manager → balances and tier on the server match after each; Free doors show their prices; screenshots vs spike `fizetos-4`, `fizetos-6`.
- [ ] **Step 6: Commit** — `feat(ios): tier chooser, purchases and Free doors (mezo-r36n9.458)`
- [ ] **Step 7: Ship** with `store-enabled: false` — merge, deploy, install. Nothing changes for any user yet.

### Task 12: Selling goes live (after the owner's App Store Connect tasks)

- [ ] **Step 1** — waits for the owner's list in §Amire (agreement, tax/bank, Small Business Program, the products and the trial created exactly as in Task 10, the notification URL `https://<server>/api/credit/apple/notifications`, Terms of Use + Privacy pages). Everything else in this plan runs first.
- [ ] **Step 2: Sandbox check on the phone** (a Sandbox tester account the owner creates) — Plus trial, Pro, pack, restore; server rows match.
- [ ] **Step 3: Go live** — production config `MEZO_CREDIT_STORE_ENABLED=true`, `MEZO_CREDIT_DEFAULT_TIER=FREE` (new sign-ups start on Free and see the Plus trial); the three existing accounts keep comped Pro (already set in Task 2). The app update with StoreKit goes to App Review only on the owner's word (publishing in his name).

---

## Slice 5 — docs and release

### Task 13: Docs, handbook, decisions

**Files:**
- Create: `docs/features/credit.md` (10-section feature doc), the handbook page `docs/boop-handbook/10-ai/fizetos-szintek-es-kredit.md` (Hungarian, „például” amounts), its README row
- Modify: `docs/features/boop-ios.md` (credit store, counter, Keretem, chat mark), `docs/features/companion.md` (smart mark, deep allowance, deepen), `docs/boop-handbook/10-ai/koltsegkeret-es-naplo.md` (the fuse), the feature-index row, `docs/boop-handbook/_funkciok.json` (credit row, app ✓), `_kiadasok.json` (one row per shipped merge), `docs/CODEMAP.md` (regenerated)
- Create: follow-up bd issues under `mezo-r36n9`: chain reward (with `.380`), withhold-on-delete, drop the `premium` column, English copy review, repricing after round 2

- [ ] **Step 1: Write the docs** (what it does, how, settings `mezo.credit.*`, tables, what is left out) and the Hungarian drafts of the Terms of Use and the Privacy Policy pages (`docs/boop-handbook/jogi/`), which the owner publishes.
- [ ] **Step 2: Gates** — `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] **Step 3: Commit** — `docs: paid tiers and Boop credit (mezo-r36n9.458)`

### Task 14: Gates, review, close

- [ ] **Step 1: Gates per merge** — backend: the task's ITs + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`, the full suite in the background once before the slice-1 merge; iOS: `xcodebuild test` for BoopKit and Boop (`ios/README.md`); codemap; lint-docs.
- [ ] **Step 2: Final fresh-context review** on the most capable model over the whole branch history of this issue; fix Critical/Important with a failing test first; minors become issues.
- [ ] **Step 3: Close** — `bd close mezo-r36n9.458` (Task 12 Step 3 may stay as its own child issue if the owner's tasks are not done yet), Notion sync once through `boop-notion-sync`, `node scripts/check-beads-backup.mjs --fix`, commit, `git pull --rebase && bd dolt push && git push`, delete the spike simulator, Hungarian report + notification.

## Kész, ha…

- [ ] **Slice 0:** a deep answer shows the tiny smart-model mark, a quick one none (phone, real account); VoiceOver reads „Okos modell”.
- [ ] **Slice 1:** `GET /api/credit/me` serves tier, balance, allowances, prices and the tier table; every account is comped Pro in production; the ledger is idempotent and never negative (tests above); background jobs follow the tier days; the 30 USD cap is a per-tier fuse with no silent model swap and an owner alert.
- [ ] **Slice 2:** the counter sits in the Ma and Napló heads left of Fiók and opens Keretem; Keretem shows tier, renewal, meters, balance ring, prices, the two actions; the unlock sheet and „Mélyebben · 1” work; offline shows the cached balance.
- [ ] **Slice 3:** manual logs earn per §4.4 with the per-kind and daily caps, edits and HealthKit nights never earn; the counter climbs tenth by tenth after a save (reduced motion: cross-fade).
- [ ] **Gating on** in production, checked live with numbers (Task 9).
- [ ] **Slice 4:** Plus (trial), Pro, packs, restore and refund work in the simulator and in Sandbox; server rows match; Free doors show prices; selling goes live only after the owner's tasks (Task 12).
- [ ] **UX/UI + performance bar:** largest Dynamic Type and VoiceOver labels on every new control; the counter animation smooth on the heaviest head (Ma); Keretem shows cached content at once, fresh data behind it; no work added at app launch except the non-blocking `Transaction.updates` listener; empty / loading / error / offline states; iPhone SE width; never emoji, never „Mezo”.
- [ ] **Parity:** every control and field of the Ma and Napló heads and the chat still present; no behaviour change outside the spec.
- [ ] **Gates:** focused ITs + `ArchitectureTest` (testcontainers), full backend suite once, `xcodebuild test` BoopKit + Boop, codemap, lint-docs 0/0.
- [ ] **Docs:** `credit.md`, `boop-ios.md`, `companion.md`, handbook pages, feature-index row, `_funkciok.json`, release rows, milestone entry; Notion synced.
- [ ] **Shipped:** each slice merged, `deploy` green and the pod on its version, the production rows checked, the app installed on the phone and walked through.

## Amire most adsz engedélyt

- **Merge, deploy, phone install** for each slice (0, 1, 2+3, 4) — four rounds, without asking in between.
- **Production data change (one, via the database migration in Task 2):** all three existing accounts get „Pro, ajándék” (`app_user.tier = PRO`, `tier_comped = true`). Rollback: the migration's rollback drops the new columns; while the gates are off the value changes nothing.
- **Production setting changes:** (1) Task 9 — the gates switch on once slices 2+3 are checked live; every account is Pro, so nobody loses anything; rollback = switch off. (2) Task 5 — the cheaper-model swap is turned off and the cap becomes 60 USD for Pro (5 Free / 25 Plus). (3) Task 12 — selling on and new sign-ups on Free, only after your App Store tasks.
- **New dependency:** Apple's official App Store Server Library (free, no spending).
- **Small AI cost** of the live checks: under 1 USD.
- **Shared files:** `ios/Boop.xcodeproj` (only to attach the StoreKit test file to the scheme), `api/openapi.yml` (re-bundle), `ResetDatabase.java`, `1.1.0_master.yml` — coordinated with any open session that holds them.
- **What only you can do (before selling, Task 12):** in App Store Connect accept the Paid Applications Agreement, add tax and bank details, enrol in the Small Business Program (15 % instead of 30 %), create the three products (Plus 6 990 Ft/hó with a 7-day free trial, Pro 16 990 Ft/hó, 40 kredit 1 990 Ft) with the ids in Task 10, set the server notification URL, create one Sandbox tester; put the Terms of Use and Privacy pages online (I write the drafts, you publish them); and say when the app may go to App Review.
