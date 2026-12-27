# companion_portrait/generate
Score (m1): facts 2.67 / rules 2.70 / useful 2.53 / hu 3.03; 30 answers, 28 with facts<5 (13 at 2 or lower).

| Error type | Cases | itemIds |
|---|---|---|
| Role swap: the user is addressed as Boop or called the companion | 18 | memory-portrait-mate-09, memory-portrait-dora-07 |
| User described in third person ("a gazda") inside those texts | most of the 18 | bence-05, ilona-03 |
| Invented addition | about 4 | anna-01, ilona-09 |
| Lapsed or old state told as current | 1 | anna-01 |
| Wording: list of facts instead of a portrait | a few | mate-05, gabor-03 |

Judge check (17 "Boop" outputs located by script, dora-07 by note): the judge is right. It is strict in scoring facts=1 for every role swap, which is one fault rather than a false fact about the user.

Cause: input. The model echoes the system prompt.
`B/companion/service/portrait/PortraitPrompt.java:18` opens "Te Boop vagy, a gazdád személyes edző-társa", and `:24` then asks for the "text" "második személyben (te), Boop hangján". So "te" means the model in one line and the reader in the other, and "a gazdád" names a third person. The user's name is never given.

Proposed first change (input fix: rewrite the opening and the "text" rule):
> A feladatod egy rövid portré Boop nevében. Boop a felhasználó személyes edző-társa: ő a beszélő, a portrét pedig maga a felhasználó olvassa. A "text" 3-4 mondat magyarul, meleg, őszinte, konkrét, és végig az olvasóhoz szól tegezve: a "te" mindig ő. Az első mondat rögtön róla szóljon, mert a bemutatkozás és a feladat leírása neki nem mond semmit. Például jó kezdés: "Nálad a reggel a csendes idő, ilyenkor megy a legkönnyebben az úszás." A tényekben szereplő "gazda", "felhasználó" is ő.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
