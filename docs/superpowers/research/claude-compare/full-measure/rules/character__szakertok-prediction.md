# character/szakertok-prediction

Score (m1): facts 3.90 / rules 3.93 / useful 3.00; 30 answers, 26 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Sentence speaks of a multi-day average, the fields check one day | 23 of 30 mention average or several days | character-predict-anna-09, mate-01, mate-09 |
| Vague "a következő napokban" | 23 of 30 | character-predict-bence-03, gabor-07 |
| Condition in the sentence but not in `condition` | about 9 | character-predict-anna-03, dora-01, gabor-05 |
| Decimal point instead of comma | 8 | character-predict-bence-01, dora-01 |
| Unsupported "because" or effect | a few | character-predict-bence-07, bence-09 |
| Opinion misread | 1 | character-predict-gabor-01 |

Judge check: dora-01 and anna-09 opened: fair (conditional or 3-day sentence, `condition` null, one day checked). gabor-01: the opinion in the case data is itself ambiguous ("hat óra körül alszol"), a weak case. ilona-03 refused correctly and was scored 5. The stored output has `day` for `dayOffset`; that is the app.

Cause: model, helped by the input: the prompt says "a következő napokban" (`B/character/service/szakertok/SzakertokProposer.java:89-100`) and the averages are printed with a decimal point (`:189`, `toPlainString`).

## Proposed first change (instruction, appended to the system prompt for Claude)

> A mezők egyetlen napot ellenőriznek, a sentence pontosan azt mondja, amit ők: nevezd meg a napot („holnapután”, „három nap múlva”), az értéket és a küszöböt, tizedesvesszővel. Ha a mondatban „ha” vagy „után” van, ugyanaz a mai feltétel álljon a condition mezőben; feltétel nélkül a condition null. Például: „Holnapután 6,5 fölött lesz az energiád.”

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
