# Boop ritmus-oldalak (Ma · Edzés · Test) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, per CLAUDE.md — one final most-capable review). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the all-card rhythm of the Ma, Edzés and Test tabs with the approved mix — full-width scenes that melt into the page, carousels with dots under them, cards only where many facts must be seen at once — exactly as the spike on `spike/boop-ma-ritmus` (mezo-r36n9.336) shows.

**Architecture:** The spike's views move out of the DEBUG flag into real files: the generic pieces (scene carousel, soft fade, band glow) into the Világos kit, the page pieces next to their pages. The `-maRitmus` flag and the `-spikeTab` debug hook are deleted; the replaced old views are deleted where nothing else uses them. Each page's ordering/visibility decision becomes a small pure function so it can be unit-tested; the views stay thin.

**Tech Stack:** SwiftUI (iOS 26 target as configured), BoopDesign Világos kit (`VK*`), Swift Testing in `ios/BoopTests`.

**Spec (folded, small visible change — owner approved the spike in the simulator 2026-12-10):** this plan's §Design + the spike branch `spike/boop-ma-ritmus` (files `ios/Boop/Ma/MaRitmusSpike.swift`, `ios/Boop/Ma/RitmusSpikeTabs.swift`, flag sites in `MaPage.swift`, `EdzesFulView.swift`, `TestPage.swift`). Owner quotes: „az Edzés tetszik nagyon”; „tartsuk meg a full screen width-et nekik … ne tegyük kártyába őket”; „átmenetesen összeolvadjon a háttérrel … mindegyik főoldalra”; „először Boop utána heti tanulás kártya utána a Rutin és utána a mai napod”; „rajzokkal maradunk, a képek nem tetszenek”.

## Design (what the owner approved)

**Ma** (today), top to bottom: hero (unchanged) → **Boop scene** (full width, warm band, face, serif headline, text, „Beszéljük meg”) → **Heti tanulás** (big tinted card: signed kcal, headline, old→new, day dots, suspicious-day box, Megnézem/Rendben, target drawing) → **Rutin scene** (full width, only while the Rutin is running: eyebrow „RUTIN · N. HÉT / M”, serif title, week road, trend weight vs goal + spark with dashed projection, three figures) → **„A mai napod” carousel** (Kaja · Sport · Egészség big slides, 300 pt, dots) → Idővonal (unchanged). Not-running Rutin states (none / half-done / planned / ended) keep today's `RutinMaCard` at the top. A past day shows: Boop scene → carousel → Idővonal.

**Edzés** (Ma inner tab): week strip hero (unchanged) → **workout poster scene** (only when today has a workout to start / resume / see its result: label, badge, serif title, focus, three big figures, progress, big main button, dumbbell drawing) → Mezociklus card (unchanged) → **„A heted” carousel** (Kardió terhelés dial · Izom terhelés dial · Sport a héten with up to 3 rows, open + log) → Izmok terhelése card (unchanged) → rest. Rest day / empty day: today's card as now.

**Test:** hero (unchanged) → **three equal full-width scenes in one paging carousel** — Alvás · Súly · Testadatok és célok (each its own colour world, drawing, big number, graphic, actions at the bottom; edge to edge, no card frame, 450 pt, dots under) → metric groups, each a carousel of trend cards (82 % width, dots under).

**Every full-width scene** fades in and out at top and bottom (mask: clear 0 → black 16 % → black 80 % → clear 100 %); no hard colour edge anywhere. Drawings only, no photos, no emoji, never „Mezo” in a visible string.

## Global Constraints

- Owner rule #221: a carousel is never inside a card; dots always under it.
- Owner rule #119: no plain one-line-fact pages; every scene has a clear hierarchy (eyebrow → big number/title → support → graphic → actions).
- At accessibility type sizes every carousel stacks vertically (spike behaviour, keep).
- Reduced motion: dot animation off.
- Parity: every control and data field of the replaced views stays reachable (list in Task 5).
- Don't edit paths owned by other in-progress issues: `ios/Boop/Rutin/**` (.339), `ios/Boop/Ritmus/**`, `ios/Boop/Naplo/**` (.340), `ios/Boop/AHeted/**` (.320), `ios/Boop/Testadatok/TestadatokPage.swift` (.341). `TestWeightCard` / weight fields are being changed by .337 — see Task 4 ordering.

