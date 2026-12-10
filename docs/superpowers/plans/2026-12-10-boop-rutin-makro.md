# Rutin macro split step — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline, the owner's default) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a new Rutin wizard step „Milyen arányban eszel?”. He picks one of six diet styles, the recommended one
preselected. The server's targets, the day-by-day view and the weekly menu follow the style. Boop writes the
missing recipes that fit it.

**Architecture:** `diet_settings` stays the one store and gains two presets and a protein override. The goal
engine computes protein first, then the fat floor, then the fat share, and carbohydrate takes the rest (keto caps
carbohydrate at 50 g a day). The Rutin draft carries the choice. The preview projects it and recommends a style.
Approve writes it. `MenuPlanner` scores recipes by ratio fit. The iOS step mirrors the maths locally so it shows at
once, and replaces it with the server numbers when they arrive.

**Tech Stack:** Spring Boot / JPA / Liquibase / OpenAPI-first (backend), SwiftUI + BoopKit (Swift Testing).

**Spec:** `docs/superpowers/specs/2026-12-10-boop-rutin-makro-design.md` (owner OK 2026-12-10, spike OK
2026-12-10, screens `2026-12-10-makro-spike-{1,2}.png`). Issue `mezo-r36n9.339`.

## Global Constraints

- **Style ids:**
  - `balanced`: fat 30 %;
  - `high_protein`: protein +0.3 g/kg, fat 25 %;
  - `high_carb`: fat 20 %;
  - `low_carb`: fat 40 %;
  - `keto`: carbohydrate ≤ 50 g per day;
  - `custom`: protein 1.6–2.6 g/kg, fat 20–45 %.
  - `low_fat` stays valid and shows as Egyéni with fat 20 %.
- **Protein base:** cut 2.2, maintain 1.8, lean_bulk/bulk 2.0 g/kg; +0.2 with ≥ 3 gym days; −0.2 with sport but no
  gym; clamped to 1.6–2.6 g/kg.
- **Order of the maths:** protein floor 1.6 g/kg → fat floor 0.6 g/kg → protein → fat share (≥ floor) →
  carbohydrate = remainder, ≥ 0.
- **Recommendation:**
  1. intense or endurance sport on ≥ 3 days, or > 300 sport min a week → `high_carb`;
  2. cut, or recomp with ≥ 1 gym day → `high_protein`;
  3. building with ≥ 4 gym days → `high_protein`;
  4. else `balanced`.
  - Keto and low_carb are never recommended.
- **Screen copy:** the names, card texts, „miért” lines and the keto warning come verbatim from the spec and the
  spike. No emoji, no SF Symbols except chevrons and arrows, never „Mezo” on screen.
- **AI spend:** the recipe fill runs once per Receptek visit, with at most 6 workshop calls. Tests use stubs only.
- **Merge flow:**
  1. `git fetch && git rebase origin/main`;
  2. detached `--no-ff` merge;
  3. `push origin HEAD:main`;
  4. fast-forward the primary checkout.

## Review Focus

1. **Low kcal plus heavy weight:** carbohydrate clamps at 0, the floors hold, and the „szűk” line shows. Tests go
   in Task 1 (engine) and Task 5 (local mirror).
2. **Keto on a by_day cycle:** the served day never exceeds 50 g of carbohydrate, and kcal deltas go to fat.
   Task 2.
3. **An old half-done draft** (version 1, step index past `izmok`) reopens on the same page. Task 5.
4. **Modify mode with an untouched step** sends nothing, so his Étel-room style stays. Tasks 3 and 5.
5. **A recipe pool with zero fitting recipes:** the menu still fills every slot with the best available recipe,
   and the coverage is 0. Task 4.

---

### Task 1: Engine — presets, protein override, floors, keto

**Files:**
- Modify: `api/feature/diet-settings/diet-settings.yml`: add `high_protein` and `keto` to the preset enum, and an
  optional `proteinGkgX10` (16–26).
