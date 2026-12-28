# proactive_feed/midday

Score (m1): facts 2.20 / rules 3.25 / useful 3.25; 20 answers, 19 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Copies the app prompt's typo "azt beszámolom" | 11 | other-midday-01, -14, -39 |
| Silent card: prose before the JSON | 1 | other-midday-18 |
| Rolling 7 days called a week, "three in a row" when two, wrong run list | several | other-midday-01, -05, -14, -35 |
| "Two weeks" claimed from 7 days of data | a few | other-midday-03 |
| Ignores today's meals or events | a few | other-midday-12, -14 |
| Cause stated, then hedged | a few | other-midday-10 |

Judge check: other-midday-14 and -18 opened: fair (the listed run of the 25th is outside the given window; prose is silence). Journal complaints in other-midday-18, -25, -37 are unfair where the text is absent from the input.

Cause: PRODUCT BUG, not the model: `B/proactive/service/CompanionMessageGenerator.java:713` says "azt beszámolom" (should be "azt beszámítom"), and the model quotes it. Otherwise model counting. Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész. A darabszámot és a sorozatot a sorokon végigszámolva add meg, és az időszakot úgy nevezd meg, ahogy az adat: „az elmúlt hét napban”, nem „a héten”. Például két jó éjszaka egy gyenge után két egymás utáni jó éjszaka. A déli üzenet abból induljon ki, ami ma már történt: a mai étkezés, mozgás vagy bejegyzés az első mondanivaló.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
