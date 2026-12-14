---
title: Boop — paid tiers (Free · Plus · Pro) and the Boop credit
date: 2026-12-14
issue: mezo-r36n9.458
epic: mezo-r36n9
status: approved by the owner 2026-12-14 („Igen, jöhet”)
economic model: docs/superpowers/research/fizetos-szintek/ (Artifact https://claude.ai/artifact/SgARxSVcmQB5YhLJbcUQei)
---

# Boop — paid tiers and the Boop credit

## 1. Intent

Today an invisible, per-account 30 USD rolling cap limits Boop's AI. At 70 % it silently moves every call to the cheap
model, at 90 % it stops the expensive background jobs, at 100 % it stops all AI. The average user reaches 70 % on day
13, the heavy ones stop on day 14–22, and nobody is told. The owner wants a **visible, motivating paid system**
instead, in his words:

> „ki kéne találni egy paywall és currency systemet. ne egy invisible használati díj legyen a havi 100% dolláros
> költség, hanem realisztikusan lőjük be, hogy mi fér bele a fizetős tearbe az 1-5ig usernek és a featureket aszerinte
> árazzuk be. az alap funkciók minden tearben elérhetőek free - plus - pro, viszont limitált mindegyik tearben, hogy
> az alap featureken felül melyiket mennyiszer lehet használni. A tearekhez előfizetéshez legyen egy currency és abból a
> currencybőll lehessen megvásárolni az extra featureket. és a system használatért a userek kaphatnak currency
> bonust, tehát minden logolásért kapnak kis currencyt amiből tudnak unlockolni extra featureket … mindenki kap X alap
> currencyt / hó az előfizetésért.”

This is product and business design, not cost reduction. Cost reduction runs separately (`mezo-r36n9.453` in flight,
a second round later) and this work does not touch its files; it prices on the post-`.453` costs and shows today's.

## 2. Owner decisions (2026-12-14, verbatim answers)

| # | Question | Answer | What it means |
|---|---|---|---|
| D1 | How do credits for logging fit „no points/levels” (#236)? | „legyen credit counter fent a headerben, csak ikonnal semmi szöveg és a szám. és amikor gyűjtesz valamiért, akkor csak simán egy smooth tizedesenként pörgő slow animationnel mnjen fel a szám a kredit számig. nem kell kiírni hogy miért kapsz kreditet … mi háttérben tudjuk miért mennyit kap de ez persze előre definiált … ezt az animációt viszont meg kell tervezni simulatorban.” | One number with an icon, top of the screen. Earning shows only as the number rolling up slowly, tenth by tenth. No reason text, no toast, no levels, no badges. The earning rules are fixed and server-side. The animation is designed in the Simulator spike. #236 stays intact: no points, no levels. |
| D2 | What happens with chat? | „Mély válasz keretben” | Each tier has a monthly allowance of **deep answers** (the stronger model). When it runs out, Boop keeps answering, without limit, on the **quick** model; one credit buys one more deep answer. The chat never stops. |
| D3 | Month end? | „Plafonig gyűlik” | Nothing expires. The monthly subscription top-up only fills up to a ceiling (2× the monthly grant). The header number never drops by itself. |
| D4 | Free tier? | „Kóstoló + próbahét” | Free: every non-AI function without limit; AI only from credits earned by logging, plus one Ma evaluation a week and the short weekly review. New users get a **7-day free Plus trial** (App Store introductory offer). |
| D5 | Price level? | „Magasabb ár” | Plus **6 990 Ft/month**, Pro **16 990 Ft/month**. Prices and allowances live on the server, so they can move after the second cost-reduction round without an app release. |
| D6 | The two existing users (and the owner)? | „most mindenki Pro-t kap” | Every account is comped **Pro** for now. Reading (correctable): until purchases are live (slice 4) every account, new ones included, is Pro; from then on the existing accounts stay comped Pro and new sign-ups start on Free with the 7-day Plus trial. |
| D7 | How does the chat show the model? | „a chatben egy picike ikonnal mostantól akkor jelezzük kérlek, ha az okos modellt használja valaki. UX UI kérdés” | A **tiny icon marks an answer made by the smart model** (a deep answer); quick answers carry no mark. Designed in the Simulator spike. „Mostantól”: it does not wait for the tiers — it ships as the first, stand-alone slice, driven by the answer mode the server already stores per message (`ai_message.answer_mode`, effective mode since `.453`). |

Interpretation recorded with D1 (correctable): the balance shows **one decimal** (`12,4`) and rolls up in tenths,
which also lets a single log be worth a small amount (0,1–0,3).

## 3. Goals, non-goals, anti-goals

**Goals**
- The user always knows what he has: his tier, deep answers left this month, his credit balance. No silent
  degradation, ever.
- Every tier covers its own AI cost for typical use; the worst case is bounded and known (§6).
- Logging feels quietly rewarded: the number grows as you use Boop.
- Credits are a real currency: they buy real AI work at a fixed, visible price.
- App Store compliant (§8).

**Non-goals**
- No points, levels, badges, streak rewards, leaderboards, quests (#236, #52).
- No reason text or toast for earning (D1).
- No web or external payments; no Android.
- No cost reduction here (`.453` and its second round own that).
- No family sharing, no yearly plan in v1 (possible later; noted in §11).

**Anti-goals (failure even if it technically works)**
- The header number drops on its own (D3).
- A promised allowance needs logging to be reached (breaks App Store 3.1.2(a) and the trust it is meant to build).
- A feature's credit price is unknown before tapping it (Cursor/Adobe backlash, §Prior art).
- Boop starts to feel like a game or a shop: nagging upsell, countdowns, „only 2 left!” pressure. Boop never pushes a
  purchase (same rule as the Pénz area: no urgency).
- The chat stops answering.

## 4. The system

### 4.1 Tiers

| | **Free** | **Plus** — 6 990 Ft/hó | **Pro** — 16 990 Ft/hó |
|---|---|---|---|
| Everything without AI: logging (meal, training, sleep, check-in, weight, habits, journal), plans, charts, the training player, habits and chains, recipes and pantry by hand, money, reminders | ∞ | ∞ | ∞ |
| Base AI: meal recognition (photo/text), meal advice after saving, recipe import and breakdown, pantry AI, voice note transcript, habit suggestions, „Mit tud rólam Boop”, training-block generator and review, calendar load scoring, day review | credits only (price §4.3) | ∞ | ∞ |
| Chat — quick answers | 0,2 credit each | ∞ | ∞ |
| Chat — **deep answers** / month | 0 (1 credit each) | **60** | **250** |
| Ma page: Boop's daily evaluation | 1 / week | 3 refreshes / day | 6 refreshes / day |
| Mail classification (if a mailbox is connected) | — | 40 / day | 100 / day |
| Szakértők evening council | — | 2 evenings / week | every evening |
| Night insight search | — | 1 night / week | every night |
| Weekly review + Sunday look-back | short version | full | full |
| Weekly fact consolidation | monthly | every 2 weeks | weekly |
| Weekly forecasts | — | — | yes, if `mezo-r36n9.457` brings them back |
| **Monthly credit grant** (ceiling) | 0 | **15** (30) | **50** (100) |
| Earned credits for logging | yes, ≤ 1,0 / day | yes | yes |
| Credit pack (any tier) | 40 credits · 1 990 Ft | same | same |

The owner's own account becomes **Pro** at migration (production write, named in the plan). #231's `premium` flag is
replaced by the tier: Pro ⇒ every council evening; Plus ⇒ two.

### 4.2 The credit

- **One unit, one decimal.** Stored as an integer of tenths (`12,4` = 124). Shown with one decimal, Hungarian comma.
- **Sources:** monthly grant (Plus/Pro, at each renewal, capped at the ceiling), earned (logging), bought (packs).
- **Nothing expires** (D3; also Apple 3.1.1 for bought credits). One balance, one number — no split wallets shown.
- **Ceiling applies only to the monthly grant:** grant = min(grant, ceiling − balance), never negative. Earned and
  bought credits are always added in full.
- **Spending order:** a gated use first consumes the tier's allowance for that feature; only when it is gone does it
  cost credits — and only after the user taps the priced action (§5.3). Background features never spend credits on
  their own.
- **Not money:** cannot be cashed out, transferred or gifted; no random rewards.

### 4.3 Credit prices (what one credit buys)

| Use | Credits | Real cost after `.453` | Margin at pack price (9,2 c/credit net) |
|---|---|---|---|
| One deep answer | 1,0 | 4,3 c | ~53 % |
| One quick answer (Free) | 0,2 | ~1,0 c | ~46 % |
| One meal recognition (Free) | 0,2 | ~0,2 c | high |
| Other base-AI use (Free) | 0,2 | ≤ 1 c | high |
| One extra Ma evaluation refresh | 0,2 | ~0,1 c | high |
| One Szakértők evening (beyond the tier) | 0,5 | ~3,6 c | ~22 % |
| One night insight search (beyond the tier) | 1,0 | ~4–10 c | −7 … +55 % — watch; reprice after round 2 |
| Full weekly review for one week (Free) | 1,5 | ~0,8 c | high |

Prices are server configuration. The app reads them; nothing is hard-coded on the phone.

### 4.4 Earning (fixed, server-side, never explained on screen)

| Logged by hand | Credits | Max / day |
|---|---|---|
| Meal | 0,2 | 4 |
| Training or sport session finished | 0,3 | 1 |
| Sleep | 0,1 | 1 |
| Morning check-in | 0,1 | 1 |
| Evening journal or gratitude | 0,1 | 1 |
| Morning or evening chain completed | 0,1 | 2 |
| **Daily ceiling** | **1,0** | |

Anti-abuse: only deliberate manual logs count (HealthKit/Watch automatic samples do not); an edit never re-earns
(`MealSavedEvent` fires on edit too — dedupe by entity id); one reward per kind per slot (e.g. per meal slot); a log
deleted within 24 h has its reward withheld from the next earnings (the number never visibly drops); idempotent by
(user, kind, source id). Research: cash-style incentives move health behaviour short-term and fade after they stop;
performance-contingent rewards can crowd out intrinsic motivation — so earning is small, capped, silent, and never the
way to reach what a tier promises.

### 4.5 The 30 USD cap becomes a safety net

The tier limits are what users meet. The rolling USD cap stays only as an abuse/bug fuse, raised per tier (Free 5,
Plus 25, Pro 60 USD as a starting point), and when it trips Boop says so honestly („Ma túl sok volt; holnap újra
megy”) and the owner is alerted. No silent model swap remains anywhere.

### 4.6 Rules settled for the builder (session's calls after the builder check, correctable)

- **Period.** Paid allowances run on the subscription cycle (from the renewal date, as Apple bills); Free's weekly
  items on the calendar week (Monday, Europe/Budapest). Per-week tier items (Plus: 2 council evenings, 1 night search)
  run on **fixed server-chosen days** (council Wednesday + Sunday, night search Sunday), not user-picked.
- **Upgrade** (Apple applies it at once): the new tier's full allowance starts at that moment, the monthly grant of the
  new tier is added (ceiling applies). **Downgrade** takes effect at the next renewal (Apple's rule). **Lapse/expiry**
  → Free; the credit balance stays and stays spendable (nothing expires). Unused allowance never carries over (credits
  do).
- **Account, not device:** tier, allowances and balance are per account on the server; every device of the account
  sees the same.
- **Deep vs quick:** automatic. Boop routes simple requests (logging, short look-ups — the `.453` fast path) to the
  quick model, which never consumes allowance; real questions use a deep answer while the allowance lasts. After that
  the answer comes on the quick model (no mark) with „Mélyebben (1 kredit)”, which re-answers the same question on the
  deep model; deep answers carry the smart-model icon (D7).
- **Denied state:** a gated action never fails silently. The server answers `402` with a typed body
  `{reason: ALLOWANCE_USED | NOT_ENOUGH_CREDIT | TIER_REQUIRED, priceTenths, balanceTenths}`; the app shows the unlock
  sheet with the balance, the price, „Kredit vásárlása” and „Szint váltása”. Features are never hidden for lack of
  credit; their price is on the button.
- **Ledger invariants:** spending never takes the balance below zero (checked in the same transaction, row lock per
  user). Purchases are deduplicated by Apple transaction id (app post and server notification may both arrive). A
  refunded pack revokes up to the remaining balance; the rest becomes a debt paid first from future credits — the one
  case where the number may drop, because the user asked Apple for the money back.
- **Watch:** no counter and no purchase on the Watch in v1; any AI the Watch triggers obeys the same server-side tier.
- **Comped tiers:** the owner can give an account a tier without payment (server setting, no UI) — needed for the
  owner, existing users and testers.

### 4.7 Rollout

The smart-model icon (slice 0) ships first, on its own. The server parts (slice 1) ship with **gating off** behind a
switch until `.453` is live and the iOS screens exist; then it is switched on. Every account is comped Pro (D6) until
StoreKit (slice 4) is live; from then the three existing accounts stay comped Pro and new sign-ups start on Free with
the 7-day Plus trial. Production writes: the tier of the three accounts (named in the plan).

## 5. What the user sees (approved Simulator spike, owner 2026-12-14: „Jó, jöhet a terv”)

Spike: branch `spike/fizetos-szintek` (6c203c270, throwaway), screenshots and the roll-up video
`docs/design_2.0/prototypes/boop-ios-spike/fizetos-1…9` on that branch. Since the spec was written the app moved from
the barless ring to the Világos shell (tabs Ma · Napló · Edzés · Test, a common page head with the calendar button on
the left and Fiók on the right); the spike placed the counter there.

1. **Header credit counter** — a coin glyph (a ring with a four-pointed spark) and the number, no text, in a glass
   capsule **in the Ma and Napló page heads, immediately left of the Fiók button** (not in the chat or rooms: credit
   prices show on their buttons there). When credits arrive, the number climbs tenth by tenth (~0,2 s a tenth, the
   whole climb ≤ 3 s, numeric-text roll per step) while the coin glows softly, then settles; a drop is one quiet step.
   Reduced motion → a plain cross-fade. VoiceOver reads „Kredit: 12,4”. Tapping it opens **Keretem**.
2. **Keretem (my allowance)** — tier name and renewal date; per feature „maradt / összes” as calm meters (deep
   answers 42 / 60, council evenings 1 / 2 …); the credit balance with its next grant and ceiling; the price list of
   §4.3; „Kredit vásárlása” and „Szint váltása”. Warning only at 80 % used, once, inside this page and in the chat —
   never a push notification.
3. **Tier chooser** — Free / Plus / Pro side by side in the Napkelte look, what each gives (App Store 3.1.2(c)), the
   7-day trial on Plus, Terms of Use + Privacy Policy links, restore purchases. Built on StoreKit 2's
   `SubscriptionStoreView` styled to the canon, or a custom view over `Product.purchase()` if the canon can't be met.
4. **Unlock moment** — when an allowance is used up and the user asks for more: a small sheet „Ez 1 kredit” with the
   balance after, one button. In the chat (D7): a deep answer carries a tiny smart-model icon (VoiceOver: „Okos
   modell”); a quick answer has no mark. When the deep allowance is used up, a quick answer to a real question offers
   „Mélyebben (1 kredit)”. No dialogs stacking, no countdowns.
5. **Free user** — sees the same screens; AI entry points show their credit price on the button („Felismerés ·
   0,2”). The home and logging look identical to Plus.

Strings Hungarian (and English per the language switch), never emoji, never „Mezo”. Dynamic Type at the largest
sizes, VoiceOver labels on every control, smallest iPhone width, offline: the counter shows the last known balance.

## 6. Economics (worst case: everyone uses the full allowance, grant and earned credits on deep answers)

Net revenue per month = price ÷ 1,27 (Hungarian VAT) × (1 − 15 % App Store, Small Business Program) at 360 Ft/USD:
**Plus 13,0 USD, Pro 31,6 USD.** AI cost per user type after `.453` (today's in brackets), USD/month:

| User type (chat questions/day) | Free | Plus | Pro | Today, no cap |
|---|---|---|---|---|
| 1 Alkalmi (2) | 0,3 | 4,0 → **+9,0** | 6,4 → **+25,2** | 11,5 |
| 2 Laza (5) | 0,6 | 7,7 → **+5,3** | 11,3 → **+20,3** | 22,0 |
| 3 Átlagos (15) | 1,0 | 13,2 → **−0,2** | 24,2 → **+7,4** | 54,2 |
| 4 Elkötelezett (25) | 1,4 | 17,5 → −4,5 | 29,9 → **+1,7** | 87,5 |
| 5 Power (40) | 1,7 | 23,5 → −10,6 | 38,0 → **−6,4** | 142,0 |

- **Paying mix** (10 % type 1 and 25 % type 2 on Plus, type 3 split Plus 20 % / Pro 15 %, 20 % type 4 and 10 % type 5
  on Pro): **+2,8 USD per payer** after `.453`, **+5,8** with the audit's further proposals — one payer carries ~4
  Free users.
- **Public mix** (75 % Free): about break-even in the worst case after `.453`; positive with the audit proposals. Real
  usage is below the worst case (not everyone exhausts the allowance), to be measured after launch.
- **Today's costs** (before `.453`) would make every paid tier negative from type 3 up: launch only after `.453` is live.
- Stress: 30 % commission (no Small Business Program) cuts Plus net to 10,7 and Pro to 26,0.
- The power user loses on every tier; rare in practice. If many appear, a higher tier is the lever (§11).
- Trial cost: one week of Plus ≈ 1–4 USD per trial user.

## 7. Approaches considered (how to build)

| Approach | What it is | Trade-off | Verdict |
|---|---|---|---|
| **A. Own server ledger + StoreKit 2 direct** | Backend owns tier and an append-only credit ledger; iOS buys with StoreKit 2 (`appAccountToken` = user id); App Store Server Notifications V2 + the App Store Server Library (Java) verify and credit renewals and packs | Most work up front; full control, no third party, no extra fee, data stays ours | **Chosen** |
| B. A third-party subscription service (e.g. RevenueCat) | Purchases and entitlements through the service's SDK; our server only reads its webhooks | Faster purchase plumbing, dashboards; new spending above its free tier, user data to a third party, the ledger still ours anyway | Rejected (new spending + privacy) |
| C. Device-only StoreKit | Entitlements checked on the phone only | Background jobs and the chat gate run on the server and could not trust it | Rejected |

## 8. App Store rules this design satisfies

- 3.1.1: credits and unlocks sold only via In-App Purchase; bought credits never expire; restore purchases offered.
- 3.1.2(a): subscriptions may include consumable credits; ongoing value; works on iPhone and Watch; the tier's promise
  needs no logging (earned credits are a bonus on top).
- 3.1.2(c): the chooser states exactly what each tier gives before the purchase.
- Earned credits cannot be cashed out; no random paid items.
- Owner actions before selling (outside the code): App Store Connect **Paid Applications Agreement**, tax and bank
  details, Small Business Program enrolment, Terms of Use + Privacy Policy pages.

## 9. Architecture (for the builder)

- **Backend, new feature `credit`** (`feature/credit/{controller,service,entity,repository,config}`, contract
  `api/feature/credit/credit.yml`):
  - `credit_ledger` (append-only, `OwnedEntity`, amount in tenths, kind GRANT/EARN/BUY/SPEND/WITHHOLD/ADJUST, source
    key unique for idempotency) and a balance read model; spending is transactional and exact (not
    `llm_log_history`, which is async and overshoots).
  - `feature_usage` per user, feature and month for allowances.
  - `TierPolicy` (`@Validated` properties: prices, allowances, grants, ceilings, credit prices, earning table) — the
    single source the API serves to iOS.
  - Earning: `@TransactionalEventListener`s on the existing events (MealSavedEvent, WorkoutFinishedEvent,
    SportSessionLoggedEvent, SleepLogSavedEvent, CheckInSavedEvent, journal/gratitude events; habits need a new
    chain-completed event). `credit` listens; the logging features never import it (ArchUnit cycle rule).
  - Gates: deep-vs-quick routing in the chat planner; `UserFanOut` gains a tier-aware fan-out replacing
    `forEachPremiumUser` (council, observation, monthly, Szakértők daily) and gating the reflection/hypothesis loop,
    weekly review/memoir, fact merge, predictions per §4.1; lazy features (`/api/boop/brief`, meal draft …) check
    allowance or credit price before calling the model.
- **Tier storage:** `app_user.tier` (FREE/PLUS/PRO) + subscription state (product, expiry, original transaction id);
  `premium` becomes derived/removed (Liquibase).
- **Purchases:** `POST /api/credit/apple/notifications` (ASSN V2, JWS-verified) for SUBSCRIBED / DID_RENEW / EXPIRED
  / REFUND / ONE_TIME_CHARGE; the app also posts each verified transaction after purchase for instant effect.
  Refund of a pack → WITHHOLD from future credits (number never drops) or block spending below zero.
- **Smart-model icon:** `ai_message.answer_mode` (adaptive / thinking / fast) already exists; `.453` stores the
  effective mode. Expose it on the chat message DTO (contract + iOS model); deep = not `fast`.
- **iOS:** `BoopCore/Credit/CreditStore.swift` (balance, allowances, prices; cached, refreshed on foreground and after
  any gated action), `BoopDesign` counter component with the roll-up motion, Keretem page, tier chooser, unlock sheet,
  chat „gyors válasz” mark. StoreKit 2 (iOS 26 target, so every current API is available).
- **The USD cap** (`mezo.llm-log.budget`) stays as a per-tier safety fuse (§4.5), with an honest message.

## 10. Slices (each mergeable, each with its own „Kész, ha…”; refined in the plan)

0. **Smart-model icon in the chat** (D7): the chat API exposes each answer's effective mode; the bubble shows the
   tiny icon on deep answers. Independent of everything below.
1. **Ledger + tiers on the server**, no purchases yet: tier column, ledger, allowances, policy, gates, the owner →
   Pro; the cap becomes a fuse.
2. **iOS: counter, Keretem, chat mark, unlock sheet** against slice 1 (tier set by hand).
3. **Earning** from logging events + the roll-up animation as approved in the spike.
4. **StoreKit:** products in App Store Connect, tier chooser, trial, packs, server notifications, sandbox + TestFlight
   check. Blocked on the owner's Paid Applications Agreement.
5. **Docs, handbook, decisions, release.**

## 11. Left to the builder / later

- Exact placement of the counter per room, the roll-up curve and duration, the counter icon and the smart-model icon (spike).
- Yearly plans, family sharing, a higher „Max” tier for power users (after real usage data).
- Repricing after the second cost-reduction round (configuration only).
- English strings for the new screens (language switch).

## Prior art

Full report: `docs/superpowers/research/fizetos-szintek/recon-prior-art.md`.
- **Adopted:** Apple 3.1.1/3.1.2 rules (credits via IAP, bought credits never expire, subscriptions may include
  consumable credits, promise without extra tasks) — https://developer.apple.com/app-store/review/guidelines/ ;
  15 % Small Business Program rate (EU terms from 1 Oct 2026:
  https://www.apple.com/uk/newsroom/2026/08/apple-announces-changes-for-apps-in-the-european-union/); StoreKit 2 with
  server-side truth and `appAccountToken` (WWDC25 „What's new in StoreKit and IAP”,
  https://developer.apple.com/videos/play/wwdc2025/241/); Duolingo's earned currency beside a paid tier, friction
  instead of a wall for free users (https://blog.duolingo.com/duolingo-energy/); visible „left this month” and a warning
  before the limit.
- **Rejected / guarded against:** opaque or silently changed allowances (Cursor 2025,
  https://techcrunch.com/2025/07/07/cursor-apologizes-for-unclear-pricing-changes-that-upset-users/; Adobe 2025
  credit cut; GitHub Copilot 2026 metered shock); EU alternative payments and US link-outs (extra duties / not final);
  random rewards.
- **Behaviour evidence:** incentives change health behaviour short-term and fade
  (https://pmc.ncbi.nlm.nih.gov/articles/PMC4728181); hence small, capped, silent earning. No source found on
  app-point abuse — the anti-abuse rules are our own.

## Codebase terrain

Full report: `docs/superpowers/research/fizetos-szintek/recon-codebase-terrain.md`.
- **Premium today:** `app_user.premium` (Liquibase `202612101700_mezo-r36n9.344_premium_and_claim_review.sql`), only
  gate `UserFanOut.forEachPremiumUser` (`backend/.../feature/auth/service/UserFanOut.java:36-40`) for the character
  jobs; iOS learns it only via `available:false` on `/api/character/szakertok/today` and hides the row silently.
- **The cap:** `application.yml` `mezo.llm-log.budget` (30 USD, rolling 30 days, 70/90/100 %), `LlmBudgetService`,
  pre-flight in `LlmCallContextHolder.runWith`, degrade routing in `LlmModelRouter`; inert when the LLM log is off;
  async writer overshoots. iOS shows nothing.
- **Expensive features:** `ReflectionJob` → `HypothesisPipelineService`; `Character*Job`, `SzakertokDailyJob`;
  lazy `BoopBriefService`; `DayReviewService` (+ warm-up job); `WeeklyReviewJob`, `MemoirJob`, `QuarterlyReviewJob`;
  `FactMergeJob`; `PredictionJob`. All fan out per user with no per-user opt-in except premium.
- **No ledger/points code exists.** The XP world (gamification, quest, progression, activity) was removed in
  `mezo-r36n9.97.5` because the web app it lived in was retired (#52) and Boop's standalone spec chose not to port it
  („Boop stays calm”); `RetiredAreasGoneIT` blocks those package names — the new package is `credit`. Lesson taken:
  points that buy nothing did not survive; a credit that buys real AI work, shown as one quiet number, is a different
  thing and keeps #236.
- **Events to hang earning on:** MealSavedEvent (save and edit), WorkoutFinishedEvent, SportSessionLoggedEvent,
  SleepLogSavedEvent, CheckInSavedEvent, WeightLogSavedEvent, journal/gratitude events; habits have none; HealthKit
  sync emits events too (excluded).
- **No StoreKit code, no receipt validation, no entitlement endpoint** — greenfield. iOS target 26.0.
- **Traps:** ArchUnit layer + cycle rules (credit listens, never called by the loggers), contract-drift gate
  (`api/feature/credit` ↔ `ios/BoopKit/Sources/BoopAPI/openapi.yaml`), Testcontainers for the full suite, CODEMAP
  regeneration, production `app_user` writes need the owner's OK, the Ma page look is owned by `mezo-r36n9.415`
  (Living Atlas) — the counter must be placed in agreement with that work.
