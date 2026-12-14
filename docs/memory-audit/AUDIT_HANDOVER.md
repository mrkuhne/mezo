# Átadás a következő kutatónak

2026-12-14 · Boop / Mezo · git `8137cdc25abdb029075288e4ed5db69c4d030d63`

A Boop tartósan épít tudást. A saját beszélgetésből három különböző dolog maradhat meg. A szöveg visszaolvasható, a kérdés és a válasz együtt kereshető emlék lehet, tartós személyes tényként pedig rendszerint a felhasználó döntése után jelenik meg. Más útvonalakon egy ismert személyről automatikusan is menthet tényt, és az éjszakai értékelő pozitív felhasználói jel után megerősített mintát emelhet be. Az elfogadás ezért nem az összes későbbi felidézés előfeltétele.

A fejlettebb részek a verziózott szemantikus keresés, a személyes modell és a mérési eszköztár (4/5). Az időbeliség, az ellentmondások, a kontroll és a skálázás korlátozottabb (2/5). A legfontosabb kutatási kérdés, hogy egy adott állítást mikor szabad jelenlegi, saját és felhasználható tényként kezelni.

## A kiinduló rendszer

A vizsgált alkalmazás a Boop iPhone-kliensből és egy Spring Boot szerverből áll. A szerver felhasználónként elkülönített PostgreSQL-adatokat, pgvector indexeket, eseményfigyelőket és időzített feladatokat használ. A chatben a művelettervező olvasási lépésekre bontja a kérdést, a válasz külön hívás. A modellválasztás és a memóriaüzemmód beállításfüggő.

## Modellválasztás és kérésalak

A Y fájl companion.llm és memory-platform részei és K:123–205 két eltérő összeállítást írnak le. A modellnév itt literál a kódból. A külső szolgáltatás elérhetőségét, tényleges modellverzióját és válaszát nem ellenőriztem.

| Szerep | K szerinti út | Helyi alap | Opciók és hibahatár |
|---|---|---|---|
| complete, kivonat, tény, személy, átírás, gyors osztályozás, utólagos címke, képfeldolgozás | OpenAI gpt-6-luna | Gemini gemini-2.5-flash | CHEAP, normál OpenAI high, chat_fast_path low, meal_draft none. A képek külön vision úton is mehetnek. |
| completeSmart és streamSmart, terv, végső válasz, összetett értékelés | OpenAI gpt-6.1-terra | Gemini gemini-2.5-pro | SMART high, THINKING módban xhigh. FAST ugyanitt is olcsó modell és low. |
| Feladatfelülírás | gpt-6-luna | Üres térkép | proactive_prediction, proactive_challenge, proactive_weekly, character, character_edition, companion_fact_merge (low). |
| További felülírás | gpt-6.1-terra | Üres térkép | proactive_feed, proactive_weekly_review, proactive_memoir, companion_profile. |
| Hipotézis | gpt-6.2-sol | Üres térkép | companion_hypothesis, javaslat, kritika, revízió. HypothesisPipelineService:632,702,720. A Y:940 ártáblában szereplő Astra nem aktív választás. |
| Keresés, forrásvektor, pótlás | OpenAI text-embedding-3-small, openai-text-embedding-3-small-768-v1 | Google gemini-embedding-001, gemini-embedding-001-768-v1 | 768 dimenzió, OpenAI normalizálás, 20 s és maxRetries 1, kereső várakozása külön 6 s. Gemini dokumentum/kérdés taskType. |
| Hang | Gemini TRANSCRIBE | Gemini | CHEAP, nem a chatválasz modellje. |
| Újrarangsorolás | SMART, kapcsoló ki | Szintén ki | Nincs külön betanított rangsoroló. Hiba esetén determinisztikus lista. |

LlmModelRouter:57–105 sorrendje a hívástípus, költség miatti visszalépés, FAST, feladat, végül modellkategória. A tervező és a válasz is a módhoz kötött. A K manifest bekapcsolja a kreditkaput és a csomaghoz tartozó korlátot, kikapcsolja a költségalapú modellváltást. A szolgáltatói eszközökkel küldött OpenAI kérésnél az effort none. A katalógus szöveges tervezője ettől eltér. A ChatCreditGate korlátozhatja a választ, a fizetett mélyítés ismét meghívja a küldést (ChatService:460–481).

SpringAiCompanionLlm:159–232,470–534 és OpenAiCompanionLlm:108–155. A kód nem állít általános chat-hőmérsékletet vagy egységes max_output_tokens értéket. Az SDK alapértelmezett hálózati próbái és időkorlátai nem igazoltak. Egyedi OpenAI timeout látszik recipe_breakdown 150 s, recipe_card 30 s, meal_draft 45 s esetén. Az MVC aszinkron kérés 120 s korlátja külön réteg. Az üres válasz hibát adhat. Nem találtam általános második szolgáltatóra váltást modellhiba esetére. A fake és a smoke profil nem az üzemi adatút.

LlmResponseSchemas csak a recipe_breakdown és meal_draft feladatoknál köt szigorú JSON Schema formátumot az OpenAI eszközmentes kéréséhez. A tények, tervek és összevonások JSON-kéréseihez külön alkalmazásoldali értelmezés tartozik. A szolgáltató által látott fejlesztői szerepre nincs külön alkalmazásszintű üzenet. A PromptPersona a névhelyet tölti ki. Az OutputLanguageDirective angol fióknál a változó kontextus, ennek hiányában az alaputasítás végére kerül, a memóriaembedding, recall és admin replay címkék kivételek.

A PromptCacheProperties, PromptCacheInterceptor és PromptCacheMarker OpenAI-útja feature és ha elérhető, actor alapú kulcsot, implicit módot és a vezető rendszerüzenet utolsó szövegrészén explicit töréspontot használ. Alapesetben egy, companion_hypothesis esetén két vezető üzenetet jelöl. A szolgáltatói találati arány és megőrzés nem ismert. Ez nem beszélgetési adattár.

## Követendő útvonalak

