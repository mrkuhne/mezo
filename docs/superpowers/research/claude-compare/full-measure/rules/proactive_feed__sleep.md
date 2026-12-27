# proactive_feed/sleep

Score (m1): facts 2.70 / rules 3.50 / useful 3.60 / hu 3.50; 10 answers, 10 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Rolling 7 days read as the calendar week, or "the dense part of week 6 is behind you" | several | other-sleep-18, -20 |
| Missing log stated as not happened ("Edzés tehát nem történt") | 1 | other-sleep-06 |
| Tie called a single best | 1 | other-sleep-10 |
| Method or data-quality talk | a few | other-sleep-10, -20 |

Judge check: other-sleep-06, -10, -18 opened: fair. Unfair: other-sleep-17 (and -04) blame it for not knowing what woke him; that journal entry is not in the input.

Cause: model; the sleep evidence itself is clean (`B/proactive/service/FeedEvidenceAssembler.java`, `sleep()`). Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Az elmúlt hét nap gördülő ablak: nevezd így, és a naptári hétről vagy a mezociklus hetéről ebből ne következtess. A hiányzó naplót ismeretlenként mondd, például „edzés ma még nincs beírva”. A legjobb vagy legrosszabb éjszakát akkor nevezd egyedülinek, ha egy sincs vele egyenlő; különben írd: „az egyik legjobb”. A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
