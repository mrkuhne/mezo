# proactive_challenge/generate
Score: facts mean 2.70; 28 of 30 below 5 (facts 1: 12, 3: 5, 4: 11). Types below cover the 17 with facts 3 or lower.

| Error type | Count | Examples (long-challenge-...) |
|---|---|---|
| unsupported or invented statement | 6 | dt-injury, mv-progress |
| misread field: total logged sets as last session (2); 6-7/10 energy or 7/10 stress read the wrong way (3) | 5 | dt-plain, gf-thin |
| wrong period (flu "last week", "yesterday's 5 workouts", "tomorrow's squat") | 3 | an-thin, mh-progress |
| overstated fatigue or earlier value | 3 | bb-progress, bb-thin |

Judge: right on the 4 checked (dt-progress, dt-plain, gf-thin, mh-progress). Many facts 4 notes criticise usefulness
rather than a fact.

Cause: mixed. INPUT: `0: Kitörés (PR≈12 kg, logolt szettek=6)` is the all-time set count with no per-session figure
(`ChallengeGenerator.java:230`); the system prompt says "mai edzésére" although every case is a planned rest day;
`elmúlt 7 nap (gördülő ablak) ... 5 gym-edzés` was read as yesterday. MODEL: check-in values and invented chains.

## Proposed first change (input fix)
Replace the set count with the last session in words, for example (invented):
`0: Evezés (PR≈40 kg; legutóbb 02-10-én 3 szett, 10 ismétlés 35 kg, RIR 2; eddig összesen 12 szett)`.
This removes the false "4 sets is a step back" reading and gives Volume a real baseline. Follow-up: on rest days say the
challenge is for the next planned session.
