# recipe_breakdown/prose
Score: facts mean 4.05, rules 3.25, hungarian 3.50; 15 of 20 below 5 (facts 1: 1, 3: 1, 4: 13).

| Error type | Count | Examples (other-recipe-...) |
|---|---|---|
| tagline breaks its rule (two strengths, wrong weak point, "makróarány") | 7 | 11, 15, 21, 35, 37 |
| defining ingredient fully replaced, or the biggest source not touched | about 5 | 13, 21, 39 |
| "jól lakat" for "jól laktat" | 5 | 05, 09, 19 |
| ingredient blamed where no FORRÁSOK line exists | 4 | 09, 19, 27, 37 |
| internal scoring wording ("teljes pont", "pontszámot") | 4 | 11, 27, 33 |
| sentence count off (summary 4, details 1) | 4 | 01, 13, 15, 33 |
| one tip spoils another dimension | 3 | 05, 07, 13 |
| statement against the data (carbs called good while under target) | 1 | 23 |

Judge check: right on 19, 23 and 39 (checked against the input). "szinte teljesen" for a 100% share is noted but not counted as false, which is fair.

Cause: model. Every broken rule is already in the prompt (`backend/src/main/java/io/mrkuhne/mezo/feature/recipe/service/RecipeBreakdownProseService.java:46-156`); the prompt is long and these get lost, so the block is a short closing check on the frequent ones.

## Proposed first change (instruction, Hungarian like the prompt)
"Küldés előtt nézd át ezt a négyet. A tagline pontosan egy erősséget és a LEGGYENGÉBBET nevezi meg, hétköznapi szavakkal, és egyezik az IRÁNY sorral. A summary legfeljebb három mondat, minden details érték kettő vagy három. Hozzávalót csak ott nevezz meg okként, ahol van hozzá FORRÁSOK sor; a makrónál elég az arány és az irány. A helyes alak „jól laktat”, a pontozás szabályait (például „teljes pont”) pedig hagyd ki."
