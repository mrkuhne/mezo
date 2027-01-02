---
title: Credit — paid tiers (Free/Plus/Pro) and Boop's own credit
type: feature-domain
status: in-progress
updated: 2027-01-02
tags: [backend, boop, credit, tier, allowance, llm, cost, ios]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/credit
  - backend/src/main/java/io/mrkuhne/mezo/techcore/credit
  - api/feature/credit/credit.yml
  - backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatCreditGate.java
  - backend/src/main/java/io/mrkuhne/mezo/feature/llmlog/service/LlmPricingService.java
  - ios/BoopKit/Sources/BoopCore/Credit
  - ios/Boop/Kredit
  - backend/src/test/java/io/mrkuhne/mezo/feature/credit
related: [companion, boop-ios, proactive, character, mail, fuel, _platform-api-backend]
---

# Credit — paid tiers and Boop's own credit — Feature Documentation

> **Reviewed 2027-01-02 (`mezo-r36n9.585`, no credit change):** Keretem reads its meters again through the phone's day signal (`DayChanges`, [`boop-ios.md`](boop-ios.md) §3) instead of a tick of its own. The rewriting of a closed text asks the same gate as its first writing.

> **Change 2026-12-27 (mezo-r36n9.421.76):** the old Keretem, tier chooser and unlock sheet were removed with the old look; the Porcelán screens below are the only ones, and there is no switch any more. Prices, meters and rules did not change.

> **Change 2026-12-19 (mezo-r36n9.421.24):** Keretem, the tier chooser, the pack and the unlock sheet have Porcelán twins (`ios/Boop/Porcelan/Kredit/`) behind the „Új kinézet” switch, chosen at two doors (`Kredit/KreditDoors.swift`: `KeretemSheet`, `CreditUnlockDoor`). The money-facing rules both looks read (title and monthly price, meters, units, extra and pack prices, the 80 % note, product ids, tier price, renewal text) live in `Kredit/KeretemRules.swift`, moved unchanged out of `KeretemPage` / `SzintValaszto`; tests `KeretemRulesTests`. No server or price change.

> **Change 2026-12-14 (mezo-r36n9.480):** credit is earned for the planned day, not per log: `service/reward`
> (`DayRewardRules`, `DayRewardReader`, `DayRewardJob` 04:20, `CreditDayService` + `GET /api/credit/day`);
> `CreditEarnListener` and `mezo.credit.earn.*` removed. iOS Keretem shows the day card and the week strip.

> **Change 2026-12-14 (mezo-r36n9.476):** `MonthlyGrantJob` grants each paying account its current cycle once, keyed `grant:<cycle start>`, on every run and at startup (`ApplicationReadyEvent`) — accounts made paid after the 04:10 run no longer wait a month; a first subscription's upgrade grant uses the same key (no double grant); a pack's `REFUND_REVERSED` credits it back once (`refund-reversed:<tx>`); `CreditEarnListener` counts its caps under the account row lock. iOS: a bare stream 402 is judged after `CreditPay.refresh()` (`refusal()`), a meal 402 is `FoodFetchError.needsCredit`.

> **Change 2026-12-14 (final review):** App Store events for an older period are ignored (never move the expiry back or end a newer period); a downgrade's new period applies at once; every balance write re-reads the account under its row lock (`CreditLedgerService.lockedAccount`); `environment=Production` verifies Production, then Sandbox (App Review); a purchase is credited to its token's owner, an unknown token is ignored with 200. Deferred minors: mezo-r36n9.476.

> Spec `docs/superpowers/specs/2026-12-14-boop-fizetos-szintek-kredit-design.md`, plan
> `docs/superpowers/plans/2026-12-14-boop-fizetos-szintek-kredit.md`, epic issue `mezo-r36n9.458`, owner decision #250.

## 1. Summary

The invisible 30 USD/month AI cap is replaced by a transparent tier + credit system. Every user has a tier
(**FREE / PLUS / PRO**) that gives a monthly allowance per AI feature; past the allowance a feature costs **credit**
(stored in integer tenths: 10 = „1,0”). Paid tiers get a monthly grant that accumulates up to a ceiling and never
expires; doing the planned day earns small amounts (mezo-r36n9.480). The gate is switchable: with `mezo.credit.gating-enabled=false`
(production until Task 9) every call passes and is only counted.

Until selling is live **everyone is Pro** (`default-tier: PRO`); the migration made the three existing accounts
comped Pro forever (`tier_comped`).

## 2. User-facing behavior

- **Header counter** on Ma and Napló: the credit glyph + balance; tap opens **Keretem**.
- **Keretem** (sheet): tier + price, the balance ring against the ceiling with the next grant dashed, renewal day,
  „Ami még maradt” meters (deep answers, councils, night insight, Ma refresh, weekly review, mail), the per-feature
  credit prices, „Szint váltása” and „Kredit vásárlása” (a calm „hamarosan” line until the store is live), and
  „+1 este ma · 0,5” / „+1 éjszaka ma · 1,0” to buy one extra background run for today.
