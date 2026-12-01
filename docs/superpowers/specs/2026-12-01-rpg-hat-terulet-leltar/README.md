# RPG app: inventory of the six areas (`mezo-r36n9.247.2`, decision #167)

Source: the original iPhone app at `origin/main` **6366ec00fe445a7d7e2d4fe0e3a9718f0012687e** (2026-12-01). This branch's
own `ios/` is older: read the source only with `git show <hash>:<path>`.

**State: DRAFTS by read-only subagents, not accepted as the parity contract yet.** Each file becomes final only after its
rows were machine checked, a sample was read against the code, and every Swift file was mapped or excluded with a reason.
**Which rows are verified: [ELLENORZES.md](ELLENORZES.md). Everything not listed there is unverified.**

| Prefix | Content |
|---|---|
| PLY | the running workout |
| EDZ | the rest of Edzés and Mezociklus |
| BLK | block builder, new block, weekly review, yearly plan |
| ETA / ETB | Étel: Ma and logging / recipes, pantry, week, settings |
| ALV | Alvás |
| SUL | Súly, wherever it appears |
| SPT | Sport |
| CHK | check-in and the whole Energia area (#171) |
| KER | the frame: menu bar, entries from outside, notifications, widgets, Health, offline queue |

**GATE (decision #176, 2026-12-01, „Építés előtt"):** the workout flow (start, running workout, finish, restore: all of PLY, those EDZ
rows, and the rows in other drafts they directly depend on) is verified in full now. Every other area, the rest of EDZ and BLK
included, is verified in full right before it is built. **No area's build may start until its whole list is verified.**
Unverified drafts may feed the spec only when marked as drafts. The spec must state this gate and the risk that something
found late can change the plan. The exact split and what is left: ELLENORZES.md, „Scope after decision #176".

**Verification (2026-12-01): 181 of the 188 feature rows of PLY and 35 of the 315 rows of EDZ were read against the code. The other eight
files have no verified row.** Exact IDs,
corrections and the defects checked so far are in ELLENORZES.md.

Row IDs are stable: never renumber, gaps are fine.

**Draft row IDs on 2026-12-01: 2223 unique.** PLY 200 · EDZ 315 · BLK 438 · ETA 251 · ETB 269 · ALV 108 · SUL 101 · SPT 232 ·
CHK 114 · KER 195. 12 of the PLY IDs are links to other areas, not features, and other files may overlap (the same thing seen
from two sides), so these are not final feature counts. Every one of the 407 non-test Swift files at the pinned commit is at
least named in KER's file list; **whether its owner or exclusion reason is right was not checked.**

**Machine check still to fix:** ALV-106, ALV-110, CHK-041, SPT-308, EDZ-306, KER-169. Explained in ELLENORZES.md: PLY-180 and PLY-189
to PLY-200 (the link table's own columns). Quoted labels to review by hand: 24 in EDZ, 1 in PLY (147). Zero in the other files
proves little, because the check only sees labels in Hungarian quotes. Parity checks still „-”: BLK 278, ETA 88, CHK 52,
KER 37, EDZ 31, SPT 27, ALV 25, SUL 20, PLY 15, ETB 0 (counted 2026-12-01 by a simple pattern, PLY partly its links).

## The workout flow: complete list and boundary (traced from the pinned code, 2026-12-01)

**Boundary.** A row is on the list when (a) it is a way of starting, running, finishing or restoring a gym workout, or a screen of
that path, or (b) the path reads, writes or calls it, so that another behaviour there would change or lose a workout. A row is
**off** the list when it only shows the plan or the result elsewhere, or edits the plan without touching a running workout.

**Traced paths.** Start: home ring orb, „+" › „Edzés indítása", Ma wall and timeline doors → `EdzesRoom` → hero or menu button →
`startOrResume` → briefing → `beginWorkout`; another day through `OtherDaySheet`. No other code starts a workout: not the widgets,
the Live Activity, Health or a Watch. Booking a past day: Napló „Edzés pótlása" → `WorkoutAsPlannedSheet`. Running: player, rest,
special sets, three questions, swap (with `GymSheet`), briefing over the player, minimise, Live Activity buttons; a plan edit
reaches it through `load(force:)`. Writes: `Outbox` → `TrainClient`. Finish: `openCeremony` → `sendFinish` → ceremony →
`finishWorkout` → `edzesTick`. Restore: `Session.bootstrap` → `updateLink` → Nap gate → room → `attach(folder:)`; or
`boop://workout` → `RitmusRouter` → `resumeAsked`.

**The list** (verified or not: ELLENORZES.md). One line per file, so it can be counted:

- FLOW-PLY: 001-188, 189-200 (links), 201 (new: the Napló door)
- FLOW-EDZ: 001, 004, 005, 008-014, 018-034, 042, 052-054, 063-079, 093-170, 184-192, 200-202, 204-233, 279, 311-314
- FLOW-KER: 030, 041, 053, 056, 062, 065, 074-079, 081, 087, 089, 100-102, 122, 123, 126, 136, 137, 141, 157, 160, 161, 168-170,
  173-175, 177, 180, 181, 189, 193, 197-199, 203, 222, 224, L01, L04, L09, L24
- FLOW-BLK: 007, 126, 137, 140, 144, 176, 183, 214, 224, 225, 235, 236, 251, 253
- FLOW-SPT: 386

Added to the old EDZ working list (picked by titles): 001, 004, 005, 008, 009, 011, 014, 018-028, 042, 052-054, 096, 097, 184-192,
200-202, 279 and 311-314 by number.

**Why each linked group is needed (code link in the pinned source):**

| Rows | Code link |
|---|---|
| KER-065, 074-079, 087, 089, 222, 224, L01, L04 (doors, routes) | `KezdolapView.go`, `ShellView.handle`, `MaWall` `onDrill(.mozgas)`, `stationTap`: how he reaches the start button, and how a resume opens the room |
| KER-077, 100-102, 122, 123, 126 (gates) | `NapView` shows `EdzesRoom` only inside `.mai`; `RootView.updateLink` sets `workoutFolder` only with a user: without them a saved workout cannot be reopened |
| KER-030, 041, 053, 056, 062 (menu bar, corner actions, covers) | `EdzesRoom.tabs` badge, `actions` (gym, „Pihenő vége"), `@SceneStorage edzes.tab`, the four workout covers |
| KER-081, 141, 160, L09 (resume asks) | `RitmusRouter.workoutReady` and `shellCovered`; `ReminderPresenter.handleTap`; `.onOpenURL` |
| KER-136, 137, 157, 203 (rest-end signal) | `EdzesStore` → `ReminderHub.restEnd.sessionChanged`; `RestEndMode` |
| KER-161, 168, 169 (Live Activity; no Watch app) | `BoopWidgetsBundle` hosts the card; `RootView` ends cards at sign-out, user switch, or when no workout file is left |
| KER-170, 173-175, 177 (Health) | The ceremony's kcal can be the watch's: the server reads the uploaded Health workouts. No Health code is called by the player |
| KER-180, 181, 189, 193, 197-199, L24 (queue, cache, folders, tick) | `Outbox`, `flushOnTrigger`, `TrainClient: OutboxSender`, `ServerCache` `train/*`, `workout.json`, `edzesTick` |
| BLK list, EDZ-052-054, 279 (plan edits during a workout) | `openWorkoutDay` → `BlockBuilderModel.lockedDay`; 409 `TRAIN_DAY_WORKOUT_RUNNING`; closing the builder calls `load(force:)`, which merges into the running workout |
| SPT-386, EDZ-313 | `edzesSportDayLine` is in the hero and in the toast of a refused start |

**Off the list on purpose:** the tab bar's own mechanics (KER-015 to 021), because the workout covers hide it; the widgets
(KER-162 to 167), which have no link and do not start a workout; other notifications; the Ma page's load page, exercise cards and
block cards (EDZ-035 to 041), because they are display only; `AreaRoom` session cards (KER-228, 231); the Napló's other rows;
the Évad and Átrendezés error texts for a running workout, which are outside the six areas; DEBUG rows not already listed
(EDZ-016, KER-143, 240); and BLK outside the running-day lock. They are checked under their own area.
