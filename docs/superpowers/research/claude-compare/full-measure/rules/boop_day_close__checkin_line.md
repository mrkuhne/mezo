# boop_day_close/checkin_line
Score: facts mean 4.17; 14 of 30 below 5 (facts 1: 1, 2: 2, 3: 4, 4: 7).

| Error type | Count | Examples (day-checkin-...) |
|---|---|---|
| comparison or meaning with nothing to support it | 5 | dora-05, ilona-01 |
| wrong time word ("délre" for 14:00, "reggel óta") | 4 | ilona-03, bence-09 |
| check-in note ignored although it contradicts the scores | 4 | anna-03, gabor-05 |
| over 25 words (rule) | 10 | anna-01, gabor-07 |

Judge: ilona-03 right. anna-03: partly disagree on rules; the system prompt never mentions the note, so "must address the
contradiction" is a rubric demand the model was not given.

Cause: model, with a thin prompt (`DayCloseLineWriter.java`, CHECKIN_SYSTEM_PROMPT). It asks to compare but says nothing
about the case with no earlier check-in, about clock words, or about the note.

## Proposed first change (instruction)
"Összehasonlítani azzal tudsz, amit megkaptál: a mai korábbi kitöltéssel vagy a heti átlaggal; ha egyik sincs az adott
dologra, mondd meg egyszerűen a mostani értéket. Időre a kitöltés órájával vagy a „most” szóval utalj. Ha a
megjegyzése és a számai mást mutatnak, mindkettőt említsd meg röviden. Például: „14:00-kor 3/10 az energiád, pedig
azt írtad, jól vagy, figyelj magadra.” vagy „Most 8/10 a kipihentséged, jó ezzel indulni.”"
