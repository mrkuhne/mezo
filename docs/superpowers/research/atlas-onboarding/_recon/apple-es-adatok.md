<!-- Raw recon report of a researcher sub-agent (sonnet), 2026-12-19, mezo-r36n9.421.18. Model output: claims are tagged by strength; the verified ones are marked in ../01-felfedezo.md. -->

## Recon report: prior art (onboarding, permissions, accounts, evidence)

Method note: developer.apple.com HIG pages are JS-rendered, so the normal URLs returned only a title. I read the same pages through Apple's own JSON mirror (developer.apple.com/tutorials/data/...), which carries the full text. HealthKit HIG footer says "Copyright 2026" and lists WWDC 2026 sessions, so it is current. The Onboarding and Launching change logs show last edits June 2024 (about 2.5 years old; no newer revision seen, treat as stable but not recently re-reviewed).

### PART A: Apple primary sources

**1. HIG Onboarding + Launching** (verified, full text)
- Goal: a flow that is "fast, fun, and optional". Ideally people learn by using the app. Onboarding comes after launch finishes and is not part of launch. No numeric length limit is given.
- Prefer interactive learning (try the action) and context-specific tips over one up-front flow (TipKit). A prerequisite flow should be brief and not require memorising.
- A separate tutorial should be skippable. If skipped, do not show it again, but keep it findable in Help, Account or Settings.
- Postpone nonessential setup and customisation. Give sensible defaults.
- Permissions: ask during onboarding only if the app cannot function without the access. Otherwise ask at first use of the feature that needs it.
- Do not ask for ratings or purchases before people have engaged.
- Keep licensing text out of the flow. Do not make downloads block onboarding. Keep onboarding about your app, not about the device.
- Splash: brief, only if needed, at the start of onboarding. Launch screen: must look like the first screen, no text, no branding. Restore previous state on relaunch (relevant for an interrupted onboarding).

**2. HIG Privacy** (verified)
- Ask only when the feature needs it, ideally at the moment of use. Launch-time asks are acceptable only if the resource is required for the app to work.
- Pre-alert screens are optional. If used: exactly one button, titled "Continue" or "Next", never "Allow". No Cancel/Close (unless law requires). No incentives. Do not imitate the system alert or show or annotate it. A misleading pre-screen leads to rejection.
- Purpose strings: one brief, specific sentence, active voice, sentence case, ends with a period, says how and why the data is used.
- The page has no denial-handling section. It only says choices can be changed in Settings > Privacy.
- Prefer passkeys, Sign in with Apple or Password AutoFill. Avoid passwords alone. Keep secrets in the keychain.

**3. Accounts and sign-in**
- HIG Managing accounts (verified): require an account only if core functionality needs it. Explain the benefits in the sign-in view. "Delay sign-in for as long as possible." Prefer passkeys when Sign in with Apple is not used. If passwords stay, add two-factor. Name the auth method on buttons ("Sign In with Face ID"). No in-app biometric opt-in toggle. Avoid the word "passcode". Account deletion: a clear in-app path (or a direct web link), real deletion, tell people when it completes, and revoke Sign in with Apple tokens.
- HIG Sign in with Apple (verified): use the system button, equally prominent, allowed titles "Sign in/Sign up/Continue with Apple". The page does not say when it is mandatory.
- App Review Guidelines (verified text; page truncated at 100k chars, revision date not captured):
  - 4.8: needed only when you use a third-party or social login. Exempt when the app "exclusively uses your company's own account setup and sign-in systems". Your email and password sign-in is therefore exempt.
  - 5.1.1(v): if there are no significant account-based features, let people use the app without login. If account creation is supported, in-app deletion is required. Do not require personal info except where core to function.
  - 5.1.3: HealthKit data may not be used for advertising or data mining, or stored in iCloud. You must disclose the specific health data collected.
- Fit: invite-only with server-side data sync is plainly "core functionality needs an account", so the sign-in gate is fine. Account deletion in-app is still mandatory.

**4. HealthKit**
- HIG HealthKit (verified): request only when needed, "not immediately after your app launches" (example: ask for weight when logging weight). Add a few succinct sentences to the system sheet (purpose strings). Do not build custom screens that replicate the system sheet. Do not add in-app screens that steer health-data flow. Never say "HealthKit" in user text; say "Apple Health". Alt-text on the page shows Apple's own example: an onboarding screen with "Sync Health Data" and "Skip for Now" buttons.
- Documentation "Authorizing access to health data" (verified): request only types you use. The system sheet is per type, followed by a screen for how much history (recent window or full). Read denial is invisible: the app cannot tell granted from denied, and queries just return nothing. `earliestAuthorizedSampleDate(for:)` exposes the history limit. Do not treat missing old samples as non-existent. SwiftUI has a `healthDataAccessRequest` modifier (HealthKitUI). Consider telling people that fuller access improves the experience.
- NOT verified: that the sheet shows again only for newly added types (the page does not say; commonly known behaviour, test on device). Background delivery was not fetched.
- Relevance: the history-window screen directly affects your "import past Health data" step, so design for a limited window.

