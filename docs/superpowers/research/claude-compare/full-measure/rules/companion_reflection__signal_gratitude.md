# companion_reflection/signal_gratitude
Score (m1): facts 4.17 / rules 4.17 / useful 3.97 / hu 4.83; 30 answers, 13 with facts<5; check.right=false 5.

| Error type | Cases | itemIds |
|---|---|---|
| mood/energy/stress inferred from gratitude alone or with no basis | 11 | decision-signal-gratitude-01, -39 |
| Missed or extra topic | 3 | -03, -40 |

check.right=false: -03 topic "sport" missing (model, mild). -14 expected topic "család" for "Lili felhívott": the text does not say Lili is family (expected value wrong). -29 expected "munka" for a patient going home: needs to know the persona is a nurse (expected value doubtful). -26 and -37: expected numbers, model answered unsure/null (model too cautious, but see below).

Judge vs expected values CONFLICT: the judge takes points for mood=4 drawn from gratitude, the expected values of -14, -29, -37 ask for mood 4-5 "sure". Decide this before tuning. Also the judge cites a rule "hála önmagában nem elég" that is NOT in the prompt.

Cause: input. `B/companion/reflection/service/TextSignalExtractor.java:52-62` is one prompt for every source kind; it never says the entry is a gratitude note or how to score one.

Proposed first change (instruction, appended to PROMPT):
> Minden számot külön indokoljon a szöveg: csak arra adj értéket, amire van benne szó vagy egyértelmű jel, a többi maradjon null, mert a kitalált szám később hamis összefüggést ad. A "hálás vagyok" vagy "köszönöm" egymagában udvarias forma, nem hangulatérték; a hangulatot az mutatja, amit mellé ír. Például: "Köszönöm a teát" -> minden szám null, "unsure". "Hálás vagyok, végre kipihentem magam és jókedvű vagyok" -> mood 4, energy 4, stress null.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
