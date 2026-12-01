# Verification state of the inventory (`mezo-r36n9.247.2`)

Pinned source: `6366ec00fe445a7d7e2d4fe0e3a9718f0012687e`. **A row ID that is not listed here as verified is UNVERIFIED.**
Verified = the cited code was opened and the claims of the row were compared with it. Anything only partly compared
stays out of the list. Passing the machine check does not count as verification.

| File | Verified by the main session (read against the code) | Rest |
|---|---|---|
| PLY | 001-201 (all: 189 feature rows, 189-200 are links) | none |
| EDZ | all rows of the README's workout list (FLOW-EDZ) | unverified |
| BLK, ETA, ETB, ALV, SUL, SPT, CHK, KER | none | unverified |

Fourth session, 2026-12-01: **all of PLY is verified**, with 201 (the Napló's „Edzés pótlása” door) added as a missing row.

## Corrections made to PLY while reading
PLY-025 (check said 61 kg, correct is 65), 026 (medium ticks), 029 (leaving a number field commits even when nothing
changed), 037 (half reps after a stopped technique), 062 (card and pad compute the drop differently), 065 (the drop hint
needs a main weight), 075 (swap and finish do not stop for the questions), 078 (stays at 0:00), 093 (dropping the last
waiting set ends the exercise and can take the special set), 187 (line range). PLY-180: a search of the pinned `ios/`
for `isIdleTimerDisabled` and `idleTimer` found nothing, so its source cell stays „NOT FOUND" on purpose.

Second session: 011 and 185 (every toast plays the success haptic), 014 (the room closes its own small sheets for the player),
080 (no selected trait), 087 (the briefing replaces the player cover, it is not stacked over it), 114 (the undo failure
sentence), 122 (what a swap does not carry over), 128 (an empty note takes the plan's), 133 (tapping the selected mode does
nothing, the warning stays), 146 (which phase flips), 152 (a past step rest is cleared too), 154 (the store must hold a
session), 158 (a failed item does not hold its group), 169 (a repeated set is NOT safe).
Third session: 106 („Eddig összesen" always shows), 110 (disabled but not dimmed during another server talk), 112 (three kinds
never appear in the question), 117 (old list stays during a re-read), 118 and 172 (weights rounded to one decimal), 119 (spaces),
129, 141 and 145 (restoring the session, the signal and the card), 158 (manual retry, the start waits for nothing), 160 (writes
after a refused start), 167 (the gym profile is read again after a failure), 170 (the eyebrow has the date), 173 (the weight
applies as he types), 174 (the brief's time is used without a day check), 175 (only once the plan is loaded), 177 (other statuses).
Fourth session: 159 (what sends the queue, when it does not), 168 (a copy is kept per calendar day; only offline uses it), 176 and 196
(the Napló throws the booking toast away), 183 (the missing labels and the missing selected trait on the questions), 184 (texts
that do not grow), 188 (gold is not only records; amber starts at exactly 10 s), 191 (all finish routes). 186 and the other
links needed no change. New row: 201.

EDZ, third session (35 rows verified): 031 earlier (without a plan the toast says rest day); 071 (the sent mark lives with the room
view), 106 (a session without a template), 111 (the fallback), 204 and 212 (`.251`), 214 (`.253`), 215 (a skip's 409).

EDZ, fourth session (the rest of the workout list): 001, 009, 012, 024 (the title of a done day), 026, 052, 053 and 096 (the block
is not read again), 064, 068, 070 (the button names), 094, 100, 107, 113, 115, 120 and 146 (tie order), 121, 122, 124, 126, 133, 136,
145, 147 (no toast layer above the ceremony), 157, 158 and 162 (no screen uses `WorkoutResult`), 170, 188, 190, 202, 217, 220, 312.

## Suspected defects checked in the pinned code (not reproduced, production not checked)
- **Confirmed:** repeated workout set (`.248`), Apple Health null overwrite (`.249`), wrong rest-day toast (`.250`, EDZ-031),
  repeated sport entry (`.216`, already filed).
- **Confirmed (third session):** after a failed start, the later writes look up a workout and can reach another one. A finish can
  close another open workout; feedback and a closing note can overwrite a completed one (`.251`, the cases and their limits are
  in the issue). A cold launch ends the workout's Lock Screen card, and the rest-end signal can be cancelled (`.252`, PLY-141, 145).
- **EDZ-111, the swap's fallback to the first exercise's plan:** no path that saves a wrong plan was found for Boop alone. The
  fallback in `EdzesStore.swapExercise` exists, but a row removed by a plan edit is soft-deleted, `ExerciseEntity` hides
  deleted rows, and `WorkoutExerciseChangeService.change` answers 404. Another day cannot be picked while a workout runs.
  Not every way a live row could be missing from today's list was read. **A second app could make one:** a today-only swap
  there leaves the old row live, so a later Boop swap of it would use the first exercise's numbers (this path was not traced
  to the end). No issue filed; weigh it in the approaches. The EDZ-111 row is verified.
- **Confirmed (third session):** a temporary server error while looking up a set makes its correction a final failure (`.253`, EDZ-214).
- **Lead, not settled:** the catch-up sheet's default time comes from the loaded brief without a day check (PLY-174), so it may
  use today's time for a past day. `MorningStore` was not read, so no issue was filed.
- **Not checked yet:** every other suspect in the handoff and in the G sections of the agent reports.

## Flagged labels in PLY
Settled in code (assembled text, an example value, a format, or an English description, not a wrong label): 002, 008, 010,
017, 018, 028, 037, 039, 050, 054, 060, 061, 062, 065, 071, 072, 077, 097, 107, 108. 110, 112: the note „<label>” kikapcsolva a termedben. The shared check script prints only 25 labels (remove its `[:25]`).
The other 8 (third session): 119 (example value), 136 (example of the body), 146 (English description), 170 (wrong example,
corrected), 147's VoiceOver sentence (assembled), 183's „kész/most/hátra" (three values) and „D / T szett kész" (same text
as 008). 147's „EDZÉS · D / T SOROZAT” (fourth session: assembled text). **No PLY label is open.**
EDZ, fourth session: the labels on the workout rows are settled. 022, 029, 095, 119, 120, 121, 188 and 211 are assembled
text, 147 and 314 are `soonToast` text, 064's example and 070's name were wrong and are corrected.
The other EDZ labels (035, 089, 174, 176, 243, 244, 297, 306) are outside the workout list and stay open.
PLY-189 to PLY-200 are links in a 4-column table, as the inventory brief asked; the script expects 7 columns there.

## Scope after decision #176 („Építés előtt")
**Now, in full:** starting, running, finishing and restoring a workout. The complete list and its boundary are in the README. Verified so far: all of PLY and all listed EDZ rows. **Still to do:**
- Other drafts: only rows these steps directly depend on, for example KER's rows about the queue, the rest-end signal, the Live
  Activity and `boop://workout`. The list is in the README.
- Workout suspects not checked: EDZ-064, 157, 124/126, the briefing swiped away, the drop weight's server side (PLY-062), the
  catch-up default time (PLY-174), and the workout parts of the EDZ and KER reports' G sections (not opened).

**Later, in full, right before the area is built** (open suspects listed under their area, none checked):
- Edzés, the rest (EDZ, BLK): nothing named in the handoffs; EDZ's G section outside the workout flow and BLK's are not opened.
- Étel (ETA, ETB): water from „+" counted twice, the food part of the „+" sheet without ETA rows; G sections.
- Alvás (ALV): the Pulzus door; G section. The Apple Health defect `.249` is confirmed and also touches Alvás, Súly and Energia.
- Súly (SUL): how two weigh-ins on one day are read; G section.
- Sport (SPT): `.216` confirmed; G section.
- Check-in and Energia (CHK): the round titles in English, „Kitöltöm" opening the current check-in, „Később" leaving the card; G section.
- Frame (KER, outside the workout flow): rooms gated on the brief and Health (KER-077); G sections of both reports.
