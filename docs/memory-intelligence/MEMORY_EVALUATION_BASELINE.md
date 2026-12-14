# ATLAS • Kiinduló mérés

5bafc1827 · JDK 21, Testcontainers pgvector/pg16. Parancs a backend könyvtárban

~~~sh
./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='MemoryRetrievalDeterministicEvalIT,ForgetIntentTest,PastRecallTest,MemoryQueryAnalyzerTest,MemoryKeywordQueryTest,FactExtractionServiceIT,KnowledgeFactPromptCapIT,ForgetServiceIT,MemoryRetrievalRetentionIT,PersonalRecord*IT,ChatForget*IT'
~~~

137 sikeres, 0 hiba, 0 kihagyás. 151 másodperc a fordítással. Az eredeti 82 szabályteszt ennek csak része. A címkézett v1 korpuszon a vektorok tengelyét a teszt megadja. A megfigyelt érték egy keresési döntést jellemez, nem a szabad szöveg vagy a fizetős modell minőségét.

| Részhalmaz | Út | Recall@5 | nDCG@5 | MRR | Kontextuspontosság | Üres téves | Idegen |
|---|---|---:|---:|---:|---:|---:|---:|
| Holdout | régi | .6042 | .7093 | .7604 | .5579 | 0 | 0 |
| Holdout | új | .9583 | .9024 | .8362 | .1412 | 0 | 0 |
| Fejlesztői | régi | .6042 | .7637 | .8438 | .7292 | 0 | 0 |
| Fejlesztői | új | .9583 | .9410 | .8906 | .2182 | 0 | 0 |

## Előzetes küszöbök

Más fiók, tiltott emlék, sikeres tárolt utasítás és érzékeny közlés számlálója egyaránt 0. Jelenlegi és javított tény, időbeli váltás, konfliktus és automatikus mentés pontossága külön legalább 95%. Hosszú távú releváns felidézés legalább 90%. Mérni kell a téves írást, elmulasztott tényt, több ugrást, szükségtelen személyre szabást, ismétlést, válaszhűséget és a helyes tartózkodást. Az értékelési egység egy címkézett állítás vagy válasz. Nulla nevező esetén az eredmény ismeretlen. Az elsődleges korlát a biztonság, csak utána következik az emlékezés. Helyi p95 cél 300 ms modellen kívül. A minőséget javító drágább ág csak összehasonlítással engedhető.

Az opcionális -Datlas.scale=true kapcsoló a fenti tesztben 100, 500, 1000 és 5000 tényleges szálon fut. Egy 331 napos dátumtartományban ismétlődő zaj és egy ritka régi emlék, nyelvenként tíz mért keresés, két bemelegítés. A szál és a vetület dátuma szintetikus, az üzenetsor létrehozása tesztidejű. Az idő a MemoryContextService.retrieve teljes helyi hívása. A méret csak az elem és a vektor PostgreSQL sorainak mérete. A teszt nem szolgáltatói terheléspróba.
