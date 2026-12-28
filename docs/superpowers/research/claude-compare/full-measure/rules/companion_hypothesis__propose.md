# companion_hypothesis/propose
Score (m1): facts 3.00 / rules 2.89 / useful 2.95 / hu 3.61; 19 answers (2 errored), 14 with facts<5 (8 at 2 or lower); check.right=false 8.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Title/mechanism states an established pattern from 1-3 points, or a time trend sold as a link | 11 | pattern-weak-stat-pattern-ilona, pattern-too-thin-anna |
| Days left out, false count or false "always" | 7 | pattern-late-meal-short-sleep-gabor, pattern-training-day-better-sleep-mate |
| Should have stayed silent (check: shouldFind=false, got candidates) | 7 | pattern-too-thin-dora, pattern-random-noise-anna |
| Silent although a clear pattern existed | 1 | pattern-short-sleep-low-energy-bence |
| Timing arithmetic wrong or check-in vs whole-day water | 3 | pattern-random-noise-ilona, pattern-asis-dora |

check.right=false: the 8 rows above (7 + 1). Expected values look right. Judge check (gabor opened): right, 11-19 (5.2 h, stress 5) is an unnamed exception. The data sits only in scattered source lines.

Stilted Hungarian: my hand count is about 45 of 224 sentences (subjective); 30 sentences contain "check-in". Five worst:
1. "Mit méred az energiával a reggeli check-inben: azt, hogyan ébredtél, vagy azt, mennyire érzed bírhatónak a napot?"
2. "...vagy a rövidebb alvás után a reggeli ébrenlét felpörgetett."
3. "...ez csökkentheti a délutáni leülős, lefekvős fáradtságot."
4. "...és mind a négyen 22:15-kor volt a vacsora." (said of days)
5. "A hét rövid éjszakájából négyen stressz 3 szerepel, a jó alvások után inkább 4–5."

Cause: model and input.
- `B/companion/service/HypothesisPipelineService.java:92-95` says no proven correlation is needed and one observation is useful; `[]` is allowed only for "nincs értelmes hipotézis". This invites guesses from thin data.
- Input: daily summaries are only the last 7 (`:537`) and the table is 7 days (`:554`); older days are loose per-source lines (`B/companion/reflection/service/ObservationContextService.java:80`), so the model joins them by hand.

Proposed first change (instruction, replacing nothing, appended to PROPOSE_PROMPT):
> Mielőtt írnál, gyűjtsd össze az összes napot, amelyre mindkét dologról van adat. Sejtést akkor adj, ha legalább öt ilyen nap van, és a minta a nagy többségükön látszik; különben a [] a jó válasz, mert egy véletlenre épült sejtés rontja a bizalmat. Az observation mondja meg, hány napból hányon látszott, és nevezd meg az összes kivételt. A title kérdés vagy feltételes mondat legyen. Úgy írj, ahogy egy ember mondaná: "reggeli bejegyzés", nem "check-in". Például: "Nyolc napból hatnál a kora esti séta után jobban aludtál; márc. 4. és 9. kivétel."
Next: a per-day joined table for the whole source window.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
