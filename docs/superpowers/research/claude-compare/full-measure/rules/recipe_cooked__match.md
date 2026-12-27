# recipe_cooked/match
Score: facts mean 4.43, rules 4.57; 3 of 7 below 5 (facts 3: 1, 4: 2).

| Error type | Count | Examples (other-cooked-...) |
|---|---|---|
| general word, the food he keeps (listed first) not chosen: null, or a different plain kind | 2 | 03, 05 |
| exact generic name chosen over the flavoured shelf food | 1 | 07 |

Judge check: right on the facts of 03 and 05, but the model is not told which candidates are on the shelf; only the order carries it. 07 is defensible (judge says so too).

Cause: partly input. `backend/src/main/java/io/mrkuhne/mezo/feature/recipe/service/RecipeCookedSelection.java` userMessage sends id, name and brand, no "on his shelf" mark, although `backend/src/main/java/io/mrkuhne/mezo/feature/pantry/service/PantryMatcher.java` (shortlist) ranks shelf foods up. The prompt says "when unsure, answer null" (`RecipeCookedSelection.java:57`). Marking shelf rows in the list would be the stronger fix.

## Proposed first change (instruction, English like the prompt)
"The candidates of a line are listed best first, and foods he keeps at home are moved ahead. When he used a general word and the first candidate is a plain, unprepared kind of that food, choose it, because it is most likely what he cooked with: for "joghurt", a first candidate "Görög joghurt" is a match, while "Joghurtos süti" is a different food."
