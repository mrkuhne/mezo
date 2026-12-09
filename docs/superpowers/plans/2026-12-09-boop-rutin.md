# Boop Rutin Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, per CLAUDE.md; one final most-capable review). Steps use checkbox (`- [ ]`) syntax. One session, slices merged one by one behind `rutinEnabled`.

**Goal:** One guided 20-step wizard builds a „Rutin” (the season renamed: one goal, one mezociklus, 4–8 weeks) and on approve calibrates the whole app — energy, week, block, meals, food rules, supplements, weekly menu, sleep — and every competing setting elsewhere is removed.

**Architecture:** The season stays the server-side owner; its draft grows the Rutin fields and one transactional approve writes every consumer through in-process ports. The app keeps a versioned local draft, previews each step through the server, embeds the real new-block and block-builder models as wizard steps, and reads the result on a Ma card and a Rutin page. Everything ships dark behind one phone switch that flips in the last slice.

**Tech Stack:** Spring Boot 3 / Java 21, Liquibase, OpenAPI contract-first, Testcontainers + ArchUnit; SwiftUI (iOS 27), BoopKit (BoopCore, BoopDesign Világos kit), XCTest with `StubTransport`.

**Spec:** `docs/superpowers/specs/2026-12-09-boop-rutin-design.md` (owner OK 2026-12-09; **§5a is the approved flow**, §5b the checked reference values). Executable look: branch `spike/boop-rutin`, `ios/Boop/RutinDemo/` (throwaway — port screens from it, never merge it).

## Global Constraints

- Visible word is **Rutin** everywhere (app, server Hungarian bundles, AI context `[Rutin]`); wire and code identifiers keep `season`. Never emoji, never „Mezo”, no SF Symbols except chevrons/arrows; switches are the drawn `VKSwitch`, never the system toggle inside a scrolling step.
- Rutin length **4–8 weeks**, set only at step 2; the block's weeks always equal it; one Rutin = one block; a block starts only through a Rutin (`SEASON_REQUIRED` stays).
- Goals: `cut` 0,25 / 0,5 / 0,75 · `maintain` · `lean_bulk` 0,1 / 0,15 / 0,25 (cap 0,25) · `bulk` 0,25 / 0,4 / 0,5 (% body weight per week).
- NEAT: level factors 1.20 / 1.35 / 1.50; with steps, interpolate ≤ 4 000 → 1.20, 8 000 → 1.35, ≥ 12 000 → 1.50, bounded to the chosen level ± one step; anchors in `application.yml`.
- Nutrition mode: `even` · `by_day` (default) · `strong_cycle`; the weekly kcal total is identical in all three; protein never moves; floors fat 0,6 g/kg, carbs 1 g/kg; never revive `dayTypeShiftKcal`.
- Supplements offered by Boop: creatine (default 5 g/day, per-dose cap 5 g), vitamin D, omega-3, caffeine (off by default, per-dose cap 200 mg, day cap 400 mg) — values and sources exactly as spec §5b. A daily amount above the cap is split into equal doses pinned to meal slots.
- Goals and limits: only lines with an EFSA / WHO reference (spec §5b), by sex and age, each showing its source; user override per line.
- Approve is **one call, one transaction**; a failure writes nothing. PUT profile is a full replace — always merge the last read.
- Health values never in `@SceneStorage`, docs, commits, tracker or Notion; examples are invented.
- Every new screen: Dynamic Type at the largest sizes, VoiceOver labels, smallest iPhone width, Reduce Motion (no motion, same content), empty / loading / error / offline states, dark and light.
- Backend: contract first (`api/feature/**`), Liquibase under `1.1.0/`, `ResetDatabase` + populator for new tables, ArchUnit layers, suite with `-Dmezo.test.use-testcontainers=true`.

## Review Focus