**5. Notifications**
- HIG Managing notifications (verified): permission is required. The page does not say when to ask. Four interruption levels. Time Sensitive only for things happening now or within an hour, never for marketing. Marketing needs explicit opt-in. Provide an in-app notification settings screen.
- Documentation "Asking permission to use notifications" (verified): ask in context (for example after the first scheduled task) rather than on first launch. `.provisional` delivers quietly to Notification Center with Keep/Turn Off buttons and no prompt at all, so you can request it at first launch. Later requests never re-prompt. Check settings before scheduling.
- Live Activities: not fetched.

**6. EventKit** (verified)
- iOS 17+: write-only (`requestWriteOnlyAccessToEvents`: can create events, cannot read any, even your own) or full (`requestFullAccessToEvents`). There is no read-only. Keys: `NSCalendarsWriteOnlyAccessUsageDescription` or `NSCalendarsFullAccessUsageDescription`. Old `NSCalendarsUsageDescription` alone is auto-denied on iOS 17+.
- EventKitUI's `EKEventEditViewController` runs out of process and needs no permission at all. Apple recommends it when the app only needs to create or edit an event via UI.
- Fit: if you only add events to the calendar, use the editor UI or write-only. Ask for full access only if you must read the calendar.

**7. Accessibility** (HIG Accessibility, Motion: verified)
- Support text enlargement of at least 200% (Dynamic Type). Label elements for VoiceOver and Voice Control. Contrast WCAG AA (4.5:1 text, 3:1 large/bold), check light and dark. Do not rely on colour alone.
- Reduce Motion: replace x/y/z transitions with fades, avoid blur transitions, tighten springs.
- Motion must be optional and must not be the only carrier of information. Add haptics or audio instead. Do not make people wait for an animation. Avoid auto-dismissing views on a timer; use a "Continue" button. Targets 44x44 pt.

**8. iOS 26 and recent**
- Verified: "Performing fast account creation with passkeys" is an iOS 26+ sample. WWDC25 session 279 "What's new in passkeys" is referenced from the HIG. The HIG says to prefer passkeys if you do not use Sign in with Apple. Fallback below iOS 26: standard passkey registration (iOS 16+) plus Password AutoFill.
- Verified: HIG Offering help describes TipKit tips (popover, inline). Keep to 3 actions or fewer, define eligibility rules, pace frequency (for example once per 24 h). TipKit minimum is iOS 17 (from memory, not opened on this page).
- Verified: the HIG Motion page mentions Liquid Glass reacting to accessibility settings.
- Not verified: the automatic passkey upgrade API details (upgrade page 404), Apple's own first-run screens in Health/Fitness/Journal, App Intents suggestions. I did not open these.

### PART B: Evidence

