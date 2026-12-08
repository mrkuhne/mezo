# Testadatok és célok Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, per CLAUDE.md; one final most-capable review). Steps use checkbox (`- [ ]`) syntax.

**Goal:** In the Boop iPhone app, one place in the Test tab plus a guided setup to enter and correct body data, the weight goal (three tempos) and the sleep anchor; the Tanult alap shown and explained; a Monday card on Ma opening a designed weekly-learning page where days can be marked complete / incomplete.

**Architecture:** App only (owner D4) — no server change. A lenient hand-written client over `RawJSONClient` (`BoopCore/Testadatok/`), pure builders with tests, one cache-first `@Observable` store, screens in `ios/Boop/Testadatok/` rebuilt from the approved spike (`spike/boop-testadatok` @ `7bb61b3dd`, reference only — copy its look, not its fake data).

**Tech Stack:** SwiftUI (iOS 27), BoopKit (BoopCore / BoopDesign Vilagos kit), XCTest with `StubTransport`.

**Spec:** `docs/superpowers/specs/2026-12-08-boop-testadatok-design.md` (owner OK 2026-12-08); spike screenshots `side-session-notes/…/testadatok-spike-*.png`.

## Global Constraints

- Look: Kaja-minta canon (`2026-12-07-boop-vilagos-ujrahuzas-design.md` §12), dark AND light; colours only `VK.fg` / `VK.ink*` / `hue.text` / `VK.shade()`; `VK.onHue` on hue-filled badges; inverted pill `fill(VK.fg)` + `VK.ground` ink; never literal `.white` / `.black`.
- Copy Hungarian business language; never emoji; never „Mezo”. Examples in docs/tests invented.
- PUT `/api/biometrics/profile` is a full replace: always send sex, heightCm, birthDate, bodyFatPct, activityLevel from the last read merged with the edit.
- The goal is changed only through the season: `previewSeason` → `applySeason(fingerprint)` on the active season's `draft`; training fields passed through untouched. No season → `getFirstSeasonDraft` → `previewSeasonDraft` → `createSeason` → `activateSeason`.
- Tempos (`ratePctPerWeek`): cut 0.25 / 0.5 / 0.75; bulk 0.1 / 0.25 / 0.4; default Közepes. Draft `weeks` never changed by this flow.
- Activity levels: `DESK` Ülő · `MIXED` Vegyes · `PHYSICAL` Fizikai.
- Day marks only for logged days in the last 56 days, never today or the future; `getIntakeDays` ranges ≤ 56 days ending yesterday.
- New learner (fewer than 10 usable days in 28, i.e. no `expenditure` week yet): show „még gyűjtöm a napokat: X / 10”, not the 4-of-7 gauge.
- Do not edit `ios/Rpg*`, Évad screens, or anything under another in-progress issue's Owns list.
- Every new screen: Dynamic Type at the largest sizes, VoiceOver labels on every control, smallest iPhone width, reduced motion, empty / loading / error / offline states.

## Review Focus

1. Offline or server error while saving the profile / goal / a mark → the sheet stays open with the error line, nothing is half-applied, the cached page still shows the last values.
2. `applySeason` 409 `SEASON_PREVIEW_STALE` → re-preview once and show the new numbers; other 409 codes → server text, sheet open.
3. Profile with body fat / activity already set, edit only height → PUT still carries the old body fat and activity (no wipe).
4. `fuel/day` `energy` null (no goal or no profile) and no expenditure week yet → hero shows what is missing + the wizard button; Tanult alap card shows the 10-day collecting state.
5. Weekly card 204 / dismissed → no Ma card; a mark on an unlogged day is never offered (server 409).

Tests pinning 1–5 live in Tasks 1–3 below.

---

### Task 1: Wire + client (`BoopCore/Testadatok`)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Testadatok/TestadatokWire.swift`, `TestadatokClient.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/TestadatokClientTests.swift`

