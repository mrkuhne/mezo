---
title: Boop — Testadatok és célok (vezetett beállítás, Testadatok oldal, Tanult alap, hétfői tanulás)
date: 2026-12-08
issue: mezo-r36n9.288.29
status: draft — waiting for the owner's OK
---

# Boop — Testadatok és célok

## 1. Intent — why

The owner (2026-12-08): „tervezzük meg a Test résznél a teljes biometric setupot ahol megadod a saját súly cél
magasság nem aktivitás mindent ami kell az appnak a működéséhez … ide tenném a súlycél megadást is, amiből
táplálkozik a napi kalória … erre az egészre kéne egy wizard … friss usernél meg meglévőnél ugyanúgy + egy külön
oldal a testen belül. … mi van ha nem logoltál rendesen akkor azt ne számítsa bele, ennek nézz utána.”

What recon found (§9) and why this matters now:

- **The weight goal cannot be set in Boop today.** It lives only inside a season (Évad), and the Évad room is hidden
  in the Világos shell (`ios/Boop/Shell/HiddenAreas.swift`). The daily kcal target is fed by that goal.
- **Body data can be entered only once**, in first-run onboarding (sex, height, birth date, first weight). Activity
  level and body fat are never asked by Boop; nothing can be corrected afterwards. The sleep need has no screen.
- **The „Tanult alap” explanation he showed is the retired web app.** Boop shows none of it.
- **The bad-logging-day rule exists and works** (§4), but it is invisible. In production the learned base updated in
  1 of the last 9 reviewed weeks: the others HOLD because fewer than 4 days of the week were fully logged. Nothing
  told him. Manual day marks were never used, because nothing ever asked.

Success = he can set and correct everything the app needs in one coherent place, a short guided flow walks a new or
existing user through it, he understands where his daily kcal comes from, and every Monday he learns what the
learning did (or why it did not) and can correct the days it misread.

## 2. Goals, non-goals, anti-goals

**Goals**
1. **Vezetett beállítás (wizard)** — one flow, the same for a new and an existing user, re-runnable any time,
   pre-filled with what is already known (server values first, Apple Health second).
2. **Testadatok oldal** inside the Test tab: every body value, the goal, the sleep need, the Tanult alap, links to
   the Kaja settings; each value editable on its own.
3. **The weight goal moves here** (cut / maintain / bulk, target weight, three named tempos).
4. **Tanult alap shown and explained** (formula vs learned, confidence, „Hogy tanultam?”).
5. **Hétfői tanulás**: a Monday card on Ma → a fully designed weekly page (the week's days, why each was used or
   left out, „Teljes volt / Hiányos volt” marks, the base change and why, earlier weeks).

**Non-goals**
- No change to the learning algorithm, its thresholds or the bad-day rule (§4: kept as is — it matches MacroFactor
  V3's own sufficiency rule, 4 of 7 days).
- No server change (owner picked approach A, §5). If a tiny server gap appears during the build, the builder may
  close it as a small deviation and list it in the final report.
- No units switch (kg / cm only; no contract supports anything else, single Hungarian user).
- Eating rhythm and macro split stay in the Kaja settings (linked, not duplicated).
- No new Évad screens; the Évad room stays hidden.

**Anti-goals** (failure even if it works)
- A plain list-of-rows settings page (owner rule `mezo-r36n9.177`): the Testadatok page needs a hero and its own
  graphics.
- Losing data: a profile save that wipes body fat or activity level (§8 trap), or a goal change that silently
  rebuilds the training block.
- Personal health values in commits, docs, Notion or the tracker; examples are invented and marked „például”.
- Emoji or „Mezo” in any visible string.

## 3. What the owner decided (2026-12-08, verbatim choices)

| # | Question | His answer |
|---|---|---|
| D1 | What goes into the wizard | **Test + cél + alvás** (body data, goal, sleep need; eating settings stay in Kaja) |
| D2 | How the tempo is chosen | **Három tempó** — Kíméletes · Közepes · Gyors cards, each with kg/hét, napi kcal, céldátum |
| D3 | Weekly learning message | **Igen, hétfőnként** — „ennek lehetne egy kártyája amire ha rányomsz elvisz egy oldalra, ahol ezeket beállítod és végig tudod nézni részletesen szépen, akkor már legyen ez is kidolgozva” |
| D4 | Build approach | **A) Csak az app** — existing server endpoints only |

