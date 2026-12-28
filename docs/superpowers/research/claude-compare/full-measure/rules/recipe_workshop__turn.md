# recipe_workshop/turn
Score: facts mean 1.60, rules 2.10; 10 of 10 below 5 (facts 1: 8, 4: 2).

| Error type | Count | Examples (other-workshop-...) |
|---|---|---|
| APP: pantryItemId set and macros nulled by name matching after the answer; judge calls it an invented id | 7 | 03, 05, 07, 09, 15, 17, 19 |
| reply contradicted by the app's rewrite ("I estimated it", "I doubled every macro") | about 6 | 05, 07, 09, 17, 19 |
| MODEL: says rows were hand-set because source is "estimate" | 1 | 13 |
| MODEL: no usable per-serving macro effect in the reply | 3 | 01, 09, 17 |
| MODEL: reply too long, talks about the pantry catalog | 2 | 03, 19 |
| MODEL: ingredient used in steps but missing from the lines | 2 | 01, 15 |

Judge check: WRONG on every "invented id". The raw answers have pantryItemId null and full macros on 03, 05, 07, 15, 19 (empty pantry), and on 09 and 17 the extra id (uborka, olívaolaj) is the app's too. No raw answer contains an id outside the catalog it was given.

Cause: APP. `backend/src/main/java/io/mrkuhne/mezo/feature/recipe/service/RecipeWorkshopValidator.java:102-110` name-matches every line without a model id, against the whole verified catalog (`RecipeWorkshopService.java:121-125`), sets the id, swaps the unit and drops the macros, and `ensureItem` puts the food on the shelf. It also does this to rows that already carried macros in the current draft, against the prompt's own "do not touch his rows" rule. Product bug worth a ticket. Reply faults: model (`RecipeWorkshopService.java:59-75`).

Rubric fix: the judge needs the raw model answer; ids and null macros added by the app are not the model's.

## Proposed first change (instruction, Hungarian like the prompt)
"A reply legyen 2–3 rövid mondat: mit változtattál, és ez nagyjából mit jelent adagonként (például „így adagonként kb. 8 g-mal több a fehérje”). Csak olyat állíts, ami a visszaadott vázlatban tényleg látszik. A "source":"estimate" becsült sort jelent, nem azt, hogy a felhasználó kézzel állította. Azt, hogy egy sor a kamrából jön-e, ne részletezd, mert az alkalmazás ezt utólag maga dönti el. Ami a lépésekben szerepel (például víz vagy fűszer), az a sorok között is legyen ott."
