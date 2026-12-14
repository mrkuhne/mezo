# ATLAS • Kutatás és működő kód

2026-12-14 · mezo-zj22n · [kutatás](../research/raw/articles/2026-12-14-atlas-memory.md) · [audit](../memory-audit/MEMORY_ARCHITECTURE_AUDIT.md)

Az audit 8137cdc25 és a fejlesztés előtti 5bafc1827 közötti diff nem módosít szervert, klienst, sémát vagy konfigurációt. A komponens-, prompt- és tesztleltár ezért újrahasználható. Az alábbi kiinduló állapotot az audit JSON és a jelenlegi belépési pontok alapján kell olvasni. A kutatás a termékleírásokat, tanulmányokat és hipotéziseket elkülöníti. A hivatkozási azonosítók nem önálló elsődleges bizonyítékok. A súlyok, árak, pontok és szolgáltatói állítások nem helyi mérési eredmények.

A = megfelelő alap, B = javítandó működő elem, C = részleges, D = hiányzik, N = itt nem alkalmazható, O = indokolatlan összetettség, V = további mérés kell. P az ütemterv fázisa. A tervoszlop cél, a szállított állapotot a [haladás](MEMORY_IMPLEMENTATION_PROGRESS.md) külön rögzíti.

Képesség és bizonyíték | Alap | Ajánlás | Hiány | Változás | Elfogadás | P | Költség és idő | Adatátállás
---|---|---|---|---|---|---|---|---
C01 B F01 F06 S04 | Üzenet, tény, gráf és verziózott vektor | Forrás és állítás külön, minden változathoz eredet | Nincs egységes életciklus | Egyetlen meglévő knowledge_fact kiterjesztése, második tár nélkül | Felhasználói mondathoz köthető írás, töröltből nulla új tény | 1 | Kis metaadatírás | Régi vektorgeneráció és forráshash megfeleltetése
C02 B F02 F11 S01 | Más szálak epizódjai és állandó ténylista | Önállóan kereshető epizód | A saját szál kizárt, indirekt utalás elvész | Pontos szülőüzenet, újraolvasott forrás és tiltás | Régi szál felidézhető, tiltott pár nem | 1 | Indexelt ellenőrzés | Napi és témaszál azonosítói, törölt források
C03 C F09 S04 S10 | Két utólagos modellút, emberi döntés saját tényre | Kizárólag saját bizonyíték | Csak egy forduló, kieshet az esemény | Modellbemenet szétválasztása, pontos szövegrész és struktúra | Asszisztens önmagában 0 jelölt | 2 | Rövidebb kivonat | Eredeti üzenet és döntéskapcsolat megőrzése
C04 C F05 F09 S03 S11 | Kategória, plafon, vétó, névszűrés | Kockázat szerinti mentés | Idézet és átmenetiség modellfüggő | Szűk, engedélyezett állításkör és vétó, egyébként döntés | Tiltás és idézet 0 írás, automatikus pontosság legalább 95% | 2 | Szabály vagy háttérmodell | Vétó újrafogalmazáskor is, régi döntések
C05 A F02 F12 S09 | Koszinusz, generáció és hash, lexikai ág, mérőkészlet | PostgreSQL és hibrid index | Változó indexterv és nincs aktuális élő minőségmérés | Verzióvédett új index megtartása, generációidegen tartalék kizárása | Eltérő térből 0 találat | 4 | Sikertelen út rövidül | 768 dimenzió, új generáció visszamérése
C06 B F13 S01 S08 | Rövid előzmény, újraírás, tervező | Magyar és angol referenciák | A névmási szabály nyelvfüggő | Előzményfüggés és keresési szándék, kérdésfelbontás csak indokkal | Két nyelvű folytatás felismerése, önálló kérdés változatlan | 4 | Átírás legfeljebb egyszer azonos szándéknál | Nyers és átírt lekérdezések összevethetősége
C07 V F03 S08 | Aktív magok és kétlépéses gráf | Gráf és tanult újrarangsoroló összevetése | Kulcsszavas indulás, korlátozott sugár | Azonos lekérdezések gráffal és anélkül, modell csak nyereségnél | Több helyes kapcsolat, nincs idegen végpont | 4 | Külön mérendő modellidő | Éltípus, súly és forrásazonosság
C08 C F08 S03 S06 | Dátum, időbeli súly, dátumozott karakterállítás | Tényidő és rögzítés külön | Ténylista külön érvényességi szűrés nélkül | Zárt napintervallum, történeti lekérés, ismeretlen kezdet jelölése | Januárban fejlesztő, júniusban vezető | 1 | Dátumszűrés | Ismeretlen kezdő és záró dátumot nem lehet kitalálni
C09 C F08 S02 S06 | Páros kiválasztás és célzott változásvizsgálat | Változás és korrekció más | A szabad tényekhez nem látszik általános konfliktusíró | Lezárás csak egyértelmű váltásnál, külön javítási döntés | Hibás állítás történetben se igaz, együttélés engedett | 2 | Zárolás állításonként | Konfliktus és felülírás külön kapcsolatok
C10 B F11 S08 | Heti összevonás és időszaki lépcső | Változásvezérelt háttér | Kategória és adag határolja, szálkivonat nincs | Tartós feladat, idempotens átmenet, meglevő összevonás | Újrafutáskor 0 duplikált hatás | 2 | Sor és újrapróba | Visszavonás, eredeti tagok, ledger
C11 B F01 F09 S10 | Minták, hipotézisek, gráf, visszamérés | Kapcsolatok és ismétlődő minták | Megfigyelésből is lehet stabilnak látszó tény | Forrásonkénti számlálás, hipotézis nem tény | Egyetlen forrás nem erősíti önmagát | 3 | Háttérmunka | Eredet, régi megfigyelési ablakok
C12 B F08 F16 S02 | Strukturált profil, hangnem, tanult profil, karakter | Újraépíthető tömör és részletes nézet | Egymásra rakódó külön portrék | Egy jogosult ténylista, személyiség és cél saját gazdánál | A profil nem mutat lejárt tényt | 3 | Kevesebb ismétlés | Meglévő kézi elsőbbség és nyelv
C13 C F10 S09 | Engedélyezett heti és karakterfolyamatok | Visszafogott személyesség | Több napi feladat kikapcsolt vagy jogosultságfüggő | Szakterülethez kötött beemelés és kihagyás | Általános kéréshez 0 kéretlen érzékeny adat | 4 | Rövidebb bemenet | Kapcsolók, kredit és dátumhatárok
C14 C F13 S12 | Külön stabil és változó rész, korlátos eszközkör | Közös keret és tömörítés | Nincs egyesített tokenkeret | Fix kimeneti hely, ismétlésszűrés és prioritás minden modellkörben | A kérdés és szabály sértetlen, kerettúllépés 0 | 4 | Kisebb bemenet | Szerepsorrend és gyorsítótárazott előtag
C15 B F03 F16 S08 | Forrásazonosítók, pontbontás, utólagos besorolás | Forrás és tényleges beillesztés | A felidézés és a felhasználás eltérhet | Rang, beküldött azonosító és utólagos becslés elkülönítése | Rekonstruálható verzió, nincs új szövegmásolat | 4 | Metaadat | Régi válaszborítékok és lejárt keresési naplók
C16 B F04 F05 F18 S05 | Tudástár, szünet, visszavonás | Átlátható módosítás és törlés | Kombinált törlés hibás szerződése és szűk nyelvi felismerés | Kompatibilis törzsnélküli hívás, bizonytalan hatókörnél pontosítás | iPhone kérés sikeres, idézet nem töröl | 1 | Azonos kérésszám | Régebbi kliens és kötelező kérésmező
C17 C F06 F07 F19 S05 | Szűrők, végleges vétó, részleges megőrzési korlátok | Tiltás, törlés, megőrzés | Napló, előzmény, eszköz és mentés külön él | Közös forrásszűrés, lejárat inaktív fióknál is | Tiltott találat 0, friss napló marad | 1 | Időzített törlés | Mentés-visszaállítás és régi ügyfélgyorsítótár
C18 B F10 F15 F19 S07 S11 | Hitelesítés, tulajdonosi szűrés, validált eszközök | Tulajdonos és projekt mint kötelező szűrő | Utólag beemelt szabad szöveg és kiemelt hozzáférés | Szerveroldali fiók, engedélyezett hatókör, adat és utasítás szétválasztása | Másik fiók és projekt 0 találat | 1 | Jogosultsági vizsgálat | Megosztott katalógus és tulajdonosi kivételek
C19 V F13 S12 | Párhuzamos keresők és időkorlátok | Késleltetés mérése | Szinkron audit, ismételt tervezés, nincs friss terhelésmérés | Eloszlás azonos szintetikus terhelésen | p50 és p95 dokumentált, helyi cél p95 300 ms alatt | 5 | Tesztköltség | Meglévő részleges válasz és határidők
C20 V F14 S12 | Adagok, HNSW, GIN, ütemezés | Méretezés mért szükséglet alapján | Soros fiókbejárás és egy példány | 100–5000 szál, adagolt feldolgozás | Költség és méret ismert, nincs teljes újraelemzés | 5 | Egyszeri terhelés | Újrafuttatás, idempotencia és lezáratlan tranzakciók
C21 B F12 F14 S08 | Portok, komponensek, szabályzatok | Saját szolgáltatáshatárok | Két kereső és több válaszút, elavult dokumentáció | Közös jogosultsági szabály a meglévő komponensekben | Azonos tény minden olvasón ugyanúgy látható | 1 | Nincs új szolgáltató | Régi generációk, DTO-k és kapcsolók
C22 B F17 S01–S12 | Szintetikus korpusz, integrációs és klienspróbák | LongMemEval és LoCoMo jellegű próbák | Nincs itt újramért teljes többéves szemantikai teszt | Idősor, elutasítás, válasz és rang külön mérve | Korpuszhash, elemszám és hibák nyilvánosak | 0 | Helyi teszt | Korpuszverzió és tanító/ellenőrző halmaz elválasztása
C23 V F13 F14 S12 | Modellválasztó, keret, használati napló és gyorsítótár | Költség és gyorsítótár | Ismételt keresés és feldolgozás, ár/haszon nem mért | Hívásszám, bemenet, szolgáltatói elszámolás összevetése | Ismeretlen egységár nem nulla | 5 | Napló összesítése | Árazási pillanatkép, keret és felületek közti elszámolás

