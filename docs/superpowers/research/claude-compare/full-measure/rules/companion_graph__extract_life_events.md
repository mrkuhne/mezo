# companion_graph/extract_life_events
Score (m1): facts 4.70 / rules 4.30 / useful 4.43 / hu 3.88; 30 answers, 9 with facts<5.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Filler or interpretation sentence added to the summary | 8 | decision-life-18, decision-life-23 |
| Translated-sounding or faulty Hungarian ("Ez egy jelentős", agreement) | 4 | decision-life-16, decision-life-30 |
| Invalid PRECEDED_BY edges | 1 | decision-life-27 |
| Another person's news stored as the user's event | 1 | decision-life-28 |

Judge check (27, 30 opened, 6 outputs scanned): right on the filler. The judge calls two sentences a fault in places, but the prompt allows "1-2 mondat" (10 of 17 summaries use two): the fault is what the second sentence says, not its existence. Also: the answer for a user called Máté names "Gábor" in decision-life-30 (worth a check of the name placeholder or the case data).

Cause: model, invited by the format. `B/companion/graph/service/LifeEventExtractionService.java:95` asks for "1-2 mondat", and the second sentence gets used to explain why the event matters.

Proposed first change (instruction, in SYSTEM_PROMPT, replacing "1-2 mondat" with "egy mondat" and adding):
> A summary egyetlen mondat arról, mi történt, a nap szövegének tényeivel. A jelentőségét, a lehetséges következményeit ne magyarázd: az, hogy eseményként felvetted, már ezt jelzi, és a felhasználó a saját híréről nem akar minősítést olvasni. Például: "Ma aláírtad az első lakásbérleti szerződésedet." Élt csak akkor adj, ha a nap szövege maga mondja ki a kapcsolatot.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
