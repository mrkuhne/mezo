# recipe_cooked/extract
Score: facts mean 1.20, rules 1.80; 10 of 10 below 5 (facts 1: 9, 3: 1). Right/wrong labels: 3 right, 7 wrong.

| Error type | Count | Examples (other-cooked-...) |
|---|---|---|
| APP: servings 1 and category "dinner" added (model said null / no category), blamed on the model | 10 | 01, 05, 07 |
| APP: default name "Főztöm" when the model said name null | 2 | 03, 19 |
| APP: unit converted to the food's basis unit (dkg, dl, ek to g/ml) | about 6 | 03, 09, 13 |
| APP: a count or unknown measure stored as that many grams ("1 db banán" shows as 1 g, flagged doubtful) | 7 | 01, 07, 11, 15 |
| MODEL: cook's "szelet" rewritten as "db" | 1 | 05 |
| MODEL: a measure word the parser does not know (adag, marék, konzerv) kept, so it lands in the food name | 2 cases | 07, 11 |

Judge check: WRONG in almost every case. It scored the app's review draft, not the model. In all 10 raw answers servings is null, name is null where nothing was said, and the units are the cook's ("8 dkg rizs", "1 db banán", "2 dl tej"). On 01, 09 and 19 there is no model error at all. The harness records the draft as output (`backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/area/OtherCases.java:505`).

Labels: the right/wrong check (`OtherCases.java:706-723`) measures the food matching (app + recipe_cooked/match), not this transcription. Of the 7 wrong: an exact generic food in the shared catalog ("Zabpehely", "Tej") beats the specific shelf food before any model is asked (01; 09 and 11 and 15 look the same kind: "Lazac" for "Lazacfilé", "Darált marha" for "Darált marhalapocka", "Skyr" for "Natúr skyr"); the pick model chose or refused differently (03, 05, 07); "mandulatej" gets no candidate at all because no word overlaps "Mandulaital" (07); the case expects no match for "áfonya" but the catalog holds "Áfonya" (07).

Cause: APP for nearly everything. Defaults: `backend/src/main/java/io/mrkuhne/mezo/feature/recipe/service/RecipeWorkshopValidator.java:65-66`, name `backend/src/main/resources/messages_hu.properties:305`. Conversion: `backend/src/main/java/io/mrkuhne/mezo/feature/pantry/service/PantryUnits.java:42-71` (a piece against a per-gram food keeps the number, doubt=true: by design, but the row reads "1 g"). Unknown measures: `backend/src/main/java/io/mrkuhne/mezo/feature/recipe/service/RecipeJsonLdParser.java:276-297` and `:338-346` ("adag", "marék", "konzerv" are missing from the unit table).

Rubric fix: judge the raw model answer, and say that the app's defaults, unit conversion, renaming and match fields are not the model's.

## Proposed first change (instruction, English like the prompt)
"Keep the cook's measure word in "ingredient" when it is on the unit list: "3 szelet sonka" stays "3 szelet sonka", not "3 db". A can is "doboz". For a measure word that is not on the list (a handful, a scoop, a mug), write only the food's name, for example "dió" for "egy marék dió": the app cannot read that word and would treat it as part of the food's name, and sourceText already keeps what he said."