- **Chat:** a turn that wanted the smart model but whose monthly deep answers are used up is answered on the quick
  model and carries „Mélyebben · 1”: one credit re-answers it on the smart model in the same place. A refusal opens
  the unlock sheet („Ez 1,0 kredit”, balance after). An 80 % note appears once per cycle (Keretem and chat share it).
- **Fuse:** when a user's own daily USD fuse trips (Task 9 switch), the chat shows „Ma túl sok volt; holnap újra
  megy.” instead of a retry.

## 3. Architecture & data flow

- **Port in techcore** (`techcore/credit`): `AiCreditGate` (`use(user, feature, pay, sourceKey, day)` → outcome,
  `allowsBackground(user, feature, day)`, `gatingEnabled()`), `CreditFeature`, `Period`, `CreditDenial`,
  `CreditRequiredException` (402 via `CreditExceptionHandler`), `CreditDays` (Europe/Budapest „today”). Consumers
  (companion, boop, meal, mail, proactive, character, recall jobs) depend only on the port.
- **Gate flow** (`CreditGate`): gating off → FREE_PASS (still counts usage); allowance left → ALLOWANCE; no price →
  TIER_REQUIRED; `pay=false` → ALLOWANCE_USED; `pay=true` → SPEND (idempotent by `sourceKey`) or
  NOT_ENOUGH_CREDIT.
- **Chat** (`ChatCreditGate`): a non-FAST turn tries DEEP_ANSWER without pay; on ALLOWANCE_USED it downgrades to
  FAST and stamps `ai_message.deeper_price_tenths`; then QUICK_ANSWER with the client's `payWithCredit`.
  `POST …/messages/{mid}/deepen` pays (`deepen:<id>`), soft-deletes the pair and re-asks in THINKING mode, prepaid.
- **Background** (`UserFanOut.forEachUserAllowed`): councils (COUNCIL — Plus Wed+Sun, Pro daily), reflection
  (NIGHT_SEARCH — Plus Sunday, Pro Thursday and Sunday; the job asks the gate itself, and its cheap upkeep follows
  `night-upkeep-days`, Pro daily; a night bought today is the 03:40 run of tomorrow), fact merge (FACT_MERGE cadence), predictions (PREDICTION, Pro). A bought extra
  (`POST /api/credit/extras`) opens one more day. The weekly review runs a short cheap variant without
  WEEKLY_REVIEW; day-review prose is skipped without BASE_AI; mail classification counts MAIL_ITEM (over it: rules
  only, reason `cap`).