## Review Focus

1. **Missing data** — no brief, no sleep nights, no weigh-in, no Testadatok profile, no season: each scene must show its empty wording (spike already has „Nincs éjszaka”, „–”, „Még gyűjtöm a mai képet.”), never a blank band. Test: `TestScenesModelTests.testEmptyStateTexts`.
2. **Largest text (XXXL / accessibility sizes)** — carousels stack, big numbers scale down (`minimumScaleFactor`), buttons wrap; a fixed 300/450 pt height must not clip at these sizes (height is dropped when stacked). Checked in the simulator, Task 6.
3. **Smallest iPhone width (iPhone SE / 375 pt)** — the Test scene's two buttons and the Edzés three figures must not truncate. Checked in the simulator, Task 6.
4. **Past day on Ma** — no Heti tanulás, no Rutin scene; carousel shows that day. Test: `MaSectionsTests.testPastDayOrder`.
5. **VoiceOver** — each scene reads as one element with a label + hint and its buttons stay separately reachable; carousel pages announce „N. / M”. Checked with Accessibility Inspector, Task 6.

---

### Task 1: Kit — scene carousel, fade, band

**Files:**
- Create: `ios/BoopKit/Sources/BoopDesign/Vilagos/VKScene.swift`
- Delete later (Task 5): `ios/Boop/Ma/RitmusSpikeTabs.swift` parts moved here

**Interfaces — Produces:**
- `public struct VKSceneCarousel<Item: Identifiable, Page: View>: View` — `init(items: [Item], widthFraction: CGFloat = 0.88, height: CGFloat? = nil, fullBleed: Bool = false, @ViewBuilder page: @escaping (Item) -> Page)`; behaviour = spike `RitmusCarousel` (stacks at accessibility sizes, dots under, `viewAligned` / paging when `fullBleed`).
- `extension View { public func vkSceneFade() -> some View }` — the 0/0.16/0.80/1 mask.
- `public struct VKSceneBand: View` — `init(_ a: Color, _ b: Color)`; spike `RitmusBand`.

- [ ] Step 1: Move the three pieces from the spike into `VKScene.swift`, made `public`; add an entry to the kit preview (`-previewKit YES` page) showing a 3-page full-bleed carousel and a peeking one.
- [ ] Step 2: `xcodebuild test` BoopKit scheme — PASS.
- [ ] Step 3: Commit `feat(boop): VKScene kit — scene carousel, soft fade, band (mezo-r36n9.342)`.

### Task 2: Ma — scenes, order, carousel

**Files:**
- Create: `ios/Boop/Ma/MaScenes.swift` (`MaBoopScene`, `MaRutinScene`, `MaWeightSpark`, `MaTanulasScene` = spike `MaTanulasSpikeCard`)
- Create: `ios/Boop/Ma/MaNapCarousel.swift` (`MaNapCarousel` + slides, on `VKSceneCarousel`)
- Create: `ios/Boop/Ma/MaSections.swift`
- Modify: `ios/Boop/Ma/MaPage.swift` (body uses `maSections`; old `boopCard`, `MaTanulasCard` call, `MaKajaCard`/`MaSportCard`/`MaHealthCard` calls removed)
- Test: `ios/BoopTests/MaSectionsTests.swift`

**Interfaces — Produces:**
- `enum MaSection: Equatable { case rutinCard, boop, tanulas, rutinScene, napCarousel, timeline, problem }`
- `func maSections(isToday: Bool, hasBrief: Bool, hasTanulasCard: Bool, rutin: RutinCardState?, hasProblem: Bool) -> [MaSection]`

- [ ] Step 1: Write `MaSectionsTests`:
  - `testTodayRunningRutin`: today, brief, card, `.active(week:7,weeks:12)` → `[.boop, .tanulas, .rutinScene, .napCarousel, .timeline]`
  - `testTodayRutinNotRunning`: `.planned(start:"2026-12-14")` → `[.rutinCard, .boop, .tanulas, .napCarousel, .timeline]`
  - `testPastDayOrder`: isToday false, card true, `.active` → `[.boop, .napCarousel, .timeline]`
  - `testNoBrief`: hasBrief false → no `.boop`, `.napCarousel`, `.timeline`
  - `testProblemNoteFirstAfterRutinCard`: hasProblem → `.problem` right before `.boop`
