# meal_coach/verdict
Score: facts mean 1.10; 30 of 30 judged answers below 5 (facts 1: 29, 4: 1); 3 further days ended empty.

| Error type (counts overlap) | Count | Examples (itemId = day-mealcoach-...) |
|---|---|---|
| misread field: context sub-scores told as real kcal/protein budget use | 21 | anna-03, bence-09 |
| invented (sugar/fibre "?" turned into claims, guessed ingredients) | ~18 | bence-01, gabor-03 |
| contradicts data / misread plant diversity "0 categories" | ~15 | anna-05, mate-07 |
| meal share of the day overstated | ~9 | anna-05, bence-05 |
| missing dimension note (rule) | ~7 | see notes file |
| NOVA 2 called unprocessed; time of day | 3 + 3 | see notes file |

Judge: right on the checked case (anna-03 says the calorie budget stands at 84% while 290 of 3100 kcal were eaten before lunch).

Cause (top type): INPUT. The prompt carries `context (Időzítés & kontextus): score 0.63 ... Időzítés 100% · kcal-keret 77% · fehérje 13%.`
These are 0-100 fit scores (meal kcal against the slot reference, meal protein against the slot target), but read as
"share of the budget used". Built: `feature/nutrition/service/MealScoringService.java` contextDim (~735-777),
`resources/messages_hu.properties:231` (`FUEL_SCORE_CONTEXT_TEXT`), appended at `feature/meal/service/MealCoachPrompt.java` ~326-333.
Automated check: 43 of 59 verdicts quote one of these percentages.
Second input issue: `MealScoringService.plantDiversityDim` (~602) counts only pantry categories, so a vegetable soup from a
composite dish shows "0 különböző növényi kategória".

Empty answers (anna-01, bence-07, gabor-07): the response looks like JSON but has wrong bracket nesting after
`dimensionNotes` (anna-01 one extra `}` before `,"glucose"`; bence-07 and gabor-07 a stray `]` where `}` belongs).
`MealCoachService.generate` cuts from first `{` to last `}`, `objectMapper.readValue` throws, the exception is caught and
`List.of()` is returned: the whole day is lost, no retry, no schema-enforced output. Separate follow-up: retry once or
use structured output.

## Proposed first change (input fix, prompt only; app UI text unchanged)
In `MealCoachPrompt`, render the context dimension from its rows in words and drop the 0-100 sub-scores, for example:
`context: ez az étkezés 420 kcal, a slot kb. 650 kcal-os kerete mellett; fehérje 18 g a slot 45 g-os céljából; időzítés az ablakon belül.`
(invented values). The model then has a real comparison to repeat and no percentage it can read as daily usage.
