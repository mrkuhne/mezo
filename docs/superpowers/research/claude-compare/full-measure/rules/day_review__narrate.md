# day_review/narrate
Score: facts mean 1.60; 30 of 30 below 5 (facts 1: 23, 3: 3, 4: 4).

| Error type (counts overlap) | Count | Examples (day-...) |
|---|---|---|
| wrong period: yesterday told as "ma", the change placed on "holnap" | 23 | anna-03, gabor-01 (see notes) |
| dimensionNotes keys are Hungarian labels, not ids (rule) | ~16 | see notes |
| two changes instead of one (rule) | ~11 | see notes |
| carbs/fat praised without a target | 10 | anna-07, see notes |
| field misread: "check-in: 1 / 4" or "napok: 3 / 7" read as week counts | few | dora-07, anna-07 |
| system-prompt example copied into the answer | few | ilona-01 |

Judge: right on the 4 checked cases (anna-03, gabor-01, anna-07, dora-07).

Cause (top type): INPUT and prompt. The user message only says `Nap: 2026-11-17`, with nothing marking it as yesterday
(`DayReviewService.java` ~431), while the system prompt (~84-115) says the user reads it in the morning about yesterday,
then asks for the one thing to change "ma", with the example "... ma este ez a legjobb befektetés".
Other input ambiguities: `c · f: 198 g · 42 g` has no target (`DayEvaluationEngine.java:233, 242-246`); `check-in: 1 / 4`
(`:469`) and `napok: 3 / 7` (`:481`, days in the rhythm window) are unlabeled.

## Proposed first change (input line plus instruction)
Render the line as `Nap: 2026-11-17 (tegnap; ma reggel olvassa)` and add to the system prompt:
"Az időket a reggeli olvasó szemszögéből írd, hogy tudja, mi történt már és mit tehet még: a napló napja `tegnap`,
múlt időben; a teendő `ma`. Például: „Tegnap későn került sorra a vacsora, ma érdemes egy órával előbbre hozni.”
vagy „A tegnapi séta megvolt, ma ugyanazt ebéd után is beillesztheted.”"