1. Approve fails halfway (e.g. block start conflict) → nothing is written, the phone keeps the draft and says „Nem sikerült elmenteni, semmi nem változott.” (IT in Task 4).
2. Closing the app mid-wizard, or a draft from an older app version → resume at the same step, or drop the unreadable draft and restart prefilled (tests in Task 7).
3. A planned Rutin whose start day arrives while another block is running → the old block is archived and the Rutin's block starts once, also when two reads race (IT in Task 3).
4. `strong_cycle` on a week with no rest day, or carbs already at the floor → totals still equal `even`, no negative macro (unit tests in Task 5).
5. Health gives no sex / birth date / steps, or the tier/programme request finds nothing that fits → manual entry without an error; the „nem fér bele” fixes are offered inside the wizard step (tests in Tasks 7 and 9).

---

## Slice R-S1 — Server: the Rutin model

### Task 1: Contract + schema
**Files:** Modify `api/feature/season/season.yml` (`SeasonDraft`, `SeasonNumbers`, new `POST /api/seasons/draft/approve` and `POST /api/seasons/{id}/approve`), `api/openapi.yml`, `api/generate/merge.yml`; Create `backend/src/main/resources/db/changelog/1.1.0/2026-12-09-rutin.yml` (+ master include); Modify `ResetDatabase.java`.
**Produces:** `SeasonDraft` fields `goalKind (cut|maintain|lean_bulk|bulk)`, `activity {level, stepsPerDay?}`, `training {sessionsPerWeek, minutes}`, sport slot `intensity (easy|moderate|hard|unknown)` + `kind (training|match)` + `minutes`, gym slot `daypart (morning|afternoon|evening)`, `meals {count, windows[]}`, `nutritionMode (even|by_day|strong_cycle)`, `sleep {minutes?, anchor (wake|bed), anchorTime}`, `block {templateId}`, `profile {…}`, `foodRules {sensitivities[], goalOverrides[], supplements[{code, dailyAmount, unit, perDoseCap, on}]}`, `allowedRecipeIds[]`. Columns on `season`: `goal_kind`, `nutrition_mode`, `steps_per_day`, `sleep_minutes_override`; `weeks` check relaxed to 4–24 → allows 4–8 for new rows.
- [ ] Write the contract and changelog; regenerate; `./mvnw -q compile`.
- [ ] Commit `feat(api): Rutin draft contract and schema (mezo-r36n9.317)`.

### Task 2: Energy + goal rules
**Files:** Modify `TdeeBootstrapService`, `SeasonDraftMath`, `FirstSeasonAssembler`, `SeasonPreviewService`, `application.yml`; Tests alongside.
**Produces:** `NeatFactor.of(level, stepsPerDay?) -> double`; `GoalKind.rateCap()`; preview returns per-day `kcal/protein/carbs/fat/dayType` for the draft's slots.
- [ ] Tests first: `neat_interpolates_between_anchors` (6 000 steps, MIXED → 1.275), `neat_is_bounded_by_level` (20 000 steps, DESK → 1.35), `no_steps_keeps_level_factor`, `lean_bulk_over_cap_is_refused` (0,4 → verdict over cap), `weeks_clamped_4_to_8_for_rutin`.
- [ ] Implement; run focused tests + `ArchitectureTest`; commit.

### Task 3: Planned → active on the start day, with its block
**Files:** Modify `SeasonService` (+ a `PlannedSeasonStarter` next to `PlannedBlockStarter`), `SeasonGateAdapter`.
**Produces:** `PlannedSeasonStarter.startDue(userId, today)` — idempotent; activates the planned season, archives any current block through the normal close path, starts the season's template block on the season's start day.
- [ ] ITs first: `planned_rutin_starts_on_its_day_with_block`, `running_block_is_archived_then_replaced`, `second_call_same_day_changes_nothing`, `closing_the_rutin_closes_its_block`.
- [ ] Implement (lazy on read from the day-plan / Ma endpoints and in the daily job); commit.

