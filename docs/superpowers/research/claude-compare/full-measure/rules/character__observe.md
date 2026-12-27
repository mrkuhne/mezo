# character/observe
Score (m1): facts 4.13 / rules 3.97 / useful 3.13 / hu 3.97; 30 answers, 17 with facts<5.

| Error type | Cases | itemIds |
|---|---|---|
| Over-interpretation beyond the signal | 9 | ilona-03, gabor-05 |
| Should have returned [] (trivial or empty signal) | 6 | bence-03, ilona-09 |
| Grammar ("hogyan éreztél magad") | about 4 | anna-01, dora-09 |
| Misread field: "nincs objektív párja" read as "no data" | 1 | anna-05 |
| Duplicate observations from one entry | 1 | anna-01 |

Judge check (anna-05 opened): the judge is right that there is data; the signal text invites the mistake: `B/character/detector/SelfCalibrationDetector.java:83` says the mental and stress scales "nincs objektív párja a rendszerben, ezért kimaradt". ilona-07: judge accepts either [] or a weight-1 note, fair.

Cause: model, helped by the contract. `B/character/service/CharacterObservationService.java:183` says "0–3 megfigyelést adj" and never says when 0 is right, so a neutral entry still gets a sentence with something added to it.

Proposed first change (instruction, appended to outputContract()):
> A [] teljes értékű válasz, és akkor ez a helyes, ha a jel semleges, egyszeri apróság, vagy csak annyit mond, hogy nincs eltérés. A felhasználónak a tartalmatlan megfigyelés csak zaj. Ha írsz, csak azt mondd ki, ami a jelben benne van: a hatást, okot vagy érzést, amit a jel nem említ, hagyd el vagy kérdezd meg. Például: "Ma vettem új futócipőt" jelre a válasz []. "Az új cipőben könnyebbnek éreztem a futást" jelre már írhatsz egy megfigyelést, a cipőről és a könnyebbségről, másról nem.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