- Create: `backend/src/main/resources/db/changelog/1.1.0/script/<ts>_mezo-r36n9.339_diet_settings_protein_gkg.sql`,
  which adds the nullable `diet_settings.protein_gkg_x10 smallint`. Register it in `1.1.0_master.yml`.
- Modify:
  - `feature/nutrition/entity/DietSettingsEntity.java`
  - `DietSettingsService.java` (map and validate)
  - `feature/goal/engine/service/DietPreferences.java` (add `Integer proteinGkgX10`)
  - `DietPreferencesResolver`
  - `GoalEngineProperties.Diet.fatShareFor`: high_protein 0.25, keto handled separately, balanced 0.30, low_carb 0.40,
    high_carb 0.20, low_fat 0.20
  - the `fatFloorGPerKg` default 0.5 → 0.6 in `application.yml`
  - `GoalEvaluationService.java:100-146`
- Test: `GoalEvaluationServiceTest` (or the existing macro unit test), `DietSettingsIT`.

**Interfaces — produces:**
- `DietPreferences.proteinGkgX10()`;
- `GoalEvaluationService.macros(int kcal, BigDecimal weightKg, BigDecimal bodyFatPct, DietPreferences p) → int[]{p,c,f}`,
  a single pure entry point that the evaluation and Task 3's recommendation grams both use.

- [ ] Write the failing tests:
  - `testMacros_shouldUseProteinOverride_whenGkgSet`: 80 kg, 2.4 g/kg gives p = 192.
  - `testMacros_shouldCapCarbsAt50AndFillFat_whenKeto`: 2400 kcal, 80 kg, moderate tier gives c = 50 and
    f = (2400 − 4p − 200)/9.
  - `testMacros_shouldKeepFatFloorAndClampCarbsToZero_whenKcalTooLow`: 1400 kcal, 110 kg, high_protein gives
    f ≥ 66, c ≥ 0, and p ≥ 1.6·110 clamped by kcal.
  - `testMacros_shouldUseFatShare30_whenBalanced`.
  - The IT `putSettings_shouldAcceptKetoAndProteinGkg` and `putSettings_shouldRejectProteinGkgOutOfRange` (400).
- [ ] Run: `./mvnw -q test -Dmezo.test.use-testcontainers=true -Dtest='GoalEvaluationServiceTest,DietSettingsIT'`.
  Expected: FAIL.
- [ ] Implement in the order of the maths. `fatShareFor` returns the preset share. For keto the engine computes
  c = min(remainder, 50) and puts the rest in fat.
- [ ] Re-run. Expected: PASS. Then `ArchitectureTest`.
- [ ] Commit: `feat(nutrition): keto + high-protein presets, protein g/kg override, fat floor first (mezo-r36n9.339)`.

### Task 2: DayTargetProjector keto days

**Files:**
- Modify: `feature/nutrition/service/DayTargetProjector.java` (it needs the preset: read through the existing diet
  preferences port or pass it in).
- Test: `DayTargetProjectorTest`.

- [ ] Failing tests:
  - `testProject_shouldMoveKcalDeltaIntoFat_whenKeto`: a training day +300 kcal gives c unchanged ≤ 50 and
    f +33.
  - `testProject_shouldNeverExceed50gCarbs_whenKetoStrongCycle`.
- [ ] Implement: when keto is active, the delta goes to fat, and the cycle mode's carbohydrate↔fat shift is
  skipped.
- [ ] PASS, then commit: `feat(nutrition): keto day targets keep carbs under the cap (mezo-r36n9.339)`.

### Task 3: Season — draft fields, preview recommendation, approve write

**Files:**
- Modify: `api/feature/season/season.yml`:
  - `SeasonRutin` gains `macroStyle` (enum of the six plus null), `proteinGkgX10` and `fatPctX10`;
  - `SeasonNumbers` / preview gains `macroRecommendation {style, reasons[], perStyle: [{style, proteinG, carbsG, fatG}]}`.