### Task 4: One-call approve
**Files:** Create `SeasonApproveService` + ports in `feature/season/port/` (`ProfilePort`, `FuelSettingsPort`, `SensitivityPort`, `KajaGoalPort`, `SupplementPort`, `AllowedRecipePort`, `SleepGoalPort`, `BlockPort`, `MenuPort`) with adapters in the owning features; controller methods for the two approve operations.
**Consumes:** Task 1 contract, Task 3 starter. **Produces:** `approve(userId, SeasonDraft, fingerprint?) -> SeasonView`, `@Transactional`; start today → active now, start in the future → planned.
- [ ] ITs first: `approve_writes_everything` (profile, season + goal, slots, block attached, meals per day, sensitivities, goal overrides, supplements with doses, allowed recipes, nutrition mode, sleep), `approve_rolls_back_when_block_template_is_missing` (nothing changed in any table), `stale_fingerprint_is_409_SEASON_PREVIEW_STALE`, `modify_running_rutin_keeps_start_and_never_restarts_block`, `profile_merge_keeps_unsent_fields`.
- [ ] Implement; `ArchitectureTest`; commit `feat(season): one-call Rutin approve (mezo-r36n9.317)`.

### Task 5: Day-type nutrition + rename
**Files:** Create `NutritionModeRule` after `DayTargetProjector`; Modify the Hungarian message bundles and AI context builders (`Évad` → `Rutin`).
**Produces:** `NutritionModeRule.apply(mode, weekTargets, weightKg) -> weekTargets`.
- [ ] Tests first: `even_gives_weekly_average_each_day`, `by_day_is_identity`, `strong_cycle_moves_carbs_to_fat_on_rest_days_only`, `weekly_kcal_equal_in_all_modes`, `floors_hold_and_no_negative_macro`, `week_without_rest_day_equals_by_day`.
- [ ] Implement; wire into day targets read by Kaja goals, day plan and menu; grep the bundles for „vad” and fix; commit.

## Slice R-S2 — Server: food