- [data, vendor-sourced] Adapty State of Onboarding 2026 (subscription apps; sample size undisclosed; correlational): median onboarding is 5 screens (Health and Fitness 12). Completion is 89.7% for 1 to 5 screens and 62.8% for 21+. Screen 1 loses about 10% of sessions, about 5x any later screen. From screen 3 each screen loses 1.5% or less. 39% of top US apps use a "permission warm-up" screen. Transfers: the first screen matters most and mid-flow screens are cheap, so front-load value. Does not transfer: the conversion numbers (paywall).
- [data, controlled] RevenueCat Everlove A/B (19 Nov 2026, about 24k users): cutting 28 to 19 steps raised completion from 78.1% to 86.7%, but trial starts among paywall viewers fell 18%. Short flows increase completion but can remove commitment or qualifying questions. No retention figures were published.
- [report/claim, old] Appcues 2019, citing Localytics 2018 and Clutch 2017: day-1 retention 24.9%, 2-week 9.4%. Users give up if onboarding takes over 2 minutes. 82% want a reason for personal-data requests. Outdated and secondary; use only as direction. Amplitude 2025 report (via search snippet, not opened): half of products lose more than 98% of new users by week 2.
- [data/report] Notification opt-in on iOS: Airship 2025 median 48.85% (retail 43.5%); Batch Jul 2024 to Jul 2025 average 56% on iPhone. These are vendors that sell push tools. Airship's claim that onboarding campaigns lift opt-in by up to 40% is a vendor claim with no method seen. I found no rigorous public A/B on priming or delayed asking. Your app is a single known user, so opt-in benchmarks matter little; the in-context ask matters more.
- [data] NN/g "Permission Requests" (28 Apr 2019): users were 12% more likely to grant access when given a reason, and 81% more with a compelling versus a weak reason. Ask core permissions at first launch and others when the feature is needed. Offer value first.
- [data] NN/g "Mobile-App Onboarding" (21 Jun 2020): deck-of-cards tutorials did not improve task performance, so skip them or keep few cards, one idea each, with a visible skip. Contextual tips at the moment a feature becomes usable work better. Interactive practice helps for unfamiliar tasks. Asking for customisation data (for example fitness level) is fine if needed at start, with a stated reason. Visual-preference choices belong in settings. This is consistent with Apple's HIG.
- [data, via secondary summaries; paper not opened] Endowed progress: Nunes and Drèze, J. Consumer Research 32(4), 2006. Car-wash cards with 2 of 10 stamps pre-filled showed more persistence than 8-stamp cards. The effect is stronger when a reason is given for the head start. Use: show "already done" steps (such as signed in) as progress. Labour illusion: Buell and Norton, Management Science 57(9), 2011. Five experiments showed visible "work" lifts perceived value through perceived effort. I could not confirm effect sizes. Use: a real import-progress view (counting days read from Health) is legitimate. Fake loading is a dark pattern and would contradict Apple's "don't make people wait" motion guidance. Goal gradient, IKEA effect and first-week programmes: I did not find or open primary sources, so no claim.
- [claim] Time to value and day-1/day-7 retention: no rigorous source found that ties a first key action to D1/D7. Mobbin 1,460-flow study (about 25 screens average, iOS 27) is descriptive only (via search snippet, not opened).

### Recommendation
Follow Apple's own model:
1. Keep sign-in short, with passkey or AutoFill (and a passkey offer on iOS 26+).
2. Ask the profile questions only if the first screens need them; otherwise use defaults.
3. Get to a real screen quickly, then ask for Health, notifications and calendar each at the moment its feature is used, via a one-button "Continue" pre-screen and a specific purpose string.
4. Request notifications as provisional (no prompt) or ask in context, and use EventKitUI or write-only for the calendar.
5. Show real progress during the history import, and show an in-context path (Settings, Apple Health) if read access turns out empty.
6. Use TipKit for day 2 to 7 teaching.

### URLs opened (page date where seen)
- https://developer.apple.com/tutorials/data/design/human-interface-guidelines/onboarding.json (HIG Onboarding; change log Jun 2024)
- .../human-interface-guidelines/launching.json (Jun 2024)
- .../human-interface-guidelines/privacy.json (no date on page)
- .../human-interface-guidelines/managing-accounts.json (no date; cites WWDC25 279)
- .../human-interface-guidelines/sign-in-with-apple.json (no date)
- .../human-interface-guidelines/healthkit.json (Copyright 2026)
- .../human-interface-guidelines/managing-notifications.json (no date)
- .../human-interface-guidelines/accessibility.json and motion.json and offering-help.json (no date)
- .../documentation/healthkit/authorizing-access-to-health-data.json
- .../documentation/eventkit/accessing-the-event-store.json
- .../documentation/usernotifications/asking-permission-to-use-notifications.json
- .../documentation/authenticationservices/performing-fast-account-creation-with-passkeys.json (iOS 26+)
- https://developer.apple.com/app-store/review/guidelines/ (revision date not captured; text truncated at 100k chars)
- https://www.nngroup.com/articles/permission-requests/ (28 Apr 2019)
- https://www.nngroup.com/articles/mobile-app-onboarding/ (21 Jun 2020)
- https://adapty.io/state-of-onboarding/report/ (data window Nov 2025 to Oct 2026)
- https://www.revenuecat.com/blog/growth/everlove-onboarding-experiment (19 Nov 2026)
- https://www.appcues.com/blog/mobile-app-user-retention (7 Nov 2019, outdated)
- Search-only (not opened): Airship 2025/2026 push benchmarks (https://www.airship.com/mobile-app-push-notification-benchmarks-for-2026/), Batch benchmark, Nunes and Drèze via https://ideas.repec.org/a/oup/jconrs/v32y2006i4p504-512.html, Buell and Norton via https://pubsonline.informs.org/doi/fpi/10.1287/mnsc.1110.1376, Mobbin https://mobbin.com/blog/the-long-onboarding-a-study-of-1-460-flows

Not covered (time-boxed): RevenueCat State of Subscription Apps, Superwall, Mixpanel, Lenny's, goal gradient, IKEA effect, first-week programme evidence, common-mistakes lists, HealthKit new-types re-prompt and background delivery, Live Activities, iOS 18 passkey upgrade, Apple's own app first-run screens.
