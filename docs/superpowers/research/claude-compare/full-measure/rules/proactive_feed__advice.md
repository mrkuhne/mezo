# proactive_feed/advice

Score (m1): facts 1.90 / rules 2.90 / useful 3.40 / hu 3.70; 10 answers, 10 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| New action beyond the given SUGGESTIONS (snack, yoghurt, eat on waking) | about 5 | other-advice-13, -08, -15, -18, -20 |
| Claim beyond the FACTS about the rest of life ("everything else holds", "third unrested morning", misread habit chain) | about 6 | other-advice-04, -02, -06, -10, -17 |
| Three paragraphs where a short card is asked | most | other-advice-13 |

Judge check: other-advice-04 and -13 opened: fair. The task forbids new actions (`B/proactive/service/FeedMessagePrompts.java:26-28`). -04: "the other chains hold" is not supported.

Cause: model, helped by the input: the whole snapshot and personal facts are attached although the task is to personalise one fact, and the shared prompt says to write as many paragraphs as there is to say. Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Ez a kártya egyetlen tanácsot tesz személyessé: a teendő pontosan az, ami a JAVASLATOK között áll, te azt mondod meg, hogy az ő napjába hogyan illik. Ténynek azt írd, ami a TÉNYEK között vagy a hozzá tartozó sorban szó szerint látszik. Például a „sétálj ebéd után” javaslatnál ennyi: „a mai nyugodt napba ez befér”. Két rövid bekezdés elég. A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
