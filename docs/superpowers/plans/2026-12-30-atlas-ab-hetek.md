# Atlas: A–B weeks — plan

Spec: [`2026-12-30-atlas-ab-hetek-design.md`](../specs/2026-12-30-atlas-ab-hetek-design.md) (OK 1: 2026-12-30) · Epic
`mezo-r36n9` · Issue `mezo-r36n9.593` · Branch `claude/dazzling-archimedes-vxq0rs` · Decision #TBD · Status: **the look is missing; the owner's
OK 2 covers the look and this plan together. No build step starts before it.**

## Step 0 — on the Mac, before OK 2

The simulator, `bd` and the production database are only reachable there.

1. Fetch the branch. Create the bd issue under `mezo-r36n9`, claim it, copy §Kész, ha… of the spec into `--acceptance`,
   and put its id into the spec, this plan and the commits.
2. **Spike** (own branch, sample data in the preview transport, no server). Read `docs/IZLES.md` first. Screens:
   - Builder · Napok: A hét / B hét switch above the day strip; „3 napon szerepel”; picking the day's workout; the day's
     menu with „Külön másolat”. His real plan as the sample (four workouts, `docs` names below).
   - Builder · Izmok for the chosen week; Builder · Mezociklus with „Váltott hetek”, and the confirmation for turning it off.
   - Edzés with „A hét” next to the week number; Mezociklus detail with the other week.
   - States: a one-week block (must look exactly as now), light week, paused, largest text size on the smallest iPhone.
3. A separate agent reviews it (`munkamenet` §Review before the look); fix Critical and Important findings.
4. Show him the stills with this plan's summary, including „Amire most adsz engedélyt”.

Sample plan. **A:** DB Lateral Lunge to Overhead Press 3×8/side, Pull-Up 3×8–10, Romanian Deadlift 3×8–10, Face Pull
3×12–15, Lateral Raise 3×12–15, DB Kneeling Halo 3×10/direction. **B:** DB Side Lunge Gorilla Row 3×8/side, Seated DB
Shoulder Press 3×8–10, Bulgarian Split Squat 3×8–10, DB Pullover 3×10–12, Lateral Raise 3×12–15, Hanging Leg Raise
3×8–12. **Kar 1:** Incline DB Press 3×8–10, Cable Fly 3×12–15, Incline DB Curl 3×8–12, Hammer Curl 3×10–12, Cable Overhead
Extension 3×10–12, Tricep Pushdown 3×10–12. **Kar 2:** DB Bench Press 3×8–10, Low-to-High Cable Fly 3×12–15, EZ-Bar Curl
3×8–10, Preacher Curl 3×10–12, Skullcrusher 3×8–10, Single-Arm Pushdown 3×12–15. A week: A · Kar 1 · B · Kar 2 · A. B
week: B · Kar 1 · A · Kar 2 · B. Weekend rest.

## Step 1 — server: the fields and the one rule

- Migration: `workout_session.week_variant varchar(1)` (check `A`/`B`) and `workout_key uuid`, both nullable.
- `WorkoutSessionEntity`, `MesoDayJson` (a document without the fields must still read), mapper, contract
  (`MesoDay`, `MesoDayInput`, optional), regenerate the API and the phone's copy.
- New pure `WeekVariant`: `of(startDate, date, weeks)`, `rowsFor(rows, variant)` (null rows always included). No other
  class compares variants itself.
- Validation on write: both variants present or neither; a weekday at most once per variant; same key = same exercises;
  an A–B run starts on a Monday.
- **Full rounds** (spec §3, owner 2026-12-31): one pure `Rounds` beside `WeekVariant` answers „is this length allowed”
  (5, 7, 9), the phase curve by round and the round of a week. `MesoWeeksGuard` and `MesocycleWeeksService` use it for a
  block with variants (length by a round, light week last, nothing after it, started weeks keep their phase); one-week
  blocks keep 4–8. `train.yml` maximum 8 → 9 at the four places; the service, not the contract, refuses 9 for a one-week
  block. The template write computes the curve itself, so the phone cannot store a broken one.
- **The other places that stop at 8** (found by the review, checked in the code): `SeasonApiService.RUTIN_MAX_WEEKS` (the
  approve answers 400 for 9; allow 5/7/9 when the picked template has variants); `RutinActionHandler.MAX_WEEKS` (a chat
  change of a Rutin with an A–B block goes by the same rule, otherwise its sentence says why not); the check
  `ck_training_year_block_weeks` (1–8 → 1–9 in this migration, because `MesocycleWeeksService` writes the run's length onto
  a linked year block); `YearPlanService:446` cuts an adopted run at 8 and must take its real length. What the yearly plan
  itself offers stays 8. `MesoPlanCandidatesService` stays at 8: a new programme has one kind of week.
