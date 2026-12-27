# proactive_feed/morning

Score (m1): facts 2.05 / rules 3.20 / useful 3.45; 20 answers, 19 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Silent card: prose before the JSON | 1 | other-morning-03 |
| Counts or ranges wrong (a value left out of a range, 3 weeks written as 3 years, wrong weekday) | several | other-morning-07, -10, -27, -29 |
| Missing log or old data turned into a statement ("three days of rest", old sleep as fresh) | a few | other-morning-05, -08 |
| Health or cause guess without support | several | see notes |

Judge check: other-morning-03 verified: the response is prose, so silence was wrong and the score is fair. Unfair where the note misses a journal entry: the text is not in the model input (other-morning-10, -25, -31, -37).

Cause: model (prose, counting); input (journal missing). Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész. Minden számot, napot és sorozatot a kapott sorokból számolj vissza, és az időszakot úgy nevezd meg, ahogy az adat: „az elmúlt hét napban”, nem „a héten”. Például ha öt érték közül a legkisebb 3 és a legnagyobb 7, a tartomány 3–7. Ami nincs naplózva, az számodra ismeretlen: „tegnapról nincs bejegyzés”.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
