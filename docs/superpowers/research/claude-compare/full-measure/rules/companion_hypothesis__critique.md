# companion_hypothesis/critique
Score (m1): facts 4.22 / rules 4.11 / useful 4.03 / hu 4.17; 36 answers, 13 with facts<5 (4 at 2 or lower).

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| statistical 0.4-0.6 although no r/n value exists | 7 | pattern-asis-dora#2, pattern-late-meal-short-sleep-mate#2 |
| grounded=true or l3align too lenient | 5 | pattern-too-thin-anna#2, pattern-short-sleep-low-energy-anna#2 |
| Hypothesis' false "always/only/range" passed on unchecked | 4 | pattern-late-meal-short-sleep-gabor, pattern-too-thin-anna#2 |
| Wording: jargon, loan translations | 4 | pattern-short-sleep-low-energy-anna, pattern-too-thin-gabor#2 |

Judge check (asis-dora#2 input opened): right on the missing r/n. Its facts=1 punishes the critique for a claim it repeated from the hypothesis; that is fair only because checking is the critic's job.

Cause: input (prompt) mostly. `B/companion/service/HypothesisPipelineService.java:128-140`: "ha nem hivatkozhatsz konkrét r/n értékre, pontozz alacsonyra" gives no number for "low", and the closing line "A kevés statisztika önmagában nem teszi megalapozatlanná az óvatos kérdést" is read as leave to score higher.

Proposed first change (instruction, appended to CRITIQUE_PROMPT):
> A statistical pontnak rögzített mércéje van: ha nem tudsz r és n értéket idézni a statisztikai mintákból, legfeljebb 0.3, akkor is, ha a példanapok meggyőzőek. A grounded és a kérdés megtartása ettől független. Minden "mindig", "egyik sem", "kivétel" és tól-ig állítást vess össze soronként az adatokkal, és ha egy ellenpéldát találsz, írd le a napját. Például: "a reasoning szerint nem minden úszós nap volt nyugodt: márc. 6-án a feszültség 7". A reasoning legfeljebb négy rövid mondat.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
