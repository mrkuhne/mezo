# companion_person_fact_extract/extract
Score (m1): facts 4.69 / rules 4.59 / useful 4.59 / hu 4.79; 29 answers (decision-person-51 errored), 5 with facts<5; check.right=false 3.

| Error type | Cases | itemIds |
|---|---|---|
| Missed fact because "anyu" (alias of Erzsi) is not in the input | 3 | decision-person-05, -54 |
| Nuance weakened or shifted | 2 | -04, -06 |

check.right=false: -05, -16, -54. The expected values are right for the app; the model is not at fault: it saw only "ISMERT SZEMÉLYEK: Erzsi" and was told to use listed names only.

Judge check (05, 16, 54 opened): judge says this itself but still scores 2-3. It should not count against the model.

Cause: input. `B/companion/service/PersonFactExtractionService.java:137` maps known persons to `name` only and `:155` sends that list. `KnownPerson` already carries `aliases` (`B/people/service/PersonFactService.java:82`), and `B/companion/service/PersonExtractionService.java:560-565` already prints them.

Proposed first change (input fix): render each person as "Erzsi (anyu)" the way PersonExtractionService does, and add to the prompt:
> A zárójelben álló szó ugyanannak a személynek a másik megszólítása: ha a felhasználó azt használja, a tényt a listán álló névhez írd. Például "Pali (bátyám)" mellett a "Bátyám minden reggel fut" Palira vonatkozik.
Check `resolve` (`:357-366`) still matches the returned name.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