- [ ] Step 2: Run — FAIL (`maSections` undefined).
- [ ] Step 3: Implement `maSections` in `MaSections.swift`; move the spike views into the two view files (Boop scene + Rutin scene use `.vkSceneFade()` backgrounds); `MaPage` switches over the sections.
- [ ] Step 4: Run `MaSectionsTests` + existing `MaDrillTests`, `MaPhasesTests`, `MaRitmusTests`, `MaFoodRowsTests` — PASS.
- [ ] Step 5: Commit `feat(boop): Ma in the rhythm — Boop scene, Heti tanulás, Rutin scene, A mai napod carousel (mezo-r36n9.342)`.

### Task 3: Edzés — poster scene, A heted carousel

**Files:**
- Create: `ios/Boop/EdzesFul/EdzesFulScenes.swift` (`EdzesPosterScene`, `EdzesWeekCarousel`)
- Modify: `ios/Boop/EdzesFul/EdzesFulView.swift`; `ios/Boop/EdzesFul/EdzesFulModel.swift` (predicate only)
- Test: `ios/BoopTests/EdzesFulScenesTests.swift`

**Interfaces — Produces:**
- `extension EdzesFulToday { var showsPoster: Bool }` — true when `primary != .none` and `kind ∈ [.workout, .potlas]` (spike condition).

- [ ] Step 1: Write tests `testPosterForWorkoutDay`, `testNoPosterOnRestDay`, `testNoPosterWithoutPrimaryAction`, `testSportSlideKeepsLogAction` (the sport slide exposes both `openSport` and `logSport`).
- [ ] Step 2: Run — FAIL.
- [ ] Step 3: Implement; the sport slide gets the „Rögzítés” button the old `EdzesFulSportCard` had; delete `EdzesFulLoads`/`EdzesFulSportCard` if nothing else uses them (grep).
- [ ] Step 4: Run new tests + `EdzesMaTabTests`, `EdzesFulWeekPlanTests`, `EdzesFulBuilderTests` — PASS.
- [ ] Step 5: Commit `feat(boop): Edzés in the rhythm — workout poster, A heted carousel (mezo-r36n9.342)`.

### Task 4: Test — three scenes, metric carousels

**Order:** start after mezo-r36n9.337 (Súly trend card) is merged to main and rebased in: the Súly scene shows **its** content — trend in front with direction to the goal, today's/last weigh-in and its gap to the trend, „Még N kg” — not the spike's raw kg + chart. If .337 is not merged by then, build Ma + Edzés first and do this task last.

**Files:**
- Create: `ios/Boop/Test/TestScenes.swift` (`TestSceneCarousel`, private `TestSceneTile`, `TestGroupCarousel`)
- Create: `ios/Boop/Test/TestScenesModel.swift`
- Modify: `ios/Boop/Test/TestPage.swift` (old `TestSleepCard`/`TestWeightCard`/`TestTestadatokCard` calls replaced; the three structs deleted only if unused elsewhere)
- Test: `ios/BoopTests/TestScenesModelTests.swift`

**Interfaces — Produces:**
- `enum TestScene: String, CaseIterable, Identifiable { case sleep, weight, body }` (order fixed: sleep, weight, body)
- `struct TestBodyScene: Equatable { let baseKcal: String; let goalPill: String?; let sourceLine: String?; let primaryLabel: String }` and `func testBodyScene(_ store: TestadatokStore?) -> TestBodyScene` — `primaryLabel` = „Kitöltöm lépésről lépésre” when data is missing, else „Megnyitom”; `baseKcal` = „–” without energy.