Session call (stated to him, not his decision): the goal stays owned by the season behind the scenes; Test edits it
through the season's preview → apply path. Detaching the goal would break the „no training block without a season”
gate the parallel mezociklus session (`.288.28`) relies on.

## 4. The bad-logging-day rule — finding and decision

**How it works today** (`feature/goal/engine/service/IntakeDayClassifier.java`, `docs/features/goal-engine.md` §3
„Learned expenditure” Part 1 + 2):

| Day status | Rule | Effect |
|---|---|---|
| `unlogged` | nothing logged (kcal ≤ 0) | carries no information about the base |
| `suspicious` | logged kcal < **60 %** of the median of the prior 28 logged days (fewer than 5 such days → the day's served target is the reference) | left out automatically |
| `marked_incomplete` | he marked it „hiányos” | left out |
| `confirmed_complete` | he marked it „teljes” | used even if it looked suspicious |
| `usable` | otherwise | teaches the base |

A reviewed week with **< 4 usable days or < 2 weigh-in days HOLDS** (base unchanged). Otherwise the weekly step:
dead band 30 kcal, a new direction moves half, a confirmed direction the full delta, capped ±150 kcal, railed to
formula ± 35 % and ≥ 1.10 × BMR. Confidence from the posterior SD: ≤ 100 „Biztos”, ≤ 200 „Közepesen biztos”, else
„Még tanulok”. A mark re-chains the affected week and every later one immediately.

**Production check (read-only, counts only):** 12 reviewed weeks; status UPDATED in 4, HOLDING in 8 (1 UPDATED
since early October); 13 days auto-excluded as suspicious; 0 manual marks; learning switch on. **Verdict: the rule
works as designed; the real problem is silence**, so the decision is **keep the rule, make it visible and
correctable** (D3).

## 5. Approaches

| | Approach | Trade-off | Verdict |
|---|---|---|---|
| A | iPhone app only, on the existing endpoints (profile, weight, season preview/apply, sleep goal read, expenditure weeks/explanation/weekly-card/days/marks, diet-settings preview) | fastest, no deploy, no data migration; tempo cards cost 3 preview calls | **picked (D4)** |
| B | A + a server read model returning the whole page and the three tempos in one call | faster page, one source for tempo numbers; backend + contract + deploy | rejected: nothing he can feel now |
| C | Detach the goal from the season | breaks the season-owned goal and the mesocycle gate | rejected |

## 6. The design

### 6.1 Where things live

- **Test tab** (`ios/Boop/Test/TestPage.swift`): a new **„Testadatok és célok” card** between the Súly card and the
  trend groups — mini summary (goal line „például 82 kg felé · Közepes tempó”, today's kcal base, sleep need) and a
  completeness hint when something is missing („2 adat hiányzik”). Tap → the Testadatok page.
- **Testadatok oldal** (new, full page in the Test tab's navigation, Kaja-minta canon §6.6).
- **Vezetett beállítás** (new, full-screen cover): started from the Testadatok page („Végigmegyek a beállításon”),
  from the Test card when data is missing, and automatically once for an existing user who has no goal or no
  activity level (one-time nudge, dismissible; never blocks the app). New users: onboarding hands over to the same
  flow (§6.3).
- **Hétfői kártya** on Ma (`ios/Boop/Ma/MaPage.swift`) → **Heti tanulás oldal**. The same page opens from the
  Testadatok page's Tanult alap card („Hogy tanultam?”).

### 6.2 Testadatok oldal — sections, top to bottom

1. **Hero** (`VKHeroPanel` in the Test hue): the daily kcal **base** as the big number with its confidence word, and
   a small three-part bar showing how today's target is built: Alap + Mozgás ± Cél — read from
   `GET /api/fuel/day/{date}` `energy` (`FuelDayEnergy`: `baseKcal`, `plannedMovementKcal` + `extraMovementKcal`,
   `balanceKcal`, `targetKcal`, `baseSource`, `formulaBaseKcal`, `baseSdKcal`, `baseConfidence`), never recomputed on
   the phone. `energy` null (no goal / no profile) → the hero says what is missing and offers the wizard.
2. **Cél card**: trajectory chip (Fogyás · Tartás · Tömegnövelés), target weight, tempo name, kg/hét, expected
   date, a mini course graphic (start → now → target on a line). Tap → goal editor (the wizard's goal + tempo steps
   as a sheet).
3. **Tanult alap card**: „Képlet szerint · például 2 371” → arrow → „Tanult alap · például 2 183”, confidence word +
   ± kcal, last week's status in words (Tanul / Frissült / Stabil / Kitart), a 12-week sparkline of the applied
   base. Tap → Heti tanulás oldal (§6.5) on the latest week.
4. **Testem card**: sex, birth date (age shown), height, current weight (from the weight trend, read-only here,
   „Mérés rögzítése” opens the existing capture), body fat (manual value; if Apple Health has a recent measurement,
   show it with „Átveszem”), activity level (Ülő · Vegyes · Fizikai, each with a one-line description). Each row
   opens a small editor sheet.
5. **Alvás card**: the sleep need „az edzésből számolva” (season-owned, read-only number) + his anchor (wake-up or
   bedtime, editable — season-owned need, owner-owned anchor, `docs/features/season.md` §3.4).
6. **Kaja beállítások link card**: macro split, protein tier, meals/day — opens the existing Kaja settings.
7. **Bottom**: „Végigmegyek a beállításon” (re-run the wizard).

Empty / missing states: each card shows what is missing and one button to fill it. Offline: cached values with age;
editing needs the net (the sheet says so and stays open).

### 6.3 Vezetett beállítás — steps

One step per screen, progress dots, back always possible, every step pre-filled. **Saving (session call):** steps
2–4 (body data, weight, activity) save at their own „Tovább” — quitting halfway keeps them; steps 5–7 (goal, tempo,
sleep anchor) are one season change and are saved together by step 8's „Mentés”; quitting before it keeps the old
goal.

1. **Üdv** — what this sets up and why (one paragraph, no jargon), „Kezdjük”.
2. **Alapadatok** — sex, birth date, height. Pre-fill: server profile → Apple Health characteristics (sex, date of
   birth, latest height) → empty. Always editable fields, never locked.
3. **Mai súly és testzsír** — today's weight (pre-filled with the latest trend/measurement; „Ez a mai” confirms
   without a new log, changing it logs a new weigh-in through the existing outbox), body fat optional (Apple Health
   latest as a suggestion).
4. **Életmód** — Ülő · Vegyes · Fizikai, three illustrated cards; explains it is the day *without* training.
5. **Cél** — Fogyás · Tartás · Tömegnövelés, then the target weight (ruler dial, the existing `RulerDial`) for cut /
   bulk; maintain asks nothing more.
6. **Tempó** (cut / bulk only) — three cards: **Kíméletes · Közepes · Gyors**. Each card shows kg/hét, the resulting
   daily kcal and the expected target date, computed by the server (`previewSeason` / `previewSeasonDraft` once per
   tempo); a card the server grades too aggressive shows its warning text. Default selection: Közepes.
7. **Alvás** — wake-up or bedtime anchor and time; shows the derived need.
8. **Összegzés** — everything on one screen, the new daily kcal target and the date; „Mentés” applies the season
   change (one `applySeason` with the preview fingerprint) and closes with a short Boop line.

**Goal length vs the season (session call, checked in `SeasonDraftMath`):** with both a target and a pace the
server sets the goal's target date from the pace (`weeks = ⌈|start − target| ÷ kg/hét⌉`), independent of the
season's own 4–24-week length. The wizard sends the season's existing `weeks` (or the first draft's default) and
never changes it; each tempo card shows the server's target date. If a preview is refused or graded unrealistic, the
card shows the server's text instead of numbers and cannot be picked; at least one card always comes back (Közepes
is the engine's usual pace).

Tempo values (builder may tune, must stay in healthy ranges): cut 0.25 / 0.5 / 0.75 % body weight per week; bulk
0.1 / 0.25 / 0.4 %. These map to the season draft's `ratePctPerWeek`.

**New user**: onboarding today is profile → weight → Health connect → hello. Change: after the Health connect step,
the wizard runs from step 4 (steps 2–3 were just answered) — or the builder may replace onboarding's profile and
weight steps with wizard steps 2–3 if that is simpler; the user must not answer anything twice.

**Draft source (session call):** an active season → its own `SeasonResponse.draft` (from `getSeasonOverview`), with
only goal and sleep-anchor fields changed. 409s other than `SEASON_PREVIEW_STALE` (e.g. `SEASON_BLOCK_NEEDS_GYM_DAY`,
`TRAIN_DAY_WORKOUT_RUNNING`) show the server's Hungarian text and keep the sheet open; stale → re-preview and show
the new numbers. The builder verifies that `getFirstSeasonDraft` works for a user with a profile but no goal (add a
focused test or fall back to a phone-built draft if it does not).

**No season yet** (fresh user, or his season closed and none active): the goal steps build a draft from `getFirstSeasonDraft`, apply
the wizard's choices and `createSeason` + activate it. The training parts of the draft keep the server's defaults;
this flow never edits training.

### 6.4 The goal editor (from the Testadatok page)

The wizard's steps 5 → 6 → 8 as a sheet: change trajectory, target or tempo, see before → after kcal and date, save.
A goal change goes through `previewSeason` → `applySeason` with only the goal fields changed; the training block,
slots and recipes in the draft are passed through untouched.

### 6.5 Hétfői kártya + Heti tanulás oldal (D3)

**The card** (Ma — appears with the Monday review and stays until he dismisses it or the next week's review
replaces it; shown while `GET /api/goals/expenditure/weekly-card` returns a card that is not
dismissed; the server already decides "worth saying": the base moved, a day was excluded, or the week held):
- headline by status, e.g. „Múlt héten 3 jó nap volt — az alap kitart” / „Az alapod 60 kcal-lal nőtt”;
- one line about a suspicious day if there is one: „Kedden szokatlanul keveset írtál fel. Hiányos volt?”;
- tap → the Heti tanulás oldal; a small „Rendben” dismisses it (server dismiss).

**The Heti tanulás oldal** (a designed page, not a list — owner rule):
1. **Hero**: the week (dates), the applied base before → after, the status word, confidence ± kcal.
2. **A hét napjai**: seven day tiles in a strip — each with the logged kcal, the status as icon + word
   (Jó nap · Kihagyva: nem írtál fel · Kihagyva: szokatlanul kevés · Hiányosnak jelölted · Teljesnek jelölted),
   weigh-in dot (from the Súly store — the day status carries no weigh-in). Tap a logged day → a sheet: why it was
   judged so in generic words („szokatlanul kevés a szokásos napjaidhoz képest”, with its kcal; the server does not
   expose the reference median, and the phone does not re-implement the rule), and the two buttons „Teljes volt” / „Hiányos volt” (+ „Jelölés törlése” when marked). After a mark the
   page shows the base before → after from the mark result (`IntakeDayMarkResult`).
3. **Miért** card: plain-language explanation from the server's explanation (`getExpenditureExplanation`): good days
   vs needed (e.g. „4 jó nap kell, 3 volt”), weigh-ins vs needed, water events.
4. **Mennyi kell a tanuláshoz**: a small 7-dot gauge „heti 4 jól felírt nap és 2 mérés”.
5. **Korábbi hetek**: weeks history chart (`getExpenditureHistory`, last 12 weeks; applied base line + status per
   week), each week tappable. **Session call:** only the latest week has the full explanation
   (`getExpenditureExplanation` takes no week); an older week's page shows what the history row carries (base
   before → after, status, confidence, jó napok / mérések vs needed) plus its day strip, without the Miért details.
6. **Hogyan számolok?**: a collapsed explainer — formula vs learned, why days are left out, what confidence means.

Marking a day is possible for any logged past day (not today, not the future) within the last 56 days — the day
strip calls `getIntakeDays` in ranges of at most 56 days ending yesterday.

**New learners:** before the first learning a user needs 10 usable days in 28 (`min-usable-days`); until then the
gauge and the „Hogyan számolok?” explainer say „még gyűjtöm a napokat: X / 10”, not the weekly 4-of-7.

## 7. Look

Kaja-minta canon, `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §12, in **both dark and
light mode** (light is live since merge 3693ed526). Colours only through `VK.fg` / `VK.ink*` / `hue.text` /
`VK.shade()`, never literal `.white` / `.black`; `VK.onHue` on hue-filled badges; inverted pill = `fill(VK.fg)` with
`VK.ground` ink. 3D icons from the existing set (weight, body-fat, sleep, target, trend, edzes-calendar,
edzes-check, macro-kcal …); a new icon only per §12.6's brief. Wizard screens on `VKFlowFrame` like onboarding.
No carousel inside a card (`mezo-r36n9.221`). Visual iteration in a named simulator only (spike), owner OK before
the build.

## 8. Constraints and traps

- **PUT `/api/biometrics/profile` is a full replace** (`BiometricProfileService.java:90-91`): always read first and
  resend sex, height, birth date, body fat and activity level, or the omitted ones are wiped. Required trio
  sex/height/birth date.
- A profile save recomputes the active goal (server side); a season apply needs the fresh preview fingerprint
  (409 `SEASON_PREVIEW_STALE` → re-preview and show the new numbers).
- Body fat from Apple Health lives in the wearable samples, not in `biometric_profile.body_fat_pct`; the formula uses
  the profile value — offer „Átveszem”, never copy silently.
- HealthKit: sex / birth date are read-only characteristics; `notSet` cannot be told apart from denied — fall back to
  manual entry.
- The Évad room is hidden; reuse `EvadClient` / `EvadDraft` wire types, not Évad screens; respect the hidden-area
  guard.
- `ios/Rpg*` is a separate app with copies of onboarding — do not edit.
- Parallel sessions: score calculation (`.288.20` / `.288.21`) — body data is read, not changed in meaning;
  mezociklus (`.288.28`) owns Edzés planning — this flow passes the training draft through untouched; Étel AI
  logging (`mezo-r36n9.303`) owns food logging — this flow only reads day statuses and writes marks. Ma page and
  Test tab: check `bd list --status=in_progress` Owns lists before editing.
- Done-checklist („Kész, ha…”) per CLAUDE.md: Dynamic Type largest sizes, VoiceOver labels, smallest iPhone width,
  reduced motion, empty / loading / error / offline states, `xcodebuild test`, codemap, lint-docs, docs, handbook,
  `_funkciok.json` (`biometrics-testadatok`, `goal-sulycel`, the learned-expenditure row), phone install.

## 9. Prior art

Researcher report (MacroFactor in depth; the others not covered — gap noted):
- **MacroFactor partial logging** (https://help.macrofactorapp.com/en/articles/241-what-is-partial-logging,
  …/29-how-do-macrofactors-coaching-algorithms-deal-with-partially-logged-days): an optional weekly check-in module
  flags days that look partially logged and asks the user to mark them; marked days are ignored. **Adopted**: the
  Monday card + per-day „Teljes volt / Hiányos volt” (D3). Our detection heuristic (60 % of the own median) is ours.
- **MacroFactor Expenditure V3** (https://macrofactor.com/expenditure-v3/): pauses when more than 3 of 7 days lack
  data, visible holding vs updating states; guidance „log 6 of 7, weigh 3×/week”. **Adopted**: the holding state in
  words and the „N/7 jó nap” gauge; our 4-of-7 rule is equivalent. **Rejected**: imputing unlogged days (heavy, not
  needed).
- **MacroFactor goal pace** (https://help.macrofactorapp.com/en/articles/222-…, https://macrofactor.com/goal-features/):
  rate as % body weight/week with a recommended range, live kcal + date. **Adopted** as three named tempos (D2)
  rather than a slider.
- **Apple HealthKit characteristics** (https://developer.apple.com/documentation/healthkit/hkcharacteristictype):
  sex and date of birth are read-only; read-denied is indistinguishable from not set. **Adopted**: pre-fill,
  always editable, manual fallback.
- MacroFactor shows no confidence band; ours (± kcal + word) is our own design.
- Not researched: Bevel, Apple Health setup, Cronometer, Lose It, RP Diet onboarding; Apple HIG onboarding text.

## 10. Codebase terrain

- **Backend (read/used, unchanged)**: `feature/biometrics/profile` (`PUT/GET /api/biometrics/profile`, contract
  `api/feature/biometrics-profile/biometrics-profile.yml`), `feature/biometrics/weight` (log + trend),
  `feature/season` (`getFirstSeasonDraft`, `previewSeasonDraft`, `createSeason`, `activateSeason`, `previewSeason`,
  `applySeason`, `getSeasonOverview`; `docs/features/season.md`), `feature/goal` expenditure endpoints
  (`getExpenditureExplanation`, `getExpenditureHistory`, `getExpenditureWeeklyCard`, `dismissExpenditureWeeklyCard`,
  `getIntakeDays`, `setIntakeDayMark`, `clearIntakeDayMark`; `api/feature/goal/goal.yml:45-135`,
  `docs/features/goal-engine.md` §3), `sleep-goal` (`getSleepGoal`), `diet-settings` (preview for the kcal split).
- **iOS today**: Test tab `ios/Boop/Test/{TestPage,TestState,TestData}.swift`; onboarding `ios/Boop/Onboarding/` +
  `BoopCore/OnboardingModel.swift` (generated client for the profile); Évad wire/client
  `BoopCore/Evad/{EvadWire,EvadClient,EvadStore}.swift` (lenient `RawJSONClient`); goal step reference
  `ios/Boop/Evad/EvadNewSeason.swift:78-160`; Súly `BoopCore/Suly/{SulyClient,SulyWire}.swift` (`SulyProfile` decodes
  only height — a full profile wire is needed); settings editor pattern `ios/Boop/Etel/DietSettings.swift` +
  `FoodClient.swift:784-849`; Ma `ios/Boop/Ma/{MaPage,MaCards}.swift`; kit `BoopKit/Sources/BoopDesign/Vilagos/`.
- **Patterns**: lenient hand-written clients for new reads (unknown fields ignored, enums as String), stores
  `@MainActor @Observable` cache-first via `ServerCache`, pure logic in `BoopCore` with tests, DEBUG preview launch
  args + `PreviewTransport` for every new screen.
- **Staleness**: `docs/features/me.md` is web-era; `boop-ios.md` §5 still says plans are set up in the web app;
  `_funkciok.json` `biometrics-testadatok` overstates „Kész” — all fixed with this work.

## 11. Left to the builder

- Exact copy of every line (Hungarian business language, no jargon); icon picks within the existing set.
- Whether onboarding's profile/weight steps are replaced by wizard steps or the wizard starts at step 4 for new users.
- Caching keys, store split (one `TestadatokStore` or several), how the three tempo previews run (parallel).
- The once-only nudge trigger for existing users (stored per account on the phone).
