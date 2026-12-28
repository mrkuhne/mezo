# companion_consolidation/weekly
Score: facts mean 2.75; 27 of 28 below 5 (facts 1: 11, 2: 1, 3: 1, 4: 14).

| Error type | Count | Examples (memory-week-...) |
|---|---|---|
| unsupported pattern, cause or trend | ~16 | anna-05, bence-04 |
| wrong weekday for a date | 4 | bence-02, ilona-04 |
| arithmetic or range error | 3 | bence-08, mate-03 |
| third person instead of addressing the user (rule) | very frequent | bence-02, mate-07 |

Judge: bence-02 right (11-11 was Wednesday, the 4/10 night was Sunday). anna-05: partly disagree; the judge says the rule
forbids calling two days a pattern, but the system prompt asks for recurring patterns and contains no minimum.

Cause: model, enabled by prompt and input. The task says "a visszatérő mintákat és a hét ívét emeld ki" even with 2-3 days
(`feature/companion/service/PeriodSummaryService.java:51-56`). Day lines carry bare dates `- 2026-11-11: ...` (`:135`),
so weekdays are computed by the model. "Bence hetéről" invites third person.

## Proposed first change (instruction; add weekday names to the lines as the follow-up)
"Mintát akkor nevezel meg, ha legalább három napon látszik, és mondd meg, mely napokon; kevesebb napnál egyszerűen
elmondod, mi volt a napokon, mert két pontból még nem rajzolódik ki a hét íve. Napokra a kapott dátummal hivatkozz.
Például: „Három reggel (03-02, 03-04, 03-05) is fáradtan indultál.” vagy „Két napról van adat: 03-02-án úsztál,
03-03-án korán lefeküdtél.”"
