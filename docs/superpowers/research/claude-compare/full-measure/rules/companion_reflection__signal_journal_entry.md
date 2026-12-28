# companion_reflection/signal_journal_entry
Score (m1): facts 4.67 / rules 4.70 / useful 4.43 / hu 4.86; 30 answers, 6 with facts<5; no check.right=false.

| Error type | Cases | itemIds |
|---|---|---|
| Energy or stress inferred, not in the text | 5 | decision-signal-journal-04, -51 |
| Topic inferred | 1 | -42 |
| Misleading keyword | 1 | -51 |

Judge check (04, 51, 54, 15 read against input): the judge is right that the extra number has no words behind it, but it is strict: "alig bírom nyitva tartani a szemem" supports energy 1, and the judge accepted it while counting the stress value.

Cause: model, with a prompt that shows one "confidence" for all three numbers (`B/companion/reflection/service/TextSignalExtractor.java:52-60`): once an entry is "sure", the model fills every slot.

Proposed first change (instruction, appended to PROMPT, same as signal_gratitude, one change for all three signal functions):
> A "sure" nem azt jelenti, hogy mindhárom szám kitöltendő. Minden számot külön indokoljon a szöveg: hangulat, energia, feszültség közül csak arra adj értéket, amire van benne szó vagy egyértelmű jel, a többi maradjon null. Például: "Dühös vagyok a szomszédra" -> mood 2, stress 4, energy null. "Egész nap ásítottam" -> energy 2, mood null, stress null.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
