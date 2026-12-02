# Boop ceremonial result pages — Implementation Plan

> **STATUS: APPROVED by the owner on 2026-11-30** in the fő session („jóváhagyom a tervet, mehet az építés", #158).
> The four points below come with this OK, as recommended; they were not answered one by one.
>
> **For agentic workers:** REQUIRED SUB-SKILL: `superpowers:executing-plans`, **inline** (recommended: the steps share
> interfaces and the look is settled). One step = one al-session, `Edzés, Étel n/8 · …`. Read this file down to „Steps",
> then only your own step, plus the spec sections it names. Close with `munkamenet` lezárás.

**Goal:** Bring back the festive workout close (star arc, rising orb, two steps) and add a short meal result sheet.

**Architecture:** Pure rules in `BoopCore`, drawing and timing in new `BoopDesign` files, pages in `ios/Boop`. Closing a
workout freezes its session first, so a late refresh cannot change the stars. All meal hosts share one presenter.

**Tech stack:** SwiftUI (iOS 27 SDK), Swift Testing, the existing outbox. No backend, API or database change. If one turns
out to be needed, stop and report it.

**Spec:** [`2026-11-30-boop-unnepi-oldalak-design.md`](../specs/2026-11-30-boop-unnepi-oldalak-design.md) (approved; look in
§12, #157). **Issue:** `mezo-r36n9.240`. Pictures: `docs/superpowers/specs/assets/unnepi-oldalak/1…4-*.png`.

## Global constraints

- Workout pass 2.7 s: stars 0.45–1.7, verdict 1.75, cards 2.05, record card 2.35, button over the last 0.3 s. Meal: 0.5 s
  landing, then a 1.0 s pass. The frame clock is paused when settled.
- Gold is only for stars and records. The meal ring is green. The star is drawn: no emoji, SF Symbol or „Mezo".
- Reduce Motion: final state at once. One `.success` haptic for a workout (none without stars), one light impact for a
  meal. Review: no haptic.
- Text caps: meal number `.large`, workout verdict `.accessibility1`, workout eyebrow `.accessibility2`. Buttons stay
  pinned; at accessibility sizes step two's quiet button scrolls.
- No XP, levels, quests, sport, Watch, sharing, new AI text, or stars elsewhere (`.246`).
- Spike `origin/spike/boop-unnepi-oldalak` at `8f890d8e6`: read with `git show 8f890d8e6:ios/Boop/UnnepiSpike/<file>`.
  **Never merge or cherry-pick it.** Retype what a step names, without `USpikeFlags`, `USpikeScroll`, `still:`, `UWorkout`,
  `UMeal` and the stand-ins.
- `.235`'s rows stay as approved (its spec §5.9) and only `WorkoutRecordRows` draws them.

## Review focus

1. A refresh lands while the ceremony is open: stars, records and „előtte" must not change → step 2, `loadLeavesAClosingWorkoutAlone`.
2. The Lock Screen card logs a set after the finish: ignored → step 2, `lockScreenDoesNothingWhileClosing`.
3. Every exercise was skipped: no „Mind a 0 szett megvan" → step 3, `subtitleWithoutCountedSets`.
4. Emoji in a long note: the server counts UTF-16 units (max 1000), Swift counts characters → step 2, `noteIsCutAt1000Units`.
5. The composer is swiped away during a save: a toast, and no sheet appears later → step 6, `lateSaveIsAToast`.

# What was checked for this plan (2026-11-30)

Code was read on `origin/main` (`0a2d685e6`; `b4639e32d` is a Notion-record commit). Nothing was tested in the app.

## Other tickets

| Ticket | State now | Effect |
|---|---|---|
| `.227` meal page | **Not merged.** Rebuilt page on `claude/meal-page-tile-cause-8f0be6`; its 4/4 is waiting for `.245` | Meal steps wait. It owns `MealDetailPage`, `RecipeDetail`, `PreviewTransport`, `ios/README.md`; **not** `EtelRoom` |
| `.245` wrong tile | In progress; may need shared frames (`.230`), with the owner's OK | No direct overlap; holds up `.227` |
| `.239` refresh after „+" | Built on `feat/plus-meal-reload`, not merged. Touches `ShellView`, `RitmusEnvironment`, `EtelRoom` | Must merge before step 6; keep its reload and tests |
| `.229` Étel look | **Already being built:** 1/10 done, 2/10 running, on `feat/boop-etel-szin`; merges only at the end. Step 1 owns seven `Napkelte` files (new `RoomLook` and six existing); step 2 owns `FoodClient`, `APIClient`, `Session`, `RootView`, `EtelRoom`. Steps 3–10 change `ios/Boop/Etel/**` | Meal steps wait until it has **merged** |
| `.230` top buttons | Open. Claims head buttons in `WorkoutPlayer` plus `Area`, `Drill`, `Frames`, `Glass`, `FloatingPlus`, `NKSectionCard`, if fixed | Leave all of these alone. Our kit files are new |
| `.235` per-day records | Look approved; no plan or code, no Owns list | Neither waits; see below |
| `.234` technique video | Spec only, no Owns list. Will touch player files | Not blocking; recheck before step 2 |
| `.125` rest pause | In progress, `allapot:var-rad`, no Owns list in the ticket | Not blocking; recheck before step 2 |
| `.15` B5 | **Corrected 2026-12-01:** its 2026-11-16 build-phase Owns covers `Edzes/**`, `BoopCore/Train/**` and `BoopTests/Edzes*`, so our player files too. App part merged (`ceef35928`), ticket open, no release found | Settled for steps 2–5 by the owner („Igen, mehet", #168): only the files and functions each step lists, only against `.15` and `.113`. Both claims stay as they are |
| `.113` plan recommender | Its Owns include `EdzesRoom`, **flow presentation only** | Steps 2–4 change only the workout covers, finish and note. Ask that session before step 2 |
| `.243` | Open | Step 5 covers the closing page half. The player's rest clock stays there |

**What can start:** after the owner's OK, **only step 1 can start now**; its files are new and nobody lists them. Step 2
may follow once its Owns check above is clean. Steps 3–5 follow in order. Steps 6–8 wait for `.227`, `.239` **and** `.229`
to merge. Workout ships alone at step 5. Run this check again at the start of every step and record the result in bd.

**`.235`:** if it merges first, step 3 moves its rows unchanged into `WorkoutRecordRows`. If we merge first, it rebases and
edits only that view. Whoever merges second compares the rows with `assets/napi-rekord/`, at normal and largest text.

## Workout finish routes

From code. Only the menu route with 0 sets was **seen** working in the simulator. Step 5 checks every row with real taps.

| # | Route | What the code does |
|---|---|---|
| R1 | Last normal set → three questions → „Mentés · edzés vége" | `log` gives `.debrief`; `finishExercise` gives `.finish` → `onFinish` (`WorkoutPlayer:758`). No break found; not run |
| R2 | Last technique set (drop, mini, half reps, „Elég volt") → questions | Ends in `.debrief`, then as R1. The checks at 682/841/849/857 are not the normal exit. No break found; not run |
| R3 | Skipping the last open exercise | `:1068`. A half-done final technique set goes to the questions first. No break found; not run |
| R4 | Menu: ending early, or „Lezárom az edzést" | `:1076`. Seen only with 0 sets |
| R5 | **„Később csinálom meg" on the only unfinished exercise** | **Never reaches the page; see below** |
| R6 | Last set from the Lock Screen | Session moves to the questions; on return, R1. Not run |
| R7 | App killed on the ceremony, reopened offline | Saved session is at `.finish`; „Folytatom" opens the same empty player until the server confirms. From code, not run |
| R8 | Finished elsewhere, or „Megvolt" | No player session to show: no ceremony, as today |

**R5 evidence.** A throwaway program compiled with the real `WorkoutSession.swift` and `TrainModels.swift` (two exercises,
the first finished) printed: `postpone last remaining: finish current: nil B done: false progress: (done: 1, total: 2)`.
The menu action (`WorkoutPlayer:1054-1057`) never calls `onFinish`, `.finish` draws a 1 pt clear view (`:113`), and the
menu is disabled without a current exercise. The model result was run; the empty screen was read from code, not seen.
Step 2 fixes the cause and adds a way out of `.finish`, which also covers R7 and any session already stuck.

## Traps

| Trap | Evidence | Pinned by |
|---|---|---|
| **Targets and records can change under the open ceremony.** Finish → `edzesTick` → `load(force:)` → `apply(plan:)`, which replaces `planned`, `bestKg` and `bestReps`. The server's „last week" comes from the newest **completed** workout and the method read has no today exclusion, so it can be the one just finished | `EdzesStore:418-422`; `ExerciseHistoryResolver:148`, `WorkoutService:769`. Not run end to end | Step 2 tests; step 5 late-kcal check |
| A relaunch applies the fresh plan before `endIfFinishedOnServer()`, so the review could differ | `EdzesRoom` `.task` | `loadLeavesAServerFinishedWorkoutAlone` |
| Closing the ceremony any way ends the workout; never call `endIfFinishedOnServer()` while it is up | `EdzesRoom:258-263`, `281-284` | `endingOnServerWaitsForTheCeremony`, cover tests |
| A dismissed cover may write its binding late and overwrite the next phase (a risk, not seen) | setters in `EdzesRoom` | `coverClosed` tests |
| A note needs the ref before `endWorkout()`. `enqueue` does not send, and separate Tasks may reorder two saves | `EdzesRoom:866-895`, `enqueue` | Step 2 note tests |
| The server accepts a note after the finish: last write wins, blank clears | `WorkoutService:1218`, `train.yml:2290` | Outbox test; no server change |
| The room's sheets and toasts are hidden under a cover | `boop-ios.md` §9 | Note sheet belongs to the ceremony; hosting test |
| Closing the note sheet must not close the ceremony | spec §4.5 | Hosting test + real swipe |
| Records and muscles use only non-skipped exercises today; §4.3 keeps logged sets from skipped ones | `WorkoutCeremony` `done` | `skippedSetsStayInTheOtherSections` |
| `finishedAt` is when the ceremony **closes**, so the review's minutes can differ | `EdzesStore.endWorkout` | `reviewKeepsTheOpeningTime` |

## Two „Hát" rows: confirmed, recommend merging (owner approves)

`muscleSets` groups by raw key, while `muscleName` gives „hát" for both `back` and `traps`, and „mell" for `chest` and
`chest-upper` (the latter two and `traps` are tested in `EdzesStoreTests:222`). Keys that differ can therefore produce
rows with the same name. **Recommendation:** merge rows by displayed name, adding their sets, then take the top five.
The body map keeps the raw keys and its detail. Keeping today's split would be more detailed but look like a mistake. If
the owner prefers it, step 1 groups by raw key and changes that one test.

## What the owner would see beyond the approved look (covered by the plan OK)

1. Same-name muscle rows are merged.
2. „Később csinálom meg" on the last open exercise keeps him there and says „Ez az utolsó hátralévő gyakorlat, nincs mögé
   mit tenni."
3. A player with nothing left shows „Minden gyakorlat végére értél." and „Lezárom az edzést", not an empty screen.
4. The meal part waits for `.229`. Alternative: pause `.229` at an agreed point and build ours first, but both change the
   same screens, so one of them must be adapted again.

# Every step

**Start:** `gh run list --branch main --workflow ci.yml --limit 1` (red: stop and report), `git fetch`, branch from fresh
`origin/main` unless the step says otherwise, the Owns check above, then create and claim a child issue of `.240` with
the step's Owns and *Kész, ha…*, and add its `_jegyek.json` row.

**Tests** run on this session's own simulator. Never use another session's device, or run the panel's `detach`: it
has also detached other sessions' views. Never reuse a `-derivedDataPath` while another run uses it.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
UDID=$(xcrun simctl create "Boop · <child-id>" "iPhone 17 Pro Max") && xcrun simctl boot "$UDID"
# KIT (from the repo root)
(cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination "id=$UDID" -skipPackagePluginValidation -derivedDataPath ../build/kit 2>&1 | tail -30)
# APP
(cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination "id=$UDID" -skipPackagePluginValidation -derivedDataPath build/app 2>&1 | tail -30)
```

To run one suite, add `-only-testing:BoopCoreTests/<Suite>`, `BoopDesignTests/<Suite>` or `BoopTests/<Suite>`. First run:
the named new tests fail for the missing symbol or behaviour. After the code: `** TEST SUCCEEDED **` with a non-zero test
count. Before any merge, run the full KIT and APP, then `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs`
(0 errors, 0 stale). Commit after every green test group: `feat(boop): … (<child-id>)`.

**Merging:** rebase on main, rerun the gates, local `--no-ff` merge from a detached HEAD, regenerate the codemap, check for
conflict markers, push, and fast-forward the primary checkout (boop skill §3). Refresh the tracker backup, `bd dolt push`
and push. Delete your simulators. Only step 8 pushes Notion. A step that cannot merge alone pushes its branch and hands off.

# Steps

| n/8 | Step | Depends on | Merges alone |
|---|---|---|---|
| 1 | Rules and star kit | owner OK | Yes, not used yet |
| 2 | Safe finish | 1, clean Owns check | Yes: the R5 fix and a frozen result |
| 3 | Workout, step one | 2 | No: kcal, muscles and the note come in 4 |
| 4 | Workout, step two and note | 3 (same branch) | No: 5 checks and ships it |
| 5 | Workout check and ship | 4 | Yes: **workout part ships** |
| 6 | Meal result and presenter | 1, 5; `.227`, `.239`, `.229` merged | No: there is no sheet yet |
| 7 | Meal sheet and Részletek | 6 (same branch) | No: 8 checks and ships it |
| 8 | Meal check, ship, series end | 7 | Yes: **meal part ships** |

Steps 3–5 share `feat/unnepi-edzes`; steps 6–8 share `feat/unnepi-etkezes`.

## Step 1/8: Rules and star kit

**Owns (all new):** `BoopCore/Train/WorkoutResult.swift`, `BoopCore/Etel/MealResult.swift`,
`BoopDesign/Napkelte/{CeremonyStars,CeremonyClock,CeremonyKit}.swift` (under `ios/BoopKit/Sources/`);
`BoopCoreTests/{WorkoutResultTests,MealResultTests}.swift`, `BoopDesignTests/CeremonyClockTests.swift` (under
`ios/BoopKit/Tests/`). **Spec:** §4.3, §4.4, §5.2, §5.3.

**Produces** (all `public`):
- `WorkoutResult.init(_ session: WorkoutSession)` with `ratio: Double?`, `stars: Double?`, `verdict: String`.
- `WorkoutResult.muscleRows(_ session: WorkoutSession, name: (String) -> String) -> [WorkoutMuscleRow]`, where
  `WorkoutMuscleRow` has `name: String`, `sets: Int`, `level: Double`. It counts logged non-warm-up sets from every
  exercise, skipped ones too. Order: sets descending, then name; at most five; level = sets / top row's sets.
- `MealResult.init(score: Double)` with `points: Int`, `stars: Int`, `verdict: String`.
- `StarFill { outline, half, full }`, `StarFill.of(_ stars: Double, at: Int) -> StarFill`, `starsSpoken(_: Double) -> String`.
- `GoldStar(fill:size:)`, `IgnitingStar(target:size:age:)`, `StarRow(stars:size:)`, `StarSparks(bursts:)`.
- `CeremonyClock`: `workoutTotal = 2.7`, `starsStart = 0.45`, `starsEnd = 1.7`, `verdict = 1.75`, `fiveStarBurst = 1.78`,
  `cards = 2.05`, `record = 2.35`, `mealLanding = 0.5`, `mealTotal = 1.0`, `mealTold = 0.8`; `ease(_:)`,
  `ramp(_:from:length:)`, `workoutLights(_ i: Int, stars: Double) -> Double?`, `mealLights(_ i: Int, stars: Int) -> Double?`.
- `CeremonyCard(gold:)`, `CeremonyStatusVeil(safeTop:)` (modifiers), `CeremonyFooter`, `CeremonyButton(title:hue:chevron:action:)`.

**Port:** `UnnepiStar.swift` in full → `CeremonyStars` (facets, colours, 0.95 s sparks and spring numbers unchanged); `Pass`
→ `CeremonyClock` (`mealLights`: the `lit` formula in `UnnepiMeal.stars`); `UCard`, `UStatusVeil`, `UFooter`,
`UPrimaryButton` → `CeremonyKit`. Edit no existing kit file.

- [ ] Write `WorkoutResultTests`. Helper: `e(_ plan: [(kg: Double?, reps: Int?)], done: [(kg: Double?, reps: Int)], …)`, which
      builds the session through `TodayWorkout`, `log`, `skip`, `addSet` and `dropSet`. Older warm-ups come in through
      `Codable`, because the normal initialiser drops them.

| Test | Session | Expected |
|---|---|---|
| `perfect` | 3 × 80×8, all done | ratio 1, 5, „Hibátlan nap." |
| `halfDone` | 4 × 100×10, two done | 0.5, 2.5, „Elindult." |
| `sharesAreAveraged` | 4 × 100×10; done 100×10, 100×10, 100×5 | (0.75 + 0.625 + 0.625)/3 → 3.5 |
| `bodyweightCanReachFive` | 3 × nil×10, done nil×10 | 1, 5 (no weight share) |
| `mixedPlanWeighsOnlyTheWeightedSlots` | A 1 × 100×10, done 100×10; B 1 × nil×10, done 40×5 | sets 1, reps 0.75, weight 1 → 2.75/3 → 4.5 |
| `missingKgCountsZeroOnlyWithATarget` | 1 × 80×8, done nil×8 | (1+1+0)/3 → 3.5 |
| `aSlotWithoutTargetRepsCountsOnlyAsASet` | 1 × 80×nil, done 80×12 | 1, 5 |
| `zeroKgTargetIsNotAWeightSlot` | 1 × 0×10, done 0×10 | 1, 5 |
| `eachShareIsCapped` | 1 × 80×8, done 120×12 | 1 |
| `skippedIsNeutralWithoutSets` | A perfect, B skipped with 0 sets | 5 |
| `skippedIsNeutralWithSets` | A perfect, B skipped after 1 of 3 | 5 |
| `onlySkippedSetsMeansNoStars` | B skipped after 1 set | nil, nil, „Rögzítve." |
| `nothingLogged` | 0 sets | nil, nil, „Rögzítve." |
| `addedSetRaisesTheTarget` | 2 × 100×10 + `addSet`, two done | 2/3 → 3.5 |
| `droppedSetLowersIt` | 3 × 100×10 − one, two done | 1, 5 |
| `techniqueLegsDoNotCount` | 1 drop-set slot 100×8, done 100×8 + leg 70×6 | 1; volume and reps use only the main part |
| `unstartedTechniqueSlotCounts` | 2 × 100×10, last one a technique set; only the first done | 0.5 → 2.5 |
| `movedSpecialSetUsesItsOwnPlan` | special set done, then a set added and done | target = `plan(at: i)` at each index |
| `oldWarmupIsIgnored` | perfect 2 × 80×8 + one `.warmup` logged **first** | 1; the warm-up moves no slot and adds no set target |
| `aSwapUsesTheCurrentPlan` | after `swap(_:for:)` | targets from the new `planned` |
| `halfStarIsTheFloor` | 1 of 30 × 100×10 | 0.5, „Ez is számít." |
| `verdictLimits` | stars 5 / 4.5 / 4 / 3.5 / 3 / 2.5 / 1.5 / 1 / 0.5 | the §4.3 texts |
| `aReopenedResultIsTheSame` | encode and decode the session | equal result |
| `sameNamedMusclesAreOneRow` | `back` 3 sets, `traps` 2, `chest` 5 („hát", „hát", „mell") | hát 5 / 1.0, mell 5 / 1.0, in that order |
| `muscleRowsKeepTheTopFive` | six names, 6…1 sets; one muscle only from a skipped exercise | first five, skipped sets counted |

- [ ] Run, see them fail, implement, run, commit. To keep slots right with an older warm-up, remove `.warmup` sets on a
      **copy** of the exercise (lower a set `specialAt` by the number of warm-ups before it), then read its `setCount` and
      `plan(at:)`. Only slots in `0..<setCount` count. Stars = `max(0.5, (ratio * 10).rounded() / 2)`.
- [ ] Write `MealResultTests.starsAndVerdicts`: score 0 → 0 points, 1 star; 0.20 → 20, 1; 0.21 → 21, 2; 0.52 → 52, 3;
      0.74 → 74, 4; 0.83 → 83, 5; 1 → 100, 5; each with its §5.2 verdict. Also `roundsFirst`: 0.204 → 20 points, 1 star,
      and 0.206 → 21 points, 2 stars. See them fail, implement, see them pass, commit.
- [ ] Write `CeremonyClockTests`. `lastStarLightsAtTheEnd`: for 4.5 stars, light 0 = 0.45, light 4 = 1.7, strictly
      increasing. `unearnedStarsNeverLight`: 3 stars → indexes 3 and 4 are nil. `oneStar`: 0.5 → index 0 lights at 1.3.
      `mealLights`: 5 stars → 0.15…0.8; 1 star → 0.5. `fills`: 3.5 → full, full, full, half, outline.
      `spoken`: 4.5 → „4 és fél csillag az ötből", 0.5 → „Fél csillag az ötből", 4 → „4 csillag az ötből".
      See them fail, add the kit, see them pass, commit.
- [ ] Compare `GoldStar` (full, half, outline) in an Xcode preview with picture 1. Full gates, merge.

## Step 2/8: Safe finish

**Owns:** `ios/Boop/Edzes/{EdzesStore,EdzesRoom}.swift` (workout covers, finish and note only), `WorkoutPlayer.swift` (the
`.finish` case and the postpone row only), `WorkoutActivityController.swift` (`run` only), new
`ios/Boop/Edzes/WorkoutClosing.swift`; `BoopCore/Train/WorkoutSession.swift` (`postpone` only); tests
`BoopCoreTests/{WorkoutSessionTests,TrainOutboxTests}.swift`, `BoopTests/EdzesStoreTests.swift`, new
`BoopTests/WorkoutClosingTests.swift`. **Branch:** `feat/unnepi-lezaras`. **Spec:** §4.5, §10. The existing ceremony stays.

**Produces:**
- `WorkoutSession.canPostpone(_ id: UUID) -> Bool` (public): another exercise is unfinished. `postpone` changes nothing when
  it is false.
- `EdzesStore.closingSince: Date?`, `beginClosing()` (keeps the first date, needs a session), `isFinishedOnServer(_:) -> Bool`
  (today's `endIfFinishedOnServer` conditions). `endWorkout()` saves `closingSince ?? clock()`, then clears it.
- `WorkoutPhase` at file scope (internal) and `coverClosed(_ cover: WorkoutPhase, now: WorkoutPhase) -> CoverClose`, with
  `CoverClose { ignore, hide, finish }`.
- `@MainActor final class ClosingNotes`: `init(session: WorkoutSession, date: String, send: @escaping (OutboxItem) async -> Void)`,
  `save(_ text: String)`, `saved: String`, `settle() async`, and `static func clean(_ text: String) -> String`.

- [ ] `WorkoutSessionTests`: `postponingTheLastOpenExerciseStaysOnIt` (the R5 setup: `current` stays B, step is not `.finish`,
      order unchanged), also with a technique set running (it stays running);
      `postponeStillWorksWithAnotherOpen`; `everyRouteEndsInFinish`: R1; each R2 ending; R3 with and without a half-done
      final technique set; a set logged through `WorkoutLiveActions.apply` belongs in `WorkoutClosingTests` (R6).
      See the postpone tests fail, implement, see them pass, commit.
- [ ] `EdzesStoreTests`, using its stub transport: `loadLeavesAClosingWorkoutAlone` (after `beginClosing()`, a plan with other
      targets, `lastWeek` and order → the session is unchanged and `energy` arrives); `loadLeavesAServerFinishedWorkoutAlone`
      (no closing date, today's matching completed workout); `loadStillAppliesAPlanWhileTraining`;
      `endingOnServerWaitsForTheCeremony` (`endIfFinishedOnServer()` does nothing while closing);
      `reviewKeepsTheOpeningTime` (opened 10:00, ended 10:07 → `finishedAt` 10:00);
      `theReviewIsTheClosedSession` (equal `WorkoutResult`). `load` skips `apply(plan:)` if `closingSince != nil` **or**
      `isFinishedOnServer(running)`. See them fail, implement, see them pass, commit.
- [ ] `WorkoutClosingTests.lockScreenDoesNothingWhileClosing`: `.logSet` through `run` with a closing live store → the session
      is unchanged. Implement this guard in `run`, commit.
- [ ] `coverClosed` tests: player closed while `.playing` → `.hide`; player closed late while `.ceremony` → `.ignore`;
      ceremony closed while `.ceremony` → `.finish`; ceremony closed while `.hidden` or `.result` → `.ignore`; briefing
      closed while `.playing` → `.ignore`; result closed while `.result` → `.hide`. Use it in all four setters. `onFinish`
      calls `beginClosing()`, sets `.ceremony`, then calls `sendFinish()`, in that order. The `-previewEdzesCeremony` hook
      also calls `beginClosing()` (still sends nothing). Commit.
- [ ] `ClosingNotes` tests: `noteHasNoExercise` (`.workoutNote`, `exerciseId` nil, session ref and group);
      `savesGoOutInOrder` (`send` is slower for the first → „a" then „b"); `emptyClears` (spaces only → `note == nil`,
      `saved == ""`); `worksAfterEndWorkout` (save, `endWorkout()`, `settle()` → sent with the ref);
      `noteIsCutAt1000Units` (1200 letters → 1000 units; 999 letters + one emoji → 999 letters, never half an emoji).
      Saves wait for each other in one task chain, and each gets a new item id.
      `TrainOutboxTests.noteAfterFinishIsSent`: start, finish, flush, then the note → `saveWorkoutNote` gets the same
      workout id; `noteWaitsOffline`: offline, start, finish, note → after the net returns, they arrive in that order.
      In the room, `send` queues, then calls `ritmus.sendNow()`. Step 4 connects the sheet. Commit.
- [ ] Player: the postpone row with `!canPostpone` closes the menu and says „Ez az utolsó hátralévő gyakorlat, nincs mögé mit
      tenni." `case .finish` shows „Minden gyakorlat végére értél." and the existing `primary("Lezárom az edzést")`
      calling `onFinish`. Do not touch the head. Commit.
- [ ] Simulator, real taps: R5 keeps him on the exercise; R1 and R4 reach today's ceremony; a session saved at `.finish` can
      be closed. Update `docs/features/boop-ios.md`; full gates; merge. The phone install waits for step 5.

## Step 3/8: Workout, step one

**Owns:** `ios/Boop/Edzes/WorkoutCeremony.swift` and new `WorkoutCeremonyStage.swift`, `WorkoutCeremonyCards.swift`;
`EdzesRoom.swift` (ceremony and result covers, ceremony preview hook); tests: new `BoopTests/WorkoutCeremonyTests.swift`.
**Branch:** `feat/unnepi-edzes`. **Spec:** §4.1, §4.4, §4.6, §12; pictures 1, 2 and 4.

**Consumes:** step 1 types, `store.closingSince`. **Produces:**
- `WorkoutCeremony(session:hue:energy:closedAt:review:notes:onDone:)`: `closedAt: Date`, `review: Bool`,
  `notes: ClosingNotes?` (nil in review). Steps are `@State details: Bool` in the same cover.
- `WorkoutCeremonyFacts(session:closedAt:review:)`: `result`, `eyebrow`, `subtitle: String?`, `totals`, `records`,
  `heat: [NKBodyHeat]` (raw keys), `muscleRows`. It is built once per cover, never per frame.
- `CeremonyPass` (`@MainActor @Observable`): `init(total: TimeInterval, hapticAt: TimeInterval, still: Bool, silent: Bool)`,
  `settled`, `hapticCount`, `time(at: Date) -> Double`, `begin(at:)`, `skip()`, `reached(_ t: Double)`. Step 7 reuses it.
- `WorkoutRecordRows(records:)`, the **only** view that draws record rows.

**Port** from `UnnepiWorkout.swift`: `UStage` and `UStageView` with `ULand` and `URays` (arc sizes 48/62/86/62/48, angles
−63/−33/0/33/63°, orb 150·k, radius 152·k, star tilt ×0.3, warmth 0.55 + 0.45·ratio or 0.45 without stars, the extra
shower at 1.78 s) → `WorkoutCeremonyStage`. `k` and the taller no-record stage, `page`, `verdict`, the skip overlay →
`WorkoutCeremony`. `URecordCard` (frame and head only; rows → `WorkoutRecordRows`) and `UNumbersCard` →
`WorkoutCeremonyCards`. Change the file's header comment for #153, #154 and #157, and the gold rule.

- [ ] Tests for `WorkoutCeremonyFacts`:
  - `minutesStayFixed` (start 10:00, `closedAt` 11:05 → „Edzés lezárva · 65 perc"; review → „A mai edzésed · 65 perc").
  - `skippedSetsStayInTheOtherSections`: a skipped exercise with one record set → totals, records, heat and muscle rows
    include it; the stars do not.
  - `subtitleWithoutCountedSets`: everything skipped → nil without records, „1 új rekord." with one. Other cases match
    today's text, including its record ending.
  - `noWeightNoKgCell`: bodyweight with sets → two cells; 0 sets → three cells with 0; weighted → three.
  - `numbersAreGrouped`: 12 340 uses the Hungarian group separator; decimal kg uses a comma (`nkKg`).
- [ ] Tests for `CeremonyPass`:
  - `skipSettlesAndPlaysOnce` (then `reached(1.7)` adds no second haptic).
  - `hapticOnTheLastStar` (none at 1.69, one at 1.7, no second one at the end).
  - `reduceMotionStartsSettled` (one haptic on begin); `silentNeverPlays` (review, no stars).
  - `settlesAndStopsAtTheEnd`; `goingBackDoesNotReplay` (a second `begin` changes nothing).
- [ ] See them fail, implement, see them pass, commit. `silent` covers review and a result without stars. The pass begins when
      the page appears, and the skip layer exists from its first frame. Text, cards and the footer do not depend on the
      frame time: each uses the ported opacity and offset. Only the stage, count-up numbers and arriving parts sit inside
      a `TimelineView(.animation(paused: pass.settled))`.
- [ ] Record rows: use `.235`'s if merged, otherwise today's. At accessibility sizes the value goes below the name.
- [ ] VoiceOver: one element for the stars, focused first (the verdict if there are none). Every value reads its final number
      during the pass. The skip layer is hidden from VoiceOver, so buttons must still work without skipping.
- [ ] DEBUG flags in the existing preview hook, invented data only: `-previewCeremonyState eros|rendben|testsuly|ures|kihagyott|visszanezes`
      (4.5 stars and two records; 3 and none; bodyweight 5; no sets; only skipped sets; review), `-previewCeremonyAt <seconds>`,
      `-previewCeremonySlow <n>`, `-previewCeremonyStep 2`, `-previewCeremonyLateKcal <seconds>` (used in step 4). Compare
      the first three stills and the no-set state with pictures 1 and 2. Push the branch and hand off; **do not merge**.

## Step 4/8: Workout, step two and the note

**Owns:** step 3's files on the same branch, plus new `ios/Boop/Edzes/WorkoutCeremonyDetails.swift`,
`ClosingNoteSheet.swift` and `BoopTests/WorkoutCeremonyPageTests.swift`. **Spec:** §4.2, §4.5; picture 2.

**Consumes:** `WorkoutCeremonyFacts`, `CeremonyPass`, `ClosingNotes`. **Produces:**
`WorkoutCeremonyDetails(facts:energy:notes:review:safeTop:onNote:onBack:onDone:)` and
`ClosingNoteSheet(initial: String, onSave: (String) -> Void)`.

**Port** from `UnnepiWorkout.swift`: `UnnepiDetails` with `recap` (stars 30 pt), `kcalCard` (40 pt; number and unit stack
at accessibility sizes), `muscleCard` and `noteRow`, the spring step change (opacity only with Reduce Motion), and the
sheet's layout only.

- [ ] Hosting tests (pattern: `BoopTests/RecipeDetailPageTests.swift`; the ceremony in a real full-screen cover):
  - `closingTheNoteKeepsTheCeremony`: open the note sheet, dismiss it through UIKit, and close it with „Mentem" →
    the same cover is still up, `onDone` count is 0.
  - `unsavedNoteIsDropped`; `savedNoteIsOnTheRowAndCanBeChanged` („a" → „b" → empty).
  - `reviewHasNoNote`: the details have no note row, and the way out says „Vissza".
  - `systemDismissFinishesOnce`: dismissing the ceremony itself gives exactly one finish.
- [ ] See them fail, implement, see them pass, commit. The ceremony presents the sheet with its **own** flag; the sheet
      closes by setting that flag and never calls a `dismiss` passed from the ceremony. While typing, the limit uses
      `ClosingNotes.clean`. The room keeps one `ClosingNotes` per session, created at `beginClosing()`.
- [ ] Section order: recap, kcal, muscles (map from `heat`, rows from `muscleRows`), note, small print (only with stars).
      An empty section is left out. Late kcal fades in over 0.6 s (no animation with Reduce Motion) and its value never
      breaks onto two lines. „Vissza az értékeléshez" shows step one settled, with no haptic.
- [ ] VoiceOver: each muscle row, kcal and the note row is one element; opening step two focuses its recap.
- [ ] Parity with the old `WorkoutCeremony`: eyebrow and minutes, verdict, subtitle, three counters (minus the approved kg
      case), kcal and both source labels, record count/name/value/„előtte", body map, five muscle rows with bars, note,
      way out, and review mode. Keep the `cer.note` and `cer.done` frame probes. Put the ticked list in bd. Push, hand off.

## Step 5/8: Workout check and ship

**Owns:** step 3–4 files for fixes; `ios/README.md` (flags; **wait for `.227` or agree with its session first, otherwise
record the flags in the bd note and add them in step 8**), `docs/features/{boop-ios,README}.md`, the milestone entry,
`docs/boop-handbook/` (the workout page, `_jegyek`, `_kiadasok`), `docs/CODEMAP.md`. Put each result in the bd notes.

**Simulator, real taps:**
- [ ] R1–R7 from the table: R1 **with the three questions**, every R2 ending, R3 both ways, R4 with sets left and none left,
      R5, R6, R7 online and offline. For each route: the page appeared, one finish was queued, and no set went missing.
      R8: no ceremony.
- [ ] All states: 4.5 stars with two records, 3 without records, bodyweight 5 (extra shower), no sets, only skipped sets,
      review. Both steps, **each at normal and the largest text**, on the Pro Max and the SE, top and scrolled: text
      stays readable (`.243`, closing page half), kcal does not break, stars are not cut, all buttons can be reached.
      Compare with pictures 1, 2 and 4.
- [ ] Skip **at normal speed** with a tap in the first 0.3 s while the cover slides in, at 1 s and at 2.6 s where
      „Részletek" will be: at 1 s and 2.6 s it only settles. Record what the very early tap does.
- [ ] **System** Reduce Motion on (not a switch in our code): final state, one haptic path, calm step change.
      Back and review do not replay, and the clock stops when settled (checked with Instruments or a temporary log).
- [ ] Note by hand: save, change, clear, swipe away, close the ceremony right after saving. Online and offline
      (`-previewOffline YES`); the queued item is there and the ceremony stays up after the sheet closes.
- [ ] Late kcal by eye, on step two, and arriving while he is on step one. Stars and records stay exactly the same. Then the
      same with no net and no kcal. VoiceOver audit in Accessibility Inspector on both steps.

**Review and ship:**
- [ ] Full KIT and APP. Fresh-context review on the most capable model (whole branch against the spec and this plan). Fix
      Critical and Important findings with a failing test first; file the minors under the epic. Docs and handbook, gates.
- [ ] Merge; look at main's CI. No deploy needed: `git diff --stat <merge>^1 <merge> -- backend api` is empty.
- [ ] Ask the parallel sessions whether the phone is free, announce the install, then run `ios/scripts/install-on-phone.sh`.

**Phone, with the owner (R1 in a real workout):**
- [ ] Page after the last set and questions; success haptic **once** on the last star and once when skipped;
      early and later normal-speed taps (**the spike's unexplained miss**); smooth by eye, plus an Instruments hitch
      check on the pass in a Release build.
- [ ] VoiceOver spoken walk (focus on the stars, final values, every button without skipping), system Reduce Motion, the
      note sheet, late kcal, the review with the same stars, large text. Record the result without personal values.
- [ ] If an early tap is lost, find out whether the page received it. If it did not, report that and file a ticket;
      do not call it iOS behaviour without proof. Add the `_kiadasok` row and update `.243` (the rest clock half stays open).

## Step 6/8: Meal result and presenter

**Start only when `.227`, `.239` and `.229` are merged and nobody owns these files.** Find the anchors below again by name.
If `MealDetailPage` can no longer open with a meal and its own store, or if edit or delete cannot work there, stop: the spec
goes back to the owner.

**Owns:** `ios/Boop/Etel/{Composer,EtelRoom,RecipeDetail}.swift` (save, log and their hosts only),
`ios/Boop/Shell/ShellView.swift` (meal composer host only), new `ios/Boop/Etel/MealMoment.swift`; tests
`BoopTests/{MealComposerTests,MealComposerDrinkTests,MealComposerEditTests,EtelStoreTests,EtelRoomReloadTests,RecipeDetailPageTests}.swift`
and new `BoopTests/MealMomentTests.swift`. Add other callers the compiler finds (today `MealDetailPage` and any test
host) to the Owns list before editing them. **Branch:** `feat/unnepi-etkezes`. **Spec:** §5.1, §5.4, §10.

**Produces:**
- `struct MealMoment: Identifiable, Equatable { let meal: BoopCore.Meal; let quiet: [String] }`, `id = meal.id`.
- `enum MealSaved: Equatable { case moment(MealMoment, toast: String), toast(String) }`. Every moment also carries today's
  full toast, in case the sheet cannot open. `MealSaved.of(_ meal:toast:quiet:) -> MealSaved`: not a drink and
  `meal.score != nil` → moment, otherwise toast.
- `SaveOutcome { saved(MealSaved), failed(String) }`. `logRecipe(_:clientRef:) -> SaveOutcome`,
  `saveCard(_:box:) -> SaveOutcome`. `MealComposerSheet`'s `onDone` takes `MealSaved?`. Corrections always return `.toast`.
- `struct MealMomentGate` (pure): `surface: Surface { clear, open, closing }`, `mutating arrive(_:) -> MealMomentAction`,
  `mutating surfaceClosed() -> MealMomentAction`; `MealMomentAction { none, present(MealMoment), toast(String) }`. `.clear`
  presents, `.closing` waits for `surfaceClosed()`, `.open` gives a toast (he has moved on). Plain toasts always pass through.
- `View.mealMoment(_ model: MealMomentModel)`: the single presenter used by the shell, the Étel room and the recipe page.
  `MealMomentModel` (`@MainActor @Observable`) wraps the gate and the toast callback. Its body is connected in step 7.

- [ ] `MealMomentTests`:
  - `scoreDecides` (0 and 0.83 → moment, nil → toast), `drinkIsAToast` (even with a score).
  - `waitsForTheComposerToGo`: `.closing` + arrive → none; `surfaceClosed()` → present once, the next one → none.
  - `lateSaveIsAToast`: the composer was swiped away before the save answer, and something else is `.open` → toast;
    the next `surfaceClosed()` → none. If he is back on a clear page but swiped the composer away, it is also a toast:
    the host ignores an answer whose `MealStart.id` is no longer open and sends its toast.
  - `anotherPageOpened`: `.open` + arrive → toast.
- [ ] Save tests, one for each row of §5.1. All check the meal's id, the full toast and the quiet lines:
  - composer new meal (from „+", Ma or Étel) and parked draft confirmed later → moment;
  - no score, drink and correction → toast; offline and refused → `.failed` with today's exact text;
  - ready card: scored → moment, no score → toast, and an earlier day's card keeps that meal's `mealDate`;
  - one-tap recipe from the list path and from the recipe page → moment; its failures keep today's text;
  - photo not uploaded → „a fotó még a telefonon vár" is a quiet line; save-and-log → „<recept> elmentve" is a quiet line.
    If logging fails, today's combined toast appears, with no sheet;
  - a background send of a queued capture never calls the presenter.
- [ ] See them fail, change the result types and every caller, see them pass, commit.
- [ ] Hosts: each owns one `MealMomentModel`. The composer hosts set `.closing` before clearing the sheet and call
      `surfaceClosed()` in `onDismiss`. Save-and-log does this with its recipe sheet (its log may finish before or after the
      sheet is gone). **The recipe page presents over itself**, because a cover hides the room's sheet. A host that has
      disappeared opens nothing. Keep `.239`'s reload and its tests. Commit, push, hand off; **do not merge**.

## Step 7/8: Meal sheet and Részletek

**Owns:** new `ios/Boop/Etel/{MealMomentSheet,MealMomentDetail}.swift`, `MealMoment.swift`, the delete/undo part of
`EtelRoom.swift` (only to share it), `ios/Boop/Connect/PreviewTransport.swift` (invented score cases, if needed); tests
`MealMomentTests.swift`, `EtelStoreDeleteTests.swift` and new `BoopTests/MealMomentPageTests.swift`.
**Spec:** §5.2–5.4; pictures 3 and 4.

**Consumes:** `MealResult`, `CeremonyPass`, the kit, `MealMoment`. **Produces:** `MealMomentSheet(moment:onDetails:)` and
`MealMomentDetail(meal:onToast:onClose:)`, which owns its `EtelStore`; `MealUndo` (`@MainActor @Observable`), with the
room's existing deferred delete, undo toast, background commit and failure text. Both the room and the new detail use it.

**Port** from `UnnepiMeal.swift`: the whole sheet, `USheetGround` and the detents (content + footer height, `.large` at
accessibility sizes); ring 148 pt with the same green gradient; stars 36 pt; number 54 pt; values in four columns, two
from `.xxLarge` up.

- [ ] `MealMomentPageTests`, hosted:
  - `theSheetOpensOnlyAfterTheComposerIsGone` (shell and room), and `theRecipePagePresentsItsOwnSheet` over a full-screen
    cover: never an overlay inside a sheet (#143).
  - `detailsOpenAfterTheSheetOnTheSavedMeal`: the first frame shows this meal before any load answers; closing returns to
    the host.
  - `detailsLoadTheMealsOwnDay`: noon on `meal.mealDate` is passed to `load(now:)`, including yesterday's card.
  - `swipeAndBackDoTheSame`; `detailsOnlyOpenFromItsButton`.
  - `editUpdatesTheDetail` and refreshes the host; a correction opens no new moment.
- [ ] Delete tests: `deleteWithUndo` from the new detail, undo, commit in the background, and the server refusing.
      `deleteWaitsForTheDay`: tapping Törlés before the load answers waits for the load, then removes the meal; if the load
      fails, it says „Most nem tudom törölni — próbáld újra." and the meal stays. Existing room tests stay green.
- [ ] See them fail, implement, see them pass, commit. The pass begins 0.5 s after the sheet appears, and a tap during the
      landing also settles it. Reduce Motion: final state and one light haptic. The haptic comes at `mealTold` (0.8 s),
      also once on skip. The „Részletek" target is kept until `onDismiss`, then the shared presenter opens the cover.
      The toast and `MealUndo` sit on the host, because the detail is already gone after a delete.
- [ ] VoiceOver: stars focused first; ring „83 pont a százból, Boop értékelése"; every value is one element; quiet lines are
      read. At the largest text the content scrolls and both buttons stay reachable.
- [ ] DEBUG flag `-previewMealMoment ot|ketto|foto` (5 stars, 2 stars, photo waiting), opened through the **shared
      presenter**. Compare with pictures 3 and 4. Push the branch and hand off.

## Step 8/8: Meal check, ship and series end

**Owns:** steps 6–7 files for fixes; `ios/README.md` (meal flags, and any left over from step 5), the Étel and feature docs,
milestone entry, handbook (Étel page, `_jegyek`, `_kiadasok`, `_dontesek` if needed), `docs/CODEMAP.md`, `_notion-state.json`.

**Simulator, real taps:**
- [ ] Every row of §5.1, with each entrance: composer from „+" on Ma and outside Étel, from Ma and from Étel; ready card
      (today and earlier); recipe from the list and from its page; save-and-log; parked draft; drink; no score; correction;
      offline; failed; composer swiped away mid-save; no sheet during background sync.
- [ ] 5 stars, 2 stars, photo waiting, both quiet lines, **each at normal and largest text**, on the Pro Max and the SE,
      also a long name. Normal-speed taps during landing and the pass; swipe-down; **Reduce Motion on the meal** (system
      setting); the clock stops.
- [ ] „Részletek" from every host and from an earlier day: immediate page, loading parts, back, edit, delete, undo.
      Check `.227`'s tappable parts and `.229`'s look again, and that a meal from „+" appears on Étel (`.239`).

**Review, ship and series end:**
- [ ] Full KIT and APP; fresh-context review on the most capable model, as in step 5; docs, handbook, gates; merge; look at
      main's CI; phone free, install announced, install.
- [ ] Phone, with the owner, on a real meal: light haptic once (also on skip), landing and early taps, smooth by eye and a
      hitch check in Release, VoiceOver walk, Reduce Motion, swipe, „Részletek" with edit and delete (undo it), large text.
      Record no personal values.
- [ ] Add `_kiadasok` and check the waiting sources: the `.240` and `.246` tickets and decisions
      `d-2026-11-30-unnepi-{csillagok,arany-iv,kinezet}`. One Notion sync with the `boop-notion-sync` agent (`check` exits
      0), commit `_notion-state.json`, push, `unlock`. Close `.240` and its children only after every item below is ticked.
      Report in Hungarian with the záró blokk.

# *Kész, ha…* (also the ticket's acceptance)

**A. Look and behaviour**
- [ ] A1 Spike approved (#157) ✔; every §8 state is built as approved. *Pictures next to 1–4 (steps 5, 8).*
- [ ] A2 Star, verdict and meal star rules, including every §11 case. *`WorkoutResultTests`, `MealResultTests`.*
- [ ] A3 R1–R7 reach the page, R5 stays on the exercise, R8 has no ceremony. *Tests + real taps per route (step 5).*
- [ ] A4 Every §5.1 row and entrance behaves as listed. *Tests + real taps (step 8).*
- [ ] A5 No replay, tap to skip at normal speed, system Reduce Motion on both pages, and the clock stops. *Tests + notes.*
- [ ] A6 The result does not change after a refresh, a relaunch or a Lock Screen tap; review shows the same stars and
      minutes. *Step 2 tests + the late-kcal check.*
- [ ] A7 Note saved, changed and cleared, online and offline; closing its sheet keeps the ceremony. *Tests + by hand.*
- [ ] A8 Meal „Részletek" opens the saved meal at once on its own day from every host; edit, delete and undo work. *Tests + taps.*
- [ ] A9 Empty, loading, error and offline: no sets, only skipped sets, no kcal, late kcal, no score, failed save. *Notes.*
- [ ] A10 No emoji or „Mezo" in any string; gold only on stars and records; Hungarian numbers. *Search + pictures.*

**B. Accessibility and performance**
- [ ] B1 **Every state at the largest text**, on the SE and the Pro Max; readable when scrolled (`.243`, closing page half).
- [ ] B2 VoiceOver: labels on every touched control, star focus, final values, no skip needed. *Audit + phone.*
- [ ] B3 Haptics on the phone: workout success once, meal light once, also on skip; none without stars or in review.
- [ ] B4 Phone: the passes look smooth, a Release hitch check is clean, early taps are retested and recorded.
- [ ] B5 Content appears at once, late data fades in, and nothing new runs at app launch. *Diff + phone.*

**C. Parity and neighbours**
- [ ] C1 Every field and control of the old ceremony and today's meal saves is still there, apart from the spec and the
      four owner-approved points. *Ticked parity list.*
- [ ] C2 `.235`'s rows are unchanged; `.227`, `.229` and `.239` still work after our merge. *Pictures, their tests.*
- [ ] C3 The muscle-row choice is built as the owner decided. *Test.*
- [ ] C4 No backend, API or database change and nothing from the spike. *Empty diff; `git grep -iE 'unnepispike|uspike' -- ios` is empty.*

**D. Gates, docs and shipping**
- [ ] D1 BoopKit and Boop `xcodebuild test` green from the final commit, on an own simulator. *Counts.* Backend tests and
      `ArchitectureTest` are not needed while C4 is empty.
- [ ] D2 Codemap regenerated after the merge; doc lint 0 errors, 0 stale; no conflict markers; unique decision numbers.
- [ ] D3 Fresh review at steps 5 and 8: Critical and Important fixed, minors filed.
- [ ] D4 `boop-ios.md`, Étel docs, feature-index row, milestone entries, handbook pages and README flags.
- [ ] D5 Both parts merged, main's CI looked at, installed, and **a real workout and a real meal checked on the phone**. No
      server deploy or production data check is needed while C4 is empty.
- [ ] D6 Tracker backup, one Notion sync at the end (`check` 0, unlocked), Hungarian report, záró blokk.

# Where each unchecked point of spec §12 goes

| Not checked on the spike | Where |
|---|---|
| Haptics · real phone and frame rate | Phone checks in steps 5 and 8 (logic: `CeremonyPass` tests) |
| VoiceOver | Steps 3, 4 and 7; audit and phone walk in steps 5 and 8 |
| System Reduce Motion · on the meal | Step 5 · step 8 |
| Every state at the largest text | Steps 5 and 8 |
| Note sheet · late kcal by eye | Step 4 tests; step 5 by hand and phone |
| Meal „Részletek" · swipe-down | Step 7 tests; step 8 by hand and phone |
| Two taps that did not skip | Steps 5 and 8, simulator and phone; cause still unknown |
| Last-set finish route | Step 2 tests; R1 in step 5, simulator and phone |

# Noticed, not in scope

`TrainClient.workoutId(for:)` falls back to today's open or finished workout if this run does not know the ref. A
queued workout note sent after a restart, **on another day**, might reach another workout. That follows from the code and
was not reproduced; other queued workout writes use the same lookup. Step 2 does not change it. File a ticket in step 2
if a failing test confirms it.