### Task 6: Meals, rules, supplements, menu, pantry drafts
**Files:** Modify `KajaGoalService` (creatine goal = the Rutin's daily amount; reference lines carry `source`), supplement feature (`dailyAmount`, `perDoseCap`, doses pinned to slots), `MenuPlanner` / `MenuJob` (allowed recipes + windows + mode targets from the Rutin; empty slot allowed), Receptműhely prompt (picked pantry items + restrictions); contract files of those features.
**Produces:** `SupplementDosing.split(dailyAmount, perDoseCap, slots) -> [Dose{amount, slot}]`; `GET /api/fuel/menu/week` returns per-day `kcal`, `target`, macros and per-meal kcal/macros; `POST /api/recipe/workshop/turn` accepts `pantryItemIds[]`.
- [ ] Tests first: `20g_creatine_is_four_5g_doses`, `5g_is_one_dose`, `more_doses_than_meals_reuses_slots_evenly`, `caffeine_over_400_is_refused`, `kaja_creatine_goal_follows_rutin`, `menu_uses_only_allowed_recipes`, `slot_without_recipe_stays_empty`, `reference_values_match_spec_5b` (table-driven, by sex and age).
- [ ] Implement; focused ITs + `ArchitectureTest`; `node scripts/gen-codemap.mjs`; commit. **Merge R-S1+R-S2 to main, deploy, check `deploy` green and the pod tag.**

## Slice R-S3 — App: wizard core

### Task 7: Client, draft, flow model
**Files:** Create `ios/BoopKit/Sources/BoopCore/Rutin/{RutinWire,RutinClient,RutinDraft,RutinDraftStore,RutinFlow,WeekWarnings,MealVerdict}.swift` + tests; sync `BoopAPI/openapi.yaml` only if the generator filter needs it (hand-written lenient client over `RawJSONClient` preferred).
**Produces:** `RutinDraft` (Codable, `version = 1`, every wizard field + `step`), `RutinDraftStore.load()/save()/clear()` (per-user folder), `RutinStep` enum in the §5a order with `number` (1…20), `RutinClient.preview(draft)`, `.approve(draft, fingerprint)`, `WeekWarnings.check(gym:sport:bedtime) -> [Warning]`, `MealVerdict.rate(meals:wake:bed:sessions) -> (level, reason, best)`.
- [ ] Tests first: draft round-trip; older `version` → dropped; resume step; warnings (two hard sessions < 24 h, 3 days in a row, > 3 idle days, session < 3 h before bed, double day); verdict thresholds from spec §5.7; preview/approve request bodies against fixtures; 409 stale → one re-preview; approve failure keeps the draft.
- [ ] Implement; `xcodebuild test` (BoopKit); commit.

### Task 8: Wizard frame + steps 1–6, 12, 19, 20, interstitials, loader, finale
**Files:** Create `ios/Boop/Rutin/{RutinWizard,RutinStepFrame,RutinMotion,RutinBlocks}.swift` and `Steps/{Rolad,Cel,Eletmod,Edzes,Sport,Het,Eloszlas,Alvas,Jovahagyas,Koztes,Epitem}.swift`; `ios/BoopKit/Sources/BoopDesign/Vilagos/VKSwitch.swift`; HealthKit read types `biologicalSex`, `dateOfBirth`, `height`, step count 30-day average.
- [ ] Port each screen from the spike onto `RutinDraft` + `RutinClient.preview` (numbers come from the server preview, not the spike's local maths); „Hogyan számoltam?” sheet; close → „Félbehagyod? Ott folytatod, ahol abbahagytad.”
- [ ] States per step: loading (skeleton numbers), offline („Ehhez internet kell”, button disabled), error line with retry. Reduce Motion path. `-previewRutin` DEBUG fixtures.
- [ ] Build green; simulator walk of the nine steps, dark and light; commit.

## Slice R-S4 — App: block + food steps

### Task 9: Mezociklus steps 7–11
**Files:** Modify `BoopCore/Train/NewBlockModel.swift` (template-only path), `ios/Boop/EdzesTerv/BlockBuilderPage.swift` (proper `WizardChrome`: header, no tabs, „Tovább”, `lockedWeeks`, per-muscle table hidden on the edzésmód step); Create `ios/Boop/Rutin/Steps/{Hangsulyok,Program}.swift`.
**Produces:** `NewBlockModel.createTemplate(_ candidate) async -> String?` (generate → createTemplate, no start; sets `phase = .created`), `NewBlockModel(…, lockedWeeks: Int)`; `RutinDraft.block.templateId`.
- [ ] Tests first (`StubTransport`): `createTemplate_never_calls_start`, `weeks_follow_rutin`, `tier_change_refreshes_candidates`, `nothing_fits_offers_fixes`, `changing_days_or_minutes_after_step_9_invalidates_template` (wizard returns to step 8 with a line saying why).
- [ ] Order: edzésmód (style, techniques — stored in the draft, applied to the template on creation) → tiers → programme (pick → template) → Napok → Izmok on `BlockBuilderModel(template)`. All visible „évad” in these views → „Rutin”.
- [ ] Simulator walk: pick tiers, pick a programme, swap one exercise, see it in Izmok; commit.

### Task 10: Food steps 13–18
**Files:** Create `ios/Boop/Rutin/Steps/{Etkezesek,CelokKorlatok,Kiegeszitok,Receptek,Kamra,Menu}.swift`; reuse `FoodClient` for recipes, pantry, sensitivity, workshop.
- [ ] Port from the spike on real data: meal verdict; goals with source badge, stepper, „vissza az ajánlottra”; supplements with dose split from `SupplementDosing` (server preview) and own supplements marked as his; recipe grid + filter + generate; pantry chips → drafts for review (*Elmentem* / *Másikat* / *Elvetem*); menu with day kcal vs target, macro bars, per-meal macros, *Csere*.
- [ ] Empty states: no recipes („Még nincs recepted — írjak párat?”), empty pantry, menu slot „Ide nincs még recept”. Commit.

## Slice R-S5 — App: surfaces and removals

### Task 11: Ma card, Rutin page, removals, onboarding, rename
**Files:** Create `ios/Boop/Rutin/{RutinCard,RutinPage}.swift`; Modify `ios/Boop/Ma/MaPage.swift`, `ios/Boop/Shell/{HiddenAreas,VilagosShell}.swift`, `ios/Boop/Testadatok/*` (goal + sleep read-only „A Rutinban módosítod”, old wizard removed), `ios/Boop/EdzesTerv/{MezoHomePage,EdzesRoom,KovetkezikCard}.swift` (Új blokk, Indítás, Újraindítás, Lezárás, Éves terv hidden; Szünet / Folytatás and editing stay), Kaja goals (edit → Rutin step 14), Étel settings (meals per day → Rutin), onboarding (profile → Health → Rutin wizard, leavable).
- [ ] Card states: none · half-done „Folytasd (n / 20)” · planned „Hétfőn indul” · active „3. hét / 8” · ended. Page: week ring, goal course, this week, block, food, sleep, *Módosítás* (wizard prefilled, opens on step 20), *Rutin lezárása* (confirm; closes the block).
- [ ] Everything behind `rutinEnabled`; with it off the app is unchanged (test). Rename sweep: `grep -rn "vad" ios/Boop ios/BoopKit --include=*.swift` → no visible „Évad”.
- [ ] `xcodebuild test` BoopKit + Boop green; commit; merge.

## Slice R-S6 — Review, docs, ship

### Task 12: Gates, review, docs, release
- [ ] Full gates: backend suite with Testcontainers + `ArchitectureTest`; `xcodebuild test`; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 / 0.
- [ ] One fresh-context review on the most capable model over the whole diff; fix Critical/Important with a failing test first; file minors under the epic.
- [ ] Docs: `docs/features/season.md`, `goal-engine.md`, `boop-ios.md`, feature index, milestone entry; handbook pages (Rutin, Edzés, Étel, Test, Alvás); `_dontesek.json`, `_kiadasok.json`, `_funkciok.json`, `_jegyek.json`; boop skill §6.
- [ ] Flip `rutinEnabled`, merge, deploy, verify version live; run the production change (below); install on the phone; walk the wizard to step 20 **without approving** (the owner builds his own); Notion sync once; follow-up issue „Vasárnapi heti Rutin-átnézés”; delete `spike/boop-rutin` and the simulator; beads backup; push.

## Kész, ha…

- The 20 steps of spec §5a work on the phone against the live server, dark and light, matching the approved spike by eye; every control of the spike is present.
- Approve writes everything in one transaction and rolls back whole on failure (ITs); a planned Rutin and its block start on the start day (ITs); modifying a running Rutin never restarts the block (IT).
- Day-type nutrition: three modes, equal weekly total, floors hold (unit tests). Supplements never exceed the per-dose cap (tests). Reference values equal spec §5b (table test).
- The mezociklus's weeks always equal the Rutin's; tiers and the programme choice feed the days and muscles steps (tests + simulator walk).
- Leaving and resuming the wizard works; offline / error / empty states; largest Dynamic Type; VoiceOver labels; smallest width; Reduce Motion.
- Nothing competes: no goal editing on Test, no sleep-goal editing, no block start/stop in Edzés (editing and pause stay), meals per day only in the Rutin; no visible „Évad”, no emoji, no „Mezo”.
- Backend suite (Testcontainers) + `ArchitectureTest` green; `xcodebuild test` green; codemap regenerated; lint-docs 0 / 0.
- Docs, handbook, decisions, releases, server-feature rows updated; Notion `check` exits 0.
- Merged, `deploy` green and the version live; production shows the old season closed and soft-deleted; app installed and walked through; follow-up issue filed.

## Amire most adsz engedélyt

- **Merge to main and push**, slice by slice, and **server deploy** after the server slices and at the end.
- **Phone install** of the new app (phone unlocked; if locked, the install is the one item left for you).
- **One production data change, exactly this:** your active season „Őszi súlytartás” (id `2dc9d19c-ab8f-45bd-8aa7-fcd7bcd8c574`, since 2026-11-20) is **closed through the app's normal close path**, then it and its goal (id `3119b181-2611-4f00-be41-5baff511f759`) get `is_deleted = true`. Your running block is not touched; it runs until your new Rutin starts. **Rollback:** `is_deleted = false` on the same two rows and the season back to `active`. Nothing else in production is written by me; the schema changes go through the normal migration at deploy.
- **Shared files** (one writer at a time, none owned by another open work now): the API contract and its merge file, the Liquibase master file, the test database reset, the Xcode project only if HealthKit entitlements need it, Ma page, shell, onboarding, Edzés home, Testadatok.
- **AI calls** while testing recipe drafts (a few cents, cheap model) — no other spending.
- **One Notion sync** at the end, and deleting the throwaway spike branch and my simulator.
