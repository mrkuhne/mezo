# companion_daily_summary/narrative
Score: facts mean 3.57; 17 of 30 below 5 (facts 1: 8, 2: 1, 4: 8). Numbers are almost always exact.

| Error type | Count | Examples (memory-daily-...) |
|---|---|---|
| invented cause, effect or characterisation | ~9 | dora-07, ilona-03 |
| invented time of day or order | 3 | anna-05, gabor-05 |
| third person instead of addressing the user (rule) | ~10 | dora-09, mate-07 |
| English words kept from the input (running, breakfast) | several | anna-05 |

Judge: right on anna-05 ("running-gel indult": no time in data) and dora-07; strict on gabor-05 ("Reggel 83 kg", the
weight has no time).

Cause: mixed, mostly prompt. `feature/companion/service/DailySummaryService.java:74-78` gives the example
"kemény leg-day volt", which teaches the model to judge the day (10 of 30 answers contain "kemény"), and names the
person in third person ("{{NÉV}} napjáról"). INPUT: `Sport: running` and `(breakfast, lunch, dinner)` are raw keys.

## Proposed first change (replace the example sentence)
"Neki szólj, tegezve, és a nap tényeit egymás mellé téve mondd el, mert ebből lesz később az emléke: hogy milyen volt a
nap és mi hatott mire, azt csak az ő saját szavaival mondd. A tételeknek a megadott időpontot add, ahol van.
Például: „Úsztál 40 percet, és 7,2 órát aludtál.” vagy „Este 8-kor 4/10 volt az energiád, és ezt írtad: „…”.”
Follow-up: send Hungarian sport and meal names.
