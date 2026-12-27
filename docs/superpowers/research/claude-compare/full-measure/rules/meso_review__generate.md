# meso_review/generate
Score: facts mean 2.80, rules 2.80; 9 of 10 below 5 (facts 1: 4, 3: 1, 4: 4).

| Error type | Count | Examples (other-mesoreview-...) |
|---|---|---|
| list markers for the suggestions | 4-5 | 04, 10, 15, 20 |
| bold section headings | 4 | 06, 08, 13, 17 |
| wrong or unsupported fact (24 days for 28, weight gain called e1RM gain, "hangulat" data, week longer than 7 days) | 4 | 02, 04, 15, 20 |

Judge check: the four facts=1 are right. UNFAIR in two places: 06 (a journal note about the knee) and 20 (an 81.5 kg weigh-in) are blamed as ignored, but neither is in the input; the generator sends only title, self-rating, results and weekly context. Also in 04, 10, 15, 20 the medals are dated after the run's end date, which pushed 20 to its wrong inference (likely an artifact of how the case builds its sets; not verified).

Cause: model (`backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/MesoReviewGenerator.java:68`; the prompt already forbids headings and lists). The legend's "a late close may make the last week longer than 7 days" invites the guess in 20, and it does not explain deltaKg vs e1RM. Note that the missing journal note is a product gap if the review should know about pain.

## Proposed first change (instruction, Hungarian like the prompt)
"Írj sima bekezdéseket: a négy rész egy-egy átvezető mondattal induljon (például „Ami elakadt: …”), a javaslatok is mondatokban jöjjenek („Először…, emellett…”), mert a felület a csillagot és a listajelet nyersen mutatja. Minden számot a saját mezőjének nevével együtt olvass: a futam hossza a daysTotal, a deltaKg a legjobb szett súlyának változása, az e1RM változása a firstE1rm és lastE1rm különbsége. Csak olyan adatfajtát nevezz meg meglévőnek, amely a JSON-ban tényleg szerepel."