**Interfaces — Produces:**
- `struct TDProfile: Codable, Equatable, Sendable { sex: String?; heightCm: Double?; birthDate: String?; bodyFatPct: Double?; activityLevel: String? }` (lenient; all-null = none) and `func merged(_ edit: TDProfileEdit) -> TDProfile`.
- `struct TDDayEnergy` (`baseKcal, plannedMovementKcal, extraMovementKcal, balanceKcal, targetKcal: Int; pendingMovementKcal: Int?; baseSource: String?; formulaBaseKcal, baseSdKcal: Int?; baseConfidence: String?`) — decoded from `GET /api/fuel/day/{date}` → `.energy` (nullable).
- `TDWeek` (= `ExpenditureWeek`), `TDHistory { learningEnabled, weeks }`, `TDWeeklyCard` (= `ExpenditureWeeklyCardResponse`, `excludedDays: [TDExcludedDay]`), `TDExplanation` (only the fields the page shows: counts, `excludedDays`, `waterEvents`; unknown ignored), `TDIntakeDay { date, kcal: Int?, status: String, mark: String? }`, `TDMarkResult { day, appliedBaseBeforeKcal: Int?, appliedBaseAfterKcal: Int?, recomputed }`, `TDSleepGoal { targetMinutes: Int?, anchor: String?, anchorTime: String?, isSet: Bool }`.
- `struct TestadatokClient(raw: RawJSONClient)` with `profile()`, `saveProfile(_: TDProfile)` (PUT), `dayEnergy(date:)`, `sleepGoal()`, `history(limit: 12)`, `weeklyCard() -> TDWeeklyCard?` (204 → nil), `dismissCard()`, `explanation() -> TDExplanation?` (204 → nil), `days(from:to:)`, `mark(date:complete:) -> TDMarkResult`, `clearMark(date:) -> TDMarkResult`; all `throws(PlanFetchError)`. Season calls reuse `EvadClient`.

- [ ] Step 1: tests — decode a full and an all-null profile; `merged` keeps `bodyFatPct`/`activityLevel` when the edit touches only height (Review Focus 3); `weeklyCard()` returns nil on 204; `dayEnergy` nil when `energy` is null; `mark` sends `{"status":"complete"}` to `PUT /api/goals/expenditure/days/{date}/mark` (check the exact path/method in `api/feature/goal/goal.yml:95-135` and match it).
- [ ] Step 2: run `swift test --package-path ios/BoopKit --filter TestadatokClientTests` → FAIL.
- [ ] Step 3: implement, following `SulyClient` / `EvadWire` lenient decoding.
- [ ] Step 4: run → PASS. Step 5: commit `feat(ios): testadatok wire + client (mezo-r36n9.288.29)`.

### Task 2: Pure logic (`TestadatokLogic.swift`)

**Files:** Create `ios/BoopKit/Sources/BoopCore/Testadatok/TestadatokLogic.swift`; Test `TestadatokLogicTests.swift`.

**Interfaces — Produces:**
- `func tdMissing(profile: TDProfile, hasGoal: Bool, sleep: TDSleepGoal?) -> [TDMissing]` (`.sex, .height, .birthDate, .activity, .goal`; body fat optional, never missing).
- `enum TDTempo: CaseIterable { kimelet, kozepes, gyors }` with `func rate(trajectory: String) -> Double?` (values in Global Constraints; maintain → nil) and Hungarian `name`.
- `func tdGoalDraft(base: EvadDraft, trajectory: String, targetKg: Double?, tempo: TDTempo?, anchor: EvadSleepAnchor?) -> EvadDraft` — changes only trajectory, targetWeightKg, ratePctPerWeek (kgPerWeek = nil), sleepAnchor; maintain clears target and pace; everything else equal to `base`.
- `func tdStatusWord(_ status: String) -> String` (`learning` Tanul · `updated` Frissült · `stable` Stabil · `holding` Kitart), `tdConfidenceWord` (`high` Biztos · `medium` Közepesen biztos · `low` Még tanulok).
- `struct TDDayTile { date, weekday, kcal: Int?, kind: TDDayKind, weighed: Bool, markable: Bool }`, `TDDayKind { good, unlogged, suspicious, markedIncomplete, confirmedComplete }`, `func tdDayTiles(week: [TDIntakeDay], weighIns: Set<String>, today: String) -> [TDDayTile]` (markable = logged && date < today && within 56 days).
- `func tdGauge(week: TDWeek?, card: TDWeeklyCard?, usableLast28: Int) -> TDGauge` — `.collecting(have: Int, need: 10)` when no week exists, else `.weekly(goodDays, needDays 4, weighIns, needWeighIns 2)`.
- `func tdCardHeadline(_ card: TDWeeklyCard) -> String` (e.g. holding: „Múlt héten \(n) jó nap volt — az alap kitart”; updated: „Az alapod \(abs) kcal-lal nőtt/csökkent”) and `tdSuspiciousLine` for the first suspicious excluded day („Kedden szokatlanul keveset írtál fel. Hiányos volt?”).

