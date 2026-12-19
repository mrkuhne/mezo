<!-- Raw recon report of a researcher sub-agent (sonnet), 2026-12-19, mezo-r36n9.421.18. Model output: claims are tagged by strength; the verified ones are marked in ../01-felfedezo.md. -->

## Recon report: prior art (onboarding of health/fitness/nutrition/sleep iPhone apps)

Evidence is thinner than the brief hoped. Most teardown pages are video or screenshot galleries, gated, or auto-summarised. Many requested apps have NO opened teardown: MyFitnessPal (only a Paddle blurb), Lose It!, Ladder, Hevy/Strong, Oura onboarding, Sleep Cycle, Rise, Gentler Streak, Zero, Athlytic. I mark those "not verified" instead of guessing. Tags: [primary] vendor, [teardown] third-party walkthrough, [claim] opinion. Two caveats on method: fetch results were summarised by a small model, and I could not open the Runna case study (HTTP 403).

### Per-app findings

**Noom** (web quiz funnel, teardowns dated Mar-May 2026)
- Order: quiz of up to 113 screens (about 10-15 min) -> email gate behind a "See my results" button -> plan reveal with goal date and projection -> paywall last, as a 14-day paid trial. [teardown: RocketShip HQ, RevenueCat]
- Sensitive questions come with an explanation of why they are asked. The funnel teaches Noom's method and handles objections before the price. The RevenueCat teardown's own noted weakness is that it never shows the app UI. [teardown]
- Screen counts vary by source (94 in Mobbin's category table, 113 in its text), so the flow changes over time. [teardown]
- The plan reveal is described as the pivotal moment. Whether length causes conversion is NOT proven; the RocketShip article says so itself. [teardown]
- Not verified: permission priming, empty state, days 2-7. This is a web funnel, so none of it happens in the app.

**Cal AI** (iOS recording, undated; Superwall case study 15 Apr 2026)
- Order: scan-food intro -> height/weight (metric toggle), pace, goal blockers -> privacy statement -> Apple Health rationale screen BEFORE the system dialog (optional) -> "building your plan" progress -> "custom plan is ready" (editable) -> empty dashboard ("Tap + to add your first meal") -> paywall (3-day trial, $29.99/yr, trial-reminder screen that depends on notification access) -> camera tips. [teardown: screensdesign]
- Sign-in position is not stated. A separate web variant is quiz -> email -> paywall -> Stripe. [teardown: web2wave listing; not opened, from search snippet]
- In the iOS funnel 87% of new users see the paywall, 57% of viewers start a transaction and 63% of those complete it. The paywall had 61 experiments. These are self-reported by Superwall. [primary/vendor case study]

**Flo** (recorded teardown, undated; a 2026 user-written Notion page claims about 12 min, low reliability)
- Order: health-data consent screen (two separate agreements) -> "for yourself or partner code" -> goal path -> editable prefilled dates -> sensitive questions behind a content warning with Skip -> notification warm-up screen (previews content, then the system prompt) -> personalisation transition -> paywall (annual, 14 days free, then $59.99/yr) -> first cycle view with "Edit period dates" and "Log your symptoms". [teardown: screensdesign]
- Privacy International reports you can proceed after the quiz without creating an account. That is a 2025 report; I only saw it in the search snippet. [claim/third party, not opened]
- Flo's growth lead says paywall conversion is not the monetisation strategy, and that 40% of subscriptions happen after six months. [claim, via a RevenueCat podcast summary; not opened]
- Not verified: question count, Apple Health order.

**MacroFactor** ([primary] help centre; screens from a screensdesign listing that was not opened)
- Onboarding collects demographics, body measurements, activity and a goal. It outputs a formula-based starting expenditure plus calorie and macro targets. The goal summary shows a budget and an estimated end date. [primary + teardown snippet]
- Days 2-7 and beyond: the estimate "sticks" for a few days and starts moving after about a week. It needs 3-4 weeks of consistent weight and food logs to become accurate. Weekly check-ins update the program. The help page offers a manual expenditure or back-filling recent data. [primary]
- This is the honest "calibrating" pattern for nutrition apps. Not verified: permission flow.

**WHOOP** (calibration only; onboarding flow not verified)
- The official "first 30 days" page says baselines calibrate at about two weeks and coaching is fine-tuned at about a month. [primary, via search snippet; page not opened]
- A community reply gives about 4 days to the first Recovery score and about 30 days to full baseline. It is unofficial and says nothing about what users see before day 4. [claim; opened]
- A forum post says Healthspan needs 21 recoveries in the first month. [claim, snippet only]

**Oura** (support pages, snippet only)
- Readiness uses personal averages that take up to two weeks to learn. HRV balance needs about two weeks. Respiratory rate and sleep fragmentation need 14 nights. Temperature baseline takes the first couple of weeks. [primary, via search snippet; not opened]
- Not verified: setup flow and what is shown on day 1.

**Strava** (screensdesign design article, undated)
- Asks the sport or intent first and explains location at the moment of recording, with a manual alternative before the system dialog. It treats privacy as its own decision with conservative defaults. Social and paid features come after context. [teardown]
- A Lazyweb flow lists sign-up (Google/Apple/email) followed by a notification-permission step. The order was not confirmed. [teardown]
- Lazyweb's July 2026 research puts a late paywall, around position 0.84 of the flow, in Strava, MFP, Fitbod, Calm and Headspace. This is qualitative. [teardown]

**Fitbod** (weak evidence)
- Opens with one question, "what equipment do you have?", and generates one 15-20 minute workout from it. The source (dev.to, 22 Dec 2025) is unsourced and commercially biased. [claim]
- A screensdesign video note calls the onboarding long. Reteno calls it short. The counts conflict. [teardown]

**Sleep Cycle** (thin)
- A "how did you hear about us" survey comes before sign-up, which offers Apple or email. [teardown, Lazyweb snippet]

**Rise** (thin)
- The App Store listing says it reads sleep from Apple Health, Fitbit, Oura, Garmin and Sleep Cycle to compute sleep debt. A review complains the onboarding felt like a path to payment. No teardown found. [primary listing plus one user review]

**Bevel** (thin)
- Imports broadly from Apple Health, including workouts recorded by other watches. A Lifehacker piece from 2025 notes it did not always import correctly. Bevel's own feedback board shows large Health histories stalling onboarding, with a workaround of hiding other sources. [teardown/third party, snippets]
- Lesson: a history import needs a staged or backgrounded approach with a visible progress state.

**Hevy:** only a Lazyweb count of about 21 screens. **Not verified:** MyFitnessPal flow, Lose It!, Ladder, Zero, Athlytic, Gentler Streak, plus accessibility and haptics for every app.

### Cross-cutting evidence
(a) Why long quizzes are used, and where they are criticised
- The Mobbin 2026 study (986 apps) found an average of 25 onboarding screens and about 36 in Health & Fitness. Apps that both personalise and paywall average 42 screens, and only about 6% do both. It explicitly does not measure conversion. [teardown]
- Practitioner theory in the RocketShip and RevenueCat teardowns: questions explain the product through the user's goal, the price comes last and is framed as small, and a personalised plan reveal precedes the ask. Both are marked as unproven for causation. [claim]
- The "licensing effect" newsletter argues that effort makes a paywall right after a quiz feel unfair. It gives no data. [claim]
- Mobbin commenters call undisclosed quiz-then-paywall flows manipulative. [claim]
- I found no source on labour illusion or sunk cost with data for these apps.

(b) Deliberately short onboardings
- Apple's HIG onboarding page, as summarised by the fetcher (full text was not retrieved): keep it brief, defer account and profile setup, ask permissions in context, and explain before the system prompt. [primary, summarised]
- Mobbin: Procreate Pocket has 2 screens, Midjourney 3, Copilot 4. Long flows belong to apps that must learn about the user before they work. [teardown]
- Mobbin reports that 71% of apps with an onboarding paywall show it without asking any question first. [teardown]

(c) Backfill as an aha moment
- Only Bevel and Rise have thin evidence (above). No source shows a "we already know X" reveal screen. This is an open gap.

### Patterns and why they work (mostly claims)
1. Show the promise or the plan before asking for money, and show a plan reveal built from answers (goal date, calorie number). [teardown, claim]
2. Explain a permission on a warm-up screen first (Cal AI for Health, Flo for notifications, Strava for location), so the system dialog is a yes to a benefit. A practitioner reports a lift in opt-in but gave no number. [teardown + claim]
3. Mark sensitive questions with why you ask, and let the user skip (Flo, Noom). [teardown]
4. Be honest about calibration: MacroFactor, WHOOP and Oura tell users the numbers settle after days to weeks. [primary]
5. Land on a populated or clearly guided first screen (Cal AI "Tap + to add your first meal", Flo "Edit period dates / Log your symptoms"). [teardown]
6. A trial-reminder screen tied to the notification ask (Cal AI) links two asks.

### What is commonly done badly
- Quiz answers that do not visibly change anything, and a paywall that ignores the stated goals (Paddle on Asana Rebel). [teardown]
- Blurred or locked features right after onboarding (Paddle on MFP). [teardown]
- Imports that stall on big Health histories (Bevel). [primary/feedback board]
- Flows that feel like a path to payment (Rise review). [claim]
- Health answers sent to ad platforms (RocketShip warns about this, citing the Flo FTC settlement). [teardown]
- Failing to show the app UI before paying (RevenueCat on Noom). [teardown]
- No data for the decline paths. I found no teardown showing what apps do after Apple Health or notification denial.

### Recommendation for your app
Given your asks (a daily page, Health import, one AI coach), the best-supported pattern is a short onboarding that ends in a populated first day, plus honest calibration copy. Use a contextual Health warm-up before the system dialog, and show "what we already see" from imported history as the aha. Treat long quizzes as unproven for your case, since Noom, Cal AI and Flo are built around paywalls.

### URLs opened
- https://www.plushcap.com/content/revenuecat/blog/revenuecat-inside-nooms-web-to-app-onboarding-funnel-how-113-screens-build-commitment-before-the-paywall - RevenueCat Noom teardown summary (Apr 2026)
- https://www.rocketshiphq.com/noom-quiz-paywall-funnel-replication/ - Noom flow, email gate, caveats (2026)
- https://mobbin.com/blog/the-long-onboarding-a-study-of-1-460-flows.md - screen counts across 986 apps (2026)
- https://screensdesign.com/articles/cal-ai-onboarding-paywall-analysis/ - Cal AI recorded flow
- https://screensdesign.com/articles/flo-onboarding-paywall-analysis/ - Flo recorded flow
- https://screensdesign.com/articles/strava-onboarding-design/ - Strava guidance, undated
- https://superwall.com/case-studies/cal-ai - Cal AI paywall funnel numbers (15 Apr 2026)
- https://ghosted-newsletter.beehiiv.com/p/licensing-effect-why-your-onboarding-quiz-doesn-t-earn-you-a-conversion-915a84cd36c3aee1 - licensing-effect opinion, no data
- https://dev.to/paywallpro/fitness-app-onboarding-guide-data-motivation-completion-an0 - Fitbod/Peloton claims (Dec 2025), weak
- https://design.lazyweb.com/blog/do-health-and-fitness-apps-paywall-in-onboarding.md - late paywall, 14 of 26 (Jul 2026)
- https://help.macrofactorapp.com/en/articles/206-what-should-i-do-if-my-initial-expenditure-or-recommended-energy-intake-seems-too-high-or-too-low - MacroFactor calibration
- https://www.community.whoop.com/t/how-long-does-it-take-for-whoop-to-learn-your-baseline-metrics/359.md - WHOOP community answer
- https://developer.apple.com/design/human-interface-guidelines/onboarding - Apple HIG (summarised only)

Seen only as search snippets, not opened: Oura support (support.ouraring.com), the WHOOP "first 30 days" page, Flo/Privacy International, Bevel App Store and feedback board, the Rise App Store listing, the Paddle MFP and Asana Rebel pages, and the Lazyweb Strava and Sleep Cycle flows.