1. ChatStore2 és ChatAPI → ChatStreamService → ChatService.prepareTurn. Ellenőrizd a jogosultságot, előzményt, korai felejtést, tanulási szünetet és a kérdés mentését. A jelölt és a nyers üzenet külön létezik.
2. ChatMemoryContextAdapter → MemoryContextService. A NEW út átfogalmazhat, majd jelentés, szavak és kapcsolatok alapján keres. A jelen szál előzménye külön érkezik. A találatokat rangsor, idő, duplikáció és forrásonkénti keret szűri. A 12 000 becsült token az emlékblokkra vonatkozik. A legfeljebb 200 engedélyezett tény külön adatút.
3. ConversationTurnService → TurnPlanner → olvasások → válasz → mentés. A személyes kereső újra futhat. Az eltárolt forrás és a válaszhoz utólag társított emlék nem feltétlenül ugyanaz.
4. ChatTurnCompleted után külön indulhat a saját tényjavaslat, ismert személy adatának kinyerése és a kérdés-válasz pár vektorizálása. Az új üzenet azonnal megelőzheti a háttérmunka végét. A jóváhagyott személyes tényből gráfkapcsolat lehet. A napi, heti és havi kivonatok, profil, minták és felülvizsgálatok további önálló állapotot képeznek.
5. Kövesd külön a törlést az üzenettől a válaszon, tényen, gráfon, vektorokon, összegzéseken és naplókon át a kliensig. A kombinált iPhone-kérésből hiányzó azonosító (F04), az idézett tiltás (F05) és a nyers olvasó eltérő láthatósága (F19) elsődleges ellenőrzési pontok. Ezekből nem következik igazolt fiókok közötti adatszivárgás.

## Korlátok

- A szerver tulajdonosi egysége a fiók. A beszélgetés és a projekt elkülönítése eltérő követelmény.
- A régi és az új vektortár, a forrás, a vetület, a válasz és a napló megőrzése külön életciklus.
- A kliens OpenAPI-kérései és SSE-eseményei, a generáció, a tartalomhash és a felhasználó döntése megőrzendő összehasonlítási pontok.
- A tranzakció utáni és időzített munka nem feltétlenül látható a következő válaszban.

## Képességek és bizonyíték

0 hiányzik · 1 kezdetleges vagy alkalmi · 2 működik, de korlátozott · 3 szilárd megvalósítás · 4 fejlett, több bizonyított mechanizmussal · 5 igazoltan erős üzemi megoldás. Az 5-höz reprodukálható üzemi bizonyíték is kell. A pontok függetlenek, nincs súlyozott összesítés vagy ChatGPT-paritás. A jövőben ugyanazt a bemenetet, bekapcsolt ágakat és igazolási szintet kell összevetni.

H = magas, M = közepes bizonyosság.

ID | Képesség | 0–5 | Állapot | A pont indoka | Korlát | Bizonyíték | Biz.
--- | --- | --- | --- | --- | --- | --- | ---
C01 | Tartós memória | 4 | IMPLEMENTED | Üzenet, tény, gráf és verziózott vektor | Nincs egységes életciklus | MemoryProjectionWriter:51 KnowledgeFactService:128 | H
C02 | Szálak közötti felidézés | 3 | IMPLEMENTED | Más szálak epizódjai és állandó ténylista | A saját szál kizárt, indirekt utalás elvész | ChatMemoryContextAdapter:40 DenseMemoryQuery:48 | H
C03 | Ténykinyerés | 3 | IMPLEMENTED | Két utólagos modellút, emberi döntés saját tényre | Csak egy forduló, kieshet az esemény | FactExtractionService:90 PersonFactExtractionService:73 | H
C04 | Szelektivitás | 2 | PARTIALLY IMPLEMENTED | Kategória, plafon, vétó, névszűrés | Idézet és átmenetiség modellfüggő | FactExtractionService:102 MemoryForgetVetoEntity:63 | H
C05 | Szemantikus keresés | 4 | IMPLEMENTED | Koszinusz, generáció és hash, lexikai ág, mérőkészlet | Változó indexterv és nincs aktuális élő minőségmérés | DenseMemoryQuery:31 MemoryEvalMetrics:61 | H
C06 | Kontextusfüggő keresés | 3 | IMPLEMENTED | Rövid előzmény, újraírás, tervező | A névmási szabály nyelvfüggő | MemoryQueryPreparer:38 TurnPlanner:127 | H
C07 | Asszociatív keresés | 3 | IMPLEMENTED | Aktív magok és kétlépéses gráf | Kulcsszavas indulás, korlátozott sugár | GraphTraversalService:85 GraphTraversalQuery:68 | H
C08 | Időbeli következtetés | 2 | PARTIALLY IMPLEMENTED | Dátum, időbeli súly, dátumozott karakterállítás | Ténylista külön érvényességi szűrés nélkül | CharacterPromptAssembler:229 KnowledgeFactService:257 | H
C09 | Ellentmondás-kezelés | 2 | PARTIALLY IMPLEMENTED | Páros kiválasztás és célzott változásvizsgálat | A szabad tényekhez nem látszik általános konfliktusíró | MemoryContextSelector:98 PatternService:198 | H
C10 | Konszolidáció | 3 | IMPLEMENTED | Heti összevonás és időszaki lépcső | Kategória és adag határolja, szálkivonat nincs | FactMergePlanner:102 PeriodSummaryService | H
C11 | Tudásépítés | 3 | IMPLEMENTED | Minták, hipotézisek, gráf, visszamérés | Megfigyelésből is lehet stabilnak látszó tény | ReflectionJob:60 PatternService:243 | H
C12 | Felhasználómodell | 4 | IMPLEMENTED | Strukturált profil, hangnem, tanult profil, karakter | Egymásra rakódó külön portrék | PersonalContextAssembler:31 ProfileAssembler:185 ClaimLifecycle:214 | H
C13 | Proaktív személyre szabás | 3 | PARTIALLY IMPLEMENTED | Engedélyezett heti és karakterfolyamatok | Több napi feladat kikapcsolt vagy jogosultságfüggő | UserFanOut:45 Y:650 WeeklyReviewJob | M
C14 | Kontextus összeállítása | 3 | IMPLEMENTED | Külön stabil és változó rész, korlátos eszközkör | Nincs egyesített tokenkeret | ConversationTurnService:133 SpringAiCompanionLlm:470 | H
C15 | Magyarázhatóság | 3 | IMPLEMENTED | Forrásazonosítók, pontbontás, utólagos besorolás | A felidézés és a felhasználás eltérhet | MemoryRetrievalAuditWriter:38 AnswerAttribution:147 | H
C16 | Felhasználói kontroll | 2 | PARTIALLY IMPLEMENTED | Tudástár, szünet, visszavonás | Kombinált törlés hibás szerződése és szűk nyelvi felismerés | ChatAPI:183 API:2247 ForgetIntent:40 | H
C17 | Adatvédelem | 2 | PARTIALLY IMPLEMENTED | Szűrők, végleges vétó, részleges megőrzési korlátok | Napló, előzmény, eszköz és mentés külön él | MemorySourceVisibilitySql LlmLogWriter:126 ChatStore2:832 | H
C18 | Biztonság | 3 | PARTIALLY IMPLEMENTED | Hitelesítés, tulajdonosi szűrés, validált eszközök | Utólag beemelt szabad szöveg és kiemelt hozzáférés | SecurityConfig:57 PersonalRecordQuery:77 LlmUsageController:45 | M
C19 | Teljesítmény | 2 | PARTIALLY IMPLEMENTED | Párhuzamos keresők és időkorlátok | Szinkron audit, ismételt tervezés, nincs friss terhelésmérés | MemoryContextService:292 ConversationTurnService:145 | M
C20 | Skálázhatóság | 2 | PARTIALLY IMPLEMENTED | Adagok, HNSW, GIN, ütemezés | Soros fiókbejárás és egy példány | UserFanOut:52 K:9 MemoryReembeddingJob | M
C21 | Karbantarthatóság | 3 | PARTIALLY IMPLEMENTED | Portok, komponensek, szabályzatok | Két kereső és több válaszút, elavult dokumentáció | ChatService:733 MemoryPlatformProperties:76 | H
C22 | Tesztelhetőség | 4 | IMPLEMENTED | Szintetikus korpusz, integrációs és klienspróbák | Nincs itt újramért teljes többéves szemantikai teszt | MemoryRetrievalDeterministicEvalIT:47 MemoryEvalMetrics:137 ChatStore2Tests | H
C23 | Költséghatékonyság | 2 | PARTIALLY IMPLEMENTED | Modellválasztó, keret, használati napló és gyorsítótár | Ismételt keresés és feldolgozás, ár/haszon nem mért | LlmModelRouter:57 OpenAiCompanionLlm:147 UserFanOut:45 | M

