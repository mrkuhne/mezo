# character/monthly
Score (m1): facts 2.50 / rules 2.50 / useful 2.75 / hu 3.25; 8 answered (gabor-02 errored), 7 with facts<5.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Rule broken: RETIRE proposed on age/silence alone | 5 | mate-02, ilona-01 |
| Misread field: "utolsó mozgás" read as activity/measurement, not record change | 3 | dora-01, ilona-01 |
| Contradicts data: "no sleep/weight data" although logs exist | 2 | anna-01, ilona-01 |
| Grammar "a 1 aktív állításból" (template) | most cases | see cause 3 |

Judge check (ilona-01 opened): the experts receive only the claim lines, no logs and no tools. "No sleep data" follows from the input. The judge is right that it is false, wrong to put it on the model alone. The skeptic has tools and can see the logs.

Cause: input, three parts.
1. `B/character/service/CharacterMonthlyService.java:295` renders "<id> (biztonság x, kora N nap, utolsó mozgás N nap): text". "Mozgás" is a sport word in this app.
2. `CharacterMonthlyService.java:67-70` asks to RETIRE everything "amit a jelenlegi adatok már nem támasztanak alá", but gives no current data.
3. `CharacterMonthlyService.java:77` "a %d aktív állításból" is wrong for 1 and 5.

Proposed first change (input fix):
- Line format: "(biztonság x, az állítás N napja létezik, a bejegyzést N napja nem módosította senki)".
- Append to the monthly marker:
> Te itt csak az állításokat látod, a naplót, a súly- és alvásadatokat nem. Ezért arról, hogy egy adat létezik-e, ne nyilatkozz. Az állítás kora és az, hogy régóta nem módosult, csak annyit jelent, hogy érdemes ellenőrizni, ezért ilyenkor DOWN javaslatot tegyél, és írd meg, milyen adat döntené el. RETIRE-t akkor javasolj, ha a kapott sorok közt van olyan, ami ellentmond neki. Például: "Heti kétszer úszik" mellett egy "a válla miatt abbahagyta az úszást" sor indokolja a RETIRE-t, a puszta 60 napos csend nem.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
