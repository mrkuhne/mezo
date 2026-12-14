# Memóriaképességek és érettség

2026-12-14 · Boop / Mezo · git `8137cdc25abdb029075288e4ed5db69c4d030d63`

0 hiányzik · 1 kezdetleges vagy alkalmi · 2 működik, de korlátozott · 3 szilárd megvalósítás · 4 fejlett, több bizonyított mechanizmussal · 5 igazoltan erős üzemi megoldás. Az 5-höz reprodukálható üzemi bizonyíték is kell. A pontok függetlenek, nincs súlyozott összesítés vagy ChatGPT-paritás. A jövőben ugyanazt a bemenetet, bekapcsolt ágakat és igazolási szintet kell összevetni.

A rövid hivatkozás osztály- vagy Swift-fájlnév és forrássor. A teljes elérési út a [leltárban](MEMORY_COMPONENT_INVENTORY.md) és a JSON evidence mezőiben található. Y = backend/src/main/resources/application.yml, K = k8s/backend/deployment.yaml, API = api/feature/companion/companion.yml. H = magas, M = közepes bizonyosság. A magas bizonyosság a kódra vonatkozik, nem egy élő válaszra.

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

## Életciklusok

ID | Emlékezet | Állapot | Tárolás | Írás, változás és eltávolítás | Olvasás és következtetés | Hatókör és tartósság | Forrás
--- | --- | --- | --- | --- | --- | --- | ---
T01 | Munkamemória | IMPLEMENTED | PreparedTurn, terv, műveleti eredmény és előzmény | Kérésenként újraépül, körönként bővül, a futás végén elengedhető | Tervező és válasz bemenete, csak egyes bizonyítékok kerülnek üzenetbe | Futás, fiók és szál, nincs eszközök közti élő állapot | ChatService:316 ConversationTurnService:133
T02 | Beszélgetés | IMPLEMENTED | ai_conversation, ai_message, melléklet, iOS JSON | Létrehozás, hozzáfűzés, átnevezés, témaszál logikai törlése | Ablak és lapozó eszköz, korábbi eszközszövegek is | Fiók és szál, szerver igen, helyi gyorsítótár külön | ConversationService:70 ChatService:1199 ConversationHistory:23
T03 | Epizódok | IMPLEMENTED | Napló, döntés, chat_turn, napi és időszaki kivonat | Esemény vagy pótlás, új hash felülír, elrejtés és forrásellenőrzés | Keresésből kiválasztott dátumozott részletek | Fiók, tartós, közös eszközök között | MemoryEmbeddingWriter:99 MemoryProjectionWriter:52 MemorySourceVisibilitySql
T04 | Szemantikus tudás | IMPLEMENTED | learned_fact → knowledge_fact, knowledge_node és knowledge_edge | Jóváhagyás, kézi és mintaforrás, módosítás, némítás, egyesítés, vétó | Ténylista, gráf és külön ténykereső más fogyasztóknak | Fiók, tartós, eszközfüggetlen | FactCandidateService:54 KnowledgeFactService:229 ForgetService:48
T05 | Preferenciák | IMPLEMENTED | companion_preferences, saját szöveg, tanult profil, személytények | Kézi PUT vagy visszajelzésekből heti generálás, felülírás vagy használat kikapcsolása | Önálló személyes blokk, explicit stílus elsőbbsége | Fiók, szerver igen, összes mező szerkesztése iOS-en nem igazolt | PersonalContextAssembler:31 ChatAPI:240 ProfileAssembler:185
T06 | Eljárások | IMPLICITLY IMPLEMENTED | Szokás, protokoll, edzésterv, katalógus és eszközszabályok | Domainművelet hozza létre és zárja le, alkalmazáskód módosítja a szabályt | Napi állapot és eszközök, nincs beszélgetésből tanult futtatható készség | Fiókadat tartós, eszközleírás közös | PracticeTools TrainTools CompanionToolRegistry
T07 | Célok | IMPLEMENTED | goal, life_goal, pillérek, season, daily_intention | Felvétel, állapot és teljesítés, lezárás vagy törlési esemény | Aktív cél, napi blokk, gráfszinkron, célolvasó eszköz | Fiók, eszközök között közös | BoopDayContext:100 GoalTools LifeGoalTools GraphPromotionListener:77
T08 | Viselkedés | IMPLEMENTED | text_signal, pattern, effect_link, flag, feedback_rollup | Naplók, reakciók és idősorok értékelése, újraszámolás, megerősítés, elvetés vagy felejtés | Profil, megfigyelés, proaktív tartalom és felvett tények | Fiók, tartós, származtatott | ReflectionJob:60 PatternService:160 EffectLinkService FeedbackLearningJob
T09 | Kapcsolatok | IMPLEMENTED | person, alias, mention, person_fact, gráf | Névillesztés, automatikus mentés, állapotváltás, visszavonás | Említett személy, gráf és háttér, érzékenység korlátozva proaktív úton | Fiók, nem a másik személy fiókja | PersonFactService:56 PersonFactService:83 PeopleRecall:58
T10 | Időbeliség | PARTIALLY IMPLEMENTED | Előfordulás, érvényességi mezők, állításverziók | Naptári és megfigyelési ablak, lejárat vagy módosítás rétegenként | Dátumszűrés, időbeli súly és állítások, nincs közös történeti nézet | Fiók, tartós, történet hiányos | DenseMemoryQuery:38 ClaimLifecycle:299 MemoryCandidateFusion:71
T11 | Projektmemória | NOT IMPLEMENTED | Nincs önálló projektkulcs a vizsgált kérésben vagy tényben | Szál adható, projektéletciklus nincs | A keresés fiókon belül átlépi a szálhatárt | Nincs projektizoláció | MemoryRequest KnowledgeFactEntity ChatMemoryContextAdapter:46
T12 | Metamemória | PARTIALLY IMPLEMENTED | Keresési futás, rang, forrás, visszajelzés, vétó, használat | Auditírás, utólagos címkézés, értékelés, részleges fizikai takarítás | Átláthatóság és külön preferenciajel, nincs általános tudásbizonytalansági modell | Fiók és futás, korlátozott történet | MemoryRetrievalAuditWriter:38 AnswerAttribution:147 MemoryRetrievalRetentionJob
T13 | Külső tudás | PARTIALLY IMPLEMENTED | Katalógusok, importok, egészségadat, naptár, e-mail, pénzügyi hírek, fájl | Saját import és domainfrissítés, forrásfüggő törlés | Napi blokk, szakterületi modell vagy eszköz, nem általános webes dokumentumtár | Katalógus lehet közös, személyes sor fióké, szinkron szerverről | BoopDayContext:100 MailJob PenzNewsJob ChatFileService PantryScrapeLlmAdapter

