# proactive_feed/people

Score (m1): facts 2.60 / rules 2.80 / useful 2.10 / hu 3.60; 10 answers, 10 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Blamed for not using the week's excerpts (not the model's fault) | 10 | other-people-02, -08, -20 |
| Calls friends or colleagues "mentee" (test artefact) | several | other-people-08, -13 |
| Recites the method ("too few weeks", "absence proves nothing") | most | other-people-04, -08 |
| Invented comparison or pattern ("your week is calmer", "mentees appear at the edge of the day") | a few | other-people-04, -08 |

Judge check: other-people-04 and -08 opened. UNFAIR in large part: the model gets only name, relation, weekly count and direction (`B/proactive/service/CompanionMessageGenerator.java`, HETI EMBERKÉP block, about lines 830-848), no excerpts; and every person is labelled "Mentee · teszt" by `backend/src/test/java/io/mrkuhne/mezo/support/populator/PersonPopulator.java:32`. Fair: the method recital and the invented comparisons.

Cause: input first (no excerpts: a product limitation; wrong label: harness bug), model second. Shared by the eight proactive_feed kinds: (1) the answer is read as bare JSON (`B/proactive/service/FeedGenerationService.java:128`, `stripJsonFence` at :151 only removes a fence at the very start), so prose in front of the object means a silent card; (2) today's journal texts reach the model only through memory recall (`B/proactive/service/FeedContextAssembler.java`), so judge notes that miss them blame the model for data it never got.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Annyit mondj a hétről, amennyit a sorok mutatnak: ki hányszor került elő, és egy kérdés róla. A módszertani fenntartásokat tartsd meg magadnak. Például: „Juli háromszor került szóba. Mi volt vele a héten, ami megmaradt benned?” Rövid kártya a jó kártya. A válaszod egésze egyetlen JSON objektum, az első karaktere „{”, az utolsó „}”: az alkalmazás csak ezt tudja beolvasni, minden elé írt gondolatmenet miatt a kártya elvész.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
