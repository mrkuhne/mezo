# Atlas: „Mozgást észleltem” — brief, design and plan

Date: 2026-12-27 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.547` · Decision:
#329 · Size: medium (one feature). OKs: the content list (**given 2026-12-27**), then the look together with the plan
(§7), which is the go (**given 2026-12-27**, with the three pills). Built; what differs is in §8.

## 1. Feladatlap (`/flow` fields)

- **Cél:** Atlas notices from the Apple Health data it can read that he probably moved, asks, and he says what it was.
- **Miért:** the ring's app asked „add activity” while Atlas said nothing.
- **Az ő szavai:** „hogy ha mozgást érzékelünk a megkapott pulzus és hrv és mindenféle adatokból az apple healthen
  keresztüll, akkor feldobjuk, hogy észlelütmnk egy mozgást és beállíthatja a user hog az mi volt” · on the list: „jó így”.
- **Hol és mi a baj:** Atlas only imports finished Health workouts. An unmatched one shows silently on Aznapi mozgás;
  movement with no workout is never noticed.
- **Marad:** the sport log, the evening's watch pre-fill, Aznapi mozgás, the burned-energy rule, #327's Ma layout
  (one lead card, one filled button, no permanent movement tile). Nothing is ever logged without his tap.
- **Amit megnéztem:** §5. **Not looked at:** his real data (no database or phone access from the cloud session).
- **Teszt:** `MovementDetectorTests` (new, first); server: §7 step 1.
- **Minta:** `PMaTanulasCard` (conditional card on Ma), `SportLogSheet` (sheet, outbox save).
- **Az én ötletem:** the walk does not raise the food budget; no question in kímélő mód; the off switch (all in the agreed list).
- **Mekkora:** one session on the Mac plus his look OK; no new spending.

### The agreed content list

| Information or action | Place |
|---|---|
| „Mozgást észleltem”, from–to | lead of the card |
| „Mi volt ez?” · „Nem edzés volt” | front |
| Sport kind (guess preselected, „Séta” is new) · start and length · effort · average pulse and estimated kcal | the sheet |
| Off switch | settings |
| Pulse chart, HRV | dropped |

In the app only: no notification in the first round.

## 2. The rule

A pure function in BoopCore, `MovementDetector`; no I/O. Input: heart-rate and step samples, workouts, logged sessions,
sleep, resting pulse, age. Output: episodes. **It runs on the phone**, which already reads raw samples
(`HealthReader.readSamples`), so no step series has to be sent to the server and no new Health permission is needed.
(The owner was told the phone would have to send step times; this is simpler and changes nothing he sees.)

**Two sources of a question**
1. **Imported:** a Health workout of at least 10 minutes that matches no logged session. *Calibrated on the phone,
   2026-12-28:* a ring files every calm stroll as a workout by itself, several a day, so a walk or a workout without a
   sport's name also needs an average pulse at the bar of source 2. A named sport asks at any pulse.
2. **Detected:** at least 10 minutes with pulse at or above `rest + 40 % × (220 − age − rest)` **and** steps in the same
   minutes; gaps up to 3 minutes are bridged. Pulse without steps never asks.

**Never asks:** the episode ended less than 20 minutes ago · it overlaps a workout, a logged, running or finished
session, or sleep · it was answered or dismissed · it started before yesterday 00:00 · kímélő mód is on · the switch is
off · age or resting pulse unknown (source 1 still works). One card at a time, the earliest first, with
its day and clock times and how many more follow (owner, 2026-12-28: „mi van ha több lesz … egész nap edzem 5x”; before that
the newest was shown, without a time).

**These numbers are a proposal, not measured.** Plan step 2 calibrates them on real days, counts only.

**Guess for the kind:** an imported type that names a sport keeps it. A detected episode is „Futás” from 140 steps a
minute, else „Séta”. He can always change it.

**Late ring workout:** if a workout arrives after he answered, the logged session absorbs it (§4.3). If it arrives before,
the imported question replaces the detected one for the same time.

## 3. The look, against the six rules of `design-taste`

**Card on Ma**, today only, directly under the lead card:

```
[clay figure]  Mozgást észleltem
               (42 perc) (♥ 118) (210 kcal)        ← three pills, his change of 2026-12-27
