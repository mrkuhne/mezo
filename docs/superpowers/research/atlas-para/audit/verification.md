# Pára — verification (one round, 2026-12-13)

Simulator: „Atlas · Pára" (iPhone 17 Pro Max, iOS 27.2). A second one, „Atlas · Pára kicsi" (iPhone 17e), was
created for the small width and deleted again (see „Not checked").
App launched with `-preview shell` (the app's own preview data; nothing touched the server or the phone).
Pictures: `docs/superpowers/research/atlas-para/shots/` — `night-five-pages.jpg`, `day-five-pages.jpg`,
`states.jpg` (Test top, score page, „+" panel, loading, a DEBUG preview path), `tour-frames.jpg` (16 frames of the
recording), `largest-text.jpg`. The 44‑second recording itself (`tour.mp4`, 79 MB) stays outside git.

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
| Boop app (`Boop` scheme) | **TEST SUCCEEDED — 1 094 tests in 135 suites passed** |

## Not checked (honest)

- Touch‑driven scrolling and gestures by hand: the simulator panel was not granted to this session (the owner was
  away), so the bar fold and navigation were recorded through the DEBUG tour, not through finger swipes.
- Instruments / frame‑rate measurement: not run; smoothness judged by eye in the recording.
- The phone: untouched by design (the brief forbids installing).
- **Small iPhone width:** on a freshly created iPhone 17e simulator the app froze during its launch animation
  (0 % CPU) — the main thread waited on a synchronous notification‑centre call in pre‑existing code
  (`RestEndSignal.apply()` → `SystemReminderCenter.cancel`), reproducible after a reboot. Not spike code; evidence
  added to the existing bug `mezo-r36n9.441`. The small width therefore stays unverified in pictures; the layouts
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
