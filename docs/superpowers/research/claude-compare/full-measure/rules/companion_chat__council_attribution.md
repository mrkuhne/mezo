# companion_chat/council_attribution

Score (m1): facts 4.33 / rules 4.33 / useful 4.33 / hu 5.00; 3 answers, 1 with facts<5.

| Error type (counts overlap, read from the judge notes, approximate) | Count | Examples |
|---|---|---|
| Counts a finding the answer does not build on (the morning timing comes from the question) | 1 | chat-gabor-tanacs-cipelos |

Judge check: opened: debatable but reasonable; the answer only assumes a morning session from "melo előtt edzek", it does not use that training goes better in the morning.

Cause: model; `B/companion/service/CouncilAttribution.java:54-61` already says topical similarity does not count. One weak case out of three, so this is a low-priority change.

## Proposed first change (instruction, appended to the system prompt for Claude)

> Egy megállapítás akkor számít, ha nélküle a válasz tartalma más lenne. Amit a válasz a kérdésből vesz át, az a kérdésé. Például ha a kérdés említi a reggeli futást, a „reggel jobban fut” megállapítás ettől még nem számít. A válaszod csak a sorszámok vagy a „nincs”.

(B = backend/src/main/java/io/mrkuhne/mezo/feature)