- Modify: `SeasonDraftJson.Rutin` and its mapper, and `SeasonGoalAdapter.java:108`, which passes the draft's
  `DietPreferences` instead of `null` when `macroStyle` is set (custom adds proteinGkgX10 and fatPctX10; the
  others take the resolver's saved prefs with the preset swapped).
- Create: `feature/season/service/MacroStyleRule.java`, which is pure:
  - `recommend(RutinGoal, int gymDays, int intenseSportDays, int sportMinutesWeek) → Recommendation(style, reasons)`;
  - reason codes: `SPORT_LOAD`, `CUT_WITH_GYM`, `BUILD_FREQUENT`, `DEFAULT`.
- Modify: `SeasonPreviewService` (fills `macroRecommendation` and the per-style grams for the weekly-mean kcal via
  `GoalEvaluationService.macros`), `SeasonApiService.approveRutin`, and
  `SeasonFoodPort` / `SeasonFoodAdapter.dietStyle(owner, style, proteinGkgX10, fatPctX10)`, called before the season
  create/apply and only when `draft.rutin().macroStyle() != null`.
- Test: `MacroStyleRuleTest`, `RutinApproveIT`.

- [ ] Failing tests:
  - `MacroStyleRuleTest` (one case per rule line, plus "keto never recommended").
  - `RutinApproveIT.approveWritesTheChosenStyle`: diet_settings has preset keto after approve.
  - `RutinApproveIT.approveWithoutStyleLeavesDietSettings`.
  - `RutinApproveIT.previewFollowsTheDraftStyle`: the preview's proteinG changes with high_protein.
  - `RutinApproveIT.previewRecommendsHighProteinForACutWithGym`.
- [ ] Implement, then run the ITs and `ArchitectureTest`. PASS.
- [ ] Commit: `feat(season): Rutin macro style — preview recommendation, draft projection, approve write (mezo-r36n9.339)`.

### Task 4: MenuPlanner ratio fit and coverage

**Files:**
- Modify: `feature/season/service/MenuPlanner.java:212-275` (add a comparator term), plus `MenuService` (pass the
  preset and expose coverage).
- Modify: the menu response in `season.yml`, which gains `coverage: [{meal, fitting}]`.
- Test: `MenuPlannerTest`.

**Produces:**
- `MenuPlanner.fits(RecipeCandidate r, Window w, String preset) → boolean`: the carbohydrate share is within 10
  percentage points of the window's, and for keto the recipe's carbohydrate is ≤ the window's share of 50 g;
- `coverage(List<RecipeCandidate>, windows, preset) → Map<SlotKey,Integer>`.

- [ ] Failing tests:
  - `testChoose_shouldPreferRatioFit_whenKcalTies`;
  - `testChoose_shouldSkipCarbHeavyRecipe_whenKeto`;
  - `testChoose_shouldStillFillSlot_whenNothingFits`;
  - `testCoverage_shouldCountFittingPerMeal`.
- [ ] Implement, PASS, commit: `feat(season): weekly menu follows the macro style (mezo-r36n9.339)`.

### Task 5: iOS kit — step, draft, local maths, wire

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Rutin/RutinFlow.swift`, adding `.arany` before `.hatas` in the case list
  and in `numbered` (count 21).
- Modify: `RutinDraft.swift`:
  - the fields `macroStyle: String?`, `proteinGkgX10: Int?`, `fatPctX10: Int?`, `macroTouched = false`;
  - `currentVersion = 2`;
  - a version-1 decode that migrates `step` (+1 when the old index ≥ the old `hatas` index, 13);
  - `init(modifying:)` reads them from `EvadRutin`;
  - `serverDraft()` sends them only when `seasonId == nil || macroTouched`.
- Modify: `RutinWire.swift` (`EvadRutin` and the preview's `macroRecommendation`, lenient).
- Create: `BoopCore/Rutin/MacroMath.swift`, a pure mirror of the server maths:
  - `static func split(style:kcal:weightKg:goal:gymDays:sportNoGym:proteinGkg:fatShare:) -> (p: Double, c: Double, f: Double, tight: Bool)`;
  - `static func recommend(goal:gymDays:intenseSportDays:sportMinutes:) -> (style: String, reason: String)`.
- Test: `ios/BoopKit/Tests/BoopCoreTests/RutinTests.swift`, with the numbered steps `1...21` assertion.

- [ ] Failing tests:
  - `macroMathMatchesTheServerCases`, using the same numbers as Task 1;
  - `ketoCapsCarbsAt50`;
  - `lowKcalClampsCarbsAndFlagsTight`;
  - `recommendFollowsTheRuleOrder`;
  - `version1DraftReopensOnTheSamePage`;
  - `modifySendsStyleOnlyWhenTouched`;
  - `numberedStepsAreOneToTwentyOne`.
- [ ] Implement, then run `xcodebuild test` (BoopKit, `-only-testing:BoopCoreTests/RutinTests`). PASS.
- [ ] Commit: `feat(boop): Rutin macro style in the draft + local maths (mezo-r36n9.339)`.

### Task 6: iOS app — the step screen, the day view, the Étel read-only

**Files:**
- Create: `ios/Boop/Rutin/RutinArany.swift`, from the spike (branch `spike/boop-rutin-makro`), without the
  `makroTail` hack.
  - It uses `RTModel.macroStyle` / `customProtein` / `customFat` bindings (writing sets `macroTouched`) and
    `MacroMath`.
  - Server `perStyle` grams replace the local ones when the preview is live.
  - The „szűk” line shows when `tight`.
  - The custom slider's lower bound is live: max(20 %, floor share).
- Modify:
  - `RutinModel.swift`: style bindings, recommended from the preview or else `MacroMath.recommend`, `dayMacros`
    fallback through `MacroMath`;
  - `RutinSteps.swift`: the hero and body switch, the copy row, and the counter reading `RutinStep.count`;
  - `RTJovahagy`: a summary row „Arány: <name>” that jumps to the step.
- Modify: `ios/Boop/Etel/DietSettings.swift`. Behind `RutinFeature.enabled` the style is read-only with „A Rutinban
  módosítod”, and it opens the Rutin wizard (modify when a season exists, otherwise start).
- Test: `ios/BoopTests/RutinModelTests.swift`, with `pickingAStyleMarksItTouched` and
  `recommendedIsPreselectedWhenNothingPicked`.

- [ ] Failing tests, then implementation, then `xcodebuild test` (Boop). PASS.
- [ ] Simulator check of the step, both parts. The counter shows `/ 21`. The largest Dynamic Type size
  (AX5) wraps with no truncation, and VoiceOver reads the grams.
- [ ] Commit: `feat(boop): Rutin step „Milyen arányban eszel?” (mezo-r36n9.339)`.

### Task 7: Boop fills the missing recipes

**Files:**
- Modify:
  - `ios/Boop/Rutin/RutinFoodModel.swift`: `coverage` computed locally with the same `fits` rule over the allowed
    recipes and the day plan's windows, falling back to the server menu coverage when present;
  - `fill() async`: up to 2 requests per short meal, ≤ 6 in all, through
    `POST /api/recipe/workshop/turn`, with `message` built from the meal, the grams, the style, the sensitivities,
    the food rules and up to 12 pantry items;
  - `keep(_:)` saves through `createRecipe` and adds the recipe to `allowedRecipeIds`.
- Modify: `RutinSteps.swift` `RTReceptek`, adding the card „A <stílus>-hoz kevés a recepted: reggeli 0, …  Boop írjon
  hozzá?”, the result cards with keep and drop, and the offline/failed quiet line.
- Test: `ios/BoopTests/RutinModelTests.swift` with a stub transport:
  - `fillAsksOnlyForShortMeals`;
  - `fillNeverExceedsSix`;
  - `fillRunsOncePerVisit`;
  - `keptRecipeIsSavedAndAllowed`;
  - `droppedRecipeIsNotSaved`.
- [ ] Failing tests, then implementation, then PASS. Commit:
  `feat(boop): Boop writes recipes that fit the chosen style (mezo-r36n9.339)`.

### Task 8: Docs, review, ship

- [ ] Update the docs:
  - `docs/features/boop-ios.md` §The Rutin, `season.md`, `fuel.md` / `goal-engine.md`, and the feature-index row;
  - the handbook `04-terv/11-rutin.md` (21 steps, the new step) and the Étel settings page;
  - `_jegyek.json` row for `.339`, `_funkciok.json`, and `_dontesek.json` (the 2026-12-10 owner choices).
- [ ] `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs` (0 errors / 0 stale), and
  `node scripts/check-ios-contract.mjs`.
- [ ] Final whole-branch review on the most capable model. Critical and Important findings are fixed RED→GREEN;
  minors go to a bd issue.
- [ ] Gates:
  - the full backend suite `-Dmezo.test.use-testcontainers=true` in the background;
  - BoopKit plus Boop `xcodebuild test`.
- [ ] Rebase, merge `--no-ff`, push main, fast-forward the primary checkout. Add the `_kiadasok.json` row
  (merge sha, using existing Notion select values: Új funkció / Újratervezés).
- [ ] Deploy: watch until the pod image equals the new version.
- [ ] Phone install with `ios/scripts/install-on-phone.sh`. If the phone is not connected, name it as the one
  remaining item. Walk the new step on the phone without approving.
- [ ] Notion sync through the `boop-notion-sync` worker (`check` exits 0). Then `check-beads-backup --fix`, push,
  close `.339`, and delete the spike branch and simulator `C386DA81…`.
- [ ] Hungarian report covering rulings, deferred minors and what is not done.

## Kész, ha…

- [ ] The step is in place before „Így oszlik el a heted”. The counter reads 21. The six styles show with their
  text, bar and grams. The recommended style is preselected, with the „miért” line. The keto warning shows with
  intense sport. Egyéni opens with the stepper and the slider.
- [ ] The numbers show at once (local), are replaced by the server numbers online, and stay local offline.
- [ ] Approve writes the style. „Így oszlik el a heted”, the Étel day targets and the weekly menu follow it. Keto
  days never exceed 50 g of carbohydrate.
- [ ] With fewer than two fitting recipes for a meal, the fill card shows. At most 6 recipes are proposed, and
  only kept ones are saved and allowed.
- [ ] Modify opens on his stored style. Untouched, it sends nothing. An old half-done draft reopens on the same
  page.
- [ ] The Étel room shows the style read-only with „A Rutinban módosítod”.
- [ ] The UX bar is met:
  - Dynamic Type AX5 with no truncation;
  - VoiceOver labels with grams on every card and control;
  - reduced motion respected;
  - the smallest iPhone width works;
  - no emoji, no „Mezo”.
- [ ] Gates are green:
  - backend focused ITs plus `ArchitectureTest` plus the full suite;
  - BoopKit plus Boop tests;
  - codemap, lint-docs and the iOS contract check.
- [ ] The docs, handbook, Notion and release row are updated.
- [ ] Merged, deployed (pod = new version), installed on the phone and walked through.

## Amire most adsz engedélyt

- **Merge and push to main**, task by task or once at the end.
- **Server deploy.**
- **Phone install.**
- **One database schema change through the normal update path:** a new empty column for the protein setting.
  Existing data is not changed.
- **One change to everyone's daily targets:** the minimum fat rises from 0.5 to 0.6 g/kg. This moves your current
  daily targets by a few grams if they were at the floor.
- **AI spend:** when you use the recipe fill, at most 6 recipe requests per visit, a few cents. No live AI calls
  during development.
- **Shared files:** the server contract, the database change list and the app contract copy.
- **One Notion sync.**
- **Deleting** the spike branch and my simulator.
- **Walking the new step on the phone** without approving a Rutin.