- [ ] Steps 1–5 (TDD): tests per function — draft keeps `gymDays`/`block`/`allowedRecipeIds`/`weeks` untouched; maintain clears pace; tempo rates exact; day 57 not markable, today not markable, unlogged not markable; collecting state with no week (Review Focus 4); headline strings for holding/updated ±. Commit `feat(ios): testadatok logic (mezo-r36n9.288.29)`.

### Task 3: Store (`TestadatokStore`)

**Files:** Create `ios/BoopKit/Sources/BoopCore/Testadatok/TestadatokStore.swift`; Test `TestadatokStoreTests.swift`; Modify `ios/Boop/RootView.swift` (inject).

**Interfaces — Produces:** `@MainActor @Observable final class TestadatokStore` — state `profile, energy, sleep, history, card, explanation, season: EvadOverview?, offline: Bool, ageText: String?`; `func load() async` (cache `testadatok/*` via `ServerCache` first, fresh behind); `func saveProfile(_ edit: TDProfileEdit) async throws(PlanFetchError)` (read-merge-PUT, then refresh energy); `func tempoPreviews(trajectory:targetKg:) async -> [TDTempo: Result<EvadPreview, PlanFetchError>]` (three in parallel); `func applyGoal(_ draft: EvadDraft) async throws(PlanFetchError)` (preview → apply; on `SEASON_PREVIEW_STALE` re-preview once and throw `.stale(newPreview)` for the UI to show; no season → create + activate); `func days(weekStart:) async -> [TDIntakeDay]`; `func mark(_ date: String, complete: Bool?) async throws(PlanFetchError) -> TDMarkResult` (nil = clear; refreshes history/card/energy); `func dismissCard() async`.

- [ ] Steps (TDD with `StubTransport`): offline save throws and leaves `profile` unchanged (Review Focus 1); stale apply re-previews once (Review Focus 2); a 409 `SEASON_BLOCK_NEEDS_GYM_DAY` surfaces its text; dismissed card → `card == nil` (Review Focus 5); cache-first load shows cached values with `offline = true` on failure. Commit `feat(ios): testadatok store (mezo-r36n9.288.29)`.

### Task 4: Testadatok page + Test card + editor sheets

**Files:** Create `ios/Boop/Testadatok/{TestadatokPage,TestadatokCards,TestadatokSheets,TDShared}.swift` (port from the spike); Modify `ios/Boop/Test/TestPage.swift` (card between Súly card and trend groups), `ios/Boop/Shell/VilagosShell.swift` (navigation).

- [ ] Build the page per spec §6.2 and the spike: hero from `TDDayEnergy` (Alap + Mozgás ± Cél bar, confidence pill), Cél card (course line start → now → target from the weight trend), Tanult alap card (formula → learned, ± kcal, status word, 12-week sparkline, collecting state), Testem rows → sheets (sex, birth date, height ruler, body fat with „Átveszem” when Health has a recent value, activity cards), Alvás card (need read-only „az edzésből számolva” + anchor editor via goal draft), Kaja beállítások link (opens the existing Kaja settings), „Végigmegyek a beállításon”. Test card shows goal line / base / sleep need / „N adat hiányzik”.
- [ ] States: loading skeleton, empty (no profile → wizard CTA), offline (age line, editing disabled with „Ehhez internet kell”), error per card.
- [ ] Goal editor sheet (trajectory, target ruler, three tempo cards from `tempoPreviews`, before → after kcal) — tempo card with a refused/aggressive preview shows the server text and is disabled.
- [ ] `xcodebuild` build green; commit `feat(ios): testadatok page (mezo-r36n9.288.29)`.

### Task 5: Wizard + onboarding handoff + existing-user nudge

**Files:** Create `ios/Boop/Testadatok/TDWizard.swift`; Modify `ios/Boop/Onboarding/OnboardingFlow.swift`, `ios/BoopKit/Sources/BoopCore/OnboardingModel.swift` (only if needed for the handoff).

