# Egyedi edzés on the builder's day editor — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, repo rule). Steps use `- [ ]`.

**Goal:** The Egyedi edzés editor becomes the block builder's day editor (hero summary, rows, techniques), and the
server applies a custom workout's technique in the player.

**Architecture:** `BlockBuilderModel.Source.custom(id: String?)` wraps one custom workout as a one-day `BlockDraft`
(the `.template` precedent: `block(of:)`, own save branch). `BlockBuilderPage` gets a `CustomChrome` (the
`WizardChrome` precedent) that shows only the day card, with the head + summary on the hero panel (approved spike
`spike/boop-egyedi-edzes-epito`). `WorkoutService` treats an `origin = "custom"` day as techniques-on.

**Tech stack:** SwiftUI / Swift Testing (BoopKit, Boop); Spring Boot + JUnit ITs (backend).

**Spec:** `docs/superpowers/specs/2026-12-10-boop-egyedi-edzes-epito-design.md`

**Branch:** `feat/boop-egyedi-edzes-epito` from `origin/main` (the spike branch is reference only, then deleted).

## Global constraints
- Hungarian UI strings, never emoji, never „Mezo” in a visible string.
- No `ios/Boop.xcodeproj`, `Package.swift`, `api/openapi.yml` or Liquibase changes (none needed).
- The builder's own behaviour (running / run / template sources) does not change.
- Presentations at page level (`boop-ios.md` §9).

## Review focus
1. A custom workout saved with a technique the catalog no longer allows → the save shows the server's 400 as „Most
   nem sikerült elmenteni…”, the draft stays (test in Task 2).
2. New workout with no name or no exercise → Mentés disabled (test in Task 2: `canSaveCustom`).
3. Comeback / readiness-lighten day on a custom workout → technique still dropped (IT in Task 1).
4. Leaving with unsaved edits → „Elveted a változtatásokat?” (uses `hasChanges`; covered by the walk-through).
5. Offline load → the page's failed state with „Újra”, not an empty editor (test in Task 2).

---

### Task 1: Server — a custom day carries its technique

**Files:** Modify `backend/src/main/java/io/mrkuhne/mezo/feature/train/service/WorkoutService.java:315-319` (and the
`deloadWeek` use inside the overlay for custom days); Test `backend/src/test/java/io/mrkuhne/mezo/feature/train/CustomWorkoutIT.java`.

- [ ] Failing ITs in `CustomWorkoutIT`:
  - `customWorkoutTechniqueReachesThePlayer`: create a custom workout with a stable machine exercise carrying
    `technique = rest_drop`, `techniqueSource = owner`; start it; the today/workout read for it has that exercise with
    `technique == "rest_drop"`. Also with no active mesocycle at all.
  - `customWorkoutChallengeReachesThePlayer`: `challenge = true` → the read carries `challenge == true`.
  - `customWorkoutTechniqueDroppedOnComeback`: with an active kímélő comeback → `technique == null`, `skippedToday`
    reason `GENTLE`.
- [ ] Run: `cd backend && ./mvnw -q test -Dtest=CustomWorkoutIT -Dmezo.test.use-testcontainers=true` → FAIL.
- [ ] Implement: `boolean custom = "custom".equals(day.getOrigin());`
  `techniquesOn = custom || (active run flagged && day belongs to it)`; `invalidPicks` as today; for a custom day pass
  `deloadWeek = false` into the technique branch and `overlayTechnique`; sport-day suppression unchanged.
- [ ] Re-run → PASS; also `-Dtest='*Technique*IT,ArchitectureTest'` → PASS.
- [ ] Commit `feat(train): a custom workout's technique reaches the player (mezo-r36n9.352)`.

### Task 2: BoopCore — the custom source

**Files:** Modify `ios/BoopKit/Sources/BoopCore/Train/BlockBuilderModel.swift`; Test (new)
`ios/BoopKit/Tests/BoopCoreTests/BlockBuilderCustomTests.swift` (stub ops `listCustomWorkouts`, `createCustomWorkout`,
`updateCustomWorkout`, `deleteCustomWorkout`, `getExerciseCatalog`, `evaluateMesoPlan`; fixture JSON in the test file,
invented values).

**Produces:**
- `Source.custom(id: String?)` (`nil` = new); `var isCustom: Bool`; `var isDetached: Bool` (template or custom) —
  every current `isTemplate` check that means „not a run” (suggestions block id, proposals, coverage, `lockedDay`,
  discard) uses `isDetached`.
- `public var customName: String` (loaded from the workout; part of `hasChanges`).
- `public var canSaveCustom: Bool` — trimmed name non-empty && day 0 has ≥ 1 exercise && `hasChanges`.
- `public func deleteCustom() async -> Bool`.
- `static func block(of w: WireCustomWorkout) -> WireBlock` — one day `id "c0"`, title = name, weekday "",
  exercises with ids `c0-<i>`, `weeks 1`, `phaseCurve ["Accumulation"]`, `techniquesEnabled true`, status `custom`.

- [ ] Failing tests:
  - `customLoadBuildsOneDayDraft`: `.custom(id: "w1")` → phase ready, one day, exercise names, `customName ==
    "Gyors felsőtest"`, `draft.techniquesEnabled`, no `listWeekProposals` / `getBlockCoverage` op.
  - `newCustomStartsEmpty`: `.custom(id: nil)` → ready with one empty day, no `listCustomWorkouts` needed,
    `canSaveCustom == false`; set name only → still false; add one exercise → true.
  - `customSaveSendsPutWithTechnique`: set `technique = .restDrop` and `sets = 4` on row 0 → `save()` sends one
    `updateCustomWorkout` whose body has `name`, row 0 `workingSets 4`, `technique "rest_drop"`; `saveState == .saved`.
  - `newCustomSaveSendsPost`: → `createCustomWorkout`, then the model's source id is the returned id (a second save PUTs).
  - `customSaveFailureKeepsDraft`: PUT → 400 → `saveState == .failed`, draft unchanged.
  - `customLoadOffline`: list → transport error → `phase == .failed(.offline)`.
  - `customDelete`: `deleteCustom()` sends `deleteCustomWorkout` and returns true.
