# boop_brief/verdicts
Score: facts mean 2.33; 29 of 30 below 5 (facts 1: 17, 4: 12).

| Error type (counts overlap) | Count | Examples |
|---|---|---|
| sleep compared wrongly (goal vs usual, direction flipped, deficit claimed for a missing night) | 8 (facts 1) | anna-07, bence-07 |
| invented cause for pulse | ~11 | see notes |
| time of day, late or past meals misjudged | ~11 | see notes |
| load or target status misread | 3 | dora-03, mate-09 |

Judge: right on anna-07 and bence-07. WRONG on rules in ~28 of 29 notes: it penalises an extra `"conflict"` key that the
model never sent (0 of 30 raw responses; 30 of 30 outputs carry `"conflict":null`, added by the app record
`BoopVerdictWriter.Verdicts`, `BoopVerdictWriter.java` ~56-70). Judge the raw response or strip app fields.

Cause (top type): model error enabled by INPUT. Two lines compare the same night with different yardsticks:
`Alvás: Tegnap 7 ó 6 p, az előző napok átlaga 6 ó 0 p (felfelé húzza)` and `7 óra 6 perc (cél 8 óra)`.
Neither says "longer than usual". Built `BoopRegeneracio.java:139-140`, `BoopPrompts.java:73, 117-222`.
Past unlogged meals are shown as "(tervezett)" (~170), which reads as still to come.

## Proposed first change (input fix)
State both comparisons in words in one place, for example (invented):
`Alvás múlt éjjel: 6 ó 40 p; 30 perccel több a szokásosnál (6 ó 10 p), 1 ó 20 perccel kevesebb a célnál (8 ó).`
and when the night is missing: `Alvás múlt éjjel: nincs adat.` Follow-up: mark past unlogged meals "nincs rögzítve".