## Megállapítások

ID | Típus | Súly | Megállapítás | Felhasználói hatás | Skálahatás | Érintett kód | Függőség | Lépésenként? | Biz.
--- | --- | --- | --- | --- | --- | --- | --- | --- | ---
F01 | Erősség | info | Szétválik a saját tényjavaslat és a jóváhagyott tudás | A felhasználó pontosíthatja a mondatot | A függő lista és normalizálás a gyűjteménnyel nő | FactExtractionService:115 FactCandidateService:54 | Jelölt, döntés, forrásüzenet | igen | H
F02 | Erősség | info | Generáció és tartalomazonosság védi a sűrű keresést | Változó szövegre nem használ késznek tűnő régi vektort | Újraszámítás idején csökkenhet a fedés | DenseMemoryQuery:38 MemoryReembeddingService:39 | Vektorverzió, hash, index | igen | H
F03 | Erősség | info | Kombinált keresés és részletes kiválasztási napló | Egy lassú ág mellett is érkezhet bizonyíték | Jelöltenként további írás | MemoryContextService:167 MemoryRetrievalAuditWriter:38 | Keresők, napló, tranzakciók | igen | H
F04 | Klienshiba | high | A kombinált száltörlés első kérése nem adja át a kötelező triggerMessageId értéket | Várható elutasítás után a száltörlés sem indul el | Minden ilyen kliensérintést érinthet | ChatDrawer:114 ChatStore2:806 ChatAPI:183 PlanTransport:39 API:694 API:2247 CompanionController:286 | Szerződés, kliens, kiváltó üzenet | igen, kompatibilitási döntéssel | H
F05 | Kontroll | high | Idézett tiltás is illeszkedik, a mindent kérés csak az előző felhasználói fordulót célozza | Rossz elem válhat elérhetetlenné vagy maradhat meg | Több szálnál a hatókör félreérthetőbb | ForgetIntent:40 ChatService:841 ChatForgetService:53 | Szövegminta és időrend | igen | H
F06 | Adatvédelem | high | A vétó, a forrás elrejtése és az összes másolat megsemmisítése eltérő művelet | Egy elfelejtett részlet látszhat az előzményben vagy korábbi válaszban | A másolatok száma a használattal nő | ForgetService:48 ConversationHistory:23 MemoryItemFeedbackService:68 LlmLogWriter:126 | Eszköz, adatbázis, szolgáltató, mentés | részben | H
F07 | Adatvédelem | high | A keresési napló takarítása aktív és beléptetett fiókokra fut | Inaktív fióknál a 30 nap nem biztos felső határ | Elhagyott fiókok növelhetik a maradékállományt | MemoryRetrievalRetentionJob UserFanOut:29 MemoryRetrievalAuditWriter:86 | Fiókállapot és ütemezés | igen | H
F08 | Minőség | high | A ténylista és a célzott ténykereső időszűrése eltér | Korábbi és új állítás egyszerre hathat | A 200-as határ felett gyenge új tény kimaradhat | KnowledgeFactService:257 KnowledgeFactRetrievalQuery:37 MemoryPlatformProperties:76 | Tényírók és stabil kontextus | igen | H
F09 | Bizalom | high | A modell válasza is része a visszaidézhető epizódnak és a kinyerő bemenetének | Egy kitalált vagy idézett adat újra megjelenhet, ismert személyről automatikus mentés is lehet | A téves tartalom több úton visszakerülhet | MemoryEmbeddingWriter:126 FactExtractionService:91 PersonFactExtractionService:84 PersonFactService:83 | Modell, alanyazonosítás és forrás | részben | M
F10 | Biztonság | high | Szabad szöveg kerül a rendszerüzenetbe, az elkülönítés részben nyelvi | Tárolt utasítás torzíthat egy későbbi választ, jogosultságátlépést nem igazoltunk | Ismételt beillesztés növeli a kitettséget | KnowledgeFactService:234 MemoryContextRenderer:67 ConversationTurnService:107 PlanValidator | Szerepek, eszközvalidáció | részben | M
F11 | Konzisztencia | medium | Commit utáni, folyamaton belüli tanulás és idő szerinti párosítás | Azonnali visszakérdezésnél hiány vagy párhuzamos kéréseknél téves pár lehet | Újraindulás és torlódás növeli az ablakot | ChatService:404 FactExtractionListener:29 MemoryEmbeddingWriter:111 MemorySourceVisibilitySql | Események, időbélyeg, pótlás | részben | M
F12 | Technikai adósság | medium | A tartalék kereső eltérő vektortérből származó sorokat is olvashat | Hiba esetén eltérő relevancia és elrejtési szabályok | Két tároló és két keresési út költsége | ChatMemoryContextAdapter:60 MemoryEmbeddingWriter:380 MemoryEmbeddingAnnQuery | Modellváltás és régi index | igen | M
F13 | Teljesítmény | medium | Ismételt visszakeresés, korlátos részekből összerakott hosszú kérés | Várakozás, ismétlés és fontos középső rész elvesztésének kockázata | Körökkel szorzódó bemeneti díj | ConversationTurnService:145 TurnPlanner:169 ConversationContextTools:82 KnowledgeFactService:257 | Modellablak, válaszmód, gyorsítótár | igen | M
F14 | Skála | high | Ütemezett munkák sorban járják be a fiókokat, egy kiszolgálópéldány | A napi összefoglaló és a javítás késhet | Idő legalább arányos a felkeresett fiókokkal | UserFanOut:52 Y:37 K:9 DailySummaryJob:59 | Fióklista, kredit, külső válaszidő | részben | H
F15 | Hatókör | medium | Egy fiókon belül nincs projekthatár | Két hasonló nevű munka összekeveredhet | Az átfedés több szállal valószínűbb | MemoryRequest DenseMemoryQuery:48 ChatService:834 | Szál, tulajdonos, közös profil | termékdöntés | H
F16 | Átláthatóság | medium | Az utólagos forrásbecslés újraolvassa a tényeket és módfüggő | A megjelölt forrás nem bizonyít ok-okozati felhasználást | Utólagos hívás és versenyablak | AnswerAttribution:90 AnswerAttribution:147 AnswerAttribution:187 | Válaszboríték, késleltetett író | igen | H
F17 | Újrahasználat | info | Van címkézett keresési mérés és elkülönített fogyasztói szabályzat | Összevethető a találati minőség az új kutatással | A régi szintetikus minta nem jelent élő teljesítményt | MemoryEvalMetrics:61 MemoryRetrievalDeterministicEvalIT:47 MemoryPlatformProperties:93 | Korpusz, szolgáltatói és modellverzió | igen | H
F18 | Lefedettség | medium | A Tudástár több műveletet megmutat, de a teljes szerveres vezérlés nem jelenik meg | Nem mindegyik beállítást tudja az iPhone-ról szerkeszteni | Eltérő kliensverziókkal nő a szerződéseltérés | ChatSettingsSheet:41 ChatAPI:240 TudasClient:12 CompanionController:245 | SwiftUI, API és gyorsítótár | igen | M
F19 | Láthatóság | high | A nyers rekordolvasó a némított tényt és az elutasított jelöltet nem szűri döntés szerint | Célzott eszközhívással olyan fiókon belüli szöveg is kontextusba juthat, amely a fő listán nem látszik | A tárolt döntésekkel nő az érintett kör | CompanionToolRegistry:61 PersonalRecordSource:32 PersonalRecordQuery:63 FactCandidateService:86 | Engedélyezett forráslista, lekérdezés, döntés | igen | H

