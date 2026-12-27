# character/skeptic
Score (m1): facts 3.25 / rules 3.50 / useful 3.25 / hu 3.00; 8 answers, 8 with facts<5.

| Error type | Cases | itemIds |
|---|---|---|
| Wording: English field names and jargon in Hungarian text | 7 | anna-01, dora-01 |
| Verdict aimed at the claim, not at the proposal (KILL on a justified DOWN/RETIRE, or grade contradicts text) | 3 | dora-03, anna-01 |
| Rule broken: suggestedConfidence null on KILL instead of omitted | 2 | anna-01, dora-03 |
| Misread field: proposed confidence taken or not noticed as the record's confidence | 2 | dora-01, bence-02 |
| Invented or wrong computation ("0,6 kg szórás" is a range) | 1 | ilona-01 |

Judge check (ilona-01 note, anna-01 input opened): the judge is right on verdict direction. It is partly unfair to "cannot verify" tool reads (dora-03, anna-01): it could not see the tool results and said so, no points should follow from that alone.

Cause: input, mostly.
- `B/character/service/KonziliumVerdictRound.java:737` prints "(biztonság " + p.confidence() + ")" after each proposal. That is the PROPOSED strength, while the rationale quotes the record's strength (P3: header 0.5, rationale "bizalma 0.55"). The label does not say which.
- The task text says "alátámasztja-e a bizonyíték az állítást" (KEEP/KILL), so for DOWN and RETIRE proposals it is unclear whether KILL kills the claim or the proposal.

Proposed first change (input fix):
- Render "(javasolt új biztonság 0.5; most a dossziéban 0.55)".
- Add to the skeptic system text:
> A fokozatod mindig a JAVASLATOT ítéli meg, nem az állítást. Ha a javaslat csökkentés vagy visszavonás, és te is úgy látod, hogy az állítás gyenge lábakon áll, az KEEP. KILL akkor jár, ha magát a változtatást nem indokolja semmi. Például: "DOWN: Este szokott olvasni", és egyetlen olvasásról szóló adat sincs: KEEP. Az érvelést hétköznapi magyar szavakkal írd, mezőneveket ne használj, mert a felhasználó is olvashatja.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
