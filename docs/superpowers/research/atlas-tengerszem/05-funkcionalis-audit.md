# ATLAS · Tengerszem — functional audit

> 2026-12-13 · branch `spike/atlas-tengerszem` · simulator "iPhone 17 Pro Max" (iOS 27.2), fixture data (`-preview shell`).
> The old↔new mapping of every function is [03-funkcioterkep.md](03-funkcioterkep.md) (72 functions, none missing).

## 1. What was verified, and how

| Area | How | Result |
|---|---|---|
| Build | `xcodebuild build` (Boop scheme, kit + app), after every fix round | green, 0 errors (7 builds) |
| Five main pages, light + dark | simulator screenshots, `showcase/01…10` | render, fit the width, data shown, bar highlights the right tab |
| Scrolled states | `-maScroll`, `-naploScroll`, `-testScroll`, `-edzesFulScroll` shots | compact header snaps in over a mist veil, bar folds on Ma/Edzés |
| One-row header (owner request mid-way) | showcase shots + tour frames | wordmark · calendar · page buttons only; no page title, no date line, none on scroll |
| Detail views | score (light, dark), A heted, Testadatok, Alvás room, chat, quick capture | all reachable and in the new palette (see §3 for leftovers) |
| Bar steps aside on pushed pages | score page shot; code: root disappear/appear | no bar over pushed pages |
| Old look intact | `-look eredeti` shot (original four-tab app, Boop, orange/lilac) | unchanged; tests run with it |
| Transitions | DEBUG tour recording `showcase/atlas-tour-light.mp4` | tab change, scroll fold, week change and back, tarn → score zoom and back, chat open |
| Automated tests | `xcodebuild test` BoopKit (2090 tests) + Boop (1094 tests) | see §2 |

## 2. Tests

- Full run: **BoopKit 2090 tests, 8 failed; Boop 1094 tests, 1 failed** — all nine are timing tests
  (`VoiceJournalTests.slowOnDeviceRecognitionTimesOutToTheUpload`, `MorningClientTests.olderLoadNeverOverwritesNewer`,
  `ChatStoreTests.refreshDuringAnAskKeepsTheQuestion`, `EtelHetLoadTests.aHungAdherenceCallNeverHoldsTheWeek`, the
  AHeted / Kapacitás / LearningPause / Sport store races). The machine's load average was 940–1000 during the run.
- The branch changes **0 lines** in `BoopCore`, `ios/BoopKit/Tests` and `ios/BoopTests`.
- Re-run of exactly those suites (`-only-testing`, 7 kit suites + `EtelHetLoadTests`): **65 + 2 tests, all passed.**
  Verdict: load-induced timing failures, not regressions. Logs: `scratchpad/test-*.log`, `retest-*.log` (not kept).
- Tests always launch the shipped look (`BoopApp` sets `.eredeti` under XCTest), so they cover the hosts' logic, which
  the faces share, not the new drawing. No UI tests were added for the faces.

## 3. Not verified / known issues

| # | Issue | Severity |
|---|---|---|
| 1 | Finger gestures not driven: edge swipe back, week-strip drag, ridge scrub, pull to refresh (no simulator panel access) | unverified |
| 2 | Largest Dynamic Type sizes and a VoiceOver walk not checked on screen (labels, values, adjustable ridges, week actions are in code) | unverified |
| 3 | Live data, Health permissions, offline and error states on a device: only fixture data in the simulator | unverified |
| 4 | ~230 deeper strings and the AI's replies still say „Boop" (Rutin wizard, Edzés reports, Szokások, job cards, `problemNote`) | known, cosmetic |
| 5 | Recoloured, not redesigned: A heted's glossy 3D objects, painted icons in the Rutin card, old glass toasts/close buttons, colourful expert avatars | known, visual seam |
| 6 | Edzés screens unreachable before stay unreachable (Pihenő vége, week-review deck, BlockLoadPage, exercise carousel, missions badge, Gyakorlatok/Előzmények) | unchanged from main |
| 7 | `-tsFold 1` debug switch is overridden by the page's own scroll logic at the top (the real fold on scroll works) | debug only |
| 8 | The one-row header leaves less of the plate photo visible, so the page weather is quieter | design trade-off |
| 9 | Bar and header text stop growing at xxLarge (system-bar behaviour, large content viewer on long press) | judgement call |

## 4. Changes to shared code outside the faces

All are inert when the look is off (`TSLook.on` false), except the first, which keeps the old behaviour identical:
`MaNapCarousel` (three calculations lifted into shared functions both looks call), `MaPaintedCard` / `maPainted`,
`SzakertokRow` / `SzakertokMaCard`, `VKBoopFace` / `VKBoopDot`, `vkStageColors`, `ChatComposer` placeholder, the
`private` → internal relaxations in the five hosts and `ScoreDetailPage`, and the Világos kit token mapping (guide §9).
No backend, API contract, AI contract, data model or persisted key changed (one new key: `boop.look`).
