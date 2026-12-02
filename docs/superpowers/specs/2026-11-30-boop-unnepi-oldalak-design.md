# Boop — ceremonial result pages (workout close, meal log)

**Issue:** `mezo-r36n9.240` · **Date:** 2026-11-30 · **Status:** approved by the owner (2026-11-30; look approved on the simulator spike, §12)
**Reference picture** (invented numbers; old workout, old meal, today's Boop close with 0 sets):
[`assets/unnepi-oldalak/regi-es-mostani.png`](assets/unnepi-oldalak/regi-es-mostani.png)

Items marked **(call)** are our calls, not owner decisions.

## 1. Why

The owner: "régen egy nagyon szép ünnepélyes oldal volt rá meg a kaja logolásra is és most mindkettő elveszett.
ezeket szeretném visszakapni". Boop's `WorkoutCeremony` deliberately dropped the old page's stars, so the festive part
is gone. A meal log ends in a toast.

## 2. Goals, non-goals, anti-goals

**Goals.** A staged gym close led by five gold stars. A short sheet with the score and stars after each scored meal.
Both feel like one family, in the Napkelte look.

**Non-goals.** XP, levels, quests, sport (#126), Watch, sharing, results of earlier days, new AI text, and server changes.

**Anti-goals.** A meal moment that wears out at 4–6 a day; a score we do not have; text that shames; waiting for AI or
the network; a replay when a result is reopened; stars lost for a skipped exercise (the player promises „az összegzés
nem büntet érte").

## 3. Owner decisions

| # | Decision |
|---|---|
| 153 | The gold stars come back on both pages, without XP or levels. |
| 154 | Workout: **A · Arany ív**. The star arc lights up while the orb rises and fills below it; details are on a second step. The meal keeps the old sheet's layout in the same look. |
| 157 | The look and motion of the simulator spike are approved (§12). |

## 4. Workout close

### 4.1 Step one — the ceremony (full screen)

Top to bottom:
1. Eyebrow: „Edzés lezárva · N perc". The minutes are fixed when the page opens **(call)**; today they keep rising.
2. **Star arc:** five gold stars, the middle one largest, with half stars. Unlit stars are faint outlines. No star number.
3. **Orb:** below the arc, it rises over the painted sky and fills to the same 0–1 ratio as the stars. This replaces
   both the old gold bar and today's fill by set count.
4. **Verdict** (§4.3).
5. **Record card**, only with records: „Ez a tiéd mostantól", then one row per record. `mezo-r36n9.235` owns the rows'
   content and look (its spec, §5.9); this page only places them.
6. **Numbers card:** sets, reps, kg moved, as today.
7. **Részletek**, the one primary button.

Gold is only for the stars and records, the second use of gold on this page. This changes the header rule in
`WorkoutCeremony.swift`. It needs a drawn star in the kit (`BoopDesign/Napkelte`): no emoji or SF Symbol, and full, half
and outline states. The meal sheet uses the same star.

### 4.2 Step two — Részletek

It replaces step one in the same cover, with no second cover:
1. Small stars and the verdict as a recap.
2. **kcal hero**, only when the server has sent it, with today's source label (estimate or watch). It may arrive late
   and fade in. It makes no „ennyivel többet ehetsz" claim, because the day budget has its own rule **(call)**.
3. **Muscles:** today's body map and up to five rows (sets per muscle), without their own stars **(call)**.
4. **„Hogy ment?"** becomes a real note (§4.5).
5. „Vissza a mai napra" (primary) and „Vissza az értékeléshez" (quiet). Going back shows step one settled.
6. Small print: „A csillagok a tervezett szettekből, ismétlésekből és súlyból számolnak."

An empty section is left out. After a close, step two always has the note and the way out; the review has only the way out. Any other way out (system dismiss) also ends
the workout, as today.

### 4.3 Stars and verdict

A pure function in `BoopCore`, calculated on the phone, offline too. It uses **exercises not skipped** and the **main
part** of each set (no technique legs). Set *i* is compared with `plan(at: i)`, over `setCount` sets per exercise.
Warm-ups never count: `PlannedExercise` already drops them (`TrainModels.swift:194`). Older saved sessions may still
have one, so the function also ignores any with kind `.warmup`.

| Share | Done | Target |
|---|---|---|
| Sets | logged sets | planned sets (`setCount`) |
| Reps | reps of logged sets whose slot has target reps | target reps of all such slots |
| Weight | kg × reps of logged sets whose slot has target reps and target kg > 0 | target kg × target reps of all such slots |

- Each share is capped at 1. A share whose **target is 0 is left out**; the ratio is the mean of the rest. The web
  version counted it as 0, so a perfect bodyweight workout could not reach five stars.
- A technique slot that was never started still counts with its main part's targets, like any unfinished set.
- A missing logged kg counts as 0 only where the slot has a kg target; otherwise the slot is not in the weight share.
- Nothing new is stored: the review recalculates from the same `WorkoutSession`. The phone saves all of it, with skips
  and adjustments (`EdzesStore.FinishedWorkout`), so the stars match.
- Sets added or dropped in the gym change the target through `setCount`, as today.
- Stars are `round(ratio × 10) / 2`, in halves, minimum 0.5 once a set counts.
- **Skipped** is neutral, even if some of its sets were logged: those sets stay in the numbers card and records, but do
  not change the stars. **Unfinished** sets (ending early) do lower them.
- A swapped exercise uses its current plan.
- **No counted set:** no star row or orb fill, verdict „Rögzítve.". If only skipped exercises have logged sets, the
  other sections still show.

| Stars | Verdict |
|---|---|
| 5 | Hibátlan nap. |
| 4–4.5 | Erős nap. |
| 3–3.5 | Rendben volt. |
| 1.5–2.5 | Elindult. |
| 0.5–1 | Ez is számít. |

The stars and verdict use the same value. The old „Ma nem jött össze." does not return. Today's subtitle (sets done,
records) stays under the verdict.

### 4.4 Motion

One pass, about 2.7 s, driven by one clock:

| Time | What happens |
|---|---|
| 0–1.7 s | the sky warms, the orb rises and fills, stars light left to right up to the result |
| ~1.75 s | verdict |
| ~2.05 s | cards, numbers count up |
| ~2.35 s | record card settles in |
| 2.7 s | button |

- A tap anywhere during the pass jumps to the final state and triggers nothing else.
- One success haptic when the last earned star lights, or on skip if it has not played. None with no stars.
- **Reduce Motion:** final state at once, no pass, and one success haptic when stars are shown.
- The frame clock **stops after the pass** (today it keeps running). Returning from step two does not replay it.
- „Megnézem a mai eredményt" opens settled, without haptic. Its step two has **no note row**, as today, and its way out
  says „Vissza".

### 4.5 Closing note

The row opens a native sheet from the ceremony, with a text field (up to 1000 characters). Saving queues the existing
`.workoutNote` outbox item with `exerciseId: nil`, so it works offline. The workout can already be finished by then.
Saving again overwrites the note, and an empty note clears it. The saved text stays on the row while the ceremony is
open. Closing the sheet without saving drops the edit. Closing this sheet must never close the ceremony, because that
would end the workout; test it. Showing the note later is out of scope **(call)**.

### 4.6 Readability (first half of `mezo-r36n9.243`)

The sky scrolls away with the page, or cards sit on a solid enough ground; the spike decides. Text stays readable while
scrolled, on iPhone SE and at the largest text size. The kcal value never breaks mid-number. Large text must not cut off
the stars. The player's rest clock stays in `.243`.

## 5. Meal moment

### 5.1 When

| Save | Result |
|---|---|
| New meal with a score: composer (from „+", Ma or Étel), ready card, one-tap recipe, „Mentem, és rögzítem mára" | **meal sheet**, no success toast |
| Drink, or the server sent no score | today's toast |
| Correction | today's toast |
| Saved offline or failed | today's messages; no sheet |
| A parked draft, later confirmed and saved | meal sheet at the confirming tap |

The score is `Meal.score` (0–1) from the save response, shown as points by the existing `mealPoints` (×100, rounded;
`EtelLogic.swift:184`). Only `nil` means there is no score; nothing waits for the coach. A score of 0 is still a score. The sheet
never opens from a background sync, because only a confirming tap saves a meal. Messages in today's success toast that
still matter stay as a quiet line: „a fotó még a telefonon vár" and „<recept> elmentve".

### 5.2 The sheet

A native sheet, sized to its content, over the page he was on:
1. Eyebrow „A napod része lett", the meal's name, and the time it was eaten.
2. **Score ring with 0–100 points** **(call)**. Boop shows meal scores this way (`EtelScoreRing`); the web used 8,3 / 10.
   Label: „Boop értékelése".
3. Five whole stars: `clamp(1, 5, ceil(points / 20))`, where points are the rounded number shown in the ring (83 → 5,
   74 → 4, 52 → 3, 0 → 1).
4. Verdict: 5 „Hibátlan választás." · 4 „Erős tányér." · 3 „Rendben van." · 2 „Ez is számít." · 1 „Rögzítve — minden
   adat segít."
5. Four values: kcal, fehérje, szénhidrát, zsír.
6. „Vissza a naphoz" (quiet) and „Részletek" (primary). Swiping down does the same as „Vissza a naphoz".

At the largest text size the content scrolls and the buttons can always be reached.

**Részletek** closes the sheet, then opens the meal's existing page (`MealDetailPage`) on that meal, over the same page.
Closing it returns there. This also works from „+" outside Étel, where no Étel store exists yet, and for a ready card
from an earlier day. The page opens **at once from the saved meal**; the store loads behind it, and parts that need it
appear as they load. It must use the meal's own day. Edit and delete must still work there, or the spec comes back to the owner.

### 5.3 Motion

After the sheet lands, one pass of about 1 s fills the ring, lights the stars, counts up the values, then shows the
verdict and buttons. The whole moment is about 1.5 s. A tap skips the pass. There is one light haptic. Reduce Motion shows
the final state with that haptic. The frame clock stops after the pass.

### 5.4 Presentation

The composer or other sheet must be gone before this one opens. It is never drawn as an overlay inside another sheet
(#143). It appears on every route in §5.1, including one-tap logging from the full-screen recipe page. One shared piece
handles presentation, not a copy per screen. When a save finishes after he has left the page, the toast is enough.

## 6. States and quality bar

- **Offline:** the workout page works fully without kcal. Meals follow §5.1.
- **Loading or error:** neither page has either state, because the data is already on the phone. Late kcal fades in.
- **VoiceOver:** the stars are one element („4 és fél csillag az ötből"), as are the ring and each value. Focus starts
  on the stars (the verdict if there are none). Final values are read during the pass, and the double-tap gesture does
  not need to skip it.
- **Dynamic Type** at the largest sizes, iPhone SE width, Hungarian decimal comma and number grouping.
- **Performance:** no dropped frames visible on the pass (check on the phone). Only the moving parts redraw.
- No emoji and no „Mezo" in any visible string.

## 7. Approaches

| Approach | Trade-off | Verdict |
|---|---|---|
| **A · Gold arc over the rising orb, two steps** | Returns the old key moment and fits Boop. Not an exact copy: the orb replaces the bar. | **Picked by the owner** |
| B · The old dark-gold page 1:1 | Closest to the old one, but clashes with the rest of the app. | Rejected |
| C · Star wreath around the orb, one scrolling page | Simpler but less ceremonial; the arc disappears. | Rejected |

The meal had one sensible layout, the old short sheet. A full page would wear out, and a toast is what he is missing.

## 8. Order and other work

1. **Simulator spike, owner OK** before the plan: the workout pass (4.5 stars with two records; 3 stars without;
   bodyweight 5; no sets), step two, the settled review, and the meal sheet (5 stars, 2 stars, photo-waiting line). Show
   the largest text size, iPhone SE and Reduce Motion too. Use invented numbers and a throwaway branch.
2. **Workout part.** It shares `WorkoutCeremony.swift` with `.235`. Keep the record rows in one self-contained view.
   **Neither waits for the other:** whoever merges second rebases and keeps `.235`'s approved rows. Without `.235`, use today's rows. Check the „Owns"
   lists of player work in progress (`.234`, `.125`, `.15`) before touching `EdzesRoom.swift` or `WorkoutPlayer.swift`.
3. **Meal part.** It needs `Composer.swift`, `EtelRoom.swift`, `ShellView.swift`, `RecipeDetail.swift` and possibly
   `MealDetailPage.swift`. `.227` owns some of these now, and `.229` will own all of `ios/Boop/Etel/**` once it starts.
   `.227` had not merged on 2026-11-30.
   Build this after it merges and **not at the same time as `.229`**. The two parts can ship separately.

Acceptance beyond this spec: finish a workout on the simulator through **every** route, especially the last set followed
by the three questions, and confirm that the page appears. Only the menu route with no sets was checked on 2026-11-30.

**Left to the builder:** animation APIs, exact sizes and colours within the approved spike, file layout, how the saved
meal reaches the presenter, and how the meal page gets its store.

## 9. Prior art

The report's web sources were Apple HIG pages. Its app comparisons came from memory and are unverified.
- **Adopted:** short, meaningful haptics, with a light one for meals
  ([HIG](https://developer.apple.com/design/human-interface-guidelines/playing-haptics)). Reduce Motion keeps the
  information and drops the movement ([HIG](https://developer.apple.com/design/human-interface-guidelines/motion)).
  Ceremony length follows how rare the moment is, it can be skipped, never replays, and never waits for AI.
- **Not adopted:** the suggested 1.2–1.8 s workout pass. The owner wants the old ceremony back, so its 2.7 s stays and a
  tap skips it. Also not a quiet inline meal reveal: he asked for the page. An animated `MeshGradient` sky is not needed,
  since the painted sky is Boop's look ([WWDC24](https://developer.apple.com/videos/play/wwdc2024/10151/)).
- **In this repo:** [`2026-09-15-ceremony-pattern.md`](../../design_2.0/2026-09-15-ceremony-pattern.md),
  [`2026-09-22-jutalomoldalak-design.md`](2026-09-22-jutalomoldalak-design.md), and the prototype `uveg-reteg.html`
  (`#cer-gym`, `#cer-etel`). The web code is in git history at `a88c6327a^`, in `cerScore.ts`, `mealCeremony.ts`,
  `WorkoutCeremony.tsx` and `FuelMealCeremony.tsx`.

## 10. Codebase terrain

**Affected:** Boop Edzés and Étel, the shell, and the `BoopDesign` and `BoopCore` kits. No contract or backend change.

| Where | What |
|---|---|
| `ios/Boop/Edzes/WorkoutCeremony.swift` | today's page: one `TimelineView` pass, reveal by progress, review mode (`finishedAt`) |
| `ios/Boop/Edzes/EdzesRoom.swift:240-277`, `866-895` | phases and covers, `sendFinish`, `finishWorkout`; `:268` the note that does nothing |
| `ios/Boop/Edzes/WorkoutPlayer.swift` | `onFinish()` at 682, 758, 841, 849, 857, 1068, 1076 |
| `BoopCore/Train/WorkoutSession.swift:148-160`, `291` | `setCount`, `plan(at:)`, `progress` |
| `BoopCore/Train/TrainClient.swift:559-573` | the workout note is already sent |
| `ios/Boop/Etel/Composer.swift:47`, `466-490`, `982` | `SaveOutcome` carries only text; the saved `Meal` is dropped |
| Composer hosts | `EtelRoom.swift:947`, `ShellView.swift:145`; `MealDetailPage.swift:46` only corrects, so no sheet |
| `ios/Boop/Etel/EtelRoom.swift:469-481`, `519-535`, `1149` | one-tap recipe, ready card, save and log; `RecipeDetail.swift:386` also logs |

**Traps**
- The finish is queued when the ceremony **opens**. Closing the cover in any way calls `finishWorkout()`. Never run
  `endIfFinishedOnServer()` while the ceremony is up.
- The workout's kcal arrives later through `edzesTick`.
- `finishWorkout()` clears the session. The note must be queued with its ref before then.
- A full-screen cover hides the room's sheets and toasts, so the note sheet belongs to the ceremony.
- Three saves skip the composer model: the ready card (`saveCard`), recipe logging (`logRecipe`, called from the recipe
  page) and save-and-log (also `logRecipe`). The server returns the `Meal` each time, but these functions keep only text,
  so their results must also carry it.

## 11. Kész, ha…

- [ ] Spike approved; every state in §8 built as approved.
- [ ] Tests for the star maths: perfect, partial, bodyweight, mixed, skipped (with and without logged sets), extra and
      dropped sets, technique legs, no sets, verdict limits; meal 0, 20, 21, 52, 74, 83, 100.
- [ ] The page appears through every workout finish route; every row of §5.1 is checked.
- [ ] No replay on return or review; tap to skip and Reduce Motion work; the clock stops after the pass.
- [ ] The note is saved online and offline.
- [ ] iPhone SE, largest text, VoiceOver, and readable when scrolled (`.243`, first half).
- [ ] `.235`'s record rows kept; every field in today's result page is still there.
- [ ] BoopKit and Boop tests, codemap, doc lint and a fresh review are green. Docs, handbook and one Notion sync done.
- [ ] Merged, installed on the phone, then a real workout and a real meal checked there.

## 12. Approved look (simulator spike, 2026-11-30)

The owner approved round 1 after it was opened on the iPhone 17 Pro Max simulator (#157): „fú nagyon tetszik … ezek a
csillagok meg ahogy töltődik a boop szerintem baromi menő!” No changes were asked for.

**Executable reference:** branch `spike/boop-unnepi-oldalak`, commit `8f890d8e6`, `ios/Boop/UnnepiSpike/**`. It is
throwaway code: **never merge it**. Open the state list with `-preview shell -previewHome etel -previewUnnepi YES`.

| Picture (invented numbers) | Shows |
|---|---|
| [`1-edzes-menet.png`](assets/unnepi-oldalak/1-edzes-menet.png) | The workout pass |
| [`2-edzes-allapotok.png`](assets/unnepi-oldalak/2-edzes-allapotok.png) | Workout states |
| [`3-etkezes.png`](assets/unnepi-oldalak/3-etkezes.png) | The meal sheet |
| [`4-kis-telefon-nagy-betu.png`](assets/unnepi-oldalak/4-kis-telefon-nagy-betu.png) | Small phone and largest text |

**Timing.** One clock drives everything. Workout: 2.7 s in total; stars 0.45–1.7 s, verdict 1.75 s, cards 2.05 s, record
card 2.35 s, button over the last 0.3 s. Meal: 0.5 s for the sheet to land, then a 1.0 s pass.

**Choices beyond the spec**

- Put to the owner as theirs to decide, with a plain OK accepting them; none was objected to: no „kg megmozgatva” cell
  when no weight was moved (the no-set state still shows 0); a larger stage when there are no records; a green meal
  ring, because gold is only for stars and records.
- Described to the owner, not asked separately: five stars get one extra joint shower of sparks.
- **(call)** Not raised separately: the buttons are pinned at the bottom; at accessibility text sizes, step two's
  quiet button scrolls with the page.
- **(call)** Readability: the sky scrolls away with the page, the cards are nearly solid, and a dark veil covers the
  status bar once scrolled. Text size is capped at `.large` for the meal number and `.accessibility1` for the workout
  verdict.
- The closing record rows of `.235` sit inside a new gold card.

**Checked in the simulator:** one recorded pass of a workout and one of a meal, with a still picture after each;
tap-to-skip on both pages, slowed 6× (workout) and 12× (meal); workout step two, back without a replay, and „Vissza a
mai napra”; Reduce Motion on the workout only, through the spike's own switch; selected iPhone SE, largest-text and
scrolled views.

**Not checked; the build must cover these:** haptics, VoiceOver, a real phone and its frame rate (performance was not
measured), the system Reduce Motion setting, Reduce Motion on the meal, every state at the largest text size, the note
sheet by hand, the late kcal fade by eye, the meal's „Részletek” and swipe-down. Two taps at normal speed did not skip
the pass. The cause is unproven, so retest this on the phone. The last-set finish route is also untested (a build task).

**Stand-ins:** the note stays in the spike's memory, and the meal's „Részletek” opens an explanation page.

**For the plan:** today's muscle rows are grouped by raw key, so one Hungarian name („Hát”) can appear twice.

**Later idea, not in scope:** the owner would like to reuse the stars and the filling orb elsewhere. No place was
chosen; this is tracked in `mezo-r36n9.246`.
