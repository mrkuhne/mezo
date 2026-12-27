# character/integrate

Score (m1): facts 3.65 / rules 4.05 / useful 3.45 / hu 3.95; 20 answers, 17 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| App header "és utánkövetésből" held against the answer (unfair) | 14 notes mention it | character-integrate-anna-03, bence-01 |
| Accepts a proposal text that the read data contradicts, or that says more than the data | a few | character-integrate-anna-03, ilona-02, dora-06 |
| Values in the reason that no read returned | 1 verified | character-integrate-gabor-01 |
| Reason repeats the Skeptic or re-judges evidence strength | several | character-integrate-bence-05, dora-02, mate-03 |
| Overstatement ("cáfolt") or inference stated as fact | a few | character-integrate-anna-01, bence-05, dora-02 |
| English field names in the reason | 1 or 2 | character-integrate-bence-01 |

Judge check: gabor-01 verified: the reason quotes three nightly sleep hours, but the read result lists only ids and dates for those days, so the judge is right. The header "N javaslat M napi forrásból és utánkövetésből" is app text (`B/character/service/KonziliumProposalRound.java:135`), and quoted proposal texts and Skeptic lines come from other calls: unfair to the integrator.

Cause: model; contract at `B/character/service/KonziliumVerdictRound.java` integratorContract() already says not to repeat the Skeptic, but not what to do when an accepted text is wrong (the integrator cannot edit it).

## Proposed first change (instruction, appended to the system prompt for Claude)

> Az elfogadott javaslat szövege változtatás nélkül kerül a dossziéba, ezért csak olyat fogadj el, amelynek minden mondata megáll a kapott adatok mellett; ha egy része nem áll meg, utasítsd el, és a reason mondja meg, mi a hibás. A reason-ben annyi számot és dátumot írj, amennyit egy forrásolvasás szó szerint visszaadott. A reason egy-két mondat, magyar szavakkal: például „súlybejegyzés”, „alvásnapló”.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
