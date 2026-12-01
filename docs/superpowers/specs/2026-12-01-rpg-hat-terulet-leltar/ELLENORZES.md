# Verification state of the inventory (`mezo-r36n9.247.2`)

Pinned source: `6366ec00fe445a7d7e2d4fe0e3a9718f0012687e`. **A row ID that is not listed here as verified is UNVERIFIED.**
Verified = the cited code was opened and the claims of the row were compared with it. Anything only partly compared
stays out of the list. Passing the machine check does not count as verification.

| File | Verified by the main session (read against the code) | Rest |
|---|---|---|
| PLY | 002-004, 006-010, 013, 017-030, 032-039, 041, 044-049, 051-056, 059-075, 077-079, 083-084, 086, 088-095, 098-100, 102, 104-105, 109, 115, 121, 126-127, 130, 180, 187 | unverified |
| EDZ, BLK, ETA, ETB, ALV, SUL, SPT, CHK, KER | none | unverified |

Not read yet for PLY: `EdzesRoom`, `EdzesStore`, `TrainClient`, `TrainPayloads`, most of `TrainModels`, the rest-end signal,
the Live Activity and its controller, `WorkoutAsPlanned`, `Outbox`, and the sheet frame. `SwapSheet` was read with some
lines filtered out (text and padding lines), so the labels of the swap rows are unverified. Rows that name an
`OutboxKind` or a payload were left out for the same reason (for example PLY-040, 085, 096).

## Corrections made to PLY while reading
PLY-025 (check said 61 kg, correct is 65), 026 (medium ticks), 029 (leaving a number field commits even when nothing
changed), 037 (half reps after a stopped technique), 062 (card and pad compute the drop differently), 065 (the drop hint
needs a main weight), 075 (swap and finish do not stop for the questions), 078 (stays at 0:00), 093 (dropping the last
waiting set ends the exercise and can take the special set), 187 (line range). PLY-180: a search of the pinned `ios/`
for `isIdleTimerDisabled` and `idleTimer` found nothing, so its source cell stays „NOT FOUND" on purpose.

## Flagged labels in PLY
Settled in code (assembled text, an example value, a format, or an English description, not a wrong label): 002, 008, 010,
017, 018, 028, 037, 039, 050, 054, 060, 061, 062, 065, 071, 072, 077, 097, 107, 108. For 110 and 112 only the assembly of
the note („<label>” kikapcsolva a termedben.) was read; the rows are unverified. The check script prints only 25 of the
33 labels: **the other 8 were not seen**; remove its `[:25]` limit. EDZ's 24 labels are still open.
PLY-189 to PLY-200 are links in a 4-column table, as the inventory brief asked; the script expects 7 columns there.