- **Earning for the planned day** (`service/reward`, mezo-r36n9.480; replaced the per-log `CreditEarnListener`):
  pure `DayRewardRules` judge one day's `DayFacts` — morning chain 0,1, evening chain 0,1, all four check-in slots
  0,2, food 0,2 (kcal within ±10 % of target AND protein ≥ target; nothing logged = open), every non-excused planned
  session done 0,2 (none planned = not part of the day), perfect day +0,2 when every planned item is done; a kímélő
  day is neutral. Perfect week +1,0 when perfect days ≥ ⌈0.8 × counted days⌉ with ≥ 3 counted. `DayRewardReader`
  reads a date range read-only, one query per source: the Szokások rows by the Szokások outcome rule (a chain is part of
  D once it has a row on or before D and is not paused; done when every active habit's row on D is done, else open —
  the streak view could not be used, it shows "today" as ahead whether missed or paused), check-in slots,
  `AdherenceService.range` (food, sessions, kímélő), and `SeasonTrainPort.doneSessions` for today's live preview.
  `DayRewardJob` (04:20 Budapest, `mezo.credit.reward-cron`) pays D-1 and D-2 per item (`earn:<item>:<date>`,
  `earn:perfect-day:<date>`) from `mezo.credit.reward-from` (2026-12-15) on, and on Monday and again on Tuesday last
  week (`earn:perfect-week:<monday>`, so Sunday's late entries count); idempotent, never taken back, whatever the
  gating switch.
- **On demand with `?pay`**: brief refresh (MA_REFRESH), meal AI drafts (BASE_AI) answer 402 `CreditDenial`.
- **Monthly grant** (`MonthlyGrantJob`, 04:10 Budapest): paid tiers on their cycle day get
  `min(grant, ceiling − balance)`, `grant:<day>`.
- **Fuse** (`feature/llmlog`): `ActorTierLookup` (implemented read-only by `CreditTierLookup`) gives the user's
  tier fuse; with `tier-fuse-enabled` it replaces the global hard cap, with `degrade-enabled=false` the silent
  cheap-model swap stops. Both switches flip in Task 9. Tripped fuses count `mezo_llm_fuse_tripped{tier}` → vmalert
  `LlmFuseTripped`.
- **Claude cost accounting** (`feature/llmlog`, mezo-wx6vq): native cache writes are stored separately from
  ordinary prompt and cache-read tokens. The frozen price snapshot includes the 5-minute write rate;
  Haiku 5.5 selects its higher rate when the full prompt exceeds 100k tokens. This feeds the same
  USD fuse and usage screens when Claude is centrally enabled. Old rows keep their prior snapshots.

## 4. Data model & API

Tables `credit_account` (tier, tier_comped, balance_tenths, cycle anchor, subscription fields), `credit_ledger`
(kind GRANT/SPEND/EARN/…, amount, unique `source_key`), `feature_usage` (user, feature, period start, used);
`ai_message.served_smart`, `ai_message.deeper_price_tenths`. API: `GET /api/credit/me` (overview: tier, balance,
ceiling, next grant, renewal, allowances, prices, tiers, pack, storeEnabled), `GET /api/credit/day` (Keretem's day card: today's items as they stand, `yesterdayTenths` paid, the Monday-first
week with perfect/short/neutral/today/ahead and the perfect days still needed), `POST /api/credit/extras`,
`POST /api/companion/conversation/{cid}/messages/{mid}/deepen`, `?pay` on brief refresh and meal drafts.

## 4b. The app's purchase flow (Task 11)

`StorePurchaser` buys `boop.plus.monthly`, `boop.pro.monthly` and `boop.credit.40` with StoreKit 2, the user id as
`appAccountToken`; each verified transaction goes to `POST /api/credit/apple/transactions` and is finished only after
the server applied it (an unfinished one is redelivered, so nothing paid is lost). Renewals and Ask to Buy arrive
through `Transaction.updates`. The tier chooser and the pack sheet appear only when the overview says
`storeEnabled` (off until Task 12). Free's AI doors (asking Boop, meal recognition) carry the price on the button and
send `payWithCredit` / `pay=true`; Plus and Pro never pay silently.

## 5. Integrations

LLM cost ledger (fuse), Micrometer/vmalert, and the **App Store** (Task 10, server side): the app posts each StoreKit
transaction to `POST /api/credit/apple/transactions`; Apple posts App Store Server Notifications V2 to
`POST /api/credit/apple/notifications` (its own permit-all chain — the JWS is the proof). `LibraryAppleVerifier`
(App Store Server Library 3.5.0) checks the chain up to the bundled Apple Root CA - G3, the bundle id, the app id
(`MEZO_CREDIT_APPLE_APP_ID`, needed for Production) and the environment (`Sandbox | Production | Xcode`, Xcode only
with `accept-xcode`); anything unverifiable answers 400 `CREDIT_APPLE_UNVERIFIED` and changes nothing.
`ApplePurchaseService`: products `boop.plus.monthly`, `boop.pro.monthly` (one group, the 7-day trial is Plus's intro
offer), `boop.credit.40`; subscription → tier + expiry + original transaction id, an upgrade grants at once
(`grant:upgrade:<tx>`), a downgrade waits for the renewal (`pending_tier`), expiry/refund → Free unless comped
(balance kept); pack → BUY 400 (`buy:<tx>`, app post and notification dedupe), refunded pack → REFUND up to the
balance, the rest `debt_tenths`; a transaction whose app-account token is another user's is ignored.

## 6. How to use it (consume)

Inject `AiCreditGate`; call `use(...)` with a stable `sourceKey` before the AI call, or `allowsBackground(...)` in a
job. Hand-built services take it through a public setter (`no_field_injection`).

## 7. How to extend it

New feature: a `CreditFeature` value, its allowance per tier and price in `CreditProperties` / `application.yml`,
a Keretem label in `KeretemLabels`.

## 8. Testing

`CreditApiIT`, `MonthlyGrantJobIT`, `ChatAllowanceIT`, `ChatAllowanceOffIT`, `DayRewardRulesTest`, `DayRewardJobIT`,
`DayRewardReaderIT`, `CreditDayApiIT`, `BackgroundTierIT`, `LazyGateIT`,
`ApplePurchaseServiceIT`, `LlmBudgetServiceTest` (fuse), iOS `CreditStoreTests`, `CreditDayTests`, `CreditFormatTests`, `ChatDeepenTests`, `KeretemLabelsTests`, `KeretemRulesTests`.

## 9. Decisions, gotchas & deferred

- Two `Budget` constructors broke Spring's record binding: the canonical one carries `@ConstructorBinding`.
- The Szakértők feed's old premium check is gone; the `premium` column is unused (drop: follow-up).
- Gating, the fuse and no-degrade flip together (Task 9) so cost cannot jump while gating is off.

## 10. Key files

See `key_files` above.
