# companion_consolidation/monthly
Score: facts mean 2.11; 8 of 9 below 5 (facts 1: 6, 4: 2).

| Error type | Count | Examples (memory-month-...) |
|---|---|---|
| invented arc or characterisation beyond the weekly lines | ~5 | anna-03, dora-01 |
| week date turned into an invented week number | 2 | gabor-02, mate-02 |
| third person instead of addressing the user (rule) | frequent | gabor-02, see notes |

Judge: gabor-02 is right ("16. héten" / "23. hétre" do not exist in the data). mate-02's ordinal is debatable.

Cause: model, pushed by the prompt. It asks "a hónap ívét és a heteken átnyúló mintákat emeld ki" even when the input is
two one-line weeks (`feature/companion/service/PeriodSummaryService.java:57-61`). Input lines read
`- 2026-11-16 hete: ...` (`:171`), which invites an ordinal. "{{NÉV}} hónapjáról" also invites third person.

## Proposed first change (instruction)
"Annyit mondj, amennyit a heti sorok hordoznak, mert a felhasználó a saját emlékeként olvassa vissza. Kevés sor esetén
egymás mellé teszed, mi történt, a sorokban szereplő dátumokkal („a november 9-i héten”), és neki szólsz (tegezve).
Például: „A november 9-i héten visszatértél az úszáshoz, a következő héten pedig korábban kerültél ágyba.”
Irányt vagy összefüggést akkor nevezel meg, ha valamelyik heti sor maga is kimondja."
