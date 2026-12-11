# Boop Szokások — Reggeli lánc, Esti lánc, szokás-varázsló, Rutin-bekötés (design)

- **Date:** 2026-12-11 · **Issue:** `mezo-r36n9.380` (epic `mezo-r36n9`)
- **Status:** draft, waiting for owner approval
- **Inputs:** owner chat 2026-12-11; recon (prior art + codebase terrain); inventory of the retired web habit builder
  (`git show a88c6327a^:frontend/src/...`, files listed in §Codebase terrain).

## 1. Intent and why

The habit engine lives on the server (`feature/habit`, 14 endpoints, nightly job) but the iPhone app has no surface for
it: Boop hid habits on 2026-11-11 and decision #52 parked the area "until a checkpoint". The owner now wants it back,
in his words: he loves **habit stacking**, wants the app to **remind** him (like the reminders already built), wants a
**small daily gamification**, and sees **the morning and the evening routine** as the two that give people the most.
They work **together with the Rutin** (the 4–8-week plan): good mornings and evenings are what make the Rutin's goals,
bedtime, wake-up and good training actually happen.

This decision is also the #52 checkpoint outcome for `habit`: **kept, and brought to the iPhone app.**

## 2. Goals, non-goals, anti-goals

**Goals**
- Two chains, **Reggeli lánc** and **Esti lánc** (umbrella name **Szokások**), each a short stack where every habit is
  anchored to the previous one ("Miután felkeltem → fény → mérlegelés → fehérjés reggeli").