[ Mi volt ez? ]        [ Nem edzés volt ]
```

**Sheet „Mi volt ez?”** (`SportLogSheet` with a new `detected` entry, Edzés rose): kind picker · start · length ·
effort · one quiet line „átlagpulzus 118, körülbelül 210 kcal” · „Mentés” as the foot. The existing title line shows the
clock time. The sets, shoulder and note fields behave as today. Example values are invented.

| Rule | How it is met | Risk to check on the still |
|---|---|---|
| 1 One hero | Ma keeps its lead card; this one is white, both buttons are quiet (`PCSecondaryButton`) | two buttons may outweigh the lead |
| 2 No filler | title + the three measured facts as pills, nothing else | — |
| 3 Nothing twice | the clock time is only in the sheet and in the VoiceOver label | the sheet's title must not repeat the start field |
| 4 No unexplained label | whole words, no „HR”, no confidence percent | — |
| 5 One unit | three different facts, each once, each in its own pill; no progress measure | — |
| 6 Distinct sections | same skeleton as its sibling cards | must not read as part of the lead card |

**States:** nothing to ask → no card, no gap · dismissed → the card leaves with „Visszavonom” for a few seconds · saved →
leaves at once, also offline (outbox) · Health unreadable → no card, no error · older than today → „Tegnap …”.
Largest text: figure above, buttons under each other. VoiceOver: „Mozgást észleltem, ma 17 óra 10-től 17 óra 52-ig”,
then the two buttons. The old look gets no card.

## 4. What changes under it

1. **A 13th sport kind, `walking` („Séta”)**: contract patterns (`train.yml`, `season.yml`), the three database checks
   (Liquibase, as `202612181000_…_sport_kind_yoga.sql`), MET row, names, muscle table, `SportKind`, icons, the chat's list.
2. **A walk does not raise the food budget.** In `WorkoutWindowQueryService` a `walking` session is left out of
   `plannedKcal` and `extraKcal`, and **before `nearestPlan`**: that matcher goes by clock time, so a walk could
   otherwise take a planned volleyball slot. The day's burned energy comes from Health and stays as it is.
3. **No double load.** `WorkoutReconciler` also needs the kind to fit, so „strength” answered as „Röplabda” would count
   twice. New: when the two windows overlap by at least 80 % of the longer one, a logged *sport* matches whatever the kind.
4. **Health types that arrive as `other`** (swimming, hiking, football, basketball, tennis) get their names in
   `HealthKitReader` and `WorkoutMapper`, so the guess is right.
5. **Answers and dismissals** are remembered on the phone per user (start–end, 14 days). A later episode that overlaps a
   remembered one by half does not ask again. No server table.

Not in this round: notification, Core Motion (needs a new permission; the next step if driving or false questions turn
out to be a problem), learning from corrections, the Watch app, Aznapi mozgás as a second entry point.

## 5. Codebase terrain

- Health in: `BoopCore/Health/HealthKitReader.swift` (raw samples, 5-minute pulse buckets), `HealthSync.swift`,
  `HealthBackground.swift` (pulse does not wake the app; a locked phone skips) → **detect after a sync and on foreground**,
  never at launch before the first frame.
- Sport log: `ios/Boop/Sport/SportSheets.swift` + `Porcelan/Sport/PSportSheets.swift`. Trap: with a Health pre-fill the
  kind and length controls are hidden, and `save()` uses today's date; the new entry must show both and send its own
  date and time.
- Ma: `Porcelan/Ma/PMaPage.swift`, `Ma/MaSections.swift`. Today's evening card can offer the same workout
  (`SportReadService.tonight()`, `RECORDED`): see §8.
- Server: `WorkoutReconciler`, `WorkoutOverlap` (ring and watch copies count once), `RecoveryPeriodService` (kímélő mód).
- Traps: phone-local day vs. the server's `Europe/Budapest`; a ring user has a night pulse, not a resting one
  (`PulseBasis`); the threshold must use the one he has.

## 6. Prior art

Oura, WHOOP and the Oura export are from **search summaries**; their sites were not reachable from the session.

- Oura: at least 10 minutes, a card on the first screen, confirm / edit / dismiss → adopted.
  <https://support.ouraring.com/hc/en-us/articles/360063022993-Automatic-Activity-Detection>
- WHOOP: 15 minutes of raised pulse, logs only after it has ended, can be switched off → the last two adopted.
  <https://support.whoop.com/hc/en-us/articles/360046006574-Why-Didn-t-My-Activity-Auto-Detect->
- Oura to Apple Health: pulse yes, daytime HRV most likely not → HRV is not used. Whether an *unconfirmed* activity is
  written is unknown. <https://support.ouraring.com/hc/en-us/articles/360025438734-Apple-Health-Integration>
- Apple (read): background delivery frequency is a maximum, steps at most hourly → the question comes late, never live.
  <https://developer.apple.com/documentation/healthkit/hkhealthstore/enablebackgrounddelivery(for:frequency:withcompletion:)>
- Core Motion history (read), 7 days back → later. <https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager/queryactivitystarting(from:to:to:withhandler:)>

## 7. Plan

0. **Look (Mac):** issue + claim; the card and the sheet as a spike with invented data (`-pMaOpen mozgas`); own
   walk-through; the `design-taste` matrix (iPhone SE and 17 Pro Max × default and largest text × no card / detected /
   imported) scored by a separate agent; fix every *súlyos*; show him. **His OK covers this plan too.**
1. **Server, test first:** kind `walking`; a walk leaves the food target and the planned slot untouched; the 80 % match;
   nothing counted twice. Focused ITs + `ArchitectureTest`.
2. **Detector, test first:** walk, run, pulse without steps, gaps, overlap with each excluded thing, unknown age,
   midnight, daylight-saving change, ring-only pulse, workout arriving later. Then calibration on his phone in a DEBUG
   screen: episodes per day over 14 days. Counts only, nothing leaves the phone, no value is written down. Target: at
   most about one unjustified question in three days; if missed, raise the bar, not the number of cards.
3. **App:** type names, remembered answers, card, sheet entry, settings switch, undo.
4. **Finish:** review of what the look review did not see, gates, docs (`boop-ios.md`, `train.md`, feature index,
   roadmap, decision number), merge, deploy, phone install, live check, report.

### Kész, ha…
- [ ] A 40-minute walk with raised pulse and steps shows one card; saving it as „Séta” shows it on Aznapi mozgás once.
- [ ] That walk leaves the day's food target and the planned sport slot unchanged (server test).
- [ ] A dismissed episode never returns, also after a restart and when the ring's workout arrives later.
- [ ] No question for: pulse without steps, sleep, a gym session, a logged session, kímélő mód, switch off.
- [ ] An imported workout answered with another kind counts once in the load and the burned energy.
- [ ] Every cell of the matrix has no *súlyos* problem; VoiceOver order right; swipe-back and Reduce Motion fine.
- [ ] Offline save arrives later exactly once; detection never delays launch or the first frame of Ma.
- [ ] Backend and iOS gates, `gen-codemap`, `lint-docs` green; docs updated; `IZLES.md` checked.
- [ ] Merged, deployed, installed on the phone and walked through.

### Amire most adsz engedélyt (at the look OK)
Merge to main, server deploy (a database rule extended with „séta”; no existing row changes), phone install, the 14-day
calibration on the phone. He unlocks the phone for the install. No cost.

## 8. Built differently from the plan

- The card shows length, average pulse and energy as three pills instead of the from–to line (owner, 2026-12-27).
- The question does **not** stay away when Sport offers the same workout: Ma shows no such offer. Instead an answer under
  any name claims that workout, so Sport stops offering it, and a log made anywhere refreshes the question.
- A logged session without a clock time silences its whole day.
- A **planned** walk raises no budget either (weekly base, day target, pending preview), fills no other sport's place in the
  weekly count and makes no training day.
- The calibration is a console line (`-mozgasSzamlalo YES`), not a screen.

## 9. Changed on 2026-12-30 (`mezo-r36n9.587`, decision #TBD)

Two rules above no longer hold. „Pulse without steps never asks” (§7) missed every ski day until it was accepted in the ring's
own app, so raised pulse for ≥ 20 min asks too (a short known time inside it no longer silences it); and the question now also comes as a notification. How both work:
`docs/features/boop-ios.md` §9 *the noticed movement* and *The movement notification*.
