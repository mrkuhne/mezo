# boop_day_close/day_line
Score: facts mean 3.33; 17 of 30 below 5 (facts 1: 11, 4: 6).

| Error type | Count | Examples (day-dayline-...) |
|---|---|---|
| wrong period: a past day told as "ma"/"holnap" | 9 at facts 1; 16 of 23 past-day answers use it | anna-03, dora-07 |
| actual result read as the goal | 2 | dora-05, gabor-07 |
| amount misstated (188/170 g told as over by 188) | 1 | mate-01 |
| over 25 words (rule) | 11 | gabor-03, anna-07 |

Judge: right about the data, but note the model cannot know the day is past: it gets `Nap: 2026-11-30`, no current date,
and the system prompt says "Most zárta le a napját". The judge sees `daysAgo`, the model does not.

Cause (top type): INPUT. The app accepts closing past days (`DayCloseService.java:339-343`, max-past-days) and the prompt
never says which day it is (`DayCloseLineWriter.java` dayPrompt ~85-90). Second: a goal line with one value,
`Vízfogyasztás: 0,6 liter (nem teljesült)`, does not say it is the achieved amount.

## Proposed first change (instruction; keeps the cached line valid, unlike a relative date in the message)
"A napot úgy nevezd meg, hogy bármelyik reggel is zárta le, igaz maradjon: „ez a nap”, „aznap”, a pihenést pedig
időpont nélkül kívánd. A célsorokban az érték az, amit elért. Például: „Ez a nap 4/5 lett, a 7 200 lépés is megvolt,
pihenj jól.” vagy „Aznap 1,2 liter víz jött össze, most lazíts nyugodtan.”"
