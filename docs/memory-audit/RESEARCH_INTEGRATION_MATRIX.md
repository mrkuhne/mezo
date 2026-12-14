# Kutatási összevetés

2026-12-14 · Boop / Mezo · git `8137cdc25abdb029075288e4ed5db69c4d030d63`

Minden C azonosítóhoz külön jegyezd fel a külső állítást, ellenőrizhetőségét, működési feltételeit és az érintett F/S azonosítókat. A forrásból látható viselkedést különítsd el a más rendszerek belső megoldásáról szóló feltevéstől. A „bővíthetőség” oszlop egy tesztelhető meglévő illesztést azonosít, nem tervet.

A rövid hivatkozás osztály- vagy Swift-fájlnév és forrássor. A teljes elérési út a [leltárban](MEMORY_COMPONENT_INVENTORY.md) és a JSON evidence mezőiben található. Y = backend/src/main/resources/application.yml, K = k8s/backend/deployment.yaml, API = api/feature/companion/companion.yml. H = magas, M = közepes bizonyosság. A magas bizonyosság a kódra vonatkozik, nem egy élő válaszra.

Capability | Current implementation | Evidence | Current limitation | Extensibility | Research question | Candidate integration point
--- | --- | --- | --- | --- | --- | ---
C01 Tartós memória | Üzenet, tény, gráf és verziózott vektor | MemoryProjectionWriter:51 KnowledgeFactService:128 | Nincs egységes életciklus | MemoryProjectionWriter | Mi számít megőrzendő eredetinek? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryProjectionWriter.java
C02 Szálak közötti felidézés | Más szálak epizódjai és állandó ténylista | ChatMemoryContextAdapter:40 DenseMemoryQuery:48 | A saját szál kizárt, indirekt utalás elvész | PersonalMemorySearchService | Mikor kell újra lekérdezni a korábbi választ? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalMemorySearchService.java
C03 Ténykinyerés | Két utólagos modellút, emberi döntés saját tényre | FactExtractionService:90 PersonFactExtractionService:73 | Csak egy forduló, kieshet az esemény | FactExtractionListener | Mennyi kontextus kell a helyes alanyhoz? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionListener.java
C04 Szelektivitás | Kategória, plafon, vétó, névszűrés | FactExtractionService:102 MemoryForgetVetoEntity:63 | Idézet és átmenetiség modellfüggő | MessageExtractionGate | Mikor igényel megerősítést egy következtetés? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/MessageExtractionGate.java
C05 Szemantikus keresés | Koszinusz, generáció és hash, lexikai ág, mérőkészlet | DenseMemoryQuery:31 MemoryEvalMetrics:61 | Változó indexterv és nincs aktuális élő minőségmérés | EmbeddingPort | Mekkora a találati arány magyar átfogalmazásokon? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/EmbeddingPort.java
C06 Kontextusfüggő keresés | Rövid előzmény, újraírás, tervező | MemoryQueryPreparer:38 TurnPlanner:127 | A névmási szabály nyelvfüggő | MemoryQueryAnalyzer | Milyen előzmény segít a szándék megőrzésében? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryAnalyzer.java
C07 Asszociatív keresés | Aktív magok és kétlépéses gráf | GraphTraversalService:85 GraphTraversalQuery:68 | Kulcsszavas indulás, korlátozott sugár | GraphMemoryRetriever | Mikor ad új bizonyítékot egy második él? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/GraphMemoryRetriever.java
C08 Időbeli következtetés | Dátum, időbeli súly, dátumozott karakterállítás | CharacterPromptAssembler:229 KnowledgeFactService:257 | Ténylista külön érvényességi szűrés nélkül | KnowledgeFactService | Mi a közlés és az érvényesség ideje? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java
C09 Ellentmondás-kezelés | Páros kiválasztás és célzott változásvizsgálat | MemoryContextSelector:98 PatternService:198 | A szabad tényekhez nem látszik általános konfliktusíró | KnowledgeRecheckService | Mikor kérdezzen vissza két érvényes állításnál? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/KnowledgeRecheckService.java
C10 Konszolidáció | Heti összevonás és időszaki lépcső | FactMergePlanner:102 PeriodSummaryService | Kategória és adag határolja, szálkivonat nincs | FactMergeJudge | Mikor biztonságos az automatikus összevonás? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/merge/FactMergeJudge.java
C11 Tudásépítés | Minták, hipotézisek, gráf, visszamérés | ReflectionJob:60 PatternService:243 | Megfigyelésből is lehet stabilnak látszó tény | HypothesisEvaluationService | Hogyan különüljön el a jel és a bizonyosság? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/HypothesisEvaluationService.java
C12 Felhasználómodell | Strukturált profil, hangnem, tanult profil, karakter | PersonalContextAssembler:31 ProfileAssembler:185 ClaimLifecycle:214 | Egymásra rakódó külön portrék | PersonalContextAssembler | Melyik réteg dönt egy konfliktusban? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalContextAssembler.java
C13 Proaktív személyre szabás | Engedélyezett heti és karakterfolyamatok | UserFanOut:45 Y:650 WeeklyReviewJob | Több napi feladat kikapcsolt vagy jogosultságfüggő | MemoryContextBlock | Mekkora a kéretlen emlékeztetések értéke? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextBlock.java
C14 Kontextus összeállítása | Külön stabil és változó rész, korlátos eszközkör | ConversationTurnService:133 SpringAiCompanionLlm:470 | Nincs egyesített tokenkeret | PlannerContext | Mely blokkok hoznak többletértéket tokenenként? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlannerContext.java
C15 Magyarázhatóság | Forrásazonosítók, pontbontás, utólagos besorolás | MemoryRetrievalAuditWriter:38 AnswerAttribution:147 | A felidézés és a felhasználás eltérhet | AnswerAttribution | Mikor nevezhető egy forrás felhasználtnak? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AnswerAttribution.java
C16 Felhasználói kontroll | Tudástár, szünet, visszavonás | ChatAPI:183 API:2247 ForgetIntent:40 | Kombinált törlés hibás szerződése és szűk nyelvi felismerés | ChatForgetService | Egy állításra, szálra vagy minden másolatra vonatkozzon a kérés? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatForgetService.java
C17 Adatvédelem | Szűrők, végleges vétó, részleges megőrzési korlátok | MemorySourceVisibilitySql LlmLogWriter:126 ChatStore2:832 | Napló, előzmény, eszköz és mentés külön él | MemorySourceVisibilitySql | Melyik másolat meddig maradhat visszakereshető? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/MemorySourceVisibilitySql.java
C18 Biztonság | Hitelesítés, tulajdonosi szűrés, validált eszközök | SecurityConfig:57 PersonalRecordQuery:77 LlmUsageController:45 | Utólag beemelt szabad szöveg és kiemelt hozzáférés | PlanValidator | Milyen szöveg tekinthető utasításnak? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlanValidator.java
C19 Teljesítmény | Párhuzamos keresők és időkorlátok | MemoryContextService:292 ConversationTurnService:145 | Szinkron audit, ismételt tervezés, nincs friss terhelésmérés | MemoryQueryEmbedder | Hol nő meg a p95 különböző feladatoknál? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryEmbedder.java
C20 Skálázhatóság | Adagok, HNSW, GIN, ütemezés | UserFanOut:52 K:9 MemoryReembeddingJob | Soros fiókbejárás és egy példány | UserFanOut | Hány aktív fióknál csúszik át a reggeli ablak? | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserFanOut.java
C21 Karbantarthatóság | Portok, komponensek, szabályzatok | ChatService:733 MemoryPlatformProperties:76 | Két kereső és több válaszút, elavult dokumentáció | ChatMemoryContextAdapter | Melyik visszaállási utat kell megőrizni? | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/ChatMemoryContextAdapter.java
C22 Tesztelhetőség | Szintetikus korpusz, integrációs és klienspróbák | MemoryRetrievalDeterministicEvalIT:47 MemoryEvalMetrics:137 ChatStore2Tests | Nincs itt újramért teljes többéves szemantikai teszt | MemoryEvalMetrics | Mi a helyes felejtés és felidézés közös mércéje? | backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/eval/MemoryEvalMetrics.java
C23 Költséghatékonyság | Modellválasztó, keret, használati napló és gyorsítótár | LlmModelRouter:57 OpenAiCompanionLlm:147 UserFanOut:45 | Ismételt keresés és feldolgozás, ár/haszon nem mért | LlmBudgetService | Mi az egy helyesen felidézett tényre eső költség? | backend/src/main/java/io/mrkuhne/mezo/feature/llmlog/service/LlmBudgetService.java