- `CapacityTrainAdapter.deloadMondays` leaves an A–B block out, so the advice „előrébb a könnyű hét” never names one.
- Carry both fields through `TrainService.stampRun`, `MesoTemplateService.daysOf`, rerun, restart, save as template. New
  runs get fresh keys, mapped one to one.
- Tests first: `WeekVariantTest` (odd/even, before the start, last week, whole-week shift), a template round-trip IT, and
  a golden test that an existing block's today, list and volume answers are byte-identical; `RoundsTest` (5, 7, 9; even
  lengths; extend and shorten with weeks started; 9 weeks without variants refused); ITs for `POST /api/seasons/rutin`
  with a 9-week A–B template and with a 9-week one-week template (refused), and for 7 → 9 on a run linked to a year block.

## Step 2 — server: the right day on every date

- `WorkoutService.effectiveTemplate` takes the rows of the **asked** date; the same in `EffectivePlanService`,
  `WorkoutWindowQueryService` (ranges cross weeks: resolve per date), `BlockPlan.plannedTemplate`.
- `PlannedSkipService.plannedGymWeekdays` becomes per week. `MesocycleReportService.adherence` sums each elapsed week's own
  non-empty days. `RecoveryReturnService:298` and `ClosingBlockService:50` (every copy of a workout) are checked too.
- `BlockDayArrangeService` refuses an A–B block with its own error code; it deletes rows today.
- Tests: his plan over four weeks, every weekday; a move and a skip in a B week; pause and resume; adherence.

## Step 3 — server: weekly amounts and growth

- `TemplatePlan.rows` and `VolumeLedger.planSetsByGroup` take a week. Callers: `VolumeArcService`, `WeekProposalService`
  (`build`, `:541`, `:672`), `TierChangeProposalService`, `TechniquePlanService`, `TechniqueAiRefiner`,
  `MesoPlanEvaluateService`, `LoadLinePreview`, `WeeklySignalReader`, `MuscleProgressReader`.
- `WeekProposalService.build`, only for A–B blocks:
  - candidates are the workouts of the **coming** week, one entry per `workout_key`, weighted by occurrences;
  - a workout in both weeks is judged from last week's log, one in a single week from the log two weeks ago; both against
    what that same week had planned. Fatigue, pain and soreness always come from last week;
  - the weekly-recurring workouts pick first, the others get what is left of the group's step;
  - a raise is allowed only if the **heavier** of the two weeks stays under the ceiling; at most one per exercise a week;
  - every set change, restore, tier fix and technique line is written to all rows of the key. `orderIndex` stays unique
    across the two weeks, because the restore matches on it.
- `VolumePath` mirrors the same rules.
- **By round:** no set step for week 2 of an A–B block; `EffortRamp` gets the position among rounds, not weeks, so both
  weeks of a round ask for the same reserve; the light week halves the A rows only.
- `SlotHistoryResolver`: „on this day” means every row with the slot's key.
- `replaceDayExercises` and the mid-workout „Mezociklusra is” change write to all rows of the key; „Külön másolat” gives the
  row a new key.
- Tests: in both weeks, in one week only, twice in one week, the ceiling reached in the heavier week, light week and
  restore, manual review mode, history across weekdays, the same phase and effort for both weeks of a round, no set step
  for week 2.

This is the riskiest step: run the full backend suite before its commit.

## Step 4 — phone

- `BlockDraft`: the two fields, the shown week, days filtered by it; edits go to every day with the same key.
  `BlockBuilderModel:296,503` and `BlockDraft:795` stop falling back to the bare weekday.
- `OtherDay`, `TrainClient:282`, `Mezociklusok:123`, `EdzesRoom` weekday lookups: only the asked week.
- Rounds: `turnOnWeeks(length:)`, `roundLengths`, the round curve, −/+ by two weeks; the wizard writes the new length into
  the Rutin draft and keeps the picked programme fresh (`blockKey`), otherwise the next step throws his plan away. The
  *Program* step keeps asking with the length from before the switch, so the same pick is the same block; another pick
  brings that length back. The *Cél* step's −/+ goes by a round while the block alternates (5–9), else 4–8. A running
  Rutin's edit needs to know that its block alternates before the builder opens: one field on the Rutin response.
- The chart names a phase once per round, under both columns; in the largest text the light week's word is left out (the
  sentence under the chart says it). In the light week no switch says „itt tartasz”.
- The approved screens in `Porcelan/Blokkepito`, `PMcDetail`, Edzés. Save and evaluate must keep the new fields
  (`PlanWire` merges stored JSON).
