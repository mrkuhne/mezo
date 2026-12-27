# meal_draft/text
Score: facts mean 4.00; 20 of 30 below 5 (facts 1: 3, 3: 1, 4: 16). Most 4s name no concrete factual error.

| Error type | Count | Examples (day-mealdraft-...) |
|---|---|---|
| detail added that the user did not say (lekvár to szilvalekvár, olaj to olívaolaj) | 2 | m39, m57 |
| count given by the user marked "estimated" (rule) | 2 | m17, m31 |
| unit "szelet" not converted (rule) | 1-2 | m51 |
| macros inconsistent with kcal or mass | 2 | m47, m57 |
| food swapped for a shelf item by the APP, blamed on the model | 4 lines | m07, m55 |

Judge: WRONG on m07 and on the shelf names in m31/m55/m57. The raw model says "dió", "mustár", "banán", "sült tofu" with
`pantryItemId:null`; the server matcher renamed them (Mag Mix Lidl, Mustard, Banana, Tofu Plain). m39, m57 are right.

Cause: model for added detail. m07 is a real APP fault: `PantryMatcher` scores matched said words / said words
(`feature/pantry/service/PantryMatcher.java:62-72`), so search term "dió mag" matches "Mag Mix Lidl" on "mag" alone
(0.5 plus shelf bonus, above `MealLineMatcher.LOW_MIN_SCORE` 0.35, `:35`, `:192-198`). Worth its own bug ticket.

## Proposed first change (instruction, English like the prompt)
"Keep each name as specific as the user's own words, because the name is matched against their shelf and a guessed kind
picks the wrong product: \"tea mézzel\" gives \"méz\", not \"akácméz\"; \"egy kis tejjel\" gives \"tej\". A count the
user wrote, including a spelled one such as \"egy körte\", is amountSource \"stated\"."
