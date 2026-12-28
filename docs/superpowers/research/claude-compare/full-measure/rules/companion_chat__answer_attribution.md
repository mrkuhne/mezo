# companion_chat/answer_attribution
Score (m1): facts 4.75 / rules 4.80 / useful 4.75 / hu 5.00; 20 answers, 2 with facts<5.

| Error type | Cases | itemIds |
|---|---|---|
| Handle marked although the answer's detail came from elsewhere | 1 | chat-mate-tanacs-vall |
| Defensible but indirect mark | 1 | chat-mate-alvas-energia |

Judge check (mate-tanacs-vall): right that the rest day in the answer (3 Dec, Thursday) comes from the training plan, not from the stored "Sunday is rest day" fact. The attribution call never sees tool results, so it cannot know that: input. facts=1 is harsh for one extra handle.

Cause: input. `B/companion/service/AnswerAttribution.java:55-61` gets memories and facts only, and the answer.

Proposed first change (instruction, appended to PROMPT; small gain only):
> A válasz egy része lekért naplóadatból vagy tervből jöhet, amit te nem látsz. Akkor jelölj meg egy tényt, ha a válasz állítása megegyezik vele, nem csak a témája. Például: ha a tény szerint "kedden jógázik", a válasz pedig egy szombati pihenőnapról szól, ne jelöld.
Low priority: leave as is unless it is cheap to pass the names of the tools used.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
