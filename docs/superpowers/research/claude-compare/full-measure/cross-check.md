# Second judge (cross-check, round m1)

`gpt-6.2-sol` scored 10 cases of each function that the Claude judge had already scored. The bar stays on the Claude
judge (plan, Task 21). OpenAI spend: 0.21 USD.

| Function | Claude judge, facts | Second judge, facts | Same side of "5 or below 5" |
|---|---|---|---|
| `companion_profile/assemble` | 4.00 | 1.40 | 10 of 10 |
| `proactive_memoir/generate` | 3.60 | 1.40 | 5 of 10 |
| `proactive_weekly_review/generate` | 3.30 | 1.00 | 8 of 10 |

Reading of six of the seven split verdicts (one further split, `long-memoir-anna-w3`, went the other way, 4 against 5):

- The second judge gives 1 for any inference, also for ones a reader would accept ("fáradt péntek" from 6 hours of sleep
  and energy 4; "a napló üres maradt" for days with no entry). That explains most of the distance.
- It also takes points for fields the app itself drops from the stored text (anchor indexes, `candidateFacts`).
- It is right at least once where the Claude judge gave 5: `long-memoir-bence-w3` calls Friday the low point of the week,
  while only sleep quality was lowest that day. `long-memoir-b-thin` ("végig hetesen állt", from two logged days) is
  borderline.

So a 5 of the Claude judge means "nothing a careful reader would call false", not "no inference at all", and it can miss
a superlative that holds for one measure only. The tuning blocks of these functions ask for such statements to be checked.