- [ ] Eight steps per spec §6.3 on `VKFlowFrame`; steps 2–4 save on „Tovább” (`saveProfile`, weight via the existing weight outbox only when changed); steps 5–7 saved together by step 8 (`applyGoal`); Tartás skips Tempó; pre-fill server → Health characteristics → empty.
- [ ] New user: after the Health connect step, the wizard opens at step 4 (steps 2–3 were onboarding's profile/weight) — nothing asked twice.
- [ ] Existing user without goal or activity level: one-time dismissible nudge card on the Test tab (flag per account in `UserDefaults`).
- [ ] Build green; commit `feat(ios): testadatok wizard (mezo-r36n9.288.29)`.

### Task 6: Heti tanulás page + day sheet + Monday card

**Files:** Create `ios/Boop/Testadatok/{HetiTanulasPage,HetiTanulasParts}.swift`; Modify `ios/Boop/Ma/MaPage.swift` (+ `MaCards.swift` for `MaTanulasCard`).

- [ ] Page per spec §6.5 / spike: hero, 7 day tiles (`tdDayTiles` + weigh-ins from `SulyStore`), day sheet (generic why + kcal, „Teljes volt” / „Hiányos volt” / „Jelölés törlése”, before → after from `TDMarkResult`), Miért (latest week from `explanation`), gauge, 12-week chart (tap → reduced older week from its history row + its real day strip via `days(weekStart:)`), „Hogyan számolok?” collapsed.
- [ ] Ma card when `store.card != nil`: headline + suspicious line, „Megnézem” opens the page, „Rendben” → `dismissCard()`.
- [ ] Build green; commit `feat(ios): heti tanulás + Ma card (mezo-r36n9.288.29)`.

### Task 7: Previews, gates, checks

- [ ] Teach `ios/Boop/Connect/PreviewTransport.swift` the new operation ids with invented data; DEBUG args `-previewTestadatok page|wizard|het|macard`, `-tdStep N` kept from the spike.
- [ ] `xcodebuild test` BoopKit + Boop green (`ios/README.md` commands, own simulator `Boop · mezo-r36n9.288.29`).
- [ ] One check round in the simulator, dark + light: every screen, largest Dynamic Type, VoiceOver labels, iPhone SE-width simulator, reduced motion, offline. Screenshots to the notes folder.
- [ ] Commit fixes.

### Task 8: Docs, review, ship

- [ ] Docs: `docs/features/boop-ios.md` (Test tab, Testadatok, wizard, Heti tanulás, Ma card; fix §5 „set up in the web app”), feature-index row, dated milestone, `docs/boop-handbook/` page for Testadatok és célok (+ Tanult alap / hétfői tanulás), `_funkciok.json` (`biometrics-testadatok`, `goal-sulycel`, learned-expenditure rows → app), `_dontesek.json` (D1–D4), `_jegyek.json` state; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] Final fresh-context review on the most capable model; fix Critical/Important with failing tests first; minors → bd issues under `mezo-r36n9`.
- [ ] Merge: `git fetch && git rebase origin/main` → detached `--no-ff` merge → `git push origin HEAD:main` → regenerate codemap if needed → fast-forward primary checkout; delete branch; `_kiadasok.json` row (merge sha).
- [ ] Phone install (`ios/scripts/install-on-phone.sh`), walk through on the phone (read-only look at his real page; no saving on his behalf).
- [ ] Notion sync once via `boop-notion-sync`; `check-beads-backup --fix`; `bd dolt push`; close the issue; delete the simulator; Hungarian report + záró blokk.

## Kész, ha…

- Test tab card + Testadatok page + editor sheets work against the real server contract (tests), dark and light, matching the approved spike by eye.
- Wizard: 8 steps, pre-filled, steps 2–4 save as they go, goal + tempo + sleep anchor saved by Mentés; new user asked nothing twice; existing-user nudge once.
- Profile save never wipes body fat / activity (test); goal change leaves training untouched (test); stale preview handled (test).
- Heti tanulás page with real day statuses, marks round-trip with before → after; Monday card on Ma, dismiss works.
- Empty / loading / offline / error states; largest Dynamic Type; VoiceOver labels; SE width; reduced motion.
- `xcodebuild test` green; codemap regenerated; lint-docs 0/0; docs + handbook + `_funkciok` / `_dontesek` / `_jegyek` / `_kiadasok` updated.
- Merged to main, pushed, app installed on the phone and walked through, Notion synced.

## Amire most adsz engedélyt

- **Merge to main and push** (app-only change; no server deploy needed).
- **Phone install** of the new app version (the phone must be unlocked; if locked, everything else is finished and the install is the one item left).
- **No production data change by me.** The app writes your profile, goal and day marks only when *you* press save or mark.
- **Files touched outside this work's own folder:** Test tab page, Ma page (new card), onboarding flow (handoff), shell navigation, preview data — none is owned by another open work right now.
- **One Notion sync** at the end. No spending.