- [ ] Run: `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'id=<udid>' -skipPackagePluginValidation -derivedDataPath ../build/kit -only-testing:BoopCoreTests/BlockBuilderCustomTests` → FAIL.
- [ ] Implement in `fetchBlock` / `performLoad` / `save` (custom branch like the template branch, body
  `WireCustomWorkoutUpsert(name: customName.trimmed, exercises: draft.dayInput(draft.days[0], forSave: true).exercises)`).
- [ ] Re-run the new suite plus `BlockBuilderTemplateTests`, `BlockBuilderEditorTests`, `BlockBuilderBudgetTests` → PASS.
- [ ] Commit `feat(boop): the block builder edits a custom workout (mezo-r36n9.352)`.

### Task 3: Boop — the page

**Files:** Modify `ios/Boop/EdzesTerv/BlockBuilderPage.swift` (port the approved spike: `CustomChrome`, hero head,
`BuilderDaysView.pager/hero`, `BuilderDayCard.hero` + `summaryBody(inHero:)`), `ios/Boop/EdzesFul/EdzesFulLayers.swift`
(`EdzesFulCustomLayer` opens `BlockBuilderPage(model: BlockBuilderModel(client:, source: .custom(id:)), initialMode:
.napok, custom: …)` as `fullScreenCover`, reloads the list and shows the „Elmentve” / „Törölve” toast on close; remove
`EdzesFulCustomEditor`, keep `EdzesFulCatalogPicker` only if still used elsewhere), `ios/Boop/RootView.swift`
(`-previewEgyedi YES` | `uj` on `PlanPreview` fixtures, DEBUG only).

- `CustomChrome { back: () -> Void; onSaved: () -> Void; onDeleted: () -> Void }`.
- Hero: back (asks on unsaved changes), ⋯ top-right with „Edzés törlése” (saved workouts only, confirmation dialog
  „Törlöd az edzést?” / „Törlöm” / „Mégsem”), eyebrow „Egyedi edzés”, `TextField` bound to `model.customName`
  (placeholder „Az edzés neve”, accessibility label „Az edzés neve”), the line, then `summaryBody`; the empty-day line
  from the spec. Mentés bar: `VKButton("Mentés")`, disabled unless `model.canSaveCustom`, progress while saving,
  `onSaved` after `.saved`.
- Technique picker: `aiNote` nil when `isCustom`.
- [ ] Build; run Boop unit tests: `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'id=<udid>' -skipPackagePluginValidation -derivedDataPath build/app` → PASS (update `EdzesFulWeekPlanTests` if it referenced the old editor).
- [ ] Simulator walk-through with `-previewEgyedi YES` and `uj`: hero, rows, picker, settings sheet, add, swap,
  delete + undo, empty state, Mentés disabled/enabled, leave confirm; largest Dynamic Type (AX5), VoiceOver labels on
  the name field / ⋯ / Mentés, reduced motion, iPhone SE width (375 pt).
- [ ] Commit `feat(boop): Egyedi edzés on the builder's day editor (mezo-r36n9.352)`.

### Task 4: Docs, gates, ship

- [ ] `docs/features/boop-ios.md` (Egyedi edzés section) + the train feature doc (custom technique rule), handbook page
  under `docs/boop-handbook/` for Edzés · Egyedi edzés, `_jegyek.json` row, `_kiadasok.json` row after merge,
  `_funkciok.json` if a custom-workout row exists.
- [ ] `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] Final gates on the rebased branch: backend `CustomWorkoutIT` + `ArchitectureTest` (testcontainers), BoopKit +
  Boop `xcodebuild test`. One fresh-context review (most capable model) of the whole diff.
- [ ] Merge (detached `--no-ff`, push main), wait for `deploy` green and the pod on the new version; install on the
  phone (`ios/scripts/install-on-phone.sh`); live check: open a saved custom workout, set a technique, save, start it,
  the player shows the technique. Production read only (`SELECT technique FROM exercise …` for that workout).
- [ ] Notion sync (boop-notion-sync worker), beads backup, close the issue, delete the spike branch and the simulator.

## Kész, ha…
- The editor opens as a full page; hero with name, facts and muscle bars on the hero panel; rows identical to the
  builder's day card; the builder's technique picker with dimmed reasons.
- Saving a technique and starting the workout shows it in the player (live, on the phone).
- New / edit / delete / empty / loading / failed / offline states work; Mentés rules hold.
- AX5 Dynamic Type, VoiceOver labels, reduced motion, 375 pt width checked; smooth drag and scroll.
- The block builder (running, run, template) unchanged: its test suites green.
- Gates green, docs + codemap + lint, merged, deployed, installed, Notion synced.

## Amire most adsz engedélyt
- Beolvasztás a fő ágba és szerverfrissítés (élesítés).
- Telepítés a telefonodra (a végén legyen feloldva).
- Éles adatot nem módosítok, csak olvasok (ellenőrzéshez).
- A mezociklus-építő oldalához is hozzányúlok (közös darabok), a meglévő működése nem változik.
