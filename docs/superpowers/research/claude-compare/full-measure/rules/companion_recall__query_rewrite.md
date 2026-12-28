# companion_recall/query_rewrite
Score (m1): facts 4.37 / rules 3.87 / useful 4.00 / hu 4.30; 30 answers, 13 with facts<5.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Lost or changed meaning (time word, "azóta", "legnehezebb") | 6 | memory-rewrite-38, memory-rewrite-16 |
| Keyword phrase or label instead of one question | 4 | memory-rewrite-17, memory-rewrite-40 |
| Added aspect the user did not ask | 3 | memory-rewrite-14, memory-rewrite-30 |
| Invented detail | 1 | memory-rewrite-51 |
| Narrowed subject, grammar, third person | 3 | memory-rewrite-06, memory-rewrite-39 |

Judge check (17, 30, 38, 51 opened): the judge is right. The automatic check passed all four because it only looks for search terms.

Cause: model. `B/companion/memory/service/LlmMemoryQueryRewriter.java:21-25` asks for a "keresőkérdés", and the model turns that into a web search query ("okai és mikor kell orvoshoz fordulni").

Proposed first change (instruction, appended to SYSTEM_PROMPT):
> A keresés a felhasználó saját emlékei és naplója között történik, nem az interneten. Ezért az ő kérdését tartsd meg, a saját szemszögéből és ragozásával, és csak az utaló szavakat ("az", "ő", "róla") cseréld arra, amit jelentenek. Az időre utaló szavak ("azóta", "tegnap", "mindig") maradjanak benne. Semmit ne tegyél hozzá. Például az úszásról szóló előzmény után a "Azóta jobban bírom?" átírva: "Amióta úszni járok, jobban bírom?"
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
