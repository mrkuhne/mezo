# proactive_memoir/generate
Score: facts mean 3.65; 13 of 20 below 5 (facts 1: 4, 2: 1, 4: 8).

| Error type | Count | Examples (long-memoir-...) |
|---|---|---|
| invented time of day or order within a day | 5 | a-life, bence-w1 |
| wrong sequence or trend | 3 | g-contra, i-inj |
| interpretation or cause without data | 3 | gabor-w2, gabor-w4 |
| journal line tied to the wrong event | 1 | ilona-w1 |

Judge: right on a-life ("Este ezt írtad", the entry has a date only) and g-contra ("két nap nyugalom", only 11-25 was
free). a-life is strict: one invented word caps an otherwise exact chapter at 1.

Cause: model, invited by the genre. Day summaries and journal entries arrive with dates only
(`MemoirGenerator.java` ~234, journal block from `WeeklyReviewContextSources.java:199`), while the prompt asks for a
story with an arc and concrete moments, so the model supplies "este", "aztán", "csak fogyott".

## Proposed first change (instruction)
"Az adatok napra pontosak, a napon belüli időt és sorrendet nem tartalmazzák, ezért a történet a napok sorrendjében
halad: egy napon belül egymás mellé teszed a mozzanatokat. Napszakot akkor írj, ha a szöveg maga kimondja. Mielőtt
ívet rajzolsz (végig, egyre, két napig), nézd végig az érintett napokat. Például: „Kedden úsztál, és ugyanarra a napra
ezt jegyezted fel: …” vagy „Az alvás szerdán rövidebb lett, péntekre újra hosszabb.”"
