# ATLAS • Döntési határok

## Kiindulás · 5bafc1827

~~~mermaid
flowchart LR
 U[iPhone] --> C[ChatService]
 C --> F[Teljes tényablak és karakter]
 C --> R[Hibrid keresés vagy régi ANN]
 C --> P[Tervező és nyers olvasó]
 F --> L[Modell]
 R --> L
 P --> L
 L --> M[Üzenetpár]
 M -.-> E[Commit utáni figyelők]
 E --> D[(Jelöltek, személytények, vektorok)]
~~~

## Cél · az egyes elemek állapotát a haladási napló jelzi

~~~mermaid
flowchart LR
 S[Felhasználó és eredeti szakterületi rekord] --> G[Jog, idő, forrás és tiltás]
 G --> Q[Szándék és engedélyezett keresés]
 G --> K[Aktuális és történeti tények]
 K --> V[Feladatra épített nézet]
 V --> B[Közös bemeneti keret]
 Q --> B
 B --> A[Tervezés és válasz]
 A --> T[Üzenet és feldolgozási állapot]
 T -.-> W[Bizonyíték és írási döntés]
 W --> K
 K -.-> H[Összegzés, minta és portré]
 H --> G
 X[Javítás és felejtés] --> G
 X --> K
~~~

A korábbi modellválasz történeti adat. A FactExtractionService és PersonFactExtractionService csak a felhasználó szövegéből indulhat. A jelöltek gazdája FactCandidateService, a jóváhagyott állításé KnowledgeFactService. A mérés, étkezés, edzés, alvás és cél hiteles forrása a saját szolgáltatása. A profil olvasási nézet, a portré megjelenítés. A keresési pontszám nem ad engedélyt. Bizonytalan, idegen vagy nem engedélyezett elem kiesik.

Az összegzés és a gondolkodás nem előfeltétele a válasznak. Az elveszett háttéresemény javítható munka legyen. Újraküldés előtt a forrást, döntést, szünetet és szövegtiltást ismét ellenőrizni kell. Az állapot szerinti különbségeket a [haladás](MEMORY_IMPLEMENTATION_PROGRESS.md) rögzíti.
