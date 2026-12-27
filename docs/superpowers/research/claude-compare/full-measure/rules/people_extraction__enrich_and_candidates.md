# people_extraction/enrich_and_candidates
Score (m1): facts 4.87 / rules 4.73 / useful 4.70 / hu 5.00; 30 answers, 4 with facts<5.

| Error type | Cases | itemIds |
|---|---|---|
| Tone read in where the text states no feeling | 2 | decision-people-38, decision-people-40 |
| Intensity or context debatable | 2 | decision-people-29, decision-people-30 |
| Possible lasting fact not recorded | 1 | decision-people-29 |

All four are facts=4: small, and no invented people or facts.

Judge check (38 opened): the judge is arguable. A cancelled workout read as mildly negative is allowed by the case's own expected value ("neutral|negative").

Cause: model, with a prompt that defines the tone values but not when to use neutral: `B/companion/service/PersonExtractionService.java:150-180` (marker at `:95`).

Proposed first change (instruction, appended under the tone bullet):
> A tone azt írja le, amit a szöveg érzésként kimond vagy egyértelműen mutat. Ha csak az történt meg van írva, mit csináltak vagy mi maradt el, a tone "neutral" és az intensity 1. Például: "Zsolt átvitte a csomagot" neutral; "Zsolt átvitte a csomagot, nagyon hálás vagyok" positive.
Low priority.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
