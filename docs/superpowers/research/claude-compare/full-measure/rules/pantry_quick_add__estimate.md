# pantry_quick_add/estimate
Score: facts mean 4.50, rules 5.00; 4 of 10 below 5 (facts 3: 1, 4: 3). Labels: 8 right, 2 wrong.

| Error type | Count | Examples (other-pantry-...) |
|---|---|---|
| fatty prepared food estimated at or below the lean end (kcal, fat) | 2 | 05, 09 |
| protein or carbs a little off a typical product | 2 | 03, 15 |

Judge check: fair; both label failures (05, 09) are real underestimates.

Cause: model knowledge; the prompt (`backend/src/main/java/io/mrkuhne/mezo/feature/pantry/service/PantryQuickAddService.java:56`) only says "typical values of the generic food". The answer stays one JSON object.

## Proposed first change (instruction, English like the prompt)
"Cured meats, rich pastries, fried snacks and other fatty prepared foods are usually heavier than a first guess, so take the typical full-fat shop or home version rather than the lean end: a salami is often near 500 kcal per 100 g, and a butter croissant has well over 20 g of fat."
