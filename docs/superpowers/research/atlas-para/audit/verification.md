# Pára — verification (one round, 2026-12-13)

Simulator: „Atlas · Pára" (iPhone 17 Pro Max, iOS 27.2). A second one, „Atlas · Pára kicsi" (iPhone 17e), was
created for the small width and deleted again (see „Not checked").
App launched with `-preview shell` (the app's own preview data; nothing touched the server or the phone).
Pictures: `docs/superpowers/research/atlas-para/shots/` — `night-five-pages.jpg`, `day-five-pages.jpg`,
`states.jpg` (Test top, score page, „+" panel, loading, a DEBUG preview path), `tour-frames.jpg` (16 frames of the
first recording), `largest-text.jpg`, `bar-fold.jpg` (the bar folding into „Kérdezd Atlastól" and opening again),
`shared-day.jpg` (one past day moving Test, Edzés and Étel together, then back), and `tour.mp4` — the whole
hands‑free walk, 40 s, compressed to 296×640 (8 MB) to stay light in git.

## Checked and seen

| What | How | Result |
|---|---|---|
| Five main pages, night mist (Sötét) | `night-five-pages.jpg` | all five render with mist, frost, one porcelain tile, one‑row header, week strip, bar |
| Five main pages, day mist (Világos) | `day-five-pages.jpg` | all five render; type stays legible on the pale fog |
| One‑row header (owner lesson) | every main page screenshot | ATLAS · (page control) · calendar · settings; no page title, no date line |
| Score page (Terhelés) | `states.jpg` (2nd) | full dial with today's target band, values, Atlas reading, back · ATLAS · info header |
| „+" capture panel | `states.jpg` (3rd) | meal entrances as white discs, quick doors as glass discs, dimmed ground |
| Loading | `states.jpg` (4th, `-holdLoading YES`) | skeleton tiles, empty dials, no invented numbers |
| Bar fold / unfold, tab changes, score push/pop, past day and back, „+" | `tour.mp4` / `tour-frames.jpg` (`-paraTour YES`) | the bar folds into the active icon + „Kérdezd Atlastól" field with mic and „+", and opens again; the score page pushes and pops; all five places switch; a past day moves Test and Edzés together and the header shows the „Ma" chip; back to today; the „+" panel rises |
| Largest text size (accessibility XXXL) | `largest-text.jpg` (Ma, Test, Edzés) | scores stack vertically, porcelain tiles grow, header row and bar stay capped; long words break („Egészségfi‑gyelő") and two Edzés facts truncate („68 p…") — minor, listed under known gaps |
| Function parity (code level) | `function-map.md` (independent check) | 73 kept, 22 moved, 27 changed (incl. wording), **0 missing** |
| Bugs found by the parity check | fixed in `ab2005c44` | whole tiles open their page; round buttons have a 44 pt target; the bar's push count is per place; „Pótlom" reachable for VoiceOver; inert rows not announced as buttons; over‑100 marker on the load gauge; past‑day rest wording; 8‑line reading on the score page |
| Build | `xcodebuild build` (Boop scheme) | **BUILD SUCCEEDED** |

## Tests

| Suite | Result |
|---|---|
| BoopKit (`BoopKit-Package`, 2 090 tests) | run 1: 1 failure caused by this spike (`VKAppearanceTests.groundAnswersPerLook` — the dark ground colour changed on purpose; the test now expects the new value) + 13 timing‑dependent BoopCore failures while three builds ran. Run 2 (quieter machine): `groundAnswersPerLook` passes; 7 timing‑dependent BoopCore failures (a different set from run 1: debounce, time‑out, in‑flight tests) and `NapkelteTokensTests.groundMatchesSpec` (passed in run 1; `NK.ground` is untouched — the colour resolves by the current trait, so it depends on test order). BoopCore and the Napkelte kit are untouched by this spike (`git diff ebdd02570 -- ios/BoopKit/Sources/BoopCore ios/BoopKit/Sources/BoopDesign/Napkelte` is empty) |
| Boop app (`Boop` scheme) | **TEST SUCCEEDED — 1 094 tests in 135 suites passed**; rerun after the review fixes: **1 094 passed** |
| BoopDesign tests alone, after the review fixes (`-only-testing:BoopDesignTests`) | **112 tests in 9 suites passed** — including `groundMatchesSpec`, which confirms its earlier failure was test order, not this spike |

## Final fresh-context review (most capable model) and fixes

An independent read of `ebdd02570..HEAD -- ios/` found nine issues; all nine are fixed on the branch.

| # | Severity | Issue | Fix | Checked |
|---|---|---|---|---|
| 1 | critical | Étel lost the shared day: its day handlers sat on the day page, which is swapped for the skeleton while a day loads, so a pick snapped back and never reached the other places | handlers moved to the Étel root; the place's first load starts on the shared day | `-paraDay` launch opens Étel on the past day; in the recorded tour a mounted Étel follows a past day picked elsewhere (frames 31–32 s) |
| 2 | important | a future day picked in Edzés was reset to today by the other places writing „today" back | a place writes back only a day it picked itself (never today over a future shared day); Edzés treats nil and today as the same day | code read |
| 3 | important (speed) | every bar fold mid‑scroll recomputed all five mounted pages | the bar lives in its own small view that alone reads the fold and push count | tour: fold → „Kérdezd Atlastól" field → unfold still works |
| 4 | minor (speed) | backdrop decode and blur on the main thread | a mood's five backdrops are built off the main thread at launch; one asked for earlier is built on the spot as before | build + tour |
| 5 | minor | a hidden, visited Étel kept polling and could pop its „ready" drawer over another place | polling and the drawer run only while Étel is on screen | code read |
| 6 | minor | links into Étel landed on whatever page was left open; the menu link skipped the hidden‑menu guard | a link closes Étel's open pages first; the same hidden‑menu guard as the old room | code read |
| 7 | minor | meal rows on the timeline said kcal and protein twice (also for VoiceOver) | said once | code read |
| 8 | minor (a11y) | time column clipped at the largest text sizes | single line that scales down, minimum width instead of a fixed one | code read |
| 9 | minor (a11y) | the custom bar had no large‑content preview (the system tab bar has one) | long‑press preview on every place, the folded place, ATLAS, mic and „+" | code read |

## Owner round 2 (2026-12-14)

Asked: (1) cut the needless text on the five main pages — gauges, tracks and colour say a value's direction and
scale, obvious things are not written out, icon buttons (check, pencil, +); (2) strengthen the three‑gauge glass line
and redraw Ma's lower cards (weekly learning, habits, the Rutin „Őszi fogyás" card, experts) in it; (3) a breath of
rain and crumple (~5 %) on the cards, calming, not sad.

| What | Result | Evidence |
|---|---|---|
| Ma lower cards | weekly learning, A heted, Rutin card and scene, habits, experts redrawn as glass gauge tiles (`ParaMaCards.swift`); same data and actions; the dashed projection, the weekday letters, the struck‑through old base and the experts' day dots are no longer drawn (their facts stay in gauges and VoiceOver) | `round2-ma-cards.jpg` |
| Text diet | captions, obvious titles, repeated units and explanation sentences removed on Ma, Étel, Napló, Edzés, Test; directions shown by arcs, tracks, coloured arrows and dots; obvious buttons became icons; every removed word is in a VoiceOver label or hint | `round2-five-pages.jpg` |
| Texture | static tileable rain streaks, droplets and soft folds (`PRTexture.swift`), soft‑light on glass, multiply on porcelain, off under Reduce Transparency, built off the main thread | visible only on a second look in the screenshots |
| Build and tests (also covering the notification‑queue fix) | **BUILD SUCCEEDED**; app tests **1 094 / 1 094 passed** | test log |

Left as is: the Napló journal card keeps its „Mentés" / „Másik napra" text buttons (a shared old component, not part
of the Pára files).

## Owner round 3 (2026-12-14)

Asked: still too much text. Ma — Atlas as a message icon + name opening the morning message; weekly learning as „Mennyit
égetsz valójában" + a tiny ± graphic; the day block without the score and the „Étel" label (kcal + three macros),
workout name + play, steps apart, 9/9 + arc; habits only the gauges and the next habit; „Őszi fogyás" → „Rutin" + one
thin length line. Look — the white (porcelain) cards and the calendar's white day were too bright: every card light
glass. Edzés — today's workout only name + start + swap; the program only name + progress; no „A heted" title; the
sport tiles out, the day's scheduled sport in a carousel next to the workout with „+" to logging. Test — sleep and
weight stripped to number + graphic; body data as one figure + chart.

| What | Result |
|---|---|
| Ma | as asked; the full morning message opens on its own page (`ParaMaMessagePage`) with „Beszéljük meg" and „Atlas a tegnapodról" |
| Light glass | porcelain is now a lifted light glass with light ink (white text ≈ 4.4–5.3:1 on day mist, 7.8–9.5:1 on night mist); the selected day and the „Ma" chip are glass; the ↗ marks are glass |
| Edzés | the custom workout / custom sport entries moved into the swap button's menu; the sport page opens from the cardio tile |
| Test | as asked |
| Build and tests | **BUILD SUCCEEDED**; app tests **1 094 / 1 094 passed**; pictures `round3-pages.jpg` |

Left as is: the bottom bar's selected disc, the „+" panel's white discs and the Napló journal card's text buttons.

## Not checked (honest)

- Touch‑driven scrolling and gestures by hand: the simulator panel was not granted to this session (the owner was
  away), so the bar fold and navigation were recorded through the DEBUG tour, not through finger swipes.
- Instruments / frame‑rate measurement: not run; smoothness judged by eye in the recording.
- The phone: untouched by design (the brief forbids installing).
- **Small iPhone width:** on a freshly created iPhone 17e simulator the app froze during its launch animation
  (0 % CPU) — the main thread waited on a synchronous notification‑centre call in pre‑existing code
  (`RestEndSignal.apply()` → `SystemReminderCenter.cancel`), reproducible after a reboot. Not spike code; evidence
  added to the existing bug `mezo-r36n9.441`. The picture it froze on (the page in a small box at the top left) is
  the normal launch animation mid‑way: the big simulator shows the same box for a moment at every launch.
  Later the big simulator froze the same way right after a fresh boot, so the trigger is a freshly booted
  simulator, not the screen size. **Fixed on this branch** (not on main): the notification centre's removals and
  adds now go through one background queue (`NotificationQueue`), so nothing on the UI path waits and a cancel
  still lands before the add that follows it; after the fix the freshly booted simulator opens the app normally.
  The small width was not re‑shot (the machine had no memory left for a second simulator). The small width therefore stays unverified in pictures; the layouts
  use flexible grids and stack at large type sizes.
- Reduce Motion: implemented (every animation goes through the motion tokens with a `still` fallback), not
  recorded.
- Live server data: the preview data only (the simulator app cannot reach the server through the Mac's firewall).

## Known bugs and gaps

- Ma's lower legacy cards (weekly learning, „A heted", Rutin, habits, experts) keep their own coloured scenes.
- Deep pages are skinned only (legacy skin), not composed in Pára.
- The Étel hour grid's „+" buttons are 34 pt (old code, unchanged).
- At the largest text size the Test monitor title breaks mid‑word and two Edzés facts truncate.
- On the first visit to Edzés, before its data arrives, the „Építsd fel a Rutinod" tile flashes for a moment
  (same as the old page's empty state).
- The `-edzesFul` preview switch shows the old training view (a DEBUG path that mounts the old view directly);
  the real Edzés tab shows the Pára page.
