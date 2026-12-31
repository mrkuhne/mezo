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
- Carry both fields through `TrainService.stampRun`, `MesoTemplateService.daysOf`, rerun, restart, save as template. New
  runs get fresh keys, mapped one to one.
- Tests first: `WeekVariantTest` (odd/even, before the start, last week, whole-week shift), a template round-trip IT, and
  a golden test that an existing block's today, list and volume answers are byte-identical.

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
- `SlotHistoryResolver`: „on this day” means every row with the slot's key.
- `replaceDayExercises` and the mid-workout „Mezociklusra is” change write to all rows of the key; „Külön másolat” gives the
  row a new key.
- Tests: in both weeks, in one week only, twice in one week, the ceiling reached in the heavier week, light week and
  restore, manual review mode, history across weekdays.

This is the riskiest step: run the full backend suite before its commit.

## Step 4 — phone

- `BlockDraft`: the two fields, the shown week, days filtered by it; edits go to every day with the same key.
  `BlockBuilderModel:296,503` and `BlockDraft:795` stop falling back to the bare weekday.
- `OtherDay`, `TrainClient:282`, `Mezociklusok:123`, `EdzesRoom` weekday lookups: only the asked week.
- The approved screens in `Porcelan/Blokkepito`, `PMcDetail`, Edzés. Save and evaluate must keep the new fields
  (`PlanWire` merges stored JSON).
- Tests in BoopCoreTests first: switch on and off, linked edit, separate copy, save payload, „Másik nap” in a B week.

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
choosing another programme on the *Program* step makes a new one-week template, as today. The switch copied B rows without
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

Merge, deploy, phone install; one new template with the five-day plan above in his own account, not started (rollback:
delete the template). He starts the block himself, because that closes the running one. No new spending.

## Traps

- `backend` tests: always `clean`, Testcontainers mode. Regenerate `docs/CODEMAP.md` **after** the last doc edit: a stale
  map turned main's lint red on 2026-12-30.
- `MesoWeeks` counts from the start date, „done this week” is Mon–Sun. `MesoContextAssembler:231` has its own copy.
- `ios/Rpg*` is a look-alike tree; confirm which app target is live before editing.