## Kompatibilitás és nyitott döntések

ID | Adatátvitel és kompatibilitás | Eldöntendő kérdés
--- | --- | ---
C01 | Régi vektorgeneráció és forráshash megfeleltetése | Mi számít megőrzendő eredetinek?
C02 | Napi és témaszál azonosítói, törölt források | Mikor kell újra lekérdezni a korábbi választ?
C03 | Eredeti üzenet és döntéskapcsolat megőrzése | Mennyi kontextus kell a helyes alanyhoz?
C04 | Vétó újrafogalmazáskor is, régi döntések | Mikor igényel megerősítést egy következtetés?
C05 | 768 dimenzió, új generáció visszamérése | Mekkora a találati arány magyar átfogalmazásokon?
C06 | Nyers és átírt lekérdezések összevethetősége | Milyen előzmény segít a szándék megőrzésében?
C07 | Éltípus, súly és forrásazonosság | Mikor ad új bizonyítékot egy második él?
C08 | Ismeretlen kezdő és záró dátumot nem lehet kitalálni | Mi a közlés és az érvényesség ideje?
C09 | Konfliktus és felülírás külön kapcsolatok | Mikor kérdezzen vissza két érvényes állításnál?
C10 | Visszavonás, eredeti tagok, ledger | Mikor biztonságos az automatikus összevonás?
C11 | Eredet, régi megfigyelési ablakok | Hogyan különüljön el a jel és a bizonyosság?
C12 | Meglévő kézi elsőbbség és nyelv | Melyik réteg dönt egy konfliktusban?
C13 | Kapcsolók, kredit és dátumhatárok | Mekkora a kéretlen emlékeztetések értéke?
C14 | Szerepsorrend és gyorsítótárazott előtag | Mely blokkok hoznak többletértéket tokenenként?
C15 | Régi válaszborítékok és lejárt keresési naplók | Mikor nevezhető egy forrás felhasználtnak?
C16 | Régebbi kliens és kötelező kérésmező | Egy állításra, szálra vagy minden másolatra vonatkozzon a kérés?
C17 | Mentés-visszaállítás és régi ügyfélgyorsítótár | Melyik másolat meddig maradhat visszakereshető?
C18 | Megosztott katalógus és tulajdonosi kivételek | Milyen szöveg tekinthető utasításnak?
C19 | Meglévő részleges válasz és határidők | Hol nő meg a p95 különböző feladatoknál?
C20 | Újrafuttatás, idempotencia és lezáratlan tranzakciók | Hány aktív fióknál csúszik át a reggeli ablak?
C21 | Régi generációk, DTO-k és kapcsolók | Melyik visszaállási utat kell megőrizni?
C22 | Korpuszverzió és tanító/ellenőrző halmaz elválasztása | Mi a helyes felejtés és felidézés közös mércéje?
C23 | Árazási pillanatkép, keret és felületek közti elszámolás | Mi az egy helyesen felidézett tényre eső költség?

## Összehasonlítási szabály

Az S01–S12 esetekben külön rögzítsd a helyes alanyt, az elfogadott és tiltott forrásokat, az időpontot, a keresési listát, a tényleges kontextust és a választ. Mérd külön a hamis mentést, a hiányzó találatot, a tiltott ismételt megjelenést, a késést és az árat. Az új kutatásból ne következtess automatikusan migrációra, szolgáltatóra vagy engedélyezett adatfelhasználásra.
