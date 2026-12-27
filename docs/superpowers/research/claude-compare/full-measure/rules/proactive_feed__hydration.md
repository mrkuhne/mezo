# proactive_feed/hydration

Score (m1): facts 4.30 / rules 3.60 / useful 3.10 / hu 3.70; 10 answers, 7 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Mostly data-quality talk about the log, several sentences | most | other-hydration-04, -06, -20 |
| Today's sleep or training time not connected | a few | other-hydration-06 |
| Stiff, half-hidden request | 1 | other-hydration-04 |

Judge check: other-hydration-04 and -06 opened: fair. The task text itself asks for one factual sentence about water (`HIDRATÁCIÓ` payload), which the answer overshoots.

Cause: model. The system prompt's caution that the log is not the true intake (`B/proactive/service/FeedMessagePrompts.java:30`) invites the long explanation. Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> A vízről egy tárgyilagos mondat szól, a naplóra elég egy fél mondat („eddig ennyi van beírva”). A hátralévő helyen azt írd meg, mi teszi ma a vizet érdekessé: a mai edzés időpontja, a rövid éjszaka vagy a meleg étkezés, ha az adatban látod. Például: „Este hatkor edzel, addig egy-két pohár még jól fér.” Egy rövid bekezdés elég. A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
