# Pára — verification (one round, 2026-12-13)

Simulators: „Atlas · Pára" (iPhone 17 Pro Max, iOS 27.2) and „Atlas · Pára kicsi" (iPhone 17e, iOS 27.2).
App launched with `-preview shell` (the app's own preview data; nothing touched the server or the phone).
Screenshots and recordings: `docs/superpowers/research/atlas-para/shots/`.

## Checked and seen

| What | How | Result |
|---|---|---|
| Five main pages, night mist (Sötét) | screenshots `night-*.png` | all five render with mist, frost, one porcelain tile, one‑row header, week strip, bar |
| Five main pages, day mist (Világos) | screenshots `day-*.png` | all five render; type stays legible on the pale fog |
| One‑row header (owner lesson) | every main page screenshot | ATLAS · (page control) · calendar · settings; no page title, no date line |
| Score page (Terhelés) | `state-score.png` | full dial with today's target band, values, Atlas reading, back · ATLAS · info header |
| „+" capture panel | `state-capture.png` | meal entrances as white discs, quick doors as glass discs, dimmed ground |
| Loading | `state-loading.png` (`-holdLoading YES`) | skeleton tiles, empty dials, no invented numbers |
| Bar fold / unfold, tab changes, score push/pop, past day and back, „+" | `tour.mp4` (`-paraTour YES`) | see the recording notes below |
| Function parity (code level) | `function-map.md` (independent check) | 73 kept, 22 moved, 27 changed (incl. wording), **0 missing** |
| Bugs found by the parity check | fixed in `ab2005c44` | whole tiles open their page; round buttons have a 44 pt target; the bar's push count is per place; „Pótlom" reachable for VoiceOver; inert rows not announced as buttons; over‑100 marker on the load gauge; past‑day rest wording; 8‑line reading on the score page |
| Build | `xcodebuild build` (Boop scheme) | **BUILD SUCCEEDED** |

## Tests

| Suite | Result |
|---|---|
| BoopKit (`BoopKit-Package`, 2 090 tests) | first run: 1 failure caused by this spike (`VKAppearanceTests.groundAnswersPerLook`: the dark ground colour changed on purpose → the test now expects the new value) and 13 timing‑dependent failures in BoopCore (debounce / time‑out / in‑flight tests) while three builds ran on the machine; BoopCore is untouched by this spike (`git diff ebdd02570 -- ios/BoopKit/Sources/BoopCore` is empty). Rerun: see below |

## Not checked (honest)

- Touch‑driven scrolling and gestures by hand: the simulator panel was not granted to this session (the owner was
  away), so the bar fold and navigation were recorded through the DEBUG tour, not through finger swipes.
- Instruments / frame‑rate measurement: not run; smoothness judged by eye in the recording.
- The phone: untouched by design (the brief forbids installing).
- Live server data: the preview data only (the simulator app cannot reach the server through the Mac's firewall).

## Known bugs and gaps

- Ma's lower legacy cards (weekly learning, „A heted", Rutin, habits, experts) keep their own coloured scenes.
- Deep pages are skinned only (legacy skin), not composed in Pára.
- The Étel hour grid's „+" buttons are 34 pt (old code, unchanged).
- The `-edzesFul` preview switch shows the old training view (a DEBUG path that mounts the old view directly);
  the real Edzés tab shows the Pára page.
