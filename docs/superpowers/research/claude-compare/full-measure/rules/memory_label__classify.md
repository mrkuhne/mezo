# memory_label/classify
Score (m1): facts 4.74 / rules 4.74 / useful 4.74 / hu 5.00; 31 answers, 2 with facts<5; check.right=false 2.

| Error type | Cases | itemIds |
|---|---|---|
| Figurative or negated sensitive word labelled "special" | 2 | memory-label-45, memory-label-46 |

check.right=false: -45 "A diétám a vallásom: ..." -> model said special, expected none. -46 "politikamentes, csendes este" -> model said special, expected none. In both the model is wrong and the expected value is right.

Judge check (both opened): the judge is right.

Cause: model, helped by the prompt. `B/companion/service/MemoryLabeller.java:45-60` lists "vallás, politikai nézet" and says "Ha bizonytalan ..., az érzékenyebbet add", with no word on figures of speech, so the trigger word wins.

Proposed first change (instruction, appended to PROMPT):
> A címkét a sor jelentése dönti el, nem egy benne szereplő szó. Az átvitt értelmű vagy tagadó használat nem érzékeny adat: aki azt írja, hogy a futás a szentélye, a futásról beszél, a "vitamentes ebéd" pedig nem konfliktus. Az "érzékenyebbet add" szabály akkor él, ha valóban kétséges, hogy az emberről elárul-e ilyet.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
