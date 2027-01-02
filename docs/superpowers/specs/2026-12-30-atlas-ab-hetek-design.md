# Atlas: A–B weeks in a training block — design

Date: 2026-12-30 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.593` ·
Decision: #357 · Size: **large** (two OKs: this spec; the look together with the plan) · Status: **OK 1 given 2026-12-30** („jó így igen, építsük meg”); the rhythm changed on 2026-12-31 (§2.3, §3 *Full rounds*); OK 2 on 2026-12-31 („Mehet, építsd meg”); shipped 2027-01-02

## 1. What and why

- **Goal:** a block can alternate two weekly plans, in full rounds of an A and a B week, with one light week at the end.
- **His words:** „nekem tetszik az A - B hét. inkább tervezzük meg és csináljuk meg, hogy lehessen A B hetet csinálni.”
- **His case:** five gym days, four workouts. A week: A · Kar 1 · B · Kar 2 · A. B week: B · Kar 1 · A · Kar 2 · B.
- **Today:** a block has one weekly pattern. The planned workout is the first template day whose weekday label matches
  (`WorkoutService.effectiveTemplate`).
- **Stays:** every existing block, template and custom workout behaves exactly as now.

## 2. Decided by the owner (2026-12-30)

1. **The calendar decides**, not a queue: „naptár szerint”. A missed workout does not shift the later ones.
2. **When an amount may grow:** „emeljen amikor újra ugyanahhoz az edzéshez érsz. de ha van gyakorlat ami A és B héten is
   van, akkor annál hetente az előző edzéshez képest”.
3. **Full rounds and one light week** (2026-12-31, after walking an 8-week A–B block in the simulator). What he found:
   „ha A - B hét van, akkor a 8hetes nem jó, mert A hét az első és nincs B hét első hanem B egyből ramp up + a 8.hét B az
   a deload hét lesz, tehát párosnál nem ér végig rnedesen”. What he chose: „Teljes körök: 5, 7 vagy 9 hét: A–B körök, a
   végén egy könnyű. A 8 kimarad”.

## 3. The rules

**Which week it is.** Odd block week = A, even = B, from the one week number (`MesoWeeks`). An A–B block starts on a
Monday, so the letter never flips mid-week. A pause or a recovery return moves the start by whole weeks, so the letter
moves with it.

**Full rounds (owner rule 3).** One round = an A and a B week. A block has two, three or four rounds and then one light
week, so it is **5, 7 or 9 weeks** long. The light week is nobody's turn: it uses the A week's days at the usual half
amount and is shown without a letter. It is always the last week, cannot be moved or removed, and nothing follows it. Its
number is odd, so the one rule above already gives it A's days; there is no second formula.

| 7 weeks | 1. A | 2. B | 3. A | 4. B | 5. A | 6. B | 7. |
|---|---|---|---|---|---|---|---|
| phase | base | base | building | building | peak | peak | light |

- *Phase and effort go by round:* the first round is `MEV`, the last `MRV`, the ones between `MAV`; the reps-in-reserve
  ramp counts rounds instead of weeks. A and B get the same steps.
- *Turning it on* at an odd length keeps the length. At an even one he picks the neighbour: 8 → 7 or 9, 6 → 5 or 7, 4 → 5.
  In the Rutin wizard the Rutin's own length (end date, goal, preview) follows. Turning it off before saving brings the old
  length back; a saved 9-week block becomes 8 and every block turned off after saving gets the usual one-week climb.
- *Changing the length* later goes by a round (two weeks), in the builder and on the wizard's *Cél* step alike, and never
  cuts a started week. In the light week it is closed. A round he has begun keeps its phase, so a started block that is
  shortened may end without a peak round (7 weeks cut to 5 in week 3: base, building, light).
- *Another programme* picked after the switch is a new one-week block again, with the length from before the switch. The
  same programme stays the same block: going back a step never drops the B week.
- A one-week block keeps 4–8 weeks and every rule it has today. A closing block (1–3 weeks) cannot alternate.

**One workout, many days.** A workout is built once and can stand on several days. An edit applies to every day that holds
it. „Külön másolat” breaks the link for one day. On turning A–B on, the B week starts as the same days as the A week.

**Growth (owner rule 2).**
- *Weight and reps:* compared with the previous time the **same workout** was done, whatever weekday or letter.
- *Sets:* the weekly review only touches workouts that are planned in the coming week, and judges each from its own last
  occurrence. A workout that is in both weeks can therefore grow weekly, one that is only in the A (or B) week every
  second week. One raise per exercise per week, also when the workout comes twice in it.
- In his plan A and B are both in every week (once or twice), so all four workouts grow weekly.
- *The first round is the base:* no sets are added for week 2. From week 3 the two rules above apply. Weight and reps may
  grow from the first repeat of a workout, as today.
- *Ceiling:* a raise must keep **both** weeks under the muscle's ceiling, counting how often the workout occurs in each.
- *Planned against logged:* last week's log is compared with last week's own letter, never with the other one.
- Reductions (fatigue, pain) stay weekly. The light week halves the A week's sets.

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
| Both · at the switch | „7 vagy 9 hét legyen?”, only when the length is even | ajtó mögött (the question) |
| Both · Mezociklus | the weeks as columns, the step's name once per round, light week without a letter; length by a round (the wizard only shows it) | elöl |
| Rutin wizard · Mezociklus step | the same „Váltott hetek” on/off, off by default (2026-12-31: the wizard is the only way to a new block) | elöl |
| Edzés | „A hét” next to the week number | elöl |
| Mezociklus detail | the other week's days | ajtó mögött |
| — | swapping A and B by hand, three or more alternating weeks, different sets for one workout in A and in B | elhagynám |

## 5. Limits of the first version

- It can be turned on in a template, or in a new or planned block. A running block cannot be switched.
- Atlas's own suggestions stay one-week plans; one can be opened and turned into A–B.
- The season's automatic re-arrangement refuses an A–B block with a plain sentence instead of moving its days.
- The light week cannot be moved, removed or taken earlier in an A–B block; the server refuses it with a plain sentence.
- Turning A–B off keeps the A week, after a confirmation that names what goes.

## 6. Technical direction

- Two nullable fields on the block's template days (`workout_session`) and in `MesoDayJson`: `week_variant` (`A` / `B`,
  null = both) and `workout_key` (same key = same workout). One row per occurrence: his plan is 8 rows. Null in both is
  today's behaviour, so nothing is migrated.
- One pure helper returns the rows of a date or a week; every reader uses it. No ad hoc filtering.
- Edits, set changes, restore after a light week and technique lines are written to all rows with the same key.
- History (`SlotHistoryResolver`) tracks by `workout_key` where there is one, by day row otherwise.
- Contract: optional fields on `MesoDay` and `MesoDayInput`; no new values in existing enums.

- The block length may be 9, for an A–B block only. Every place that says 8 today: `MesoWeeksGuard`,
  `MesocycleWeeksService`, `train.yml`, the Rutin approve (`SeasonApiService.RUTIN_MAX_WEEKS`), the chat's Rutin change
  (`RutinActionHandler`) and the yearly plan's block row (a database check, 1–8). The season's own table allows 4–24.

*Rejected for the rhythm (2026-12-31):* 8 weeks with a light A and a light B week (a quarter of the block is light, with
no more hard weeks than 7 weeks give); 8 weeks where A comes once more and is alone at the peak. A light week in the middle
would need a letter rule that skips it; nothing asks for that now.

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
- **Light week every 4–8 weeks, most often 4–6, usually one week long:** Delphi consensus 2023,
  <https://pmc.ncbi.nlm.nih.gov/articles/PMC10511399/>, and a practice survey,
  <https://pmc.ncbi.nlm.nih.gov/articles/PMC10948666>. Nothing was found on alternating weeks in a block of odd length.
- Only the Apple page was read in full; the others rest on search summaries. No user feedback on A–B weeks was found.

## 9. Kész, ha…

- [ ] His plan can be built as four workouts over two weeks, and today's workout is right on every weekday of both weeks,
      across a pause, a light week and the last week.
- [ ] An edit to A shows on all its days; a separate copy does not follow.
- [ ] Rounds follow §3: 5, 7 and 9 weeks give A and B the same phases and effort, no sets are added for week 2, the light
      week has A's days; an even length, a moved or removed light week and weeks after it are refused; 9 weeks are refused
      for a one-week block.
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
