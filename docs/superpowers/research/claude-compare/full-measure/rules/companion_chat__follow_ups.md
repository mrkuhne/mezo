# companion_chat/follow_ups
Score (m1): facts 3.75 / rules 2.50 / useful 3.00 / hu 3.40; 20 answers, 17 with facts<5.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Question longer than 60 characters (script: 24 of 61 questions) | 11 | chat-ilona-mit-valtoztassak, chat-anna-alvas-energia |
| Coach's voice instead of the user's | 5 | chat-mate-uj-terd, chat-dora-javit-joghurt |
| Assumes a fact that is in neither question nor answer | 4 | chat-ilona-alvas-het, chat-anna-mit-valtoztassak |
| Grammar or unnatural phrase | 4 | chat-mate-adat-cel, chat-mate-alvas-het |
| A heading line that is not a question | 1 | chat-mate-alvas-energia |

Judge check (mate-uj-terd opened, lengths scripted): the judge is right. The answer ends with the coach's own questions, and the model repeats them: partly input.

Cause: model, plus input shape. `B/companion/service/FollowUpSuggester.java:45-48` states the limit and the voice once, with no example; the user message is "Kérdés: ... Válasz: ..." ending on coach questions. The code allows 80 characters (`:39`) while the prompt says 60, so long ones reach the screen.

Proposed first change (instruction, appended to PROMPT):
> Ezek gombok a képernyőn, amelyekre a felhasználó rákoppint és ezzel ő kérdez, ezért rövidek: legfeljebb nyolc szó. Ő mondja magáról és Boopot szólítja. Ha a válasz végén Boop kérdez tőle, azt ne fordítsd vissza, hanem azt kérdezd, amit ő akarna még megtudni. Csak a válaszban elhangzott dologra építs. Jó példák: "Mit egyek edzés előtt?", "Miért alszom rosszabbul hétfőn?"
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
