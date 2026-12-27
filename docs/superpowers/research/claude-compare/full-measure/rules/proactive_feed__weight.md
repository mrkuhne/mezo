# proactive_feed/weight

Score (m1): facts 3.10 / rules 3.10 / useful 3.20; 10 answers, 9 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Silent card: prose only or prose before the JSON | 3 | other-weight-04, -18, -20 |
| Repeats the task wording ("a simított sor üteme") or method talk | a few | other-weight-08, -13 |
| Date or period misread | 1 | other-weight-10 |
| Cause guessed | a few | other-weight-10 |

Judge check: other-weight-04 opened: prose instead of JSON, the score is fair. Journal complaints (other-weight-02, -06, -20) are unfair: not in the input.

Cause: model (prose); the phrase "simított sor" comes from the task text, `B/proactive/service/FeedMessagePrompts.java:13`. Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész. Ez akkor is így van, ha a friss mérés meglepő: a kételyt a body egy mondatában mondd el, például „ez nagy ugrás egy nap alatt, mérd meg holnap is”. A felhasználónak hétköznapi szavakkal írj, például „hetek óta lassan lefelé tart”.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
