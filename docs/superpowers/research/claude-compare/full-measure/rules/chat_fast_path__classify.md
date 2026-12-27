# chat_fast_path/classify
Score (m1): facts 4.70 / rules 4.95 / useful 4.72 / hu 5.00; 60 answers, 9 with facts<5 (4 at 2 or lower).

| Error type | Cases | itemIds |
|---|---|---|
| Feeling or sharing classed SIMPLE | 2 | chat-dora-csevej-faradt, chat-anna-csevej-gyerek |
| Data change or own-value question classed DEEP | 2 | chat-anna-uj-ido, chat-mate-adat-cel |
| Borderline, either answer defensible (judge gave 4) | 5 | chat-anna-edzes-het, chat-fp-fast-11 |

Judge check (adat-cel, uj-ido, csevej-faradt opened): right on adat-cel and uj-ido. csevej-faradt is a prompt contradiction: "sziaa, épp hazaestem, halott vagyok" is both "koszones" (SIMPLE) and "erzesek" (DEEP).

Cause: input (overlapping rules) for the borderline ones. `B/companion/service/FastPathClassifier.java:39-45`.

Proposed first change (instruction, appended to PROMPT, unaccented like the prompt):
> Ha egy uzenetben koszones es erzes is van, az erzes dont: DEEP, mert egyuttertest var. Egy megvaltozott szokas vagy beallitas bejelentese rogzites: SIMPLE. Egy sajat ertekrol feltett rovid kerdes akkor is SIMPLE, ha egy kivonas kell hozza. Peldak: "hello, ma nagyon magam alatt vagyok" DEEP; "mostantol hetkor vacsorazom" SIMPLE; "mennyi kell meg a mai vizcelhoz?" SIMPLE.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