## Beavatkozási pont, hatás és kockázat

ID | Érintett kód | Felhasználói hatás | Függőség | Kockázat növekedéskor
---|---|---|---|---
F01 | FactExtractionService:115 FactCandidateService:54 | A felhasználó pontosíthatja a mondatot | Jelölt, döntés, forrásüzenet | A függő lista és normalizálás a gyűjteménnyel nő
F02 | DenseMemoryQuery:38 MemoryReembeddingService:39 | Változó szövegre nem használ késznek tűnő régi vektort | Vektorverzió, hash, index | Újraszámítás idején csökkenhet a fedés
F03 | MemoryContextService:167 MemoryRetrievalAuditWriter:38 | Egy lassú ág mellett is érkezhet bizonyíték | Keresők, napló, tranzakciók | Jelöltenként további írás
F04 | ChatDrawer:114 ChatStore2:806 ChatAPI:183 PlanTransport:39 API:694 API:2247 CompanionController:286 | Várható elutasítás után a száltörlés sem indul el | Szerződés, kliens, kiváltó üzenet | Minden ilyen kliensérintést érinthet
F05 | ForgetIntent:40 ChatService:841 ChatForgetService:53 | Rossz elem válhat elérhetetlenné vagy maradhat meg | Szövegminta és időrend | Több szálnál a hatókör félreérthetőbb
F06 | ForgetService:48 ConversationHistory:23 MemoryItemFeedbackService:68 LlmLogWriter:126 | Egy elfelejtett részlet látszhat az előzményben vagy korábbi válaszban | Eszköz, adatbázis, szolgáltató, mentés | A másolatok száma a használattal nő
F07 | MemoryRetrievalRetentionJob UserFanOut:29 MemoryRetrievalAuditWriter:86 | Inaktív fióknál a 30 nap nem biztos felső határ | Fiókállapot és ütemezés | Elhagyott fiókok növelhetik a maradékállományt
F08 | KnowledgeFactService:257 KnowledgeFactRetrievalQuery:37 MemoryPlatformProperties:76 | Korábbi és új állítás egyszerre hathat | Tényírók és stabil kontextus | A 200-as határ felett gyenge új tény kimaradhat
F09 | MemoryEmbeddingWriter:126 FactExtractionService:91 PersonFactExtractionService:84 PersonFactService:83 | Egy kitalált vagy idézett adat újra megjelenhet, ismert személyről automatikus mentés is lehet | Modell, alanyazonosítás és forrás | A téves tartalom több úton visszakerülhet
F10 | KnowledgeFactService:234 MemoryContextRenderer:67 ConversationTurnService:107 PlanValidator | Tárolt utasítás torzíthat egy későbbi választ, jogosultságátlépést nem igazoltunk | Szerepek, eszközvalidáció | Ismételt beillesztés növeli a kitettséget
F11 | ChatService:404 FactExtractionListener:29 MemoryEmbeddingWriter:111 MemorySourceVisibilitySql | Azonnali visszakérdezésnél hiány vagy párhuzamos kéréseknél téves pár lehet | Események, időbélyeg, pótlás | Újraindulás és torlódás növeli az ablakot
F12 | ChatMemoryContextAdapter:60 MemoryEmbeddingWriter:380 MemoryEmbeddingAnnQuery | Hiba esetén eltérő relevancia és elrejtési szabályok | Modellváltás és régi index | Két tároló és két keresési út költsége
F13 | ConversationTurnService:145 TurnPlanner:169 ConversationContextTools:82 KnowledgeFactService:257 | Várakozás, ismétlés és fontos középső rész elvesztésének kockázata | Modellablak, válaszmód, gyorsítótár | Körökkel szorzódó bemeneti díj
F14 | UserFanOut:52 Y:37 K:9 DailySummaryJob:59 | A napi összefoglaló és a javítás késhet | Fióklista, kredit, külső válaszidő | Idő legalább arányos a felkeresett fiókokkal
F15 | MemoryRequest DenseMemoryQuery:48 ChatService:834 | Két hasonló nevű munka összekeveredhet | Szál, tulajdonos, közös profil | Az átfedés több szállal valószínűbb
F16 | AnswerAttribution:90 AnswerAttribution:147 AnswerAttribution:187 | A megjelölt forrás nem bizonyít ok-okozati felhasználást | Válaszboríték, késleltetett író | Utólagos hívás és versenyablak
F17 | MemoryEvalMetrics:61 MemoryRetrievalDeterministicEvalIT:47 MemoryPlatformProperties:93 | Összevethető a találati minőség az új kutatással | Korpusz, szolgáltatói és modellverzió | A régi szintetikus minta nem jelent élő teljesítményt
F18 | ChatSettingsSheet:41 ChatAPI:240 TudasClient:12 CompanionController:245 | Nem mindegyik beállítást tudja az iPhone-ról szerkeszteni | SwiftUI, API és gyorsítótár | Eltérő kliensverziókkal nő a szerződéseltérés
F19 | CompanionToolRegistry:61 PersonalRecordSource:32 PersonalRecordQuery:63 FactCandidateService:86 | Célzott eszközhívással olyan fiókon belüli szöveg is kontextusba juthat, amely a fő listán nem látszik | Engedélyezett forráslista, lekérdezés, döntés | A tárolt döntésekkel nő az érintett kör

