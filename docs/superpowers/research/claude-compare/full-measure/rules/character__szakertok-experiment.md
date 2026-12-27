# character/szakertok-experiment

Score (m1): facts 4.07 / rules 3.80 / useful 3.30 / hu 3.90; 30 answers, 26 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| askText does not end in "tegnap?" (not checked by the app) | 8 of 30 | character-experiment-anna-07, bence-09, mate-07 |
| Habit only loosely follows from the chosen opinion (generic screen-free hour) | several | character-experiment-ilona-07, dora-03, gabor-03 |
| Hypothesis in first or third person instead of addressing him | several | character-experiment-anna-01, anna-05, bence-07, mate-09 |
| Vague habit ("fix esti rutin") or double question | a few | character-experiment-mate-05, mate-07 |
| Grammar ("nő a átlagos") | a few | character-experiment-bence-07 |

Judge check: mate-09 and ilona-07 opened: fair (mate-09 even writes "az energiaszintem" and asks for an unfounded evening snack). The claimId is in the response and stripped from the stored output, so "claimId missing" would be unfair.

Cause: model. Prompt at `B/character/service/szakertok/SzakertokProposer.java:74-84`; the payload gives only day counts, no averages.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Az askText egy múlt idejű, eldöntendő kérdés a szokásról, és a „tegnap?” szóra végződik, például: „Megittál egy pohár vizet ébredéskor tegnap?”. A szokás a választott vélemény saját témájából következzen, és legyen megfogható: mit, mikor, mennyi ideig. A hypothesis tegezve szól hozzá egy mondatban, például: „Ha ebéd után sétálsz tíz percet, várhatóan jobb lesz a délutáni energiád.”

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
