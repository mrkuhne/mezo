# Verification state of the inventory (`mezo-r36n9.247.2`)

Pinned source: `6366ec00fe445a7d7e2d4fe0e3a9718f0012687e`. **A row ID that is not listed here as verified is UNVERIFIED.**
Verified = the cited code was opened and the claims of the row were compared with it. Anything only partly compared
stays out of the list. Passing the machine check does not count as verification.

| File | Verified by the main session (read against the code) | Rest |
|---|---|---|
| PLY | 001-011, 013-015, 017-075, 077-105, 108-109, 111, 114-115, 121-128, 130-140, 142-144, 146-157, 161-166, 169, 179-180, 182, 185, 187 | unverified |
| EDZ | none (only the refusal part of 031 was read and corrected, so the row stays unverified) | unverified |
| BLK, ETA, ETB, ALV, SUL, SPT, CHK, KER | none | unverified |

Second session, 2026-12-01: 153 of 188 feature rows of PLY are verified (PLY-189 to 200 are links, unverified). **Still unverified in PLY:** 012, 016, 076, 106, 107, 110, 112, 113, 116, 117, 118, 119, 120, 129, 141, 145, 158, 159, 160, 167, 168, 170, 171, 172, 173, 174, 175, 176, 177, 178, 181, 183, 184, 186, 188.
Not fully read for them: `NKRemoteThumb`, the label of `NKCloseButton`, the side fields, the second half of `SwapSheet` (from
line 292), `GymProfile`, `SwapList`, `EdzesStore` from line 460, the cache folder, `RootView.apply` (which states count as signed
out), the caller of `RestEndSignal.signedOut`, the manual retry in `Outbox`, `RitmusEnvironment`, `WorkoutAsPlanned`,
`AsPlanned`, the Xcode orientation setting, and the full VoiceOver and Dynamic Type rows.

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
EDZ-031: without a plan the toast says rest day; only this part of the row was checked.

## Suspected defects checked in the pinned code (not reproduced, production not checked)
- **Confirmed:** repeated workout set (`.248`), Apple Health null overwrite (`.249`), wrong rest-day toast (`.250`, EDZ-031),
  repeated sport entry (`.216`, already filed).
- **Not settled:** EDZ-111, the swap's fallback to the first exercise's plan (`EdzesStore.swapExercise`). The fallback exists.
  It can be reached when a re-read plan dropped an exercise he has logged sets on (`WorkoutSession.apply`). What the server
  does with that request was not read, so no issue was filed.
- **Not checked yet:** every other suspect in the handoff and in the G sections of the agent reports.

## Flagged labels in PLY
Settled in code (assembled text, an example value, a format, or an English description, not a wrong label): 002, 008, 010,
017, 018, 028, 037, 039, 050, 054, 060, 061, 062, 065, 071, 072, 077, 097, 107, 108. For 110 and 112 only the assembly of
the note („<label>” kikapcsolva a termedben.) was read; the rows are unverified. The check script prints only 25 of the
33 labels: **the other 8 were not seen**; remove its `[:25]` limit. EDZ's 24 labels are still open.
PLY-189 to PLY-200 are links in a 4-column table, as the inventory brief asked; the script expects 7 columns there.
