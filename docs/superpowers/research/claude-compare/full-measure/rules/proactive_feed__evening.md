# proactive_feed/evening

Score (m1): facts 2.65 / rules 3.10 / useful 3.25; 20 answers, 16 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Silent card: prose only or prose before the JSON | 3 | other-evening-01, -20, -35 |
| Copies the app prompt's typo "azt beszámolom" | 8 | other-evening-03, -31 |
| Rolling window called "this week", items added or left out | several | other-evening-07, -31 |
| Certain cause, then a hedge | a few | other-evening-03, -25 |
| Invented feeling or trend ("movement feels good", "zero energy" for 2/10) | a few | other-evening-16, -25, -31 |
| Main event of the day missed | a few | other-evening-05 (older pass) |

Judge check: other-evening-31 opened: fair ("eddig a héten 30 perc futás és egy könnyű erősítés" mixes two windows). other-evening-05 is scored 5/5/4 and is fine on facts. Journal complaint in other-evening-27 is unfair.

Cause: model; the typo is `B/proactive/service/CompanionMessageGenerator.java:713`. Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész. Az időszakot úgy nevezd meg, ahogy az adat: „az elmúlt hét napban”, nem „a héten”. Érzést és okot akkor írj, ha a felhasználó maga mondta vagy a sorok mutatják; különben kérdezd meg. Például: „fáradtnak jelölted magad” és „mi vette ki ma az erőt?”.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