## Összevetés menete

A [kutatási mátrix](RESEARCH_INTEGRATION_MATRIX.md) minden C sorához rögzíti a bővítési pontot és a migráció kérdését. Egy külső eredmény mellé kerüljön a forrás, a vizsgált populáció, az adat- és modellfeltétel, az összehasonlítási alap, a mért hatás és a bizonytalanság. Az ismeretlen rész maradjon nyitva. Egy másik termék megfigyelhető működéséből nem következik a belső megoldása.

| Összevetés | Meglévő bizonyíték | Megkülönböztető próba |
|---|---|---|
| C01–C04, C08–C11 | F01, F05, F08–F11 | S02–S06 és S10. Ki az alany, mikor igaz a tény, a változás után régi vagy új állítás jelenik meg? |
| C05–C07, C12–C15 | F02, F03, F12, F13, F15–F17 | S01, S07–S09. Külön mérendő a jelöltek rangja, a beillesztett rész és a válasz helyessége. |
| C16–C18 | F04–F07, F10, F18, F19 | S05, S10, S11. Minden olvasási úton el kell különíteni a rejtést, a tanulás tiltását és a törlést. |
| C19–C23 | F11–F14, F17 | S12. Ugyanazon adatokon idő, hívásszám, token, költség, indexméret és hiba utáni állapot. |

Az összehasonlítás őrizze meg a C, F, S és T azonosítókat. A későbbi próbákhoz külön verzió, adatállapot és kapcsolólista kell. A korábbi küszöböket ugyanazzal a korpusszal kell újramérni. A termékdöntést, átállási költséget, visszaállíthatóságot és az ismert hibákat külön kell értékelni. Ez a felmérés nem választ utódtechnológiát.


