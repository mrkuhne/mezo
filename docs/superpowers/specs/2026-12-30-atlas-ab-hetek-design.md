# Atlas: A–B weeks in a training block — design

Date: 2026-12-30 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.593` ·
Decision: #TBD · Size: **large** (two OKs: this spec; the look together with the plan) · Status: **OK 1 given 2026-12-30** („jó így igen, építsük meg”); next the look with the plan

## 1. What and why

- **Goal:** a block can alternate two weekly plans. Week 1 is an A week, week 2 a B week, and so on.
- **His words:** „nekem tetszik az A - B hét. inkább tervezzük meg és csináljuk meg, hogy lehessen A B hetet csinálni.”
- **His case:** five gym days, four workouts. A week: A · Kar 1 · B · Kar 2 · A. B week: B · Kar 1 · A · Kar 2 · B.
- **Today:** a block has one weekly pattern. The planned workout is the first template day whose weekday label matches
  (`WorkoutService.effectiveTemplate`).
- **Stays:** every existing block, template and custom workout behaves exactly as now.

## 2. Decided by the owner (2026-12-30)

1. **The calendar decides**, not a queue: „naptár szerint”. A missed workout does not shift the later ones.
2. **When an amount may grow:** „emeljen amikor újra ugyanahhoz az edzéshez érsz. de ha van gyakorlat ami A és B héten is
   van, akkor annál hetente az előző edzéshez képest”.

## 3. The rules

**Which week it is.** Odd block week = A, even = B, from the one week number (`MesoWeeks`). An A–B block starts on a
Monday, so the letter never flips mid-week. A pause or a recovery return moves the start by whole weeks, so the letter
moves with it. A light week keeps its letter.

**One workout, many days.** A workout is built once and can stand on several days. An edit applies to every day that holds
it. „Külön másolat” breaks the link for one day. On turning A–B on, the B week starts as the same days as the A week.

**Growth (owner rule 2).**
- *Weight and reps:* compared with the previous time the **same workout** was done, whatever weekday or letter.
- *Sets:* the weekly review only touches workouts that are planned in the coming week, and judges each from its own last
  occurrence. A workout that is in both weeks can therefore grow weekly, one that is only in the A (or B) week every
  second week. One raise per exercise per week, also when the workout comes twice in it.
- In his plan A and B are both in every week (once or twice), so all four workouts grow weekly.
- *Ceiling:* a raise must keep **both** weeks under the muscle's ceiling, counting how often the workout occurs in each.
- *Planned against logged:* last week's log is compared with last week's own letter, never with the other one.
- Reductions (fatigue, pain) and the light week stay weekly.

**Weekly amounts shown** are those of the week being looked at. Adherence and the closing report count each week by its
own plan.

## 4. Content list (step 1a)

| Where | Information or action | Mark |
|---|---|---|
| Builder · Napok | the day's workout and its exercises (as now) | kiemelt |
| Builder · Napok | „A hét / B hét” switch | elöl |
| Builder · Napok | „3 napon szerepel” on a workout that stands on several days | elöl |
| Builder · Napok | pick the day's workout: one of the block's, a new one, or rest | elöl |
| Builder · Napok | „Külön másolat” | ajtó mögött (the day's menu) |
| Builder · Izmok | amounts for the chosen week | elöl |
| Builder · Mezociklus | „Váltott hetek” on/off | elöl |
| Rutin wizard · Mezociklus step | the same „Váltott hetek” on/off, off by default (2026-12-31: the wizard is the only way to a new block) | elöl |
| Edzés | „A hét” next to the week number | elöl |
| Mezociklus detail | the other week's days | ajtó mögött |
| — | swapping A and B by hand, three or more alternating weeks, different sets for one workout in A and in B | elhagynám |

## 5. Limits of the first version

- It can be turned on in a template, or in a new or planned block. A running block cannot be switched.
- Atlas's own suggestions stay one-week plans; one can be opened and turned into A–B.
- The season's automatic re-arrangement refuses an A–B block with a plain sentence instead of moving its days.
- Turning A–B off keeps the A week, after a confirmation that names what goes.

## 6. Technical direction

- Two nullable fields on the block's template days (`workout_session`) and in `MesoDayJson`: `week_variant` (`A` / `B`,
  null = both) and `workout_key` (same key = same workout). One row per occurrence: his plan is 8 rows. Null in both is
  today's behaviour, so nothing is migrated.
- One pure helper returns the rows of a date or a week; every reader uses it. No ad hoc filtering.
- Edits, set changes, restore after a light week and technique lines are written to all rows with the same key.
- History (`SlotHistoryResolver`) tracks by `workout_key` where there is one, by day row otherwise.
- Contract: optional fields on `MesoDay` and `MesoDayInput`; no new values in existing enums.

*Rejected:* a separate schedule table with one row per workout. Cleaner to edit, but it changes the day model for every
existing block and the „done this week” rule (one completion per day row per week) would refuse Friday's A after
Monday's. Also rejected: two alternating blocks (only one block can be current).

## 7. Codebase terrain

| Area | Files | Risk |
|---|---|---|
| Date resolver | `WorkoutService:642`; copies in `BlockPlan:64`, `PlannedSkipService:288`, `MesocycleReportService:208`, `CapacityTrainAdapter:95` (verify) | medium |
| Weekly sums (all rows as one week today, 1.6 times too high for his plan) | `VolumeLedger:115`, `TemplatePlan:47`, `VolumeArcService`, `MesoPlanEvaluateService`, `TechniquePlanService`, `LoadLinePreview`, `WeeklySignalReader`, `MuscleProgressReader` | high |
| Weekly review | `WeekProposalService`, `VolumePath`, `SetSlots` | high |
| Write paths that would lose the fields | `TrainService:296`, `MesoTemplateService:315` (`daysOf`), rerun, restart, save as template | medium |
| Season re-arrange | `BlockDayArrangeService:155` (deletes rows) | medium |
| Phone | `BlockDraft:340,795`, `BlockBuilderModel:296,503`, `OtherDay:61`, `TrainClient:282`, `Mezociklusok:123`, `EdzesRoom` (weekday lookups), `Porcelan/Blokkepito/*`, `PMcDetail` | high |

Traps: `MesoWeeks` counts from the start date while the week strip and „done this week” are Mon–Sun; the resolver must use
the asked date, not today; the week number has an inlined copy in `MesoContextAssembler:231`. The anchors come from a
read-only survey; the planning step re-checks each.

## 8. Prior art

- **Adopted — define once, reference many times:** Liftosaur, <https://www.liftosaur.com/doc/liftoscript>.
- **Adopted — a break does not lose the place in the cycle:** MacroFactor Workouts,
  <https://help.macrofactorapp.com/en/articles/382-what-happens-to-my-program-if-i-miss-workouts-or-take-time-off>.
- **Adopted — previous values scoped to the same workout:** Hevy,
  <https://help.hevyapp.com/hc/en-us/articles/34105442929943-Previous-Workout-Values-Vs-Routine-Values-How-to-Adjust-in-Settings>.
- **Adopted — a two-part switch for close variants:** Apple HIG,
  <https://developer.apple.com/design/human-interface-guidelines/segmented-controls>; at the largest text sizes it needs
  another form, and VoiceOver says which week is the current one.
- **Rejected — a rotating queue:** after one miss his arm days would leave Tuesday and Thursday.
- Only the Apple page was read in full; the others rest on search summaries. No user feedback on A–B weeks was found.

## 9. Kész, ha…

- [ ] His plan can be built as four workouts over two weeks, and today's workout is right on every weekday of both weeks,
      across a pause, a light week and the last week.
- [ ] An edit to A shows on all its days; a separate copy does not follow.
- [ ] Growth follows §3 (tests: in both weeks, in one week only, twice in one week, ceiling in the heavier week, light week
      and restore).
- [ ] Weekly amounts, adherence, the closing report, skips, moves and „Másik nap” count only the right week.
- [ ] Save as template, rerun and restart keep the two weeks.
- [ ] An existing block's answers are unchanged (golden test).
- [ ] Look: smallest iPhone, largest text size, VoiceOver, swipe-back, empty / loading / error / offline states.
- [ ] Gates, docs (`train.md`, `boop-ios.md`), deploy, install on the phone and a walk-through.

## 10. Order of work

1. This spec (OK 1). 2. Simulator spike on the Mac, reviewed by a separate agent, shown with the plan (OK 2). 3. Server.
4. Phone. 5. Ship together. 6. His five-day plan entered as a template, if he allows it in the plan OK.
