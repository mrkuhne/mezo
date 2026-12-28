# proactive_prediction/generate
Score: facts mean 4.17; 17 of 24 below 5 (facts 3: 3, 4: 14). No invented numbers found.

| Error type | Count | Examples (long-predict-...) |
|---|---|---|
| cited pattern does not concern the predicted metric | ~11 | a-relapse, gabor-back3 |
| internal wording leaks (MINTA-JELÖLT, r, n, "kétesélyes") | ~4 | d-thin, anna-back3 |
| odd threshold for day counts (1,5; "more than 0") | 2 | b-thin, g-nowork |

Judge: right on a-relapse (sleep average justified with a movement pattern).

Cause: INPUT/prompt. The prompt requires every prediction to hang on a MINTA-JELÖLT and allows up to three, one per
metric (`PredictionGenerator.java` ~59, patterns listed at `:204`), while the metrics are only weight_trend, sleep_avg,
training_volume and many patterns concern stress, snacking or strength. The model attaches one anyway.

## Proposed first change (instruction)
"Jóslatot arra a metrikára adj, amelyikről valamelyik minta ténylegesen szól; egyetlen jól megalapozott jóslat többet
ér három erőltetettnél. A basis a felhasználónak szól: hétköznapi mondatban mondd el, mit láttál eddig, szakszavak és
statisztikai jelek nélkül. Például: a „késői kávé után rövidebb az alvás” minta az alvásátlaghoz tartozik; vagy
„Eddig a korai lefekvés után hosszabb volt az alvásod, és múlt héten kétszer került sorra.”"
