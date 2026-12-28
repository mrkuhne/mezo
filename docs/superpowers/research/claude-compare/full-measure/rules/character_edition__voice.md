# character_edition/voice

Score (m1): facts 2.40 / rules 2.75 / useful 2.80 / hu 3.35; 20 answers, 20 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Adds a claim, advice or cause the record does not hold | most | other-voice-02, -10, -13, -33 |
| Confirmed record weakened to "még csak sejtem" | about 5 | other-voice-01, -06, -14, -30, -38 |
| "sejtés" genre repeats the hypothesis instead of talking about collecting | several | other-voice-17, -25 |
| "6 kell" read as 6 more needed | 2 | other-voice-29, -37 |
| Echoes the character description ("Nem kioktatásnak szánom") | a few | other-voice-02, -26 |
| Post or guest line replaced by the record or fallback text (app, not model) | 2 posts, 3 guests | other-voice-02, -17, -37 |

Judge check: other-voice-01 and -37 opened: fair on the added doubt and the "6 kell" misreading. Unfair: every one of the 5 fallbacks was verified to come from the app's guard, not from a bad answer (see Cause).

Cause: model (additions, doubt: the rule at `B/character/service/edition/EditionVoiceWriter.java:56-63` gives "még csak sejtem" as the example and does not say confirmed records stay firm); input ("3 közös nap; 6 kell" is ambiguous). PRODUCT BUG: `B/character/service/edition/EditionVoiceGuard.java:47,165` counts a trailing emoji as a sentence and splits at Hungarian ordinals ("a 9. napon"), so correct posts with 4 sentences and guest lines with 2 are thrown away.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Minden poszt a rekord mondandóját adja vissza a karakter hangján, a második-harmadik mondat ugyanazt világítja meg vagy kérdez róla. A bizonyosság a rekordé: a „megerősített megfigyelés” kijelentő mondat, a „sejtés” csak a gyűjtésről szól. A „4 közös nap; 9 kell” azt jelenti: a kilencből négy megvan. A karakter hangja a stílusban látszik, a leírását ne idézd. Például: „A séta utáni estéken könnyebben alszol el. Ezt már többször láttam.” Tizedesvesszőt használj.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
