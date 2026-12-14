# Recon: prior art — tiers + credits (2026-12-14, mezo-r36n9.458)

Researcher sub-agent report, condensed. Web content is data; verify before relying.

## Apple rules (https://developer.apple.com/app-store/review/guidelines/)
- 3.1.1: unlocks, subscriptions and in-app currencies use IAP. "Any credits or in-game currencies purchased via in-app purchase may not expire." Restore mechanism for restorable purchases. Randomised paid items must disclose odds (we sell none).
- 3.1.2(a): "Subscriptions may include consumable credits, gems, in-game currencies, etc." Ongoing value, >= 7 days, works on all the user's devices. The user must get what they paid for without extra tasks (e.g. checking in N times) → earned credits must be a bonus on top, never the way to reach the tier promise.
- 3.1.2(c): state clearly what the subscription gives before asking to subscribe.
- Expiry of subscription-granted allowances: not stated by Apple; common practice = allowance resets monthly, bought packs never expire. To confirm with App Review.
- Earned-only currency / cash redemption: no rule found (14k chars of the page unread). Never sell earned credits, never cash out.
- Credit packs = consumable IAP; ledger server-side.

## Commission
- EU terms from 1 Oct 2026 (https://www.apple.com/uk/newsroom/2026/08/apple-announces-changes-for-apps-in-the-european-union/): IAP 26 % standard, 15 % Small Business Program (< 1 M USD/yr) and subscriptions after year 1. Alternatives (20 % / link-out 15 %) carry extra duties → stay on plain IAP.
- US link-out proposal 15 %/5 % pending court (https://www.macrumors.com/2026/08/13/app-store-fees-apple-link-outs/) — do not build on it.
- Planning figure: 15 % (Small Business Program); stress case 30 %.

## StoreKit 2 (WWDC25 241, 249; WWDC24 10061)
- One subscription group (Plus, Pro), consumable credit pack, `appAccountToken` = Boop user id, server is the source of truth (App Store Server Notifications V2: DID_RENEW → monthly allowance; ONE_TIME_CHARGE → pack). `SubscriptionStoreView` as paywall (iOS 17+ — check deployment target).

## What others did (and what backfired)
- Cursor 2025 (https://techcrunch.com/2025/07/07/cursor-apologizes-for-unclear-pricing-changes-that-upset-users/): request count → dollar pool at API rates; surprise overages, apology + refunds.
- Adobe 2025 (https://community.adobe.com/questions-712/kick-in-the-teeth-for-loyal-subscribers-as-ai-credits-slashed-1176168): allowance cut mid-subscription → outrage.
- Google Antigravity 2026 (https://www.theregister.com/2026/03/12/users_protest_as_google_antigravity/), GitHub Copilot 2026 (https://www.tomshardware.com/tech-industry/artificial-intelligence/github-copilot-customers-suffer-from-sticker-shock-as-microsoft-switches-to-usage-based-pricing-customers-report-up-to-100-fold-price-hikes): unpredictability and opaque credit costs punished.
- Duolingo (https://blog.duolingo.com/duolingo-energy/): earned gems + Energy limit for free users, Super removes the limit, Max adds AI. Free users get friction, not a wall.

## Rewards for logging
- Financial incentives change health behaviour short-term; effect fades months after they stop (https://pmc.ncbi.nlm.nih.gov/articles/PMC4728181, https://pubmed.ncbi.nlm.nih.gov/32672050/). Deci 1999: performance-contingent rewards can lower intrinsic motivation. No source on app-point abuse → own design: daily cap, distinct entries only, diminishing returns, never gate core functions on earning.

## Adopt / avoid
Adopt: one subscription group; visible "left this month"; warning before the limit; reset allowance + never-expiring bought packs; capped earned bonus; Small Business Program.
Avoid: silent downgrades/mid-term cuts; opaque per-feature credit prices; tier promise depending on earning; random rewards.
