# Súly: time-based trend + trend/scale card — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, project default). Steps use `- [ ]`.

**Goal:** Trend decays by calendar time (7-day half-life, capped step); the Súly card shows goal, trend and latest weigh-in; Rutin hub and Forma room stop misleading.

**Architecture:** One backend change in `WeightTrendService` behind the existing `WeightTrendQuery` seam (no API change). iOS reads the raw logs it already caches in `SulySnapshot`; the card is spike v3 made real.

**Tech Stack:** Java 21 / Spring Boot (backend), SwiftUI iOS 26 (Boop + BoopKit).

**Spec:** `docs/superpowers/specs/2026-12-10-boop-suly-trend-kartya-design.md` · bd `mezo-r36n9.337` · branch `feat/suly-trend-kartya`

## Global Constraints

- Half-life **7** calendar days; `maxStepWeight` **0.5**; validation: halfLifeDays 5–14, 0 < maxStepWeight ≤ 1.
- Hungarian strings only, no emoji, never "Mezo" visible. Numbers with decimal comma (`testNum`).
- Card copy: `Cél: 78 kg · fogyás`, `Trend`, `Ma mérve` / `Tegnap mérve` / `N napja mérve`, `+0,4 kg a trendhez` / `pont a trenden`, `Még 2,1 kg a célig` / `Elérted a célt`.
- No new endpoint, no `weight.yml` change. `ios/Rpg*` untouched.

## Review Focus

- Two weigh-ins on the same day → one daily mean, the latest tile shows that mean (Task 2 test).
- First ever weigh-in only → trend = that value, delta "pont a trenden" (Task 2 test).
- Weigh-in after a 30-day gap → trend moves exactly halfway (cap) (Task 1 test).
- No season → no goal headline, no remaining line, tiles still shown (Task 2 test).
- Largest accessibility text → tiles stack vertically, nothing truncated (Task 3 simulator check).

---

### Task 1: Time-based EWMA (backend)

**Files:** Modify `backend/src/main/java/io/mrkuhne/mezo/feature/biometrics/weight/service/WeightTrendService.java` (alpha loop ~l.88–96 + Javadoc), `backend/src/main/java/io/mrkuhne/mezo/feature/goal/engine/GoalEngineProperties.java` (`Ewma`), `backend/src/main/resources/application.yml` (`goal-engine.ewma`); tests `WeightTrendServiceIT`, `GoalEnginePropertiesIT`, and every `new GoalEngineProperties.Ewma(10)` → `new Ewma(7, 0.5)`.

**Interfaces:** Produces `record Ewma(@NotNull @Min(5) @Max(14) Integer halfLifeDays, @NotNull @Positive @DecimalMax("1.0") Double maxStepWeight)`; YAML `half-life-days: 7`, `max-step-weight: 0.5`. `WeightTrendResponse` unchanged.

- [ ] Write failing ITs in `WeightTrendServiceIT`:
  - `testComputeTrend_shouldStepByElapsedDays_whenWeighInsTwoDaysApart`: 80.0 on D, 82.0 on D+2 → latestTrendKg = 80 + (1−0.5^(2/7))·2 ≈ **80.36** (±0.01).
  - `testComputeTrend_shouldCapStep_whenLongGap`: 80.0 on D, 90.0 on D+30 → **85.00**.
  - `testComputeTrend_shouldEqualDailyStep_whenDailyWeighIns`: daily 80,81 → 80 + (1−0.5^(1/7))·1 ≈ **80.09**.
  - Rework `..._shouldMatchHandComputedWeeklyRate_whenSteadilyDescending` expected values for the new α.
- [ ] Run `cd backend && ./mvnw -q test -Dtest=WeightTrendServiceIT -Dmezo.test.use-testcontainers=true` → FAIL.
- [ ] Implement: `α_i = min(maxStepWeight, 1 − 0.5^(ChronoUnit.DAYS.between(d_{i−1}, d_i) / halfLifeDays))`; seed unchanged. Update props, YAML, Javadoc, test constructors, `GoalEnginePropertiesIT` (7 and 0.5).
- [ ] Run the focused ITs + `GoalEnginePropertiesIT`, `GoalOverviewCourseServiceTest`, `ProteinTargetTest`, `TdeeBootstrapServiceTest`, `AdaptiveCorrectionServiceTest`, `WeightGoalSignalSourceIT`, `ArchitectureTest` → PASS. Then full suite `./mvnw clean test -Dmezo.test.use-testcontainers=true` (background) → fix any IT with hard-coded trend values.
- [ ] Commit `feat(api): weight trend decays by calendar time, 7-day half-life (mezo-r36n9.337)`.

### Task 2: Card model (BoopKit + mapping)

**Files:** Modify `ios/BoopKit/Sources/BoopCore/Vitals/Body.swift` (`WeightReading`, `weightReading`), `ios/Boop/Test/TestState.swift` (`Weight`), `ios/Boop/Test/TestData.swift` (`testWeight`); Test `ios/BoopKit/Tests/BoopCoreTests/VitalsBodyTests.swift`.