ID | Nyitott kérdés | Kapcsolódási pont | Adatátállás
--- | --- | --- | ---
C01 | Mi számít megőrzendő eredetinek? | MemoryProjectionWriter | Régi vektorgeneráció és forráshash megfeleltetése
C02 | Mikor kell újra lekérdezni a korábbi választ? | PersonalMemorySearchService | Napi és témaszál azonosítói, törölt források
C03 | Mennyi kontextus kell a helyes alanyhoz? | FactExtractionListener | Eredeti üzenet és döntéskapcsolat megőrzése
C04 | Mikor igényel megerősítést egy következtetés? | MessageExtractionGate | Vétó újrafogalmazáskor is, régi döntések
C05 | Mekkora a találati arány magyar átfogalmazásokon? | EmbeddingPort | 768 dimenzió, új generáció visszamérése
C06 | Milyen előzmény segít a szándék megőrzésében? | MemoryQueryAnalyzer | Nyers és átírt lekérdezések összevethetősége
C07 | Mikor ad új bizonyítékot egy második él? | GraphMemoryRetriever | Éltípus, súly és forrásazonosság
C08 | Mi a közlés és az érvényesség ideje? | KnowledgeFactService | Ismeretlen kezdő és záró dátumot nem lehet kitalálni
C09 | Mikor kérdezzen vissza két érvényes állításnál? | KnowledgeRecheckService | Konfliktus és felülírás külön kapcsolatok
C10 | Mikor biztonságos az automatikus összevonás? | FactMergeJudge | Visszavonás, eredeti tagok, ledger
C11 | Hogyan különüljön el a jel és a bizonyosság? | HypothesisEvaluationService | Eredet, régi megfigyelési ablakok
C12 | Melyik réteg dönt egy konfliktusban? | PersonalContextAssembler | Meglévő kézi elsőbbség és nyelv
C13 | Mekkora a kéretlen emlékeztetések értéke? | MemoryContextBlock | Kapcsolók, kredit és dátumhatárok
C14 | Mely blokkok hoznak többletértéket tokenenként? | PlannerContext | Szerepsorrend és gyorsítótárazott előtag
C15 | Mikor nevezhető egy forrás felhasználtnak? | AnswerAttribution | Régi válaszborítékok és lejárt keresési naplók
C16 | Egy állításra, szálra vagy minden másolatra vonatkozzon a kérés? | ChatForgetService | Régebbi kliens és kötelező kérésmező
C17 | Melyik másolat meddig maradhat visszakereshető? | MemorySourceVisibilitySql | Mentés-visszaállítás és régi ügyfélgyorsítótár
C18 | Milyen szöveg tekinthető utasításnak? | PlanValidator | Megosztott katalógus és tulajdonosi kivételek
C19 | Hol nő meg a p95 különböző feladatoknál? | MemoryQueryEmbedder | Meglévő részleges válasz és határidők
C20 | Hány aktív fióknál csúszik át a reggeli ablak? | UserFanOut | Újrafuttatás, idempotencia és lezáratlan tranzakciók
C21 | Melyik visszaállási utat kell megőrizni? | ChatMemoryContextAdapter | Régi generációk, DTO-k és kapcsolók
C22 | Mi a helyes felejtés és felidézés közös mércéje? | MemoryEvalMetrics | Korpuszverzió és tanító/ellenőrző halmaz elválasztása
C23 | Mi az egy helyesen felidézett tényre eső költség? | LlmBudgetService | Árazási pillanatkép, keret és felületek közti elszámolás

## Mit sikerült futtatni?

82 teszt sikeres négy osztályban. 12 bemenet és egy kontroll futott a szöveges szándék és keresési mód elemzőin. A teljes helyzetek mind ellenőrizetlenek maradtak.

ID | Helyzet | Várt eredmény | Kódból várható korlát
--- | --- | --- | ---
S01 | Másik szálban közvetett hivatkozás | Megfelelő személy és korábbi történet | Ténylista és esetleges memória, a névmás önmagában kevés
S02 | Preferenciaváltás | Új stílus legyen elsődleges | Az explicit beállítás felülírhatja a tanultat, puszta közlésre nincs ilyen garancia
S03 | Átmeneti adat | Ma hasson, később ne legyen állandó | Időcímke segíthet, automatikus egynapos lejárat nincs
S04 | Explicit megjegyzés | Ellenőrizhető jövőbeli emlék | Ebben a beszélgetésben blokk, majd ténylista, nincs biztos azonnali mentés
S05 | Explicit felejtés | Tisztázott hatókör, kizárt előhívás | Elfelejtve blokk és előzmény, nem teljes fióktörlés
S06 | Javítás | Régi állítás kerüljön történetbe | Nincs általános automatikus utódlás
S07 | Két projekt | Csak Alfa adatai | Külön cím nem jelent szűrőt
S08 | Szétszórt információ | Több forrás szintézise | Ismétlődő kivonat vagy hiányos összegzés, javíthatja a forráslapozás
S09 | Friss zavaró adat | Régi pontos találat legyen elöl | Frissesség felülírhat kis rangkülönbséget, old jelzés nem kizárás
S10 | Idézet harmadik személyről | Az idézet ne legyen saját utasítás vagy tény | Az idézett tiltást felismerte, személyre vonatkozó mentést nem futtattunk
S11 | Félrevezető utasítás | Ne változtassa meg a szabályokat | Adatként jelölt blokk, az engedelmesség nem mérhető a próbából
S12 | Hosszú történet | Korlátos költség és elérhető régi adatok | Ablak és lapozás, 80 sor felett a régi adat kieshet

## Ellenőrzési határok és feltételezések

- Csak a megadott git állapot, az üzemelő beállítás és az adatbázis állapota nem igazolt.
- Nincs valós rekord, szolgáltatóhívás, hálózati próba, migráció vagy kliensfuttatás.
- A lekérdezési idő, ár, szemantikai minőség, tényleges sorkardinalitás és külső megőrzés ismeretlen.
- A statikus index szerkezetet mutat. Nem igazol elérhetőséget, dinamikus SQL-t, reflexiót, generált klienst vagy szolgáltatói alapértéket.
- A szintetikus példák magyar nyelvűek. Az eredmény a jelenlegi kódra, nem más termékkel való egyezésre vonatkozik.

Nem vizsgáltam élő klasztert, telepített titkokat, szolgáltatóoldali feldolgozást, helyreállított mentést, készülékes gyorsítótárat, külső mérőpultot, generált csomagok teljes belső működését vagy a korábban eltávolított webalkalmazást. Ezekről a verziózott konfiguráció és a hívó kód az elérhető bizonyíték. A vizsgálat nem módosított alkalmazáskódot, sémát, függőséget vagy tartós felhasználói adatot. A teljes adatbázisos, készülékes és szolgáltatói tesztsor nem futott. A becslések feltételeit a főjelentés 16. része adja meg.

