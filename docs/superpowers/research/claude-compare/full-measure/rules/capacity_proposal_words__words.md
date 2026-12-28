# capacity_proposal_words/words
Score: facts mean 4.80; 6 of 30 below 5 (all facts 4). Numbers and line counts always preserved.

| Error type | Count | Examples (long-words-...) |
|---|---|---|
| meaning drift while rephrasing (training-day bonus reads as burned; dropped half) | 5 | move-6, short-2 |
| scope widened ("busy afternoons" to "busy days") | 1 | meal-2 |

Judge: right on move-6 ("390 kcal többlet csütörtökön jár" became "az edzésed 390 kcal többlettel jár").

Cause: model. The prompt forbids new facts and numbers but does not say each line must keep its whole meaning
(`feature/capacity/service/ProposalWordingWriter.java` ~48 onward). The source word "többlet ... jár" is compact and easy
to flip into energy spent.

## Proposed first change (instruction)
"Minden sor ugyanazt állítsa, mint az eredeti: ki kap mit, mikor, milyen feltétellel, és mindkét fele maradjon meg, mert
a felhasználó ebből dönt. Ha egy sor már természetes, hagyd úgy. Például: „pénteken 200 kcal többlet jár, ha megvolt az
úszás” lehet „Pénteken 200 kcal-lal többet ehetsz, ha megvan az úszás”; „a hétfő szoros helyett laza, a szerda laza
marad” lehet „A hétfő fellélegzik, a szerda pedig laza marad”."