- [ ] Step 1: Write tests: `testSceneOrder` (`TestScene.allCases == [.sleep, .weight, .body]`), `testBodyMissingDataOffersWizard`, `testBodyCompleteOffersOpen`, `testEmptyStateTexts` (no store → `baseKcal == "–"`, no goal pill; sleep without nights → „Nincs éjszaka”).
- [ ] Step 2: Run — FAIL.
- [ ] Step 3: Implement on `VKSceneCarousel(fullBleed: true, height: 450)` with `.vkSceneFade()` tile backgrounds; button labels „Részletek” / „Rögzítés” / „Mérés”.
- [ ] Step 4: Run new tests + `TestTabTests`, `TestadatokPathTests` — PASS.
- [ ] Step 5: Commit `feat(boop): Test in the rhythm — Alvás, Súly, Testadatok scenes; metric carousels (mezo-r36n9.342)`.

### Task 5: Clean-up and parity

**Files:** delete `ios/Boop/Ma/MaRitmusSpike.swift`, `ios/Boop/Ma/RitmusSpikeTabs.swift`; remove the `spikeTab` DEBUG hook from `ios/Boop/Shell/VilagosShell.swift`; delete unused old views (grep each before deleting).

- [ ] Step 1: `git grep -n "MaRitmusSpike\|maRitmus\|spikeTab\|RitmusCarousel\|RitmusBand\|ritmusFade"` in `ios/` — empty.
- [ ] Step 2: Parity walk (simulator, preview data), each must be reachable: Ma — Boop chat, Kaja room, Edzés tab, Test tab, Heti tanulás open + dismiss, Rutin page; Edzés — start/resume/result, sport open + log, mezociklus, muscles; Test — night details, manual sleep log, weight details, weigh-in, Testadatok open, wizard when data missing, every metric group card.
- [ ] Step 3: Commit `refactor(boop): remove the rhythm spike flag and the replaced cards (mezo-r36n9.342)`.

### Task 6: Gates, docs, ship

- [ ] Step 1: `xcodebuild test` Boop + BoopKit (per `ios/README.md`) — all green (known unrelated flakes named in the report).
- [ ] Step 2: Simulator checks with screenshots: each page top + middle; XXXL text; iPhone SE width; reduced motion; dark only (app is dark); empty/offline states via preview data; VoiceOver labels with Accessibility Inspector.
- [ ] Step 3: Instruments (SwiftUI + Time Profiler) on Test while paging and scrolling — no hitches above one frame.
- [ ] Step 4: `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` — 0 errors / 0 stale.
- [ ] Step 5: Docs: `docs/features/boop-ios.md` (page rhythm section), feature-index row, milestone entry; handbook pages for Ma, Edzés, Test; `_dontesek.json` (owner decisions above), `_jegyek.json` row, `_kiadasok.json` after merge.
- [ ] Step 6: Final fresh-context review (most capable model); fix Critical/Important.
- [ ] Step 7: `git pull --rebase` origin/main → detached `--no-ff` merge → codemap regen → `git push origin HEAD:main` → fast-forward primary checkout.
- [ ] Step 8: Install on the phone (`ios/scripts/install-on-phone.sh`), walk the three pages.
- [ ] Step 9: Notion sync (`boop-notion-sync` worker, `check` exits 0), beads backup, close mezo-r36n9.342 and mezo-r36n9.336, delete `spike/boop-ma-ritmus`, delete the session simulator.

## Kész, ha…

- [ ] Ma, Edzés, Test look like the approved spike (screenshots attached to the issue), Ma order Boop → Heti tanulás → Rutin → A mai napod → Idővonal.
- [ ] Every full-width scene fades in/out at top and bottom; no hard colour edge.
- [ ] Every carousel has dots under it and none sits inside a card.
- [ ] Parity list of Task 5 all reachable.
- [ ] XXXL text: carousels stack, nothing clipped; VoiceOver labels on every touched control; iPhone SE width: no truncation; reduced motion respected.
- [ ] Empty / loading / offline states show wording, never a blank band.
- [ ] Smooth paging/scrolling on Test (Instruments).
- [ ] New unit tests + `xcodebuild test` Boop and BoopKit green.
- [ ] codemap + lint-docs clean; boop-ios.md, feature index, milestone, handbook pages updated.
- [ ] Merged to main, pushed, installed on the phone and walked through; Notion synced.

## Amire most adsz engedélyt

- Merge to main and push (local `--no-ff`, no PR).
- Install on the phone.
- Deleting the replaced old cards from the code (recoverable from git) and the spike branch `spike/boop-ma-ritmus`.
- No backend change, no production data change.
