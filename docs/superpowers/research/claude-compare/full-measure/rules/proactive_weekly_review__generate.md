# proactive_weekly_review/generate
Score: facts mean 3.25; 14 of 20 below 5 (facts 1: 7, 4: 7).

| Error type | Count | Examples (long-review-...) |
|---|---|---|
| cause of a score change unsupported or wrong component | ~9 | anna-w2, gabor-w2 |
| wrong range, superlative or "week closed" claim | ~5 | i-contra, ilona-w2 |
| speculative link (note, shift, shake) | included above | g-goal, mate-w2 |

Judge: right on anna-w2 (score 50 to 33 blamed on food; food score was 9 on both days, the activity part vanished) and
i-contra (rest days 28-34; 27 was Sunday, a training day).

Cause: model, with an INPUT trap. Each day line is `score 33 [alvás 67 · fuel 9 · checkin 28 · aktivitás –]`, nothing says
a dash means "not counted", and some days show `1 edzés` next to `aktivitás –` (`MeWeekService.renderDayLine`,
`feature/companion/service/MeWeekService.java:237-268`, used by `WeeklyReviewGenerator.java:272-281`).

## Proposed first change (instruction)
"A napi pontszám változását úgy magyarázd, hogy a szögletes zárójel részeit a két nap között összeveted, és azt a részt
nevezed meg, amelyik tényleg elmozdult; a „–” azt jelenti, hogy aznap az a rész nem kapott pontot. Ami mindkét napon
ugyanannyi, az nem lehet a változás oka. Csoportról (pihenőnapok, edzésnapok) szóló tartományt a napok felsorolása
után mondj. Például: „Szerdán az alvás-pont esett 80-ról 60-ra, ez vitte le a napot.” vagy „A pihenőnapok (kedd,
péntek) 40 és 45 között voltak.”"
