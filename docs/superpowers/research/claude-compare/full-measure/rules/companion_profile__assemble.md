# companion_profile/assemble
Score (m1): facts 3.40 / rules 2.95 / useful 3.30 / hu 4.15; 20 answers, 18 with facts<5.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Trait built from one rated decision or a few votes | 12 | long-profile-a5, long-profile-i4 |
| Lists life facts instead of how to talk to the person | 11 | long-profile-b7, long-profile-d6 |
| Implicit advice | about 4 | long-profile-b7, long-profile-m5 |
| Stale or relative time told as current | 2 | long-profile-g2, long-profile-a1 |

Judge check (g2 and d6 opened): d6 the judge is right. g2 the judge knows today's date and the model does not: the input carries "Két hete ..." inside a fact dated 2026-11-30 and no today's date. That part is input, not model.

Cause: input plus thin instruction.
- `B/companion/profile/service/ProfileAssembler.java:293` adds "AMIT A GRÁF TUD RÓLA:" and a memory block of life facts (with contradicting old and new ones). Nothing says what that block is for, so the model retells it.
- `ProfileAssembler.java:100-105` asks only about how to talk, but sets no threshold for calling something a pattern.

Proposed first change (instruction, appended to PROMPT):
> Az "AMIT A GRÁF TUD RÓLA" rész csak háttér: segít megérteni a jeleket, de a bekezdésbe ne meséld vissza, mert a társ ezeket amúgy is látja. A bekezdés minden mondata a beszélgetés módjáról szóljon. Amit egyetlen visszajelzés vagy értékelt döntés mutat, azt vagy hagyd ki, vagy mondd meg, hogy eddig egyszer látszott. Például: "Egyszer a rövid reggeli emlékeztetőt fogadta jól, ez még kevés a mintához." Ha csak ennyi a jel, két mondat is elég.
Also worth doing: put today's date in the input and drop superseded facts.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