- Tests in BoopCoreTests first: rounds and lengths, the length coming back when the switch goes off, switch on and off, linked edit, separate copy, save payload, „Másik nap” in a B week.

## Step 5 — ship

Review by a fresh agent on the most capable model (server and whatever the look review did not see) → gates (focused ITs,
`ArchitectureTest`, `xcodebuild test`, code map, doc lint) → docs (`train.md`, `boop-ios.md`, feature index, milestone,
decision) → merge → deploy → install → live check of an existing block, then of an A–B template → report.

The server goes out before the phone: the fields are optional, and only the new app can create an A–B block.

## What the spike and its reviews settled (2026-12-30, for the real build)

The spike branch `spike/atlas-ab-hetek` is the picture to match, its code is thrown away. Write these test-first:

- **Row ids are per day** (`base#dayId`). Linked days hold the same rows; one shared id sent every tap, delete and advice
  to the first of the days, also after the switch was turned off. Stored AI notes are keyed by exercise id: key by base.
- **One change may touch two linked days at once** („Igazítsd a sávba”): merge row by row, each edited row once.
- **A proposal counts occurrences**: +1 on a linked workout lands on every day it stands on in that week (Step 3).
- **Advice, coverage hints, the budget and the header pill speak of the shown week**; coverage is asked again when the
  week changes; the pill names the other week when only that one is outside its band.
- **The running workout locks every day with the same key**, not only today's row.
- **Undo** lives only while the day still holds the workout it was deleted from.
- `templateBody` and `dayInput` must carry week and key; a B day's temporary id (`…-b`) never reaches the server.
- The start sheet offers Mondays only for an A–B block. The Edzés card's fallback path carries the letter too.
- The largest text size: the detail page's day rows and foot buttons stack; „a legnehezebb A héten” may not be cut.

Deviations from the spec's wording, shown with the look: „Külön másolat” is behind „N napon szerepel” (not a day menu);
the training card's
head line says „3. hét · most az A hét” (the letter alone read as „the week”; no pill since the calm card, #345); on the
detail page the switch sits in the *Napok* card; a rest day of an A–B block has one way in, „Edzés erre a napra” (its sheet
holds „Új edzés”), so „Gyakorlat hozzáadása” and its sentence stand there only once a workout is on the day.

**The Rutin wizard (found 2026-12-31, the owner could not go from nothing to an A–B block).** A new block is made only by
the Rutin wizard, and its approve starts it; a running block cannot be switched. So the wizard's *Mezociklus* step holds the
„Váltott hetek” switch too (off, like everywhere), and its *Napok* and *Izmok* steps show the week switch once it is on. For
the build: the approve starts the block from the template with letters and keys (Step 1 covers the copy, add an IT that goes
through `POST /api/seasons/rutin`); a draft that came from the chat may say „ma indul”, an A–B block still starts on a Monday,
so the approve moves it to the next one and the recap says so; „Indítás ma” on a planned A–B block follows the same rule;
choosing another programme on the *Program* step makes a new one-week template, as today. Coming back to that step must
show the programme he picked: today it jumps to the recommended one, and „Tovább” would then replace his block. The switch copied B rows without
their stored technique and overrides: match a B row to the row it was copied from (`rowKey`).
Words that differ inside the wizard: the switch says „A következő lépésben írhatod át a B hetet.” (there is no *Napok* tab
there), the recap's training row adds „váltott hetek”, and main's own „A Mezociklus résznél bekapcsolhatod.” on the *Napok*
step gets the wizard's wording too. Walked 2026-12-31 from an empty account to a running block, with the switch on and off
(review launch `-previewMezo nullarol`); with it off no letter and no week switch appears anywhere.
Seen on the smallest phone at the largest text, main's own: the phase words under the week bars are cut („Épít…”); fix it with
the build, since the chart is touched anyway.

Since 2026-12-30 every card has one calm head (#345) and every touch is felt (#343): the switch rows, the week switch and
the confirmations use `PCSystemButton`, `.pcHaptic(.choice, …)` and `PCCardHead`; `node scripts/lint-ios-haptics.mjs` is
part of the gates.

## Amire most adsz engedélyt (shown with the look)

Merge, deploy, phone install; one new 7-week template with the five-day plan above in his own account, not started
(rollback: delete the template). He starts the block himself, because that closes the running one. No new spending.

## Traps

- `backend` tests: always `clean`, Testcontainers mode. Regenerate `docs/CODEMAP.md` **after** the last doc edit: a stale
  map turned main's lint red on 2026-12-30.
- `MesoWeeks` counts from the start date, „done this week” is Mon–Sun. `MesoContextAssembler:231` has its own copy.
- `ios/Rpg*` is a look-alike tree; confirm which app target is live before editing.
