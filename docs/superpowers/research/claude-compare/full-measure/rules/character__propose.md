# character/propose

Score (m1): facts 3.69 / rules 3.37 / useful 3.00 / hu 3.87; 52 answers, 43 with facts<5; 55 proposals, no answer was [].

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Confidence too high for one observation | very frequent | character-integrate-bence-07, mate-03, ilona-06 |
| Single event made into a trait where [] was right | many | character-integrate-bence-05, dora-04, gabor-07#2, character-complex-ilona-03#3 |
| claimId on NEW (dropped by the app) or empty string | 23 of 55 | character-integrate-anna-05, gabor-05 |
| sensitive=true on a non-sensitive topic | a few | character-complex-bence-03, character-integrate-gabor-03, gabor-07 |
| Third person instead of addressing him | a few | character-complex-mate-03, anna-03 |
| Meaning of a number or period changed ("below 6.4" to "6.4 on average") | a few | character-integrate-ilona-02, anna-01 |
| DOWN with a higher confidence than the current one | 1 | character-complex-bence-01 |
| Self-report not marked, meta remark inside the claim, Cyrillic letters | a few | character-integrate-gabor-01#2, gabor-07, character-complex-dora-03 |

Judge check: complex-bence-01 verified: current value 0.45, DOWN given with 0.6, fair. ilona-02 verified against the input: fair. Unfair: penalising a claimId on NEW, which the app sets to null (`B/character/service/KonziliumProposalRound.java:367-372`). The "character-complex-*" ids are propose calls of the complex-integrate cases.

Cause: model. The contract (`B/character/service/KonziliumProposalRound.java:418-438`) says 0-3 proposals but never when 0 is right, and gives no confidence scale.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Az üres tömb [] teljes értékű válasz: akkor ez a helyes, ha a jel egyszeri apróság. A confidence a bizonyíték mennyiségét mutatja: egy megfigyelésre legfeljebb 0,4; DOWN esetén kisebb az állítás mostani értékénél. A text neki szól, tegezve, és az időszakot meg a számot úgy adja vissza, ahogy a forrás: például „A héten kétszer úsztál” (nem: „rendszeresen úszik”). NEW javaslatnál a claimId null.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
