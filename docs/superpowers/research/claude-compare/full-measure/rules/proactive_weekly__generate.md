# proactive_weekly/generate
Score: facts mean 3.08; 21 of 24 below 5 (facts 1: 8, 3: 1, 4: 12).

| Error type | Count | Examples (long-suggest-...) |
|---|---|---|
| more than 2-3 suggestions (rule) | ~11 | a-relapse, m-goal |
| unsupported cause, trend or "already works" | ~5 | anna-back2, ilona-back3 |
| wrong period or window (rolling 7 days told as last week, today/tomorrow) | ~5 | mate-back1, g-inj |
| contradicts data (range skips a value) | 1 | dora-back3 |
| large kcal gap not mentioned (missed item) | several | a-relapse, b-goal |

Judge: right on the 4 checked (mate-back1, anna-back2, dora-back3, b-contra).

Cause: mixed. mate-back1 is INPUT: the snapshot says `elmúlt 7 nap (gördülő ablak, ... nem a naptári hét): 3 gym-edzés`
while `ELŐZŐ HÉT NAPJAI` lists 4 sessions, two counts for "the past week" (`WeeklySuggestionGenerator.java` ~150 joins
both). anna-back2, b-contra, ilona-back3 are MODEL: profile facts restated as this week's trend, or a cause asserted
against a day that contradicts it. The snapshot is also dated today, so the answer drifts to today instead of the week.

## Proposed first change (instruction)
"A múlt hétről szóló számokat és állításokat az ELŐZŐ HÉT NAPJAI sorokból vedd, mert az a lezárt hét; a pillanatkép
a mai napot írja le. Amit a felhasználó régebben mondott magáról, azt így vezesd be: „ahogy mondtad”. Okot akkor köss
össze, ha a napok következetesen mutatják. Adj pontosan két vagy három javaslatot, a hétre. Például: „A múlt heti
sorokban két úszás szerepel, a héten tartsd meg ugyanezt a kettőt.” vagy „Ahogy mondtad, a reggel megy a legjobban,
ezért a hosszabb sétát tedd reggelre.”"