## Külön státuszok

Az IMPLEMENTED működő kódutat, a PARTIALLY IMPLEMENTED részleges képességet, az IMPLICITLY IMPLEMENTED más funkció mellékhatását jelöli. A PLANNED BUT NOT IMPLEMENTED jelölést csak forrással igazolt tervhez használnám. A külső kutatási kérés önmagában nem ilyen terv.

Elem | Állapot | Alap
--- | --- | ---
Nyelvi modelles újrarangsoroló (LLM) | IMPLEMENTED BUT UNUSED | LlmMemoryReranker:65, Y memória reranker.enabled=false
Karakteres korlát itemMaxChars | IMPLEMENTED BUT UNUSED | MemoryPlatformProperties:115, nem találtam aktív olvasót a kiválasztásban
PERSONAL_CONTEXT keresési szabály | IMPLEMENTED BUT UNUSED | MemoryPlatformProperties:104, nem találtam önálló használót
Régi admin memóriaoldal | NOT IMPLEMENTED | A verzióban nincs AdminMemoryController és admin-memory API, a docs/features/admin-memory-explorer.md történeti útmutató
Általános szálkompaktálás | NOT IMPLEMENTED | ConversationHistory:23 és PeriodSummaryService eltérő feladat
Telepített modell, biztonsági mentés visszajátszása | UNVERIFIED | A manifest szándékot rögzít, nem üzemi mérést
