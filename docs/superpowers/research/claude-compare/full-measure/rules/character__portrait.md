# character/portrait
Score (m1): facts 3.31 / rules 3.00 / useful 2.71 / hu 3.42; 45 answers, 41 with facts<5.

| Error type (a case can have several) | Cases | itemIds |
|---|---|---|
| Claim strength overstated: "figyeljük"/"valószínű" stated as fact | 20 | character-monthly-mate-02, character-portrait-gabor-07 |
| Meta or filler sentence ("nem ítélkezünk", "nincs adat rólad") | about 20 | character-monthly-anna-01, character-portrait-mate-09 |
| Invented detail or frequency | 8 | character-monthly-mate-02#4, character-portrait-anna-03 |
| Role or persona echo ("Te vagy Bence ... szakértője", "halk szemmel követem") | 8 | character-portrait-bence-09, character-portrait-gabor-01 |
| Old portrait repeated with no active claim | 1 | character-portrait-anna-09 |

Judge check (mate-07, mate-02#4, anna-09 opened): the judge is right. Note that facts=4 is given to many answers whose only fault is tone; the facts score mixes in strength.

Cause: input.
- `B/character/service/PortraitWriter.java:172` renders "<figyeljük|valószínű|biztos>: text", and the task text (`:154-158`) never says what these words mean or how to phrase them.
- `PortraitWriter.java:165` feeds "Korábbi portré", while the rule says to use only the listed claims.
- `:154` asks for 2-5 sentences even when the claim list is "nincs", which forces filler.
- The system text is an expert persona ("Te vagy ..."), which the model turns into the text.

Proposed first change (instruction, appended to contract()):
> Minden sor elején azt látod, mennyire biztos az állítás, és a mondatod ugyanennyire legyen biztos. A "biztos" kimondható egyszerűen. A "valószínű" mellé tedd oda, hogy úgy tűnik. A "figyeljük" még csak sejtés, ezért kérdésként vagy nyitott megfigyelésként írd. Például: "figyeljük: Pénteken későn fekszik" így hangzik: "Lehet, hogy a péntek estéid hosszabbra nyúlnak, te is így látod?" Egy állításból egy mondat lesz, és ha kevés az állítás, a portré is rövid. A korábbi portré csak a hangnemhez segítség, tényt abból ne vegyél át. A szöveg az első mondattól neki szóljon róla, magadról és a feladatról ne írj benne.
(B = backend/src/main/java/io/mrkuhne/mezo/feature)
