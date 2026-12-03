# Verification state of the inventory (`mezo-r36n9.247.2`)

Pinned source: `6366ec00fe445a7d7e2d4fe0e3a9718f0012687e`. **A row ID that is not listed here as verified is UNVERIFIED.**
Verified = the cited code was opened and the claims of the row were compared with it. Anything only partly compared
stays out of the list. Passing the machine check does not count as verification.

| File | Verified by the main session (read against the code) | Rest |
|---|---|---|
| PLY | 001-201 (all: 189 feature rows, 189-200 are links) | none |
| EDZ | all rows of the README's workout list (FLOW-EDZ) | unverified |
| KER | all 48 rows of the README's list (FLOW-KER) | unverified |
| BLK | all 14 rows of FLOW-BLK | unverified |
| SPT | 386 (FLOW-SPT) | unverified |
| ETA, ETB, ALV, SUL, CHK | none | unverified |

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

KER, BLK and SPT, fifth session (all listed rows verified). Corrected:
- KER: 030, 053, 056, 062, 074, 075, 077, 079, 081, 089, 100, 102, 126 (the brief's loads, `ModeClock`), 136 (the rest-end signal),
  157 (when the live queue reads the file),
  160 (other uses of the links), 168 (`.252`), 169, 173, 174, 175 (`.249`), 177, 180, 181, 189 (`.251`), 193, 197, 198, 199, 222, 224, L24.
- BLK: 007, 126 (the running day is not read-only), 137, 214, 225, 236. SPT: 386.
- No behaviour change: the other listed rows.
Quoted labels (Hungarian or plain quotes) on these rows were compared with the source: the ones not found word for word are
two joined texts (077), assembled texts or placeholders (087, 136, 180, BLK-225, SPT-386), an English note (BLK-144) and a README quote (169).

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
- **Confirmed (fifth session), filed:** a released mission can come back after a fresh plan read (`.260`); after a relaunch
  offline, or without a brief or Health, a saved running workout cannot be opened (`.261`, the Nap gate of KER-077 is in it);
  the mezociklus is not read again (`.262`); the Napló throws away the booking toast, and a delivered or refused booking
  re-reads nothing (`.263`); the catch-up sheet takes today's planned time for a past day (`.264`, PLY-174); the wall and plan
  marks are per phone, not per account (`.265`, KER-222); `ServerCache.purge` has no caller in the app (`.266`, KER-197).
- **Filed by another session:** after a swap the new exercise can lose its special last set (`.255`). Its reproduction is in the
  issue and was not repeated here; whether it is intended waits for the owner.
- **Not a bug:** the drop weight's server side (PLY-062): `SetLegService` checks the technique, kind, count and lower limits and
  stores the sent weight; it computes no drop of its own. EDZ-064, 157 and 124/126 were wrong rows, corrected. The exercise
  bar's `dot` is only used in the gallery page. The workout result's different tie order reaches no screen. `blockDay` is
  never read. A background wake does not check the „connected" flag, but without permission there is nothing to read.
  The „connected" flag after a refusal follows the code comment (either may be refused). The live app always wires the
  Pénz and Átrendezés senders, so „no sender" needs a preview.
- **Not decidable from the code:** (1) the write order: `EdzesRoom.enqueue` starts a separate task for each write; nothing in
  the code guarantees the order, and no path that breaks it was shown. (2) On a rest day or without a plan the hero has no
  „Folytatom" even if a workout runs (`MaHeroPrimary.resolve`); the menu has it. Nothing read says if this is intended.
  (3) **Two queues over one file (found here, possible data loss, no issue filed):** the headless and the live `Outbox` each
  load `queue.json` once and write back their whole own list, and `HeadlessContext.handOver` keeps the cached headless one.
  A Lock Screen or reminder write still under way while the live queue is being created could be overwritten. If the state went from
  signed in to offline without a sign-out in the same run, a headless queue kept from earlier in that run could overwrite newer
  waiting writes or bring sent ones back. The steps are possible in the code; no ordinary sequence that leads there was shown. Needs a
  test on the original app, and the RPG app must not copy this. (4) Dismissing the briefing other than by its buttons would leave the workout minimised; no swipe-dismiss code was found.
- **Confirmed code behaviour, harmful only with a second sender:** a Health sleep window deletes or demotes that window's Apple
  Health nights that are not in the upload, without checking who sent them (`WearableSleepService.deleteMissingInWindow`).
  No issue filed for Boop alone. It belongs with `.249` in the approaches, before the RPG app sends any Health data.
- **Retries:** most triggers ignore the backoff, so 8 tries can go quickly. The item is kept for „Újra"; the harmful case is
  `.251`. No separate defect.
- The other G-section items (BLK's challenge picker and the rest, SPT, KER's Alvás, bell, Auth and similar) do not touch a
  listed row's workout behaviour. They stay unchecked under their own area.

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
**Now, in full:** starting, running, finishing and restoring a workout. The complete list, its counts and its boundary are in
the README. **Done: all listed rows and labels are verified, and every suspicion on them has a result above.**

**Later, in full, right before the area is built** (open suspects listed under their area, none checked):
- Edzés, the rest (EDZ, BLK): BLK's G section (the challenge row that cannot be cleared, among others) and EDZ's outside the workout flow.
- Étel (ETA, ETB): water from „+" counted twice, the food part of the „+" sheet without ETA rows; G sections.
- Alvás (ALV): the Pulzus door; G section. The Apple Health defect `.249` is confirmed and also touches Alvás, Súly and Energia.
- Súly (SUL): how two weigh-ins on one day are read; G section.
- Sport (SPT): `.216` confirmed; G section.
- Check-in and Energia (CHK): the round titles in English, „Kitöltöm" opening the current check-in, „Később" leaving the card; G section.
- Frame (KER, outside the workout flow): the Nap gate for the other rooms (KER-077; the workout part is `.261`); the rest of both G sections.