**Interfaces:** `WeightReading.latestKg: Double?` (latest log day's mean). `TestState.Weight` gains `latestKg: String?`, `latestWhen: String?`, `latestDelta: String?`, `toGoal: String?`, `paceUp: Bool?` (keeps `goal`, `pace`, `paceColor`, `kg`, `note`; drops `series` and `lastWeighIn` if no other reader — grep first).

- [ ] Failing tests in `VitalsBodyTests`: `testWeightReading_latestKgIsDayMean_whenTwoWeighInsSameDay` (81.0 + 82.0 today → 81.5), `testWeightReading_latestKgNil_whenNoLogs`, `testWeightReading_lastDaysAgo_whenLatestThreeDaysBack` (3).
- [ ] Run `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit -only-testing:BoopCoreTests/VitalsBodyTests` → FAIL.
- [ ] Implement `latestKg` in `weightReading`; map in `testWeight`: `latestWhen` by days-ago (0 `Ma mérve`, 1 `Tegnap mérve`, n `n napja mérve`), `latestDelta` rounded to 0,1 (`+x kg a trendhez` / `−x kg a trendhez` / `pont a trenden`), `toGoal` only with a season and target (`Még x kg a célig`, < 0,1 → `Elérted a célt`), `paceUp` nil inside ±0,05.
- [ ] Tests PASS. Commit `feat(boop): Súly reading carries the latest weigh-in (mezo-r36n9.337)`.

### Task 3: The card (spike v3)

**Files:** Modify `ios/Boop/Test/TestPage.swift` (`TestWeightCard`); reference `git show e1d86c478:ios/Boop/Test/TestPage.swift`.

- [ ] Port spike v3 layout: head (no trailing) · goal `title2.bold` · `ViewThatFits` HStack/VStack of `trendTile` (hue fill 0.10 + stroke 0.35, `Trend` caption uppercase in hue, `VKNumber` title rounded, arrow + pace in `paceColor`) and `scaleTile` (fg 0.05/0.10, `latestWhen` caption, `VKNumber`, delta footnote ink2) · `flag.checkered` + `toGoal` headline ink · `TestActionRow`. No chart, no `import Charts`.
- [ ] VoiceOver label: `Súly. Cél …, trend … kilogramm, …/hét, ma mérve … kilogramm, … a trendhez, még … a célig`.
- [ ] Build + launch `-preview shell`, Test tab: screenshot default, `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`, smallest iPhone (SE-size sim), no-season (`SulyPreviewTransport` noSeason), offline note. Commit `feat(boop): Súly card shows goal, trend and today's weigh-in (mezo-r36n9.337)`.

### Task 4: Rutin hub + Forma arrow

**Files:** Modify `ios/Boop/Rutin/RutinHub.swift` (~l.243 hero, ~l.250–258 *Súlyod* card), `ios/Boop/Nap/AreaRoom.swift` (~l.390).

- [ ] Rutin hero: `· most X kg` → `· trend X kg`. *Súlyod* card: read `@Environment(SulyStore.self)` snapshot → `weightReading(...)`; right side shows `Trend X kg`, a second line `Ma mérve Y kg` when `latestKg` exists.
- [ ] Forma: `trend: brief.day.weight.map { let d = $0.kg - $0.trendKg; return d > 0.1 ? 1 : (d < -0.1 ? -1 : 0) } ?? 0`.
- [ ] Build, simulator check (`-previewHome evad` / Rutin, `-previewHome forma`). `xcodebuild test` Boop + BoopKit full → PASS. Commit `fix(boop): Rutin weight labelled as trend + latest, Forma arrow by scale vs trend (mezo-r36n9.337)`.

### Task 5: Docs, gates, ship

- [ ] Docs: `docs/features/boop-ios.md` (Súly card, Rutin), `docs/features/goal-engine.md` (EWMA: time-based, 7 d, cap), feature-index row if touched, handbook `docs/boop-handbook/13-suly/` page, `_jegyek.json` row, `_dontesek.json` (7-day calendar trend + card layout), `_kiadasok.json` (merge sha), `_funkciok.json` if the trend row exists.
- [ ] `node scripts/gen-codemap.mjs` · `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] Final fresh-context review (most capable model) of the branch diff; fix findings.
- [ ] Merge: `git pull --rebase` → detached `origin/main` → `merge --no-ff feat/suly-trend-kartya` → regenerate CODEMAP → `git push origin HEAD:main`; delete branch + `spike/suly-kartya-trend`.
- [ ] Deploy: watch `deploy` for the merge commit, pod image tag = release; `GET /api/biometrics/weight/trend` for the owner → latestTrendKg matches a time-based recompute of the logs (read-only SELECT cross-check).
- [ ] Install Boop on the phone (Release, per `boop` skill), walk the Test card + Rutin + Forma.
- [ ] `node scripts/check-beads-backup.mjs --fix`, Notion sync via `boop-notion-sync` worker (`check` exit 0), `bd close mezo-r36n9.337`, `bd dolt push`, `git push`. Hungarian report.

## Kész, ha…

- Backend: the three new ITs + reworked rate IT + `ArchitectureTest` + full suite (testcontainers) green.
- Live: owner's trend matches the time-based recompute after deploy (no longer weeks behind the scale).
- Card on the phone: goal headline, Trend + Ma mérve tiles, Még N kg line, buttons; no chart.
- Accessibility XXXL: tiles stacked, nothing cut; VoiceOver reads all five facts; smallest iPhone width fine; no-season and offline states correct.
- Rutin shows trend + latest; Forma arrow follows scale vs trend.
- `xcodebuild test` BoopKit + Boop green; codemap + lint-docs clean; docs + handbook + Notion synced; merged, pushed, deployed, installed.