- **Daily check-off on Ma** in one tap, with a **filling ring** per chain and a **forgiving streak**.
- A **guided habit wizard** (Fogg "szokás-láncolás" recipe) in the same feel as the Rutin wizard.
- A **Szokások room** that works with or without a running Rutin: chains, habit pages, editor, chain editor, formation.
- **Reminders** per chain, timed from the owner's wake and bed times.
- **Rutin wizard step "Láncaid"**: Boop proposes chains fitted to the Rutin goal and sleep times; accept in one tap.
- **Szakértők "Megtartom"** turns a kept 14-day experiment into a habit (today the button promises "beépül a
  rutinodba" but only records the decision).
- The honest **formation view** ("mennyire megy már magától") from the web, ported.

**Non-goals (v1)**
- The "Négy törvény" (James Clear cue/craving/reward) recipe in the wizard — the server keeps supporting it; the app
  shows such habits read-only-correct but only creates Fogg or plain habits. Later.
- A daytime chain (`DAY` daypart) — server supports it; the app shows morning and evening only. Existing DAY habits are
  handled in the clean-up (§8).
- Home-screen widget / Watch check-off — follow-up after the Ma card works.
- New auto-tick metrics (water, steps, meditation) — v1 uses the 11 existing ones.

**Anti-goals (a failure even if it works)**
- A long dead checklist: the old web set had 16 habits, 14 never done in two weeks.
- Points, levels, badges (removed in #52; Boop stays calm).
- A streak that punishes: one bad morning must not wipe weeks of effort.
- Nagging: a reminder for a chain that is already done.
- Any visible "Mezo", any emoji.

## 3. Approaches (owner picked C)

| | Approach | Trade-off |
|---|---|---|
| A | Habits only inside the Rutin (wizard step + Rutin page tile) | Without a running Rutin the habits are homeless, yet the morning routine is needed then too |
| B | Own Szokások room; Rutin only links to it | Simple, but loses "habits serve the Rutin" |
| **C** | **Own room + the Rutin wizard wires it in** (a "Láncaid" step after sleep; Megtartom lands here too) | Most work: the Rutin wizard changes as well |

Owner, 2026-12-11: „C, mehet”. Gamification: „telő kör és sorozat számláló”. Name: „Jó így, mehet a név is”.
Scope from the web inventory: owner approved the list (Fogg wizard, chains, check-off, formation, effort, AI suggest,
reminders new; no points/levels; Clear later).

## 4. The design

### 4.1 Ma — the chain card (what he sees every day)
A **Szokások** section on Ma (new `MaSection`, placed after the Szakértők row, before the day carousel — my call).
One card, two halves:

```
 Reggeli lánc   ◔ 3/5   [sorozat-ikon] 12 nap
 Most jön: fehérjés reggeli                 [ Megvan ]
 Esti lánc      ○ 0/4   [sorozat-ikon] 4 nap
```

- **Filling ring** per chain: one segment per habit, fills as habits are done.
- **"Most jön"**: the first pending habit of the active chain (morning until the evening reminder time, then evening —
  my call). After a tick, the habit anchored to it becomes "Most jön" (web `chainPrompt` behaviour).
- **The button** depends on the habit: manual → "Megvan" (tick); derived (auto) → opens the place where that data is
  logged (weight → Súly, workout → Edzés, breakfast → Étel rögzítő, wake → alvás-napló, day close → zárás); bedtime has
  no button, only "holnap reggel az alvásodból derül ki". Derived habits are never ticked by hand (server rule).
- **Completing a chain**: a short celebration ("Tökéletes reggel") with the habit's own celebration sentence when it has
  one; light haptic; respects Reduce Motion.
- Tap the card → the Szokások room. No chains yet → a quiet "Építsd fel a reggeli láncod" card that opens the wizard.
- Yesterday: manual habits can still be ticked for yesterday (server window = 1 day) from the room, not from Ma.

### 4.2 The streak (forgiving)
- A chain's day **counts** when every active habit of that chain is done that day (server "perfect day").
- The streak = consecutive counting days, but **one missed day per rolling 7 days is forgiven** (the streak holds and
  shows a small "kihagyva, megbocsátva" mark). A second miss in 7 days ends it. A day with no rows (app not opened, chain
  paused, kímélő mód day) is skipped, never a miss.
- Shown as "12 nap"; never a red zero — after a break it reads "Kezdjük újra" and the best streak stays on the room.
- Computed on the server so Ma, the room and Boop's chat agree, on a **new endpoint** `GET /api/habit/streaks`
  (per chain: `streakDays`, `bestStreakDays`, `forgivenThisWeek`, `lastCountedDate`), derived on the fly from
  `habit_day` over the last 365 days — no new table. `GET /api/habit/summary` stays unchanged and cheap (it is read on
  every companion chat turn). My call (builder check #1).
- The formation model (§4.5) stays streak-free, as on the web: "egy kihagyás nem nulláz, csak halványít".

### 4.3 The Szokások room
Pushed page (`navigationDestination` + `.vkPage()`), reachable from the Ma card, the Rutin page tile and Boop's chat.
1. **Fent:** the two chains, each as a row of habits with ring, streak and best streak.
2. **A láncaid:** each chain opens the **chain editor**: order (move up/down), the anchor shown as a rope (anchored to
   the previous habit / to another / none — web `chainStacking`), pause, rename, "Új szokás ebbe a láncba".
3. **Szokás oldal** (tap a habit): the recipe sentence, formation (§4.5), history grid, weekday breakdown, Szerkesztés,
   Szüneteltetés, Törlés (two taps).
4. **Építs újat:** Új szokás (wizard) · Boop javasol (AI, §4.7).
5. **Emlékeztetők:** per-chain switch and time (§4.6).

### 4.4 The habit wizard (Fogg szokás-láncolás)
Same feel as the Rutin wizard (numbered steps, hero, "Félbehagyod?", resumable draft, one save at the end). Hero = the
recipe sentence filling up live: "Miután **megmértem magam**, **kiiszom egy pohár vizet**. Ünneplésül: **„Igen!”**".
1. **Melyik láncba?** Reggeli / Esti.
2. **Mihez kötöd?** Chips: the habits already in that chain ("kész a …"), plus app moments (megmértem magam, logoltam a
   reggelit, befejeztem az edzést, lezártam a napot), or own words. Default = the last habit of the chain.
3. **Mi a pici tett?** Text (+ voice dictation, the app already has it). Coach line: "tedd olyan picivé, hogy ne lehessen
   kihagyni".
4. **Mennyibe kerül?** The web effort grid (idő, fizikai, fejben, mennyire fér bele, three grades each); if heavy, the
   "tedd picivé" advice. Stored in the existing `xp` field only as an effort number (no points shown).
5. **Honnan tudjuk, hogy megvolt?** "Én pipálom" or "Az adataimból" (pick one of the 11 metrics, in plain words).
6. **Hogyan ünnepled?** Chips (ökölrázás, „Igen!”, mosoly, mély levegő) or own words.
7. **Vállalom:** the full sentence, the chain with the new habit in place, a commitment tick, Mentés.
- Guard: at most **5 active habits per chain** (prior art: caps raise completion). The wizard says so and offers to park
  one instead. My call: 5.
- Editing an existing habit reuses the same steps opened at "Vállalom" (as Rutin módosítása does).
- Existing Clear-recipe or plain habits open in the editor without losing fields; switching recipe first names what
  would be lost (web behaviour).

### 4.5 Formation ("mennyire megy már magától")
Port of the web HabitPage, backed by the existing `GET /api/habit/formation/{key}` (HabitFormationEstimator):
- a level with four stages: "még tudatos → épül → kezd magától menni → magától megy";
- under 5 repetitions: "Még gyűlik az adat: N ismétlés a becslésig" (no fake zero);
- an estimate as a range ("még 3–6 hét"); beyond the threshold: "Beérett: magától megy. Láncolj rá újat.";
- context signals (azonos napszak, horgony, ritmus), history grid (done / missed / no row = faintest), weekday row;
- the existing nightly "kezd magától menni" notification (HABIT_FORMATION) gets a deep link into the habit page — check
  it reaches the iPhone push path; if it is web-push only, route it through the app's notification path (builder).

### 4.6 Reminders
- One reminder **per chain**, local notification, same pattern as the existing reminders (`Ritmus` reminders: scheduled
  a week ahead, recomputed on save / app open / background refresh, silent when already done).
- **Reggeli lánc:** wake time + 10 min ("Indul a reggeli láncod · első: fény"). **Esti lánc:** bed target − 60 min.
  Wake and bed come from the Rutin sleep step (sleep anchor) when there is one, else 06:30 / 22:30. My call.
- Only when that chain has a pending habit at that moment. Tap → the room, chain open, "Most jön" highlighted.
- Strength (Ébresztő / Értesítés, decision 2026-11-25 D2) follows the general reminders: default Értesítés.
- Per-chain on/off and time override in the room; the overrides live on the phone (as the Ritmus reminders do).

### 4.7 AI suggestion
"Boop javasol" sheet → existing `POST /api/habit/ai/suggest` (propose-only). A card opens the wizard pre-filled, the
owner finishes it with "Vállalom". Hidden when the AI is unavailable (503 → quiet card).

### 4.8 The Rutin wizard step "Láncaid"
- New numbered step after **Alvás** (before Jóváhagyás): shows a proposed Reggeli and Esti lánc fitted to the goal and
  sleep times (e.g. fogyás + 06:30 kelés → mérlegelés, fehérjés reggeli; esti: koffein-határ, konyha zárva, lefekvés
  időben), built from the catalog's auto-tick habits plus the habits he already has. Options: **Így jó** · **Átírom**
  (opens the chain in the step) · **Most kihagyom**.
- If he already has chains, the step shows them and only suggests additions that fit the new goal.
- Saved **after** the Rutin's single approval, best-effort, like supplements and the first menu (`afterApprove`): a
  failed habit write never rolls back the Rutin; the Szokások card then offers "Fejezd be a láncaid".
- Draft versioning: the new step shifts saved step indexes → bump `RutinDraft.currentVersion` and migrate.
- The Rutin page gets a **Szokások** tile (both rings + streaks) next to Edzésblokk / Étel / Alvás.

### 4.9 Szakértők "Megtartom" → habit
On `decide("keep")` for an experiment the app opens the wizard pre-filled with the experiment's behaviour (chain guessed
from its time of day: evening experiments → Esti lánc), anchored to the last habit of that chain. One "Vállalom" saves.
If he closes it, the experiment stays KEPT and the Szakértők toast says "Rögzítve" without the "beépül" promise unless
the habit was created. My call: phone-side flow (no server coupling between `character` and `habit`).

### 4.10 Settled details (builder check, my calls)
- **Unopened day = miss.** Today rows appear only when the app reads the day, so the nightly job materialises the
  closing day's rows (above). Skipped, never a miss: a **paused chain** (`habit_chain.is_active=false`, no rows are
  created) and a **kímélő mód** day (the existing recovery state, per user per day). Everything else that is not done
  is a miss; one per 7 days is forgiven.
- **Order = position.** The chain order is the `position` field. A habit added by the wizard is anchored to its
  predecessor. Reordering re-anchors every habit that was anchored to its old predecessor to its new one; habits with a
  foreign or free-text anchor keep it (shown as such). A paused or deleted anchor is released by the server
  (`releaseAnchors`, existing) and shown as "nincs horgony". "Most jön" = the first pending habit by position; after a
  tick, a pending habit anchored to the ticked one wins (web one-hop rule).
- **Auto-tick timing.** Intraday metrics are re-evaluated on every today read (existing), so logging weight and
  returning to Ma flips the habit. End-of-day metrics (koffein-határ, konyha zárva) and bedtime show "este dől el" /
  "holnap reggel derül ki" until the night job decides; they never block "Most jön" (it skips them).
- **Reminders are local only.** Recomputed after every tick, on app open and on background refresh (which re-reads the
  day, so auto-ticks also cancel). A reminder may rarely fire after an auto-tick that the phone has not seen yet; its
  text names the first pending habit, so it stays useful. No server push for v1.
- **Láncaid proposal rules (v1 table).** Morning core: ébredés időben, mérlegelés, fehérjés reggeli. Evening core:
  koffein-határ, konyha zárva, lefekvés időben. Goal tweaks: fogyás/tartás keep the cores; lean bulk/izomépítés drop
  "konyha zárva". Sleep times from the Rutin sleep step drive the wake/bed windows. Habits he already has are kept and
  only missing core habits are suggested; never over 5 per chain. The table lives in the app (BoopCore), unit-tested.
- **Old habits vs the new rules.** The app shows morning and evening chains only; the DAY chain stays on the server but
  hidden until the owner's clean-up answer. The 5-per-chain cap applies to adding; a chain already over 5 shows all its
  habits with a "sok szokás — érdemes pihentetni egyet" hint. S1 can be built and merged behind its release switch
  without the clean-up; it is switched on for him after his §8 answers.
- **Megtartom** keeps no link between the experiment and the habit; the toast says "beépült a láncodba" only when the
  wizard saved, else "Rögzítve".
- **Formation notification:** the builder checks whether HABIT_FORMATION reaches the iPhone push path; if it is
  web-push only, routing it to the app is part of S2.

## 5. Server changes (small; the engine exists)
- New `GET /api/habit/streaks` (§4.2 rules), tested; `summary` untouched.
- `HabitJob` nightly close also **materialises the closing day's rows** for every active habit of an active chain when
  the app was not opened that day (and evaluates derived ones), so an unopened day is a real miss, not a skip (§4.10).
- Remove the dead XP surface from what the app reads (keep the DB column; `xp` field stays as effort).
- Nothing else is required for v1; all other endpoints are in `api/openapi.yml`.
- iOS client: whitelist the habit operations in `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml` and re-sync
  (`ios/scripts/sync-openapi.sh`).

## 6. Data the app shows and keeps
- Today's chains come from `GET /api/habit/day/{date}`, cached on the phone, shown instantly, refreshed behind.
- Ticks go through the existing offline outbox (`BoopCore/Ritmus/Outbox.swift`), optimistic UI.
- A today-read creates the day's rows on the server (side effect, existing). After clean-up only the kept habits
  generate rows, so other features (companion momentum, character detectors) read honest data again.

## 7. Delivery slices
1. **S1 — Ma card + room + check-off + streak** (server streak endpoint + nightly row materialisation, client whitelist, Szokások room read view,
   chain/habit pages, formation read view). Behind a release switch until S2.
2. **S2 — Wizard + editor + chain editor + reminders + AI suggest.**
3. **S3 — Rutin "Láncaid" step + Rutin page tile + Megtartom → habit.**
Clean-up of the old habits (§8) happens before S1 goes live.

A simulator spike of the Ma card, the room and the wizard comes first (owner OK), as for every visible Boop change.

## 8. The old habits (production data — owner OK needed per change)
Production has 47 habit definitions (16 active in daily use), 6 chains, ~1,400 day rows. Before S1 goes live the session
lists every active habit in plain words (what it is, done count in the last 30 days, auto or manual) and the owner marks
each **Marad** / **Kivezetjük**. Removal = soft delete (history stays). Done-rows are never deleted. The DAY chain's
habits are offered to move to morning/evening or be removed. Nothing is changed without his explicit answer.

## 9. Done-checklist (Kész, ha…)
- Ma card: ring, "Most jön", streak, chain-complete celebration, empty state, offline tick, loading from cache; the
  smallest iPhone width; Dynamic Type at the largest sizes; VoiceOver labels ("Fehérjés reggeli, kész, koppints a
  visszavonáshoz"); Reduce Motion.
- Room, habit page, chain editor, wizard (resume after "Félbehagyod?"), editor; error / offline states.
- Streak rules covered by server tests (forgiven miss, second miss, skipped day without rows, paused chain, kímélő mód).
- Reminders: fire only with a pending habit; recomputed after a tick; respect the per-chain switch.
- Rutin "Láncaid" step: accept / edit / skip; draft migration from v2; a failing habit write leaves the Rutin intact.
- Megtartom opens the pre-filled wizard; the toast no longer promises what did not happen.
- Gates: backend focused ITs + `ArchitectureTest` (`-Dmezo.test.use-testcontainers=true`); `xcodebuild test` BoopKit
  and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0/0.
- Docs: `docs/features/habit.md` rewritten for the iPhone (web parts removed), `docs/features/boop-ios.md`, handbook
  pages (new `Szokások` pages, Rutin page update, Szakértők update), `_funkciok.json` habit rows → app status,
  `_dontesek.json` rows for this design, `_kiadasok.json` per merge.
- Shipped: merged, deployed, live version checked, the app installed on the phone and walked through.

## 10. Prior art
Researcher report (2026-12-11):
- **Adopted — cap on active habits** (Streaks: caps tracked tasks, the developer credits the limit for completion;
  https://thesweetsetup.com/apps/best-habit-tracking-app-ios/, https://www.tapsmart.com/features/the-classic-app-streaks/)
  → at most 5 per chain, start with 1–3.
- **Adopted — forgiving streaks, no loss framing** (Finch-style grace; https://smashingmagazine.com/2026/02/designing-streak-system-ux-psychology/,
  https://mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs.md) → one forgiven miss per 7 days,
  "Kezdjük újra", best streak kept.
- **Adopted — derive auto-checks from own logged data at read time**, HealthKit background delivery only as a nudge
  (https://developer.apple.com/documentation/healthkit/executing-observer-queries.md) → server evaluator, no background
  dependence.
- **Adopted — Today-first placement, no new tab**, guided setup ending in one commitment (Streaks, Apple Fitness rings,
  https://www.macstories.net/reviews/achieving-personal-goals-with-streaks/).
- **Deferred — interactive widget / Control Center via AppIntent** (unverified Apple specifics; follow-up).
- **Rejected — Live Activity** for a standing daily list (fits only time-boxed sessions).

## 11. Codebase terrain
- **Backend** `backend/src/main/java/io/mrkuhne/mezo/feature/habit/` — `HabitController` (14 ops, `api/feature/habit/habit.yml`),
  `HabitService.getDay` (lazy row creation; side effect on read), `HabitEvaluator` (~66-80: intraday / end-of-day
  metrics; `SUPPORTED_METRICS`), `HabitJob` (00:10 close, formation sweep), `HabitFormationEstimator`,
  `HabitFrameworkValidator` (FOGG needs anchor + celebration; CLEAR needs cue/craving/reward), `HabitAiService`
  (propose-only, 503 `HABIT_AI_UNAVAILABLE`), `HabitCatalogService.ensureCatalog` (seeds `content/habit-catalog.json`
  on first touch; soft-deleted defs never re-imported). XP removed in `mezo-r36n9.97.5`; `xp` field is dead weight.
- **Readers of `habit_day`:** `character/service/CharacterSignalReads.java:327`, `proactive/.../FeatureAbandonmentDetector`,
  `companion/flags/.../MomentumAtRiskRule` (absence = zero), `companion/service/MetricSeriesService` (`HABITS_DONE`),
  `WeeklyScoreRepository`, `PersonalRecordSource`, `PracticeTools`. Cleaning old habits changes their inputs (for the
  better: fewer fake misses).
- **iOS client:** habit ops not whitelisted in `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml`; re-sync
  the contract first (copy was behind `api/openapi.yml`).
- **Rutin wizard:** `BoopCore/Rutin/RutinFlow.swift` (`RutinStep`, `numbered`), `ios/Boop/Rutin/RutinSteps.swift`
  (`RTWizard`, `RTStepFrame`, `RTJovahagy` recap rows), `RutinDraft.swift` (versioned, migrate on step insert),
  `RutinModel.approve()` → `POST /api/seasons/rutin`, then `afterApprove` best-effort (`RutinFoodModel.swift:244`);
  Rutin page tiles in `RutinHub.swift` (~:340). Latest inserted-step example: `RutinArany.swift`.
- **Ma:** `ios/Boop/Ma/MaSections.swift` (`maSections`, unit-tested order), rendered in `MaPage.swift` (~:224-244).
  The timeline (`DayTimeline.swift`) has no habit kind — a standalone section is cheaper than timeline plumbing.
- **Szakértők:** `SzakertokCards.swift:312-337` (Megtartom / Elengedem; toast "beépül a rutinodba"),
  `CouncilExperimentService.java:140-152` (`keep` only records the decision + an observation).
- **Reminders pattern:** `ios/Boop/Nap/BedtimeReminder.swift`, `Ritmus` reminders, `ios/Boop/Emlekeztetok/`.
- **Retired web (to port, read via `git show a88c6327a^:<path>`):** `features/today/pages/NapRutinPage.tsx`,
  `features/today/logic/{habitAction,habitCelebration,chainPrompt}.ts`, `features/me/pages/{RoutineWizardPage,HabitEditPage,ChainPage,HabitPage,RutinHubPage}.tsx`,
  `features/me/logic/{chainStacking,habitAnchors,habitEffort,habitFormation,routineSentence}.ts`,
  `data/habit/habitFrameworkRules.ts`, `features/me/sheets/AiSuggestSheet.tsx`.
- **Traps:** CODEMAP regenerate after every merge; ArchUnit layers; Testcontainers for ITs; derived habits cannot be
  hand-ticked (409 `HABIT_NOT_MANUAL`); seed import on first catalog touch; Rutin draft index shift; the name "Rutin" is
  the plan — never call habits "rutin" in visible copy (Reggeli lánc / Esti lánc / Szokások).

## 12. Left to the builder
Exact layout and motion (decided in the simulator spike), copy polish, icon set for habits, how the effort grid maps to
the stored number, the Rutin "Láncaid" proposal rules beyond the examples, where Boop's chat links into the room.