- C01 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryProjectionWriter.java
- C02 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalMemorySearchService.java
- C03 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionListener.java
- C04 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/MessageExtractionGate.java
- C05 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/EmbeddingPort.java
- C06 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryAnalyzer.java
- C07 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/GraphMemoryRetriever.java
- C08 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java
- C09 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/KnowledgeRecheckService.java
- C10 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/merge/FactMergeJudge.java
- C11 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/HypothesisEvaluationService.java
- C12 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalContextAssembler.java
- C13 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextBlock.java
- C14 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlannerContext.java
- C15 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AnswerAttribution.java
- C16 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatForgetService.java
- C17 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/MemorySourceVisibilitySql.java
- C18 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlanValidator.java
- C19 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryEmbedder.java
- C20 · backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserFanOut.java
- C21 · backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/ChatMemoryContextAdapter.java
- C22 · backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/eval/MemoryEvalMetrics.java
- C23 · backend/src/main/java/io/mrkuhne/mezo/feature/llmlog/service/LlmBudgetService.java

## A kutatás további választásai

- A · A chat, napló, személyek, célok és mérési naplók maradnak elsődlegesek. Már van Spring-port, idősoros összegzés, tulajdonosi határ, gyorsítótár és költségkapu.
- D · Projektjogosultság, elkülönített ideiglenes szál, teljes export és helyreállítási törlésjegyzék önálló termék- és adatszerződést igényel. A szálazonosító nem projektengedély.
- V · RLS csak a kapcsolatkészlet, tranzakciók, aszinkron olvasók és adminisztratív takarítás együttes tesztje után. Kulcsszétválasztás, lemez- és mentéstitkosítás külön üzemeltetési ellenőrzés. A 30 milliós particionálási példa nem helyi mérés.
- O · Neo4j, Graphiti, Mem0, Zep, Cognee, LangGraph/LangMem, Letta vagy szolgáltatói jegyzettár bevezetése külön adatgazdát adna. A meglévő kétlépéses gráfot előbb mérni kell. Replika, külön vektoradatbázis és elosztott munkasor csak igazolt kapacitáshiánynál.
- N · Angol egynyelvű FTS, 1536 dimenziós mintaséma, PostgreSQL 18 kötelezővé tétele, kliens által választott tulajdonos, biológiai mechanizmusok közvetlen utánzása. Megmarad a 16-os kiszolgáló, a 768 dimenzió és a hitelesített fiók.
- V · A kutatás 30–80 → 5–15 sémája, lineáris súlyai, érzelmi fontosság, havi felejtés és felhasználószámhoz kötött árak hipotézisek. A cél a kevesebb ismétlés és helyes tartózkodás. A felhasználói hasznosságot és tolakodást külön, engedélyezett követésben kell mérni.