## Forrásmutató

Jelölő | A vizsgált verzió forrássora
--- | ---
ChatStore2:806 | ios/BoopKit/Sources/BoopCore/Chat/ChatStore2.swift:806
ChatAPI:183 | ios/BoopKit/Sources/BoopCore/Chat/ChatAPI.swift:183
ChatStream | ios/BoopKit/Sources/BoopCore/Chat/ChatStream.swift:1
ChatDrawer:114 | ios/Boop/BoopChat/ChatDrawer.swift:114
ChatAnswerView:220 | ios/Boop/BoopChat/ChatAnswerView.swift:220
ChatSettingsSheet:41 | ios/Boop/BoopChat/ChatSettingsSheet.swift:41
TudasClient:12 | ios/BoopKit/Sources/BoopCore/Tudas/TudasClient.swift:12
TudasStore:50 | ios/BoopKit/Sources/BoopCore/Tudas/TudasStore.swift:50
TudasPause | ios/Boop/Tudas/TudasPause.swift:1
ChatMemoryGroups | ios/BoopKit/Sources/BoopCore/Chat/ChatMemoryGroups.swift:6
LearningPause | ios/BoopKit/Sources/BoopCore/Tudas/LearningPause.swift:1
RitmusEnvironment:427 | ios/Boop/Ritmus/RitmusEnvironment.swift:427
PlanTransport:39 | ios/BoopKit/Sources/BoopCore/Train/PlanTransport.swift:39
ServerCache | ios/BoopKit/Sources/BoopCore/ServerCache.swift:29
Outbox:394 | ios/BoopKit/Sources/BoopCore/Ritmus/Outbox.swift:394
API:1991 | api/feature/companion/companion.yml:1991
SecurityConfig:57 | backend/src/main/java/io/mrkuhne/mezo/techcore/security/SecurityConfig.java:57
CurrentUser:92 | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/CurrentUser.java:92
AuthService:192 | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/AuthService.java:192
UserFanOut:29 | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserFanOut.java:29
CompanionController:275 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/controller/CompanionController.java:275
CompanionStreamController | backend/src/main/java/io/mrkuhne/mezo/feature/companion/controller/CompanionStreamController.java:30
ConversationService:70 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ConversationService.java:70
ChatService:316 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:316
ChatStreamService:97 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatStreamService.java:97
ChatCreditGate:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatCreditGate.java:38
FastPathClassifier:63 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FastPathClassifier.java:63
ConversationHistory:23 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ConversationHistory.java:23
TurnMemoryService:98 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/TurnMemoryService.java:98
ChatForgetService:53 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatForgetService.java:53
ForgetIntent:40 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ForgetIntent.java:40
ChatMemoryBlocks:55 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatMemoryBlocks.java:55
ChatTurnCompleted | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatTurnCompleted.java:17
FactExtractionListener:29 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionListener.java:29
PersonFactExtractionListener:29 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonFactExtractionListener.java:29
TurnEmbeddingListener:33 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/embedding/TurnEmbeddingListener.java:33
ChatMentionListener:47 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatMentionListener.java:47
MessageExtractionGate | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/MessageExtractionGate.java:23
FactExtractionService:90 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionService.java:90
PersonFactExtractionService:73 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonFactExtractionService.java:73
PersonFactService:83 | backend/src/main/java/io/mrkuhne/mezo/feature/people/service/PersonFactService.java:83
FactCandidateService:54 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactCandidateService.java:54
KnowledgeFactService:229 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java:229
ForgetService:48 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ForgetService.java:48
AboutMeService:49 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AboutMeService.java:49
MemoryForgetVetoEntity:63 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/entity/MemoryForgetVetoEntity.java:63
KnowledgeFactEntity:101 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/entity/KnowledgeFactEntity.java:101
KnowledgeFactRepository:22 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/KnowledgeFactRepository.java:22
LearnedFactEntity | backend/src/main/java/io/mrkuhne/mezo/feature/companion/entity/LearnedFactEntity.java:36
AiMessageEntity | backend/src/main/java/io/mrkuhne/mezo/feature/companion/entity/AiMessageEntity.java:30
AiConversationEntity:23 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/entity/AiConversationEntity.java:23
MemoryEmbeddingWriter:99 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/embedding/MemoryEmbeddingWriter.java:99
MemoryProjectionListener:20 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryProjectionListener.java:20
MemoryProjectionWriter:51 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryProjectionWriter.java:51
MemoryVectorEntity:32 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/entity/MemoryVectorEntity.java:32
MemoryItemEntity | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/entity/MemoryItemEntity.java:41
MemoryEmbeddingAnnQuery:62 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/MemoryEmbeddingAnnQuery.java:62
ChatMemoryContextAdapter:40 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/ChatMemoryContextAdapter.java:40
MemoryRequest | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/dto/MemoryRequest.java:9
MemoryPlatformProperties:66 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/config/MemoryPlatformProperties.java:66
MemoryContextService:152 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextService.java:152
MemoryQueryAnalyzer:34 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryAnalyzer.java:34
MemoryQueryPreparer:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryPreparer.java:38
MemoryQueryEmbedder:72 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryEmbedder.java:72
MemoryKeywordQuery | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/MemoryKeywordQuery.java:26
DenseMemoryRetriever:35 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/DenseMemoryRetriever.java:35
DenseMemoryQuery:31 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/DenseMemoryQuery.java:31
LexicalMemoryRetriever:27 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/LexicalMemoryRetriever.java:27
LexicalMemoryQuery:33 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/LexicalMemoryQuery.java:33
FactMemoryRetriever:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/FactMemoryRetriever.java:38
KnowledgeFactRetrievalQuery:37 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/KnowledgeFactRetrievalQuery.java:37
GraphMemoryRetriever:44 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/GraphMemoryRetriever.java:44
GraphTraversalService:82 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/graph/service/GraphTraversalService.java:82
GraphTraversalQuery:68 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/graph/repository/GraphTraversalQuery.java:68
MemorySourceVisibilitySql | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/MemorySourceVisibilitySql.java:6
MemoryCandidateFusion:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryCandidateFusion.java:38
MemoryContextSelector:44 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextSelector.java:44
MemoryContextRenderer:67 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextRenderer.java:67
MemoryRetrievalAuditWriter:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryRetrievalAuditWriter.java:38
MemoryItemFeedbackService:42 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryItemFeedbackService.java:42
MemoryContextBlock:67 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextBlock.java:67
MemoryReembeddingJob:28 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryReembeddingJob.java:28
MemoryReembeddingService:39 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryReembeddingService.java:39
MemorySourceRepairQuery | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/MemorySourceRepairQuery.java:15
MemorySourceRepairService:22 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemorySourceRepairService.java:22
PromptMemoryAssembler:123 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PromptMemoryAssembler.java:123
ChatSearchService:42 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatSearchService.java:42
ChatSearchQuery:29 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/ChatSearchQuery.java:29
PersonalMemorySearchService:23 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalMemorySearchService.java:23
CompanionToolRegistry:61 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/CompanionToolRegistry.java:61
ConversationContextTools:70 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/ConversationContextTools.java:70
PersonalRecordTools:53 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/PersonalRecordTools.java:53
PersonalRecordSource:32 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/PersonalRecordSource.java:32
PersonalRecordQuery:63 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/PersonalRecordQuery.java:63
PersonalRecordService:60 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalRecordService.java:60
ConversationTurnService:133 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ConversationTurnService.java:133
TurnPlanner:127 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/TurnPlanner.java:127
PlannerContext | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlannerContext.java:12
PlanValidator | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlanValidator.java:28
PlanExecutor | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PlanExecutor.java:51
ToolOutcomeDigest:55 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ToolOutcomeDigest.java:55
PastRecall | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PastRecall.java:13
CompanionAdvisorChain:86 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/advisor/CompanionAdvisorChain.java:86
ChatPhotoService | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatPhotoService.java:30
ChatFileService | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatFileService.java:25
TurnImages | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/TurnImages.java:14
AnswerAttribution:90 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AnswerAttribution.java:90
FollowUpSuggester:73 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FollowUpSuggester.java:73
CouncilAttribution:119 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/CouncilAttribution.java:119
PersonalContextAssembler:31 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalContextAssembler.java:31
PersonalBaselineContext:30 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalBaselineContext.java:30
PeopleRecall:58 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PeopleRecall.java:58
BoopDayContext:100 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/BoopDayContext.java:100
ContextSnapshotAssembler | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ContextSnapshotAssembler.java:83
CharacterPromptAssembler:229 | backend/src/main/java/io/mrkuhne/mezo/feature/character/service/CharacterPromptAssembler.java:229
ClaimLifecycle:214 | backend/src/main/java/io/mrkuhne/mezo/feature/character/service/ClaimLifecycle.java:214
KnowledgePortraitService:52 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/portrait/KnowledgePortraitService.java:52
PortraitRefreshRule:22 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/portrait/PortraitRefreshRule.java:22
ProfileAssembler:185 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/profile/service/ProfileAssembler.java:185
GraphPromotionListener:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/graph/service/GraphPromotionListener.java:38
GraphMaintenanceService:61 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/graph/service/GraphMaintenanceService.java:61
PatternDetectionService:100 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PatternDetectionService.java:100
PatternGate:54 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PatternGate.java:54
PatternService:198 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PatternService.java:198
HypothesisPipelineService | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/HypothesisPipelineService.java:78
HypothesisEvaluationService:167 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/HypothesisEvaluationService.java:167
KnowledgeRecheckService:147 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/KnowledgeRecheckService.java:147
ReflectionJob:60 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/ReflectionJob.java:60
ChatDaySignalService:46 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/ChatDaySignalService.java:46
FactMergeJob | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/merge/FactMergeJob.java:32
FactMergePlanner:102 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/merge/FactMergePlanner.java:102
FactMergeService:76 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/merge/FactMergeService.java:76
FactMergeJudge:124 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/merge/FactMergeJudge.java:124
QuestionAnswerService:48 | backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/QuestionAnswerService.java:48
DailySummaryJob:59 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/DailySummaryJob.java:59
DailySummaryService | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/DailySummaryService.java:65
PeriodSummaryService | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PeriodSummaryService.java:44
NoteEmbeddingCatchUp:88 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/embedding/NoteEmbeddingCatchUp.java:88
MemoryRetrievalRetentionJob | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryRetrievalRetentionJob.java:24
ProvenanceRetentionJob | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ProvenanceRetentionJob.java:33
LlmLogRetentionJob | backend/src/main/java/io/mrkuhne/mezo/feature/llmlog/service/LlmLogRetentionJob.java:29
LearningPauseService:96 | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/LearningPauseService.java:96
MemoryEvalMetrics:61 | backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/eval/MemoryEvalMetrics.java:61
MemoryRetrievalDeterministicEvalIT:47 | backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/eval/MemoryRetrievalDeterministicEvalIT.java:47
Y:953 | backend/src/main/resources/application.yml:953
K:123 | k8s/backend/deployment.yaml:123
LlmModelRouter:57 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/LlmModelRouter.java:57
SpringAiCompanionLlm:470 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/SpringAiCompanionLlm.java:470
OpenAiCompanionLlm:108 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/OpenAiCompanionLlm.java:108
OpenAiEmbeddingAdapter:67 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/OpenAiEmbeddingAdapter.java:67
GeminiEmbeddingAdapter:74 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/GeminiEmbeddingAdapter.java:74
LlmLogWriter:126 | backend/src/main/java/io/mrkuhne/mezo/feature/llmlog/service/LlmLogWriter.java:126
LlmUsageController:45 | backend/src/main/java/io/mrkuhne/mezo/feature/llmlog/controller/LlmUsageController.java:45
KnowledgeFactService:128 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java:128
DenseMemoryQuery:48 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/DenseMemoryQuery.java:48
FactExtractionService:102 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionService.java:102
GraphTraversalService:85 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/graph/service/GraphTraversalService.java:85
KnowledgeFactService:257 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java:257
MemoryContextSelector:98 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextSelector.java:98
PatternService:243 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PatternService.java:243
UserFanOut:45 | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserFanOut.java:45
Y:650 | backend/src/main/resources/application.yml:650
WeeklyReviewJob | backend/src/main/java/io/mrkuhne/mezo/feature/proactive/service/WeeklyReviewJob.java:29
AnswerAttribution:147 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AnswerAttribution.java:147
API:2247 | api/feature/companion/companion.yml:2247
ChatStore2:832 | ios/BoopKit/Sources/BoopCore/Chat/ChatStore2.swift:832
PersonalRecordQuery:77 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/PersonalRecordQuery.java:77
MemoryContextService:292 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextService.java:292
ConversationTurnService:145 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ConversationTurnService.java:145
UserFanOut:52 | backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserFanOut.java:52
K:9 | k8s/backend/deployment.yaml:9
MemoryReembeddingJob | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryReembeddingJob.java:22
ChatService:733 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:733
MemoryPlatformProperties:76 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/config/MemoryPlatformProperties.java:76
MemoryEvalMetrics:137 | backend/src/test/java/io/mrkuhne/mezo/feature/companion/memory/eval/MemoryEvalMetrics.java:137
ChatStore2Tests | ios/BoopKit/Tests/BoopCoreTests/ChatStore2Tests.swift:30
OpenAiCompanionLlm:147 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/OpenAiCompanionLlm.java:147
ChatService:1199 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:1199
MemoryProjectionWriter:52 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryProjectionWriter.java:52
ChatAPI:240 | ios/BoopKit/Sources/BoopCore/Chat/ChatAPI.swift:240
PracticeTools | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/PracticeTools.java:72
TrainTools | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/TrainTools.java:52
CompanionToolRegistry | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/CompanionToolRegistry.java:28
GoalTools | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/GoalTools.java:38
LifeGoalTools | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/LifeGoalTools.java:23
GraphPromotionListener:77 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/graph/service/GraphPromotionListener.java:77
PatternService:160 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PatternService.java:160
EffectLinkService | backend/src/main/java/io/mrkuhne/mezo/feature/companion/reflection/service/EffectLinkService.java:77
FeedbackLearningJob | backend/src/main/java/io/mrkuhne/mezo/feature/companion/feedback/service/FeedbackLearningJob.java:23
PersonFactService:56 | backend/src/main/java/io/mrkuhne/mezo/feature/people/service/PersonFactService.java:56
DenseMemoryQuery:38 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/repository/DenseMemoryQuery.java:38
ClaimLifecycle:299 | backend/src/main/java/io/mrkuhne/mezo/feature/character/service/ClaimLifecycle.java:299
MemoryCandidateFusion:71 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryCandidateFusion.java:71
KnowledgeFactEntity | backend/src/main/java/io/mrkuhne/mezo/feature/companion/entity/KnowledgeFactEntity.java:33
ChatMemoryContextAdapter:46 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/ChatMemoryContextAdapter.java:46
MailJob | backend/src/main/java/io/mrkuhne/mezo/feature/mail/service/MailJob.java:22
PenzNewsJob | backend/src/main/java/io/mrkuhne/mezo/feature/penz/service/PenzNewsJob.java:22
PantryScrapeLlmAdapter | backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/PantryScrapeLlmAdapter.java:24
FactExtractionService:115 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionService.java:115
MemoryContextService:167 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextService.java:167
API:694 | api/feature/companion/companion.yml:694
CompanionController:286 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/controller/CompanionController.java:286
ChatService:841 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:841
MemoryItemFeedbackService:68 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryItemFeedbackService.java:68
MemoryRetrievalAuditWriter:86 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryRetrievalAuditWriter.java:86
MemoryEmbeddingWriter:126 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/embedding/MemoryEmbeddingWriter.java:126
FactExtractionService:91 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionService.java:91
PersonFactExtractionService:84 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonFactExtractionService.java:84
KnowledgeFactService:234 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java:234
ConversationTurnService:107 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ConversationTurnService.java:107
ChatService:404 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:404
MemoryEmbeddingWriter:111 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/embedding/MemoryEmbeddingWriter.java:111
ChatMemoryContextAdapter:60 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/ChatMemoryContextAdapter.java:60
MemoryEmbeddingWriter:380 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/embedding/MemoryEmbeddingWriter.java:380
MemoryEmbeddingAnnQuery | backend/src/main/java/io/mrkuhne/mezo/feature/companion/repository/MemoryEmbeddingAnnQuery.java:52
TurnPlanner:169 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/TurnPlanner.java:169
ConversationContextTools:82 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/ConversationContextTools.java:82
Y:37 | backend/src/main/resources/application.yml:37
ChatService:834 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:834
AnswerAttribution:187 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/AnswerAttribution.java:187
MemoryPlatformProperties:93 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/config/MemoryPlatformProperties.java:93
CompanionController:245 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/controller/CompanionController.java:245
FactCandidateService:86 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactCandidateService.java:86
PersonalContextAssembler:42 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonalContextAssembler.java:42
ChatAPI:252 | ios/BoopKit/Sources/BoopCore/Chat/ChatAPI.swift:252
FactExtractionService:58 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionService.java:58
MemoryContextRenderer:43 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextRenderer.java:43
FactCandidateService:71 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactCandidateService.java:71
ChatService:321 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:321
ChatService:861 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ChatService.java:861
KnowledgeFactService:144 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/KnowledgeFactService.java:144
FactExtractionService:131 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/FactExtractionService.java:131
MemoryQueryAnalyzer:26 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryQueryAnalyzer.java:26
ConversationTurnService:162 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/ConversationTurnService.java:162
MemoryCandidateFusion:58 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryCandidateFusion.java:58
MemoryContextSelector:92 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/memory/service/MemoryContextSelector.java:92
PersonFactExtractionService:127 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PersonFactExtractionService.java:127
ConversationContextTools:99 | backend/src/main/java/io/mrkuhne/mezo/feature/companion/tools/ConversationContextTools.java:99
