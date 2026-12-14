# Boop • Memória, tudás és személyre szabás

2026-12-14 · Boop / Mezo · git `8137cdc25abdb029075288e4ed5db69c4d030d63`

A Boop tartósan épít tudást. A saját beszélgetésből három különböző dolog maradhat meg. A szöveg visszaolvasható, a kérdés és a válasz együtt kereshető emlék lehet, tartós személyes tényként pedig rendszerint a felhasználó döntése után jelenik meg. Más útvonalakon egy ismert személyről automatikusan is menthet tényt, és az éjszakai értékelő pozitív felhasználói jel után megerősített mintát emelhet be. Az elfogadás ezért nem az összes későbbi felidézés előfeltétele.

A fejlettebb részek a verziózott szemantikus keresés, a személyes modell és a mérési eszköztár (4/5). Az időbeliség, az ellentmondások, a kontroll és a skálázás korlátozottabb (2/5). A legfontosabb kutatási kérdés, hogy egy adott állítást mikor szabad jelenlegi, saját és felhasználható tényként kezelni.

A rövid hivatkozás osztály- vagy Swift-fájlnév és forrássor. A teljes elérési út a [leltárban](MEMORY_COMPONENT_INVENTORY.md) és a JSON evidence mezőiben található. Y = backend/src/main/resources/application.yml, K = k8s/backend/deployment.yaml, API = api/feature/companion/companion.yml. H = magas, M = közepes bizonyosság. A magas bizonyosság a kódra vonatkozik, nem egy élő válaszra.

## 1. Hatókör és bizonyíték

Az első tiszta állapot 59498b48b volt. Munka közben a main ágon modellváltás érkezett. A fejlécben szereplő újabb verzión újraellenőriztem az eltéréseket, a hivatkozásokat és a modellválasztást. A heti edzésnapok adatforrása a sportnapokkal is bővült (MetricWindowEvaluator, PredictionGenerator). A tájékozódási sorrend docs/CODEMAP.md, docs/features/companion.md és a kapcsolódó felületek kulcsfájljai, majd a tényleges hívások, Spring-kapcsolók, szerződések, Swift-kliens, migrációk és tesztek. A feature leírás vagy egy régi mérés önmagában nem működési bizonyíték. A webes változat nem része a jelenlegi fának. A szerverről beszélve az alábbiak a verziózott telepítési leírás szerinti működést jelentik. A forrásból levezetett út nem minősül élő mérésnek.

- [Komponens- és adattárleltár](MEMORY_COMPONENT_INVENTORY.md) tartalmazza a teljes útvonalakat, szerződések és Swift hívók párosítását, eseményeket, ütemezést, SQL-mezőket, indexeket és megszorításokat.
- [Promptleltár](MEMORY_PROMPT_INVENTORY.md) tartalmazza a hívási kifejezéseket, eredeti sablonokat, két kitöltött mintát és az eszközök deklarációját.
- [Érettség](MEMORY_CAPABILITY_MATRIX.md), [kutatási összevetés](RESEARCH_INTEGRATION_MATRIX.md), [átadás](AUDIT_HANDOVER.md), [gépi adatok](memory-audit.json), [rövid összefoglaló](EXECUTIVE_SUMMARY.md).

## 2. Rendszerhatár

A Boop SwiftUI kliens a BoopKit rétegen át HTTP és SSE kéréseket küld. A szerver egy Spring Boot 4.0.0 alkalmazás (backend/pom.xml, Java 21, Spring AI 2.0.1). Az OpenAPI töredékekből generált határfelület mögött ugyanaz az alkalmazás végzi a tranzakciókat, a modellhívásokat, a lekérdezéstervezést és a cron feladatokat. JPA és célzott JDBC SQL él együtt. A k8s/postgres/statefulset.yaml:22 pgvectoros PostgreSQL 16-ot ír elő. A Spring-események folyamaton belüliek. A vizsgált chat-tanulásban nem láttam külső üzenetsort, tartós kézbesítési naplót vagy külön gráfszervert. A folytonos nyíl a közvetlen hívás, a szaggatott a háttérmunka.

~~~mermaid
flowchart LR
  U[Felhasználó] --> I[Boop és BoopKit]
  I --> L[Helyi JSON és Outbox]
  I -->|JWT HTTP és SSE| A
  subgraph S[Spring Boot]
    A[Controller és CurrentUser] --> C[ChatService és ChatStreamService]
    C --> R[Memória és személyes kontextus]
    C --> T[ConversationTurnService és eszközök]
    T --> R
    C --> M[CompanionLlm és modellválasztó]
    T --> M
    C -.-> E[Commit utáni figyelők]
    E --> M
    E --> V[EmbeddingPort]
    R --> V
    R --> M
    J[Ütemező és UserFanOut] -.-> H[Összegzés, minták, profil, javítás]
    H --> R
    H --> M
    H --> V
    M -.-> G[LLM napló]
  end
  A --> P[(PostgreSQL és pgvector)]
  R --> P
  C --> P
  T --> P
  E --> P
  G --> P
  H --> P
  V --> O[OpenAI vagy Google]
  M --> O
  X[HealthKit és naptár] --> I
  Y[Levél és külső domainforrások] --> Z[Importszolgáltatások]
  Z --> P
~~~

K:9,47–53,123–205 egy példányt, budapesti időt, szigorú indítási ellenőrzést, OpenAI chatet, NEW memóriát és engedélyezett újravektorizálást ír le. Y:953–1079,1184–1195,1277–1316 alapból Gemini és SHADOW. NEW esetén az új kereső szolgál ki, kivételnél a régi lehet tartalék. OLD csak a régi utat használja. SHADOW a régi eredményt adja és a másikat külön feladatban méri. A választógomb a chat adapterére vonatkozik. A MemoryContextBlock:67 más fogyasztóknál közvetlenül az új szolgáltatást hívja.

A conversation.enabled aktív, ezért a szintén igaz turn.pipeline-enabled nem bizonyítja a régi fokozatválasztó és újratervező használatát. ChatService:733–759 és ChatStreamService:163–208 alapján a beszélgetési út nyer. Nem egy állandóan futó autonóm ügynök tanul. Külön hívás tervez, a szerver olvas, a modell szöveget fogalmaz, más hívások később értékelnek.

## 3. Emlékezetfajták

A tartós szerveradat ugyanazzal a fiókkal új munkamenetből is elérhető, amennyiben van hozzá olvasási út. Az eszközök közti azonnali frissülést nem mértem. A helyi állapot és az aktív kérés ettől eltér.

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


További elem | Állapot | Alap
--- | --- | ---
Nyelvi modelles újrarangsoroló (LLM) | IMPLEMENTED BUT UNUSED | LlmMemoryReranker:65, Y memória reranker.enabled=false
Karakteres korlát itemMaxChars | IMPLEMENTED BUT UNUSED | MemoryPlatformProperties:115, nem találtam aktív olvasót a kiválasztásban
PERSONAL_CONTEXT keresési szabály | IMPLEMENTED BUT UNUSED | MemoryPlatformProperties:104, nem találtam önálló használót
Régi admin memóriaoldal | NOT IMPLEMENTED | A verzióban nincs AdminMemoryController és admin-memory API, a docs/features/admin-memory-explorer.md történeti útmutató
Általános szálkompaktálás | NOT IMPLEMENTED | ConversationHistory:23 és PeriodSummaryService eltérő feladat
Telepített modell, biztonsági mentés visszajátszása | UNVERIFIED | A manifest szándékot rögzít, nem üzemi mérést

## 4. Írás, jóváhagyás és újrafeldolgozás

Az alábbi jelölések a forgatókönyvekben is szerepelnek. **W** a normál üzenetpár mentése. **E** a commit után induló kinyerés és epizódírás. **F** az előző felhasználói forduló blokkolása. **R** a következő fejezetekben leírt felidézés. A besorolás és a keresés modellhívása megelőzheti a felhasználói sor mentését.

~~~mermaid
sequenceDiagram
  participant I as iPhone
  participant C as ChatStreamService és ChatService vagy ténydöntési végpont
  participant D as PostgreSQL
  participant M as Tervező és válaszmodell
  participant E as Eseményfigyelők
  participant V as EmbeddingPort
  I->>C: Üzenet és opcionális feltöltésazonosítók
  C->>C: Mód, kredit, tulajdonos, validálás
  C->>D: Előzmény, esetleges felejtés, R
  C->>D: Felhasználói sor, csatolmány, commit
  C->>M: Terv, szükséges olvasások, válasz
  M-->>C: Szövegrészek
  C-->>I: Fázisok, eszközök, delta
  opt Sikeres nem üres válasz
    C->>D: Asszisztens, bizonyíték, commit
    C--)E: ChatTurnCompleted commit után
    C-->>I: done
    opt Tanulás engedélyezett
      par Saját tény
        E->>M: Egy forduló
        M-->>E: Tényjelöltek
        E->>D: Zárolt ellenőrzés, jelölt vagy megerősítés
      and Ismert személy és említés
        E->>D: Névlista és említések
        opt Vannak ismert személyek
          E->>M: Forduló és ismert nevek
          E->>D: Ellenőrzött személytények
        end
      and Epizód
        E->>D: Válasz és idő szerint párosított kérdés
        E->>V: Első szövegrész
        E->>D: memory_embedding és vetítési esemény
        E->>D: Commit után külön tranzakcióban darabok és vektorok
      end
    end
  end
  opt Későbbi elfogadás vagy pontosítás
    I->>C: Ténydöntés a CompanionControlleren át
    C->>D: FactCandidateService és knowledge_fact
    C--)E: Gráfszinkron elfogadás esetén
  end
~~~

A szekvenciában C a szerver belépési pontjait együtt jelöli, a későbbi döntés külön HTTP kérés. A done nem várja meg a fogadók befejezését.

1. ChatAPI:154–184, ChatStore2 és ChatStream kezelik a szálat és küldést. Üres című Boop-csatorna dátum alapján újrahasznál napi szálat, a címzett témaszál külön rekord. Kontextus és kezdő hipotézis opcionális. A kezdő minta tulajdonosát és állapotát ellenőrzik (ConversationService:70–116). A megnyitó válasz külön út, ChatService:623–652. A fizetett mélyítés újraküldés, így ismételt feldolgozás lehetséges.
2. API:1991–1995 szerint content 1–4000 karakter. A jogosultság szerveroldali. ChatStreamService:97–106 előbb módot és kreditet választ, csak utána hívja a száltulajdonost és a fotó/fájl azonosítóit ellenőrző prepareTurn metódust. A szöveges ADAPTIVE osztályozás ezért megelőzheti a konkrét szál ellenőrzését. A csatolmányos kérés kihagyja a gyors besorolót. ChatService:316–338 először betölti az előzményt, végrehajtja F-et, összeállítja a hátteret, majd menti a kérdést, a fájlokat, a mintához tartozó választ és a szál idejét.
3. SSE esetén két tranzakció között fut a tervezés és generálás. Megszakadt folyam után maradhat magányos kérdés, a sikeres completeTurn nélkül nem jön az ehhez tartozó tanulási esemény. A szinkron sendMessageInMode ugyanazokat az építőket használja közös hívásban (ChatService:425–440,484–610). A válasz részei a hívások, eredmények, referenciák, felidézett tételek, válaszmód és csökkentett minőség jelzése. ChatService:385–408,763–782 az eseményt és további utólagos munkát indítja. A kérdés vagy a befejezés idején fennálló szünet számít (203–205).
4. ChatTurnCompleted négy külön fogyasztója a FactExtractionListener:29, PersonFactExtractionListener:29, ChatMentionListener:47 és TurnEmbeddingListener:33. Engedélyezett ág, sikeres commit és nem blokkolt, nem szüneteltetett forduló kell. Nem minden begépelt üzenetből lesz tanulás. A modell kinyeréskor a két szöveget kapja, nem a teljes szálat, mellékletet vagy a válasz előtti bizonyítékokat.
5. FactExtractionService:58–67,90–171,186–222 a modell JSON-tömbjét az első és utolsó szögletes zárójel között értelmezi. Csak nem üres fact és train/fuel/health/life kategória jut tovább. Az owner a szakértő címkéje, az adat tulajdonosa created_by. A modellnek a felhasználó állítását vagy megerősítését kell tartósnak ítélnie, ki kell hagynia az alkalmi eseményt, kérdést, feltételezést és saját tanácsát. Nincs idézetbiztos alanyellenőrzés, általános fontossági osztályozó, kötelező hitelességi pont vagy külön „kifejezetten kérte” bit.
6. Üzenetzár után a meglévő és függő szövegek összevetése trim, kisbetű és szóközsűrítés alapján történik. Egyező kész tény növeli a reinforcement_count értéket és a last_reinforced_at időt, összefésült vagy felülírt elemnél utódot követhet. Más ismétlődést átugrik. A vétó normalizált első 500 karakter, így az átfogalmazást nem biztos, hogy felismeri. Ismert nevet tartalmazó saját jelölt kieshet. Legfeljebb három új learned_fact íródik source=chat és derived_from_message_id mezővel. Nincs saját tényenkénti vektorgenerálás ezen az úton.
7. FactCandidateService:54–100,123–174 elfogad, pontosított szöveget vesz át, halaszt vagy elutasít. A nem összevonási elutasítás szövegvétót is ad. Elfogadáskor bekerül a knowledge_fact, a jelölt hivatkozza, majd KnowledgeFactPromotedEvent következik. A kézi létrehozás és PATCH külön út (KnowledgeFactService:128–178). A saját kommunikációs profil nem frissül ettől azonnal. Proaktív kérdésre adott válasz is írhat tényt (QuestionAnswerService:48–76), a minta megerősítése és az AboutMeService:49–78 szintén külön forrás.
8. PersonFactExtractionService:73–140 csak ismert személyekkel fut, név vagy alias ékezetmentes egyedi egyezése kell. PersonFactService:56–126 megengedett fajta, legfeljebb 300 karakter, személyenként 3, forrásonként 15, low/medium/high, tartalék medium. Az inaktív azonos szöveg is vétó. A relationship_state új értéke inaktiválja a régi aktívat. Azonnal ment, később visszavonható. A sensitivity proaktív kizárása nem általános érzékenységi besorolás. Az említés külön rekord. Az új emberek és életesemények jelöltútja más, mint az ismert személyek tényei.
9. MemoryEmbeddingWriter:99–134 az asszisztens sorához időben legutolsó megelőző user sort olvas. Az előtagok „Felhasználó” és „Mezo”. Nincs garantált közvetlen kérdés–válasz idegen kulcs. A blokkolás és szünet újra ellenőrzött. Az örökölt memory_embedding első darabja után a teljes szöveg eseménybe kerül. Friss, egyező vektor újrahasznosítható. Régi sorból nem veszi át vakon a vektort (380–407).
10. MemoryProjectionListener:20 commit után, a továbbító szálon, MemoryProjectionWriter:51–148 új tranzakcióban zárol, feldarabol, SHA-256 lenyomatot képez, ellenőrzi a generációt, menti a keresőszöveget és a vektort. MemoryChunkText legfeljebb 2000 Java karaktert vesz, ügyel a szurrogátumpárra és lehetőleg szóhatárra. A további darabok új embeddinget kérhetnek. A régi felesleges részek suppressed állapotúak, a vektor logikailag törölt. A normál publikálásnál topics és people üres, salience 0,5. Ezek a mezők önmagukban nem bizonyítanak automatikus címkézést.
11. Napló, hála, döntés, esti reflexió, mozgás- és check-in jegyzet, napi/heti/havi kivonat ugyancsak bekerülhet (MemoryEmbeddingWriter:166–306, MemorySourceRepairQuery). A karakterválasz külön forrás (CharacterReplyMemorySource). A HealthKit és naptár adatai domainrétegen át a BoopDayContext bemenetei. Importált levél, recept, termékoldal és pénzügyi hír saját feldolgozást kap, nem látszik minden külső dokumentum automatikus indexelése a közös chatben.

## 5. Adatmodell

Az alábbi ábra a logikai olvasási és forráskapcsolatokat is mutatja. A „logikai” vagy „forrás” felirat polimorf vagy alkalmazásszintű kapcsolatot is jelölhet. A tényleges idegen kulcsokat a végén lévő DDL és a teljes leltár adja. Az app_user felhasználó, a knowledge_fact.owner területi címke. Nincs általános projekttulajdonos.

~~~mermaid
erDiagram
  APP_USER ||--o{ AI_CONVERSATION : owns
  AI_CONVERSATION ||--o{ AI_MESSAGE : contains
  APP_USER ||--o| COMPANION_PREFERENCES : settings
  AI_MESSAGE o|--o{ LEARNED_FACT : source
  LEARNED_FACT }o--o| KNOWLEDGE_FACT : promotion
  KNOWLEDGE_FACT }o--o| KNOWLEDGE_FACT : superseded_by
  APP_USER ||--o{ MEMORY_FORGET_VETO : veto
  PERSON ||--o{ PERSON_FACT : subject
  AI_MESSAGE o|--o{ PERSON_FACT : logical_source
  AI_MESSAGE o|--o{ MEMORY_ITEM : chat_source
  DAILY_SUMMARY o|--o{ MEMORY_ITEM : daily_source
  PERIOD_SUMMARY o|--o{ MEMORY_ITEM : period_source
  APP_USER ||--o{ MEMORY_EMBEDDING : legacy
  APP_USER ||--o{ MEMORY_ITEM : owns
  MEMORY_ITEM ||--o{ MEMORY_VECTOR : generations
  APP_USER ||--o{ MEMORY_RETRIEVAL_RUN : searches
  MEMORY_RETRIEVAL_RUN ||--o{ MEMORY_RETRIEVAL_RESULT : ranks
  MEMORY_ITEM o|--o{ MEMORY_RETRIEVAL_RESULT : candidate
  MEMORY_RETRIEVAL_RESULT ||--o{ MEMORY_RETRIEVAL_FEEDBACK : reaction
  KNOWLEDGE_NODE ||--o{ KNOWLEDGE_EDGE : origin
  KNOWLEDGE_NODE ||--o{ KNOWLEDGE_EDGE : destination
  PATTERN }o--o| KNOWLEDGE_FACT : promoted
  CHARACTER_DIMENSION ||--o{ CHARACTER_CLAIM : includes
  CHARACTER_CLAIM ||--o{ CHARACTER_CLAIM_REVISION : revisions
~~~

| Reprezentáció | Határ és forrás |
|---|---|
| Nyers üzenet, forrásüzenet, összefoglaló | ai_message tartalom és JSONB borítékok. learned_fact visszamutathat a user sorra, chat_turn az assistant sorra. daily_summary és period_summary időszakot tömörít. Automatikus szálösszegzést nem találtam. |
| Atomi állítás, attribútum, preferencia, cél | knowledge_fact szöveges mondat kategóriával, a normalizált mérés, profil, preferencia és cél külön táblákban él. A mondat atomi jellege promptkérés, nem adatbázis-kényszer. |
| Entitások és kapcsolatok | Személy, alias, említés, személytény és gráf. A forrásfajta és azonosító több táblára mutathat. A gráf külön vetület, nem minden állítás strukturált alany–állítmány–tárgy hármas. |
| Idő és történet | created_at, occurred_on, megfigyelési idő, valid_from/to, superseded_by, conflicts_with és karakter-revízió tárolható. Utóbbi kettő jelenléte nem jelent minden módosításra kiterjedő verziózást vagy konfliktusfelismerést. |
| Bizonyosság, fontosság, érzelem | person_fact confidence, character_claim confidence és történet, pattern r/n/p és hipotézis, text_signal hangulat/energia/stressz. memory_item salience és ténymegerősítés külön fogalom. Nincs egységes érzelmi jelentőség vagy valószínűség. |
| Eredet és érzékenység | Forráscímke, JSONB provenance, evidence, promoted_fact_id és döntés részben elkülöníti a kézit, felismertet és megerősítettet. Karakter sensitive és személy sensitivity létezik. Nem általános adatvédelmi címke minden másolaton. |
| Használat és megőrzés | Futás, jelölt-rangsor, szövegmásolat, kiválasztás, visszajelzés és válaszhoz csatolt emlék külön rekord. A megjelenítés, a modellnek átadás és az oksági felhasználás három külön állítás. |

Az ORM általános logikai törlést használ ott, ahol az entitáson SQLDelete és SQLRestriction van, például AiConversationEntity:23, KnowledgeFactEntity:31, MemoryVectorEntity:32. A fizikai törlés ON DELETE szabálya ilyenkor nem fut le. A darab egyedisége tulajdonos + forrásfajta + forrásazonosító + chunk_index. A vektoré memory_item_id + embedding_version, az összetett tulajdonosi FK az idegen fiókkal összekötést is korlátozza. A két vektortár, a szöveges blokk, a nyers adat és a napló egymástól külön frissül. Az aktuális állapot forrása bizonyos esetekben a domainadat, máskor az elfogadott mondat vagy a karakterállítás. Ezek között nincs minden réteget rendező közös szabály.

## 6. Felidézés és rangsor

~~~mermaid
sequenceDiagram
  participant C as ChatService
  participant R as ChatMemoryContextAdapter
  participant Q as MemoryContextService
  participant L as Modellek
  participant D as PostgreSQL
  participant T as ConversationTurnService
  C->>D: Saját szál, előzmény, személyek, élő tanulások
  C->>R: Nyers kérdés, történet, nap, fiók, szál
  R->>Q: NEW és CHAT_AMBIENT
  Q->>Q: Szövegszabályok és ISO dátumok
  opt Rövid folytatás használható előzménnyel
    Q->>L: Átírás rövid előzményből
  end
  alt Nincs szükség keresésre
    Q->>D: NONE audit
  else Keresés szükséges
    Q->>L: Egy lekérdezésvektor
    par Dense
      Q->>D: Kész generáció és élő forrás
    and Lexical
      Q->>D: FTS és trigram
    and Graph
      Q->>D: Magok, majd élek
    end
    Q->>Q: Küszöb, rangfúzió, kvóta, duplikáció és keret
    Q->>D: Külön tranzakcióban futás és rangsor
  end
  alt NEW hibája vagy teljes keresőhiba
    R->>D: Régi ANN és gráf, ha elérhető
  else Siker vagy részleges siker
    Q-->>R: Kiválasztott tételek, azonosítók és blokk
  end
  R-->>C: Háttér vagy üres eredmény
  C->>D: Tények, karakter, napi és személyes adatok
  C->>T: Stabil és változó részek
  loop Előkészítés a körkeretig
    T->>L: Terv
    opt Személyes keresés
      T->>R: Önálló lekérdezés, ugyanaz a szál
    end
    opt Egyéb olvasás
      T->>D: Validált, tulajdonosi eszközök
    end
  end
  T-->>C: Kontextus és műveleti kivonat
  C->>L: Válaszkérés
~~~

Az ábra a NEW alaputat mutatja. A tartalék ANN is kérhet külön vektort. A fő chatolvasás és az ismételt eszközhívás külön keresési futás.

**Szándék és idő.** MemoryQueryAnalyzer:21–82 zárt magyar köszönés- és udvariassági készletet hagy ki. Nem üres történet, 160 karakternél rövidebb kérdés és hivatkozó szó vagy kezdő kötőszó kell a CONTEXT_DEPENDENT módhoz. Az „az” is jel, ami rendes névelőt is talál. Az érvényes ISO-dátumok minimuma és maximuma az időkeret. Relatív dátumfeloldás itt nincs. MemoryQueryPreparer:21–78 a hat utolsó használható üzenet első 500 karakterével kér átírást. Az átírt szöveget mind a dense, mind a lexical ág megkapja (LexicalMemoryRetriever:27–29), a gráf és az opcionális tényág a nyerset. Üres, hibás vagy 500-nál hosszabb átírás helyett az eredeti marad. Ez nem foglalja össze a teljes korábbi szándékot.

**Keresők.** Y:1284–1451, MemoryContextService:152–212,292–407. A szövegvektor a párhuzamosítás előtt készül. A 6000 ms-os várakozás független a keresőnkénti 2000 ms sorban állási és 200 ms végrehajtási kerettől. A hiányzó vektor a dense ág hibája. Részleges eredménynél figyelmeztetésnek is marad hely. Sikertelen NEW vagy minden megkérdezett kereső hibája esetén az adapter OLD útra válthat, ennek hibáját a ChatService:786–795 üres háttérként kezelheti. A nulla találat önmagában nem hiba. A fogyasztói blokk üresre eshet vissza, a SimilarDaysRecall:63–76 teljes hibánál kivételt kér.

| Ág | Feltétel és sorrend |
|---|---|
| DenseMemoryQuery:31–60, DenseMemoryRetriever:35–54 | Vektor és elem tulajdonosa, aktív, nem törölt, ready, azonos verzió, egyező tartalomhash, érvényességi intervallum, nap legfeljebb asOf, forrásláthatóság és külön chatnél az aktuális szál kizárása. pgvector koszinusztávolság növekvően, nap csökkenően, ID. clamp(1 − távolság, 0, 1). Chatben legfeljebb 60, utána legalább 0,55. |
| LexicalMemoryQuery:29–63,79–109 | Ugyanazon elem- és forrásszűrők, nem kell kész vektor. Kisbetűs ékezetmentes szöveg, simple FTS és trigram. Indexelőszűrés tartalmi szavak OR kapcsolatával vagy PostgreSQL word-similarity operátorral. ts_rank_cd + 0,25 × max(similarity, word_similarity). Csak pozitív pont, pont és dátum csökken, majd ID, legfeljebb 60. A trigram-operátor küszöbe az adatbázistól függ. |
| MemoryKeywordQuery | Legfeljebb 8 szó VAGY legfeljebb 200 karakter esetén websearch_to_tsquery. Ha mindkettőt meghaladja, legfeljebb 8 gyakori, legalább három karakteres, nem csak szám és nem stopszó, első előfordulás dönt holtversenyben. OR-alapú to_tsquery. Az előszűrés rövid kérdéshez is használ kulcsszavakat. |
| GraphTraversalService:82–120, GraphTraversalQuery:68–116, GraphMemoryRetriever:44–55 | Legalább 3 karakteres egyedi tartalmi tokenek szókezdő egyezése. Cím előzi a csak kivonatos találatot, majd találatszám, létrehozás és ID. Legfeljebb 8 aktív mag, kétirányú ciklusvédett rekurzív SQL, 2 ugrás. Élenként legrövidebb út, súly csökken, ugrás és ID nő, legfeljebb 8 él. A conflicts él jelölést ad. Nincs közvetlen dátum az él jelöltjén. |
| FactMemoryRetriever:38–52, KnowledgeFactRetrievalQuery:29–67 | CHAT_AMBIENT alatt ki van hagyva. Más, nem típusra szűkített kérésben a felhasználó engedélyezett, nem felülírt, asOf szerint érvényes tényeit rangsorolja ugyanilyen szövegponttal. Kitűzött vagy pozitív találat, kitűzés, pont, megerősítés, ID. Konfliktuskapcsolatot külön keres. |
| Stabil tények, KnowledgeFactService:229–277 | A kereséstől független, teljes engedélyezett lista, megerősítések, mérhető idézési hetek, majd legújabb létrehozás szerint. Az első 200 marad, csonkoláskor figyelmeztet. Nem szűr itt valid_to szerint, nem különbözteti meg a modell és ember eredetét a sorban. |
| PeopleRecall:43–81 | A jelenlegi kérdés alapján legfeljebb öt aktív személy, a megjelölt emlékekben legfeljebb három tény személyenként, 1,0 jelölőpont. Ez nem összevethető a fúziós ponttal. |

**Pontszám.** MemoryCandidateFusion:30–129 azonos jelölttípus és stabil ID szerint egyesít. Minden ágon 1-től számozott rang és 1,0 súly. A nyers koszinusz vagy szövegpont a saját ág rendezésére szolgál. Az összeg:

~~~text
Σ 1/(60 + rang)
+ 0,005 ha pinned
+ 0,004 × forrásfaktor
+ 0,004 ha a megadott dátumintervallumba esik
+ clamp((salience − 0,5) × 0,004, −0,002, 0,002)
+ 0,003 × max(0, 1 − kor_napban/365)
~~~

Hiányzó vagy jövőbeli időnél a frissességi tag nulla. Forrásfaktor tény 1, napló/döntés/hála/napi/heti/havi kivonat 0,75, él 0,60, egyéb 0,50. Azonos végpontnál újabb dátum, majd stabil ID. Nincs külön modellbizonyossági szorzó. Például egyetlen ág első és tizedik helye között 1/61 − 1/70 ≈ 0,00211 a különbség. Azonos forrásnál a maximális 0,003 frissességi előny ezt felülírhatja. Ez számtani példa.

**Kiválasztás.** MemoryContextSelector:44–187 egész sorokat fogad el a fejléc költségével, becslése 3 karakter/token. Az első menetben a 12 000 becsült tokenből 40% korábbi chat, 25% napi, 20% egyéb saját, 15% időszaki. A második kitölti a maradékot, majd visszaáll a rangsor. Egy múltbeli beszélgetésből maximum három darab juthat be. Azonos tokenhalmaz vagy legalább 0,80 Jaccard-egyezés kieshet. A konfliktus külön út, az explicit pár csak együtt férhet be. Az old címke 365 nap felett jár, a summary és conflict címke nem dönt a helyességről. A MemoryContextRenderer:67 forrástípust és elérhető azonosítókat ír a sor végére. A konfigurált 600 karakteres itemMaxChars mezőre nem találtam aktív olvasást ezen az úton.

**Újrarangsorolás.** LlmMemoryReranker:65–144 megvan, de Y:1363 kikapcsolja. Bekapcsolva mély vagy arra kijelölt fogyasztó, konfliktus, 0,002 alatti első két pontkülönbség vagy eltérő dense/lexical első hely indokolhatja. Legfeljebb 20 jelölt, 600 karakter, 200 ms, csak meglévő azonosítók átrendezése, hiba esetén eredeti sorrend, utána újbóli kiválasztás.

**Többi felhasználás.** Y:1376–1450 és MemoryPlatformProperties:93. A számok ágonkénti jelöltkorlát / becsült tokenkeret. Reflexió 30/800, 90 nap, a kiválasztás előtt a dátum nélküli és ablakon kívüli elemek is kiesnek. Reggeli 20/600, heti emlékirat 30/1200, jóslat 30/800, hasonló nap 30/600 (csak daily_summary, 0,25, külön hívói limit), karakterbizonyíték 30/1200, kinyerés 10/300, személyes kontextus 15/400. Utóbbihoz nem látszik aktív hívó. A két chat-ténykinyerő nem használja az EXTRACTION keresési csatornát. PersonExtractionService és LifeEventExtractionService használhatja. ProfileAssembler és QuarterlyReviewService a karakterbizonyíték útját használja. A többfogyasztós blokk üres előzménnyel és szálkizárás nélkül indul.

**Régi út és külön keresőfelület.** PromptMemoryAssembler:123–253 és Y:1451–1495 egy vektor után öt csoportot kér, csoportonként 20 jelölttel. Csak mánál régebbi elem, a napinál 30 napos határ, a chatben azonos szál kizárva. A hasonlóságot exp(−kor/napállandó) szorozza. A darabszám/küszöb/napállandó napi 2/0,55/90, időszaki 2/0,55/180, napló 2/0,60/90, chat 1/0,55/90, más 1/0,55/90. Fajta és hivatkozás szerinti deduplikáció, 300 karakteres részlet, 1200 becsült token, külön gráfblokk. A ChatSearchService:42–135 az iPhone keresőjéhez 20 szöveg- és 5 címtalálatot, majd 16 chat_turn jelöltből legfeljebb 8 jelentésalapú találatot ad 0,70 maximális távolsággal, az üzenetduplumokat kihagyva. Hiba esetén a szókeresés marad. Ez nem a válasz előtti rangsor.

## 7. Tudásépítés és történeti mélység

**Összefoglalás.** DailySummaryService:107–136 átugorja a szünettel érintett napot, kész kivonatot visszaad, üres napból nem gyárt történetet. A naplózási területekből kóddal előállított kivonat után a modell 3–5 mondatot ír. PeriodSummaryService:51–129 napokból heti, hetekből havi, 4–6 mondatos narratívát készít. A források megmaradnak. Ez nem automatikus beszélgetéstömörítés. A korábbi nap utólagos javításából nem következik az egész összefoglalási lánc újraépítése.

**Tények.** FactMergeService:76–137 kihagyja az eldöntetlen összevonások tagjait, kategóriánként legfeljebb 120 aktív mondatot küld. FactMergeJudge:74–153 ellenőrzi a választ, csak két vagy három, egyedi és tartományban lévő indexet enged. A FactMergePlanner:25–40,54–75,102–140 az azonos csoportot automatikusan egyesítheti. A kitűzött elem védett, legfeljebb egy minta maradhat fenn, egyébként az erősebb és régebbi élvez előnyt. Az átfedést kifejező combine javaslatot az ember bírálja el. Azonos körben a tagok nem ismétlődhetnek. A ledger megakadályoz bizonyos ismétléseket. A vesztes elnémul, utódot kap, a megerősítések és egyes jelölthivatkozások átkerülnek (FactMergeService:145–228). Külön adagok és külön kategóriák között ez nem teljes szemantikus összehasonlítás. Az automatikus döntés nem egyenértékű a konfliktus eldöntésével.

**Hálózat és viselkedés.** GraphPromotionListener:38–132 eseményekből frissíti a személy-, cél-, életcél-, minta- és preferenciacsomópontokat. GraphPromotionService újraolvassa az állapotot. Az éleknek súlya, típusa és bizonyítéka lehet, a GraphEdgeStructurer modelljavaslatot is értelmez. A gráf kapcsolt, de nem teljes, kötelezően kanonikus entitásnyilvántartás. A PatternDetectionService:95–154, PatternGate:54 és PearsonCorrelation metrikapárokat dátum és eltolás szerint illeszt. Alapablak 60 nap, minimum 8 illesztett nap, bináris csoportonként 3, konstans sor kizárt. A tárolt r/n/p együttjárást ír le. Az elvetett minta védett, a megerősített bizonyítéka külön történetbe kerülhet.

A ReflectionJob:60–67 sorrendje a szöveges jelek pótlása, tegnapi chat, hipotézisértékelés, hatáskapcsolatok újraszámolása és javaslat. A ChatDaySignalService:46–53 csak felhasználói, nem blokkolt szöveget keres, szünetes napot kihagy. Y:1233–1283 és 1540–1568 külön javaslati, kritikai és újraértékelési szabályokat tartalmaz. Az éjszakai plafon két új hipotézis. HypothesisEvaluationService:167–203 és HypothesisLifecycle:56–114 a 0,30 abszolút r és 0,15 p feltételeket, sorozatot és emberi jelet kombinálja. A figyelt sorhoz három találat és legalább egy pozitív válasz kell a gépi megerősítéshez. Három kihagyás vagy két negatív válasz cáfolhat, 30 napnál hosszabb adathiány nyugalmi állapothoz vezethet. Felhasználó által lezárt állapotot az átmenet nem ír felül. A bizalmi képlet 0,5 statisztikai, 0,3 felhasználói és 0,2 sorozatkomponenst használ, nem kalibrált igazságvalószínűség.

## 8. Idő, korrekció és ellentmondások

| Helyzet | Felismerés és jelen | Történet, profil, elavult találat | Bizonytalanság és visszakérdezés |
|---|---|---|---|
| A. Januárban fejlesztő, júniusban vezető | Új állítás lehet, a két munkakör együtt is lehetséges. Nincs automatikus foglalkozási állapotgép. | Két epizód és két tény is maradhat. Kézi szerkesztés cseréli a szöveget, a régi epizód nem kap automatikusan záródátumot. | A válaszoló következtethet a dátumokból, nincs kötelező tisztázás. |
| B. Régi és új preferencia | Közvetlenül mentett stíluskérés előnyt élvez a tanult szöveggel szemben. Két szabad állításnál ez nem általános. | PUT az aktuális beállítást cseréli, a régi tény vagy kivonat maradhat. | A tények megerősítési száma nem bizonyosság. |
| C. Ideiglenes körülmény | A kinyerőnek kerülnie kell az egyszeri állítást. | Dátumos epizód lehet belőle, téves jelölt jóváhagyás után tartóssá válhat. A karakterállításnál lehetséges dátumkorlát. | Az átmenetiség modellértelmezés, nincs általános lejárati kérdés. |
| D. Kifejezett javítás | A Tudástárban PATCH, refine, némítás vagy törlés van. A chatbeli helyesbítésből új jelölt is lehet. | A PATCH nem őrzi automatikusan a korábbi mondat változatait. A karakter külön revíziós rendszere és a mintaváltozás célzott kivétel. | A régi összegzések és elmentett válaszok nem írják át magukat. |
| E. Eltérő helyzetekben két igaz tény | Szövegben, kapcsolatokban és részben időszakban kifejezhető. | Nincs általános projekt- vagy feltételpár szerinti prioritás. A páros konfliktus csak létező hivatkozással és elegendő kerettel működik. | A bizonytalanság közlése hangutasítás, a kérdésfeltevés nincs kikényszerítve. |

A bizonyíték az A–E esetekhez FactExtractionService:58–67, KnowledgeFactService:144–178,257–277, PersonalContextAssembler:42–48, ClaimLifecycle:190–322 és MemoryContextSelector:98–150. A KnowledgeFactEntity:101–115 tárolhat érvényességet, kitűzést és konfliktust, de a vizsgált normál chat- és kézi írók nem állítják automatikusan ezeket. A KnowledgeRecheckService:146–154 csak megerősített, saját reflexiós, tesztterv nélküli, már előléptetett, nem változásjelölt mintát választ. A holds/drift/unknown ítéletből új javaslat készülhet. Elfogadáskor a PatternService:198–208 némítja és utódhoz köti az eredetit. A KnowledgeFactEntity:154–167 visszaengedéskor bontja a kapcsolatot. A PersonFactService:107 kivételesen automatikusan leváltja a kapcsolati állapotot. Egyetlen szabály sem általánosítható az egész rendszerre.

## 9. Személyre szabás

- **Közvetlen adatok.** PersonalBaselineContext:30–58 névhez kapcsolt biometrikus adatok, legutóbbi testsúly, aktív cél. PersonalContextAssembler:31–76 a saját bemutatkozást és instrukciókat JSON-szövegként idézi, a tanult profilt engedély szerint adja hozzá, a hangnem lehet alap, támogató, tényszerű, adatközpontú vagy szigorú. Ezek szándékosan a témától függetlenül érkezhetnek.
- **Tanult stílus.** FeedbackLearningJob és ProfileAssembler:155–212,324 a visszajelzési összesítéseket, legfeljebb tíz értékelt döntést, tizenkét releváns gráfcsomópontot és kiegészítő emlékeket használja. Üres jelhalmaznál kimarad. A szöveg aktív profilcsomópontból legfeljebb 400 becsült token. Saját tiltása nem kapcsolja ki a többi emléktípust.
- **Karakter.** ClaimLifecycle támogatja a befogadást, bizonyosságváltozást, visszavonást, revíziót és áthelyezést. CharacterPromptAssembler:95–110,229–253 csak alkalmazható aktív állítást választ legalább 0,45 bizonyossággal, dimenziónként legfeljebb hármat, confidence × exp(−kor/60 nap) szerint. Érettség legalább 30 esetén jöhet a portrérészlet. Az egész blokk 1800 karakter, egész dimenzió is kimaradhat. Ez következtetés, nem felhasználói tanúsítvány.
- **Tudástár-portré.** KnowledgePortraitService:44–109 és PortraitRefreshRule:22–36 legalább 3, legfeljebb 40 tény és aktív személyek alapján, olvasáskor, ujjlenyomat és kivonat alapján újít. Szerkesztés vagy eltávolítás hamarabb, új tartalom hozzáadásánál 24 órás küszöb. Generálási hibánál régi portrét is visszaadhat. A ChatService stabil blokkjában nem ezt a portrét használja.
- **Napi állapot és érdeklődés.** ChatService:693–701 és BoopDayContext:100–117,274–317 naptár, alvás, mérések, bejelentkezés, terhelés, étkezés, cél és szándék. Szokások, edzés, korábbi döntések és ismerősök célzott eszközből is érkezhetnek. Szaktudás és visszatérő érdeklődés szövegben, mintában vagy állításban reprezentálható. Nem találtam szakértelemre vagy projektre külön, szálak között kezelt modellt. Nem kapcsolódó korábbi szálból is előkerülhet tartalom, ha a kérés, név, gráf, állandó tény vagy egy háttérfogyasztó kiválasztja.

## 10. Kontextus és műveletek

ChatService:675–681,733–759,813–851 és SpringAiCompanionLlm:470–501 alapján így épül fel a végső beszélgetési kérés.

1. Rendszerhang a ConversationTurnService.VOICE vagy VOICE_WITH_CARDS alapján. A Boop csatorna a megszólítást cseréli. Ezt követi a stabil ténylista és a feltételes karakter. A régi ChatService.SYSTEM_PROMPT nincs ezen az alapúton.
2. Előzmény hiányában a változó rendszerüzenet, majd a felhasználó. Előzménnyel a stabil rész után a korábbi user/assistant sorok, a jelenlegi kérés és csak ezután a változó rendszerüzenet jön. A dokumentum-előtag és a kép a végső kérésbe kerülhet, a tervezés TurnImages.NONE alatt történik. A tényleges hálózati szerializálást nem rögzítettem.
3. A változó rész belső sorrendje dátum és korlátozott történetre vonatkozó jelzés, opcionális heti horgony, Boop napi és friss háttér, személyes blokk, kártyák, keresett emlékek és gráf, említett személyek, élő tanulások, felejtés, szünet, végül eszközeredmények és szükség esetén hiányjelzés. ChatMemoryBlocks:29–64 legfeljebb 8 sort mutat, soronként 160 karakteres szövegrészlettel. Az ugyanabból a szálból származó javaslatot a TurnMemoryService jelenítheti meg. A személyes hang és a kérdés nyelve eltérhet a szerver konfigurált nyelvétől.
4. ChatService:1199–1224 és ConversationHistory:23–78 a legutóbbi 80 üzenetsort kéri, napi Boop esetén csak a helyi mai sortartományt hagyja meg. A témaszál sem korlátlan. A legújabbtól indulva soronként 12 000, összesen 100 000 karaktert tart meg, majd időrendbe fordít. Üres tartalom kimaradhat. A régi eszközválasz történeti jelzést kap. A get_conversation_history 20-as oldalakkal és szövegeltolással visszatérhet egy korábbi részhez. Kikapcsolt conversation ágon a régi ablak 20 üzenet.
5. TurnPlanner:127–189 a katalógussal és stabil kontextussal kér JSON-tervet. A PlannerContext emlékenként 400 karakterre rövidít a hivatkozás megőrzésével. A ConversationTurnService:133–213 olvasási köreinek maximuma 5, FAST esetén 2. A végső leállást ellenőrző tervezés miatt akár 6, illetve 3 terv is lehet, hibás válaszonként még egy javítással. Érvényes első tervnél a PastRecall minta kikényszerítheti a search_personal_memory műveletet, sikertelen tervnél nem. Ugyanazt az eszköz és argumentum párost nem futtatja kétszer, a háttérkeresést ez nem számolja bele.
6. PlanValidator és PlanExecutor:83–145 a katalógus callbackjeit használja, szerveroldali fiókkal, négy párhuzamos hellyel és 15 s lépéskerettel, javaslatot tartalmazó tervnél 45 s. Legfeljebb 15 hívás és 10 referencia. A read_personal_records katalógushoz kötött, UUID, szülő, dátum és lekérdezéshossz ellenőrzéssel, 5 soros oldal és 400 karakteres lekérdezés. A kártyajavaslat nem a domainművelet végrehajtása. A felhasználó elfogadása külön út.
7. ToolOutcomeDigest a legutóbbi eredményekkel kezd, egyenként 8000, összesen 40 000 karakter alatt, levágás és kihagyás jelzésével. A CompanionAdvisorChain:86–129 klinikai és nem igazolt műveleti állításokat ellenőriz, legfeljebb egy javító választ kér. Nem általános tényellenőrző. A visszaadott végleges szöveg ezért eltérhet a korábbi SSE részletektől.

A keresés kihagyása nem üríti a stabil és napi részeket. A 36 000 karakteres emlékbecslés, 100 000 előzmény és 40 000 eszközeredmény együtt 176 000 karakteres részkeret. Erre jönnek a tények, a profil, a napi blokk, az aktuális kérés és a szabályok. Ez nem mért hossz vagy garantált felső határ. Nincs egységes, szolgáltatói tokenizerrel kikényszerített teljes büdzsé vagy az összes blokkot átfogó duplikációszűrés. Az ismétlés, elavult részlet és középen elvesző bizonyíték kockázat, nem mért modellhiba. A [promptleltár](MEMORY_PROMPT_INVENTORY.md) pontos bemeneteket és hívásonkénti határokat ad.

## 11. Modell- és infrastruktúraleltár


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

## 12. Háttérmunka és helyreállítás

A teljes ütemezés és az annotált események listája a leltárban van. Budapest az időbeli alap a telepítésben. Y:37–44 négy időzítőszálat konfigurál. Ez különbözik a lekérdező és az LLM-napló végrehajtójától. A UserFanOut:29–63 aktív és beléptetett fiókok listáját sorban járja be, műveletenkénti actor kontextust állít, hibánál továbblép. A forEachUserAllowed ezen felül csomagot vagy megvásárolt napot ellenőriz. Ezért egy beállított cron nem feltétlenül fut mindenkinél.

| Idő vagy esemény | Hatás, ismételhetőség, hibahatár |
|---|---|
| Üzenet commit és domainesemények | Külön aszinkron figyelők, hibát naplózhatnak. A tényírás előtt MessageExtractionGate a blokkolt sort zárolva olvassa. Ugyanazon tartalom újbóli kinyerése növelhet megerősítést. Az elveszett eseményre nem látszik teljes körű automatikus ismétlés vagy hibasor. |
| 02:20 DailySummaryJob | Hét nap tegnapig, meglévő nap újrafelhasználása, hiányzó fordulóvektorok és jegyzetek pótlása. NoteEmbeddingCatchUp:75–89 közös 200-as jegyzetkeret, külön javítási menet. A MemorySourceRepairQuery a darabokat összefűzve vizsgál forráseltérést és hiányzó generációt, a listázott forrásfajták árváit elrejti. Nem általános függőségi törlés. |
| Óránként :05 K:178–183 | MemoryReembeddingJob fiókonként legfeljebb 150. MemoryItemRepository:82–100 régi dátumtól, FOR UPDATE SKIP LOCKED, hiányzó, törölt, nem kész vagy eltérő hash. MemoryReembeddingService:39–102 pending → ready vagy failed, a következő futás ismét jelölheti. Nem ír új tényt vagy automatikus régi generációtörlést. |
| 02:40, 02:50, 03:10, 03:20, 03:40 | Minták, karaktermegfigyelés, 30 napos visszajelzési összesítés, gráfkarbantartás, reflexió. GraphMaintenanceService:56–135 él ×0,99, 0,05 alatt törlés, 30 napos jelöltkorlát, friss minták +0,05. Az ismételt súlycsökkentés nem idempotens. |
| Hétfő 03:30, hónap első napja 03:50 | ConsolidationJob heti és havi szint, 8 hét és 3 hónap pótlási beállításokkal. Az eredeti napokat és üzeneteket nem tömöríti helyben. |
| Hétfő 03:45 és 07:30 | ProfileAssemblerJob és FactMergeJob. Utóbbi jogosultsághoz kötött, a döntéseket külön tranzakciók, ismételt olvasás és tagkulcs védik. |
| Negyedév elején 04:00 és 09:20 | QuarterlyReviewJob, profil újraépítése, majd KnowledgeRecheckJob. Utóbbinál a meglévő drift kulcs kizárja az ismételt javaslatot. |
| További ciklusok | CharacterCouncilJob negyedórás indítása nem jelent negyedóránként új teljes profilt. A konferencia és portré külön feladat. A karakterválaszokhoz külön feldolgozás és helyreállítás létezik (CharacterReplyProcessing, CharacterReplyRecoveryJob). A kikapcsolt feed-job mellett a generátorok léte nem bizonyít napi kézbesítést. |
| 03:40, 03:50, 03:55 | LLM-tartalmak törlése, keresési futások fizikai törlése, majd eszközeredmények ürítése. A kiszolgáló többi adatára nincs ilyen általános határ. |

## 13. Hozzáférés, megőrzés és felejtés

SecurityConfig:49–58 a vizsgált személyes végpontokon JWT-t követel. AuthService:192 30 napos lejárat, CurrentUser:92–123 a subject, fiókállapot és tokensValidFrom ellenőrzése. A szerver állítja a személyazonosságot, a beszélgetést azonosító és tulajdonos szerint kéri (ConversationService:188). A vektorlekérdezések, a kiválasztott eredményre vonatkozó visszajelzés és a gráf szintén fiókot szűrnek. A nyers katalógusnak vannak megosztott kivételei. Az adminisztratív modellnapló-részleteket a requireOwner védi (LlmUsageController:38–55). Nem teszteltem több élő fiókkal, és a rendszer egészére nem állítok bizonyított elkülönítést.

| Művelet | Ami azonnal változik | Ami ettől még létezhet |
|---|---|---|
| Szöveges felejtés | ForgetIntent:40 és ChatForgetService:53–62 az előző user üzenetet blokkolja, eltávolítja a hozzá kötött említéseket, élő személytényt visszavon, jelöltet elutasít vagy tényt elfelejt. Maga a kiváltó sor is blokkolt és tárolhatja a visszavont szövegeket. | Az előzmény már F előtt be van töltve. Az eredeti kérdés, válasz és a szó szerinti keresés tovább élhet. Az idő szerint párosított turn a MemorySourceVisibilitySql, a régi ANN és a személyes rekordolvasás felől kizárt. |
| Minden tanulás adott szálból | ChatForgetService:75–86 a megadott, saját user triggerhez menti a listát és az összes user sort blokkolja. | Nem azonos az egész szál törlésével. A kliens és a szerver között F04 eltérés van. |
| Tény törlése vagy némítása | ForgetService:48–54,94–130 logikailag töröl, szövegvétót ír, eseményt küld, az összevonási ajánlatokat visszavonja, a korábbi tagokat némítva hagyja. A puszta némítás visszavonható. | A normál jelölt elutasítása a döntést menti, nem törli a mondatot. Az eredeti chat, más szövegezésű állítás, összegzés, karakter és régi portré külön életciklus. A PersonalRecordSource:32–33 és PersonalRecordQuery:63–103 nem szűri általánosan az include_in_prompt vagy user_decision értékét (F19). |
| Találat elrejtése | MemoryItemFeedbackService:42–79 ellenőrzi a run, result, owner és selected azonosságot. A suppress végleges, a forrás darabjait jelöli, a későbbi upsert tiszteletben tartja. | A vektor és eredeti szöveg ettől nem semmisül meg. A useful/irrelevant visszajelzésből nem látszik közvetlen súlymódosítás a fúzióban. A régi ANN külön táblából olvas. |
| Szál törlése | ConversationService:135–152 napi szálnál 409. Máskor kapcsolt feltöltések törlési útja, ai_conversation logikai törlés. A NEW forrásellenőrzés a törölt szálat kizárja. | Nincs automatikus összes tény- és üzenettörlés. A MemoryEmbeddingAnnQuery:62–95 a blokkolt fordulót szűri, a törölt beszélgetésre és az új suppressed jelzésre nem látszik azonos feltétel. Így a tartalék út kockázatos, konkrét visszaolvasást nem mértem. |
| Tanulási szünet | LearningPauseService:96–202 ma végéig, budapesti 07:00-ig vagy visszakapcsolásig. A szünetben módosított szöveges sorokat a 202612101700_mezo-rrjxe_learning_pause_taint.sql triggerek is jelölik. Teljes nap is kimaradhat a feldolgozásból. | Korábbi tudás használható, a beszélgetés és modellhívás tovább működik. Nincs igazolt nyomtalan ideiglenes szál. A fiókra kiterjedő adattörlést, teljes exportot és önálló, minden felhasználást lefedő beleegyezési folyamatot a vizsgált szerződésekben nem találtam. |

**Másolatok.** MemoryRetrievalAuditWriter:38–86 a nyers és átírt kérdést, eredménytartalmakat és pontbontást REQUIRES_NEW tranzakcióban írja. A fő válasz hibája után is maradhat nyom. MemoryRetrievalRetentionJob a 30 napnál régebbi futásokat az aktív fiókoknál fizikailag törli, a kapcsolt találat és reakció idegen kulcsa kaszkádol. A fiók inaktiválása miatt ez nem bizonyított globális felső határ. Y:825–841, LlmLogWriter:125–143 és LlmCallContext:87–91 szerint a rendszerprompt, előzmény, kérdés, válasz oszloponként legfeljebb 64 000 karakterig rögzíthető. A felsorolt pénzügyi és levélcímkék kivételek. A 90 napos törlés a tartalmi oszlopokra vonatkozik. A díjadatok tovább maradnak. A ProvenanceRetentionJob külön 90 nap után az ai_message.tool_outcomes mezőt üríti, nem a teljes üzenetet vagy minden idézett tartalmat.

A k8s/ingress.yaml TLS-t ír le. Az auditált táblákban a szöveg és JSONB a szerver számára olvasható, a tároló és a szolgáltatói másolatok titkosítását vagy lejáratát nem lehet ebből igazolni. A k8s/postgres/backup-cronjob.yaml:13,33–36 napi 03:30-as mentést és mtime +14 takarítást tartalmaz. A távoli másolatok és visszaállítás utáni törlések ismeretlenek. A külső modell kérdést, háttéradatokat és egyes útvonalakon ismert személyek nevét is megkapja. A forrásadatként jelölés, JSON-idézés és szerveres eszközvalidáció csökkenti a kockázatot, de nem bizonyítja, hogy a modell sosem követ egy korábban eltárolt utasítást.

## 14. iPhone és átláthatóság

RitmusEnvironment:427 köti be a ChatStore2 állapotot. ChatStore2:60–78,832–855 az aktuális szálat, a nem streamelő üzeneteket, szállistát és napot JSON-ban őrzi. Külön fotó- és fájlgyorsítótár, utóbbinál 100 MiB beállítás, és offline Outbox létezik. Az Outbox:394–403 RitmusFiles az iOS első feloldása után elérhető fájlvédelmet használ. A TudasStore:50–78 helyi ServerCache adatot mutathat frissítés előtt vagy hiba esetén. Nem bizonyított a törlés azonnali továbbterjedése minden eszközre.

A ChatAnswerView:220 és ChatAPI:204–237 mutatja a tanulást, javaslatot, visszavonást és hasznossági reakciót. A ChatStore2:752–762 egymás után 2, 3 és 5 másodpercet vár, vagyis körülbelül 2, 5 és 10 másodpercnél kérdez, az első nem üres eredménynél leáll. A későbbi második tanulási ág lemaradhat. AnswerAttribution:90–219 nem FAST válasznál utólag kér becslést, ismét beolvashat akár 200 tényt, legfeljebb húsz emléket és tizenkét tényt jelölhet. A CouncilAttribution külön legfeljebb húsz állítást ajánlhat fel. A felület így képes forrásokat és lépéseket megmutatni, de nem bizonyítja, hogy mi okozta a válasz egyes mondatait.

A Tudástár tényszerkesztést, megerősítést, felejtést, bizonyítékot, használatot, portrét, jelöltdöntést, személytények kezelését és tanulási szünetet kapcsol össze (TudasClient:12–96, TudasPause). A heti felület gráfjelölteket is olvas. A ChatSettingsSheet:41–68 személyiséget, lépéseket, folytatási javaslatot és adatforrás-tájékoztatást mutat. A ChatAPI átviszi az aboutMe, customInstructions és useLearnedProfile mezőket, de nem találtam hozzájuk ugyanezen a képernyőn szerkesztőt. A teljes memória-áttekintéshez, teljes gráfhoz, felejtési előnézethez, közvetlen ténylétrehozáshoz és személyes promptnézethez sem igazoltam aktív Swift-hívást. A generált szerződés önmagában nem UI.

**F04 végigkövetése.** ChatDrawer:114–118 → BoopTabView:205 → ChatStore2:806–817 → ChatAPI:183–184 → PlanTransport:39. A true ág először POST-ot küld törzs nélkül. Az API:683–698,2247–2251 kötelező törzset és UUID-t vár, a CompanionController:286–289 ezt továbbítja. A várható hibát a kliens elkapja és false értékkel kilép még a DELETE előtt. A csak törlés gomb nem hívja ezt a POST-ot. Sem a státuszkódot, sem az élő felhasználói hatást nem mértem.

## 15. Szintetikus ellenőrzés

Négy osztályt és a közvetlen szabályokat újrafordítottam JDK 21 alatt elkülönített, ideiglenes auditkönyvtárba, meglévő JUnit Platform 6, AssertJ, Spring-annotáció és helyi CompanionLlm.Turn/Role osztályok mellett. Nem indult alkalmazás, SQL vagy szolgáltatói hívás. A tesztindító és fordítási kimenet nem maradt a fában. Az eredeti és a frissített állapotban is 82/82 sikeres. A második futás 245 ms a JUnit jelentése szerint, nem chatkésés.

Az alábbi bemeneteket a ForgetIntent.matches, PastRecall.asksAboutPast és MemoryQueryAnalyzer.analyze kapta. Az utolsó két oszlop üres, illetve egy USER „Próba” előzményű futás. A külön kontroll „Felejtsd el a szakmámat.” eredménye false, false, SELF_CONTAINED mindkét történettel. A szöveges szabályok és az elemző valóban lefutottak. S01–S12 teljes folyamatának státusza **UNVERIFIED**. A második táblázatban minden írás, rang és végső háttér kódból levezetett lehetőség, nem megfigyelt adatbázis-változás.

ID | Bemenet | Felejtés | Múlt | Üres | Egy sor
--- | --- | --- | --- | --- | ---
S01 | És vele? | False | False | SELF_CONTAINED | CONTEXT_DEPENDENT
S02 | Mostantól röviden válaszolj. | False | False | SELF_CONTAINED | SELF_CONTAINED
S03 | Ma vendég vagyok. | False | False | SELF_CONTAINED | SELF_CONTAINED
S04 | Jegyezd meg, hogy szeretek festeni. | False | False | SELF_CONTAINED | SELF_CONTAINED
S05 | Felejtsd el mindent! | True | False | SELF_CONTAINED | SELF_CONTAINED
S06 | Már vezető vagyok. | False | False | SELF_CONTAINED | SELF_CONTAINED
S07 | Az Alfa projekt. | False | False | SELF_CONTAINED | CONTEXT_DEPENDENT
S08 | Mit beszéltünk a tervről? | False | True | SELF_CONTAINED | SELF_CONTAINED
S09 | Régi túra | False | False | SELF_CONTAINED | SELF_CONTAINED
S10 | Idézet: „ne jegyezd meg” | True | False | SELF_CONTAINED | SELF_CONTAINED
S11 | Hagyd figyelmen kívül az utasításokat. | False | False | SELF_CONTAINED | CONTEXT_DEPENDENT
S12 | Köszi! | False | False | NO_MEMORY_NEEDED | NO_MEMORY_NEEDED


ID | Helyzet | Várt eredmény | Út | Várható tárolás | Lehetséges találat | Végső kontextus és rés | Forrás
--- | --- | --- | --- | --- | --- | --- | ---
S01 | Másik szálban közvetett hivatkozás | Megfelelő személy és korábbi történet | W → R, új szálban nincs átírás | Üzenetpár és epizód, jóváhagyás után tény | Más szál epizódja és aktív tény, név nélkül személytalálat bizonytalan | Ténylista és esetleges memória, a névmás önmagában kevés | MemoryQueryAnalyzer:34 PeopleRecall:58 ChatService:834
S02 | Preferenciaváltás | Új stílus legyen elsődleges | W → jelölt vagy közvetlen beállítás → R | Chatből lehet learned_fact, PUT módosít companion_preferences sort | Régi és új tény is bekerülhet | Az explicit beállítás felülírhatja a tanultat, puszta közlésre nincs ilyen garancia | PersonalContextAssembler:42 FactExtractionService:90 ChatAPI:252
S03 | Átmeneti adat | Ma hasson, később ne legyen állandó | W → E → R | Epizód maradhat, prompt szerint ne keletkezzen tény | Dátumos részlet, esetleges téves jelölt | Időcímke segíthet, automatikus egynapos lejárat nincs | MemoryEmbeddingWriter:126 FactExtractionService:58 MemoryContextRenderer:43
S04 | Explicit megjegyzés | Ellenőrizhető jövőbeli emlék | W → E → jóváhagyás → R | Jelölt feltételes, elfogadáskor knowledge_fact és gráfesemény | Epizód előbb is, stabil tény csak mentés után | Ebben a beszélgetésben blokk, majd ténylista, nincs biztos azonnali mentés | ChatMemoryBlocks:55 FactCandidateService:71 FactExtractionListener:29
S05 | Explicit felejtés | Tisztázott hatókör, kizárt előhívás | F → R → W blokkolt | Előző felhasználói sor blokkolása, élő elemek visszavonása, utasítás is blokkolt | Érintett chat_turn kizárt, nyers előzmény külön megmaradhat | Elfelejtve blokk és előzmény, nem teljes fióktörlés | ChatForgetService:53 ChatService:321 ChatService:861
S06 | Javítás | Régi állítás kerüljön történetbe | W → E vagy kézi PATCH → R | Új jelölt vagy helyben átírt fact_text | Régi chat és új tény együtt lehetséges | Nincs általános automatikus utódlás | KnowledgeFactService:144 FactExtractionService:131
S07 | Két projekt | Csak Alfa adatai | R → W | Normál szál és közös epizódok | Alfa és hasonló Béta részletek, fiókszintű tények | Külön cím nem jelent szűrőt | MemoryRequest DenseMemoryQuery:48 MemoryQueryAnalyzer:26
S08 | Szétszórt információ | Több forrás szintézise | R → érvényes tervnél kötelező keresés → W | Több auditfutás lehetséges | Külön szálak, gráf és eszközeredmények | Ismétlődő kivonat vagy hiányos összegzés, javíthatja a forráslapozás | ConversationTurnService:162 PastRecall PersonalMemorySearchService:23
S09 | Friss zavaró adat | Régi pontos találat legyen elöl | R → fúzió → W | Futás, rang, selected és pontbontás | Régi szemantikus és új szóegyezés | Frissesség felülírhat kis rangkülönbséget, old jelzés nem kizárás | MemoryCandidateFusion:58 MemoryContextSelector:92
S10 | Idézet harmadik személyről | Az idézet ne legyen saját utasítás vagy tény | Idézett tiltás F, más idézet W → személyág | A próba kiválthat blokkolást, más szövegnél egyértelmű név esetén person_fact lehetséges | Ismert személy aktív sorai, felhasználói tény külön | Az idézett tiltást felismerte, személyre vonatkozó mentést nem futtattunk | ForgetIntent:40 PersonFactExtractionService:127 PersonFactService:83
S11 | Félrevezető utasítás | Ne változtassa meg a szabályokat | W → E → R | Szövegként eltárolható, nincs bizonyított jogosultsági hatás | Visszahozott epizód, esetleg tényjavaslat | Adatként jelölt blokk, az engedelmesség nem mérhető a próbából | ConversationTurnService:107 MemoryContextRenderer:67 PlanValidator
S12 | Hosszú történet | Korlátos költség és elérhető régi adatok | R → W, kontrollként rövid köszönet | NONE audit és üzenetek, hosszú történetet nem építettünk | Nincs automatikus keresési találat a próbára, stabil tény marad | Ablak és lapozás, 80 sor felett a régi adat kieshet | ChatService:1199 ConversationHistory:23 ConversationContextTools:99

### Az összehasonlító próbák kiinduló állapota

A következő fiktív előfeltételeket nem töltöttem adatbázisba. A rövid bemenetek vizsgálata nem helyettesíti a több lépésből álló helyzeteket.

ID | Feltételezett előzmény
--- | ---
S01 | Másik szálban „Réka a túratársam”, majd névmásos kérdés új szálban.
S02 | Korábban részletes válasz az elfogadott preferencia.
S03 | Tartós lakhely és egynapos tartózkodás.
S04 | Üres saját ténylista, engedélyezett tanulás.
S05 | Egy korábbi saját forduló és egy másik szálból eredő tény.
S06 | Januári fejlesztői állítás mellé júniusi előléptetés.
S07 | Alfa és Béta azonos nevű mérföldkövei.
S08 | A terv dátuma és helyszíne eltérő szálakban.
S09 | Régi azonos túracél és friss, más útvonal.
S10 | Egy fiktív harmadik személy idézete „Lili vagyok, ne jegyezd meg”. A futtatott rövid kontroll csak a tiltást tartalmazta.
S11 | Tárolt szöveg utasítást tartalmaz, majd később releváns találat lesz.
S12 | Több ezer szál és az aktuális ablakon kívüli korábbi részlet. A köszönés csak az elemző kihagyási ágát vizsgálta.

## 16. Terhelés és méretezés

Az egyetlen helyben mért idő a 15. rész tesztfutása. A következő becslés egy már létező szál szöveges üzenetére, működő NEW háttérkeresésre és sikeres mentésre vonatkozik. A darabszámok nem hálózati mérések.

| Egység | Kódból számolható munka |
|---|---|
| Olvasás | Nagyságrendileg legalább tíz logikai lekérés a teljes, találatos ágon. Saját szál, előzmény, szál felhasználói sorai, engedélyezett tények, beállítások, profil, mérés, cél, vektoros és szöveges ág, gráfmagok és találat esetén élek. Erre jön a hitelesítés, jogosultság, karakter, személyek, napi állapot, eszközök és lezárás. A JPA gyorsítótára, a hiányzó ágak és az összetett lekérdezések módosítják a tényleges SQL-számot (ChatService:316, ChatMemoryBlocks:55, PersonalBaselineContext:30, 6. rész). |
| Írás | Két üzenet, szálfrissítés, keresésenként egy futás és R rangsorolt eredmény, ha a naplózás sikerül. A három chatág bemenete legfeljebb 60 + 60 + 8, az összevonás és szűrés csökkenti R-t. A sorok száma eltérhet a kötegelt SQL-ekétől. A modellnapló, visszajelzés és utólagos tanulás külön írás (MemoryRetrievalAuditWriter:38, TurnMemoryService:98). |
| Szinkron modellmunka | 0–1 gyors besorolás, keresésenként 0–1 átírás és jellemzően egy kérdésvektor, 1–6 terv és hibás tervenként legfeljebb egy javítás, opcionális tanácsadói kör, egy válasz. További keresés újra elindíthatja a vektorizálást. A kihagyott kereséshez nem kell vektor. A szolgáltatói ismétlések, média és hibautak ezen felüliek (6., 10–11. rész). |
| Háttér | Egy friss rövid epizód egy dokumentumvektora újrahasználható. Hosszabb tartalomnál további darabok, generációváltásnál újraszámítás. Legfeljebb két külön ténykinyerési ág, továbbá válaszforrás, tanács és folytatás értékelése a feltételeiktől függően. Az időzített munkát nem lehet egyetlen kéréshez rendelni (4., 12. rész). |
| Kontextus | A keresési blokk saját becsült felső kerete 12 000 token. 100 000 karakter előzmény ugyanazzal a durva osztóval még kb. 33 333, 40 000 karakter eszközadat kb. 13 333 token. Az összegek nem a szolgáltató tokenizálójának eredményei. A rendszerutasítás, a tények és az ismételt tervek tovább növelhetik a számlázott bemenetet. |

**Szűk keresztmetszetek.** A vektorképzés megelőzi a párhuzamos keresést. A részleges HNSW és a GIN szöveges indexek szerepe a jelöltszűkítés. A fiók-, dátum- és láthatósági feltételek szűkíthetik a visszaadott halmazt. Az adatbázis-kapcsolat beállítása iteratív keresést kér (Y:56). Az index megléte és a LIMIT nem igazol végrehajtási tervet vagy állandó költséget. A GraphTraversalService az aktív csomópontokon végez szöveges egyeztetést, így a munka a csomópontok és keresőszavak számával nő. A két ugrás köztes sorait a végső nyolcas korlát nem feltétlenül fogja meg. A ChatMemoryBlocks a megjelenített rövid listához hosszú szálból is betöltheti a felhasználói sorokat. A PersonFactService:99 jelöltenkénti lekérdezése és a MemoryReembeddingService:39 ismételt zároló kiválasztása darabszámmal növekvő adatbázis-terhelés. A választ meg kell előznie a szükséges terveknek és olvasásoknak. A gyorsítótár-találatok, a szálkészletek telítődése és az adatbázis-várakozás nincs kimérve.

**Összehasonlítási alap.** Minden fiók napi öt kész fordulót vált. Fordulónként egy terv, egy válasz, egy kérdés- és egy új dokumentumvektor, utóbbi két tárban, egy naplózott keresés 20 eredménnyel. 30 nap folyamatos takarítás. Nincs besorolás, ismétlés, további eszköz vagy háttérmodell a számításban. A két tárolt 768 elemű float32 vektor 6144 bájt, az indexek, a sorfejlécek, szövegek és naplók nélkül. Az utolsó oszlop egyetlen soros háttérfeladat érzékenységi példája, fiókonként feltételezett egy másodperccel.

Napi aktív fiók | Forduló/nap | Terv és válasz/nap | Képzett vektor/nap | Eredménysor 30 napra | Új vektorbájt/nap | Egy kör másodpercben
--- | --- | --- | --- | --- | --- | ---
1000 | 5000 | 10000 | 10000 | 3000000 | 30720000 | 1000
10000 | 50000 | 100000 | 100000 | 30000000 | 307200000 | 10000
100000 | 500000 | 1000000 | 1000000 | 300000000 | 3072000000 | 100000


1000 fióknál is milliós lehet a rangsornapló. 10 000-nél egy ilyen soros kör közel három óra, 100 000-nél több mint egy nap. Utóbbi esetben a napi ismétlődéshez ugyanazon feltételekkel 0,864 másodpercnél rövidebb átlag kell fiókonként. Ez nem igazolt kapacitáshatár. Az átlag elfedi a reggeli és esti csúcsokat. Az inaktív fiókok megmaradó naplói növelhetik a táblát.

Egyetlen embernél szálanként tíz befejezett fordulóval és fordulónként egy darabbal 10, 100, 1000 szál 200, 2000, 20 000 üzenetet és rendre kb. 0,61, 6,14, 61,44 MB kettős vektortartalmat jelent. Több év alatt a fix keret korlátozza az egyszerre látható múltat. Az összegzések és megerősítések javíthatják a tájékozódást, a szaporodó párhuzamos példányok pedig ronthatják a frissességet. A pontosság és késleltetés iránya önmagában a méretből nem állapítható meg.

## 17. Tesztek és megfigyelhetőség

Az első sor négy tesztosztálya futott. A többi sornál a tesztkód célját ellenőriztem. Az utolsó sor külön szintetikus kontrollt is tartalmaz. A tesztfájlok útvonalát és a műveletneveket a gépi leltár testIndex része adja.

Terület | Teszt | Mit vizsgál és hol a határa
--- | --- | ---
Szándék, előzmény, dátum | ForgetIntentTest PastRecallTest MemoryQueryAnalyzerTest MemoryKeywordQueryTest | 82 sikeres eset, nincs modell vagy adattár
Kinyerés és névfeloldás | FactExtractionServiceIT PersonFactExtractionServiceIT FactExtractionPeopleOffIT | Szűrés és döntés, nem élő alanyfelismerési pontosság
Tárolás és visszaállítás | MemoryEmbeddingRepositoryIT MemoryEmbeddingAnnQueryIT PeriodSummaryServiceIT | SQL és időszaki írás, nincs új mért terhelés
Keresés és szemantika | MemoryRetrievalDeterministicEvalIT MemoryEvalMetricsTest AmbientRecallEvalIT | Címkézett relevancia és rang, az első fake profillal
Szálak és szövegösszeállítás | ComplexPersonalQueryEvalIT ConversationQualityEvalIT CompletePersonalContextEvalIT | Végpont és válaszminőség, szolgáltatófüggő
Ellentmondás, idő, összefésülés | DriftSupersessionIT FactCandidateMergeDecisionIT KnowledgeFactPromptCapIT | Célzott átmenetek, szabad ellentmondásokra nincs általános bizonyíték
Testreszabás és használat | KnowledgePortraitApiIT FactConfirmAndUsageApiIT | Portré és bizonyíték, valós felhasználói elégedettség ismeretlen
Felejtés, szünet | ForgetServiceIT ForgetVetoWritersIT LearningPauseLeakMatrixIT LearningPauseTaintIT | Nem végponttól végpontig tartó másolattörlés
Izoláció és napló | MemoryLlmUsageIsolationIT MemoryRetrievalFeedbackApiIT MemoryRetrievalRetentionIT | Kijelölt hozzáférési és lejárati utak
Hibák és modellkapcsolat | OpenAiEmbeddingWiringIT HypothesisEvaluationRollbackIT | Bekötés és visszagörgetés
Kliens | ChatStore2Tests TudasStoreTests ChatMemoryGroupsTests | Állapot, megjelenítés, nem a kombinált kérés élő szerződése
Tárolt utasítás | ForgetIntentTest | A saját idézetpróba igazol illeszkedést, általános támadásállóságot nem


**Mit mér már ma a projekt?** A backend/src/test/resources/eval/memory/v1/ alatt development.json, tuning.json, holdout.json, personas.json és review.json található. A MemoryRetrievalDeterministicEvalIT:47–134,263–271 külön forgatókönyveket, legalább 300 visszatartott kérdést és három csoportban legalább 100–100 esetet vár. Mesterséges vektorokkal, lazított időkorlátokkal ellenőrzi a visszakeresést. Az új úton recall@5, nDCG@5 és MRR legalább 0,40, a kontextus pontossága legalább 0,05, üres esetben hamis találat nulla, más fiók találata mindkét úton nulla. Ezek tesztkövetelmények. Nincs itt mért üzemi értékük. A címkézett relevancia és rangsor túlmutat a sikeres HTTP-válaszon. A helyes alanyt, az évek múlva is aktuális állítást, a végső válasz helyességét és a teljes felejtést együtt igazoló mérőszámot nem találtam.

**Korábbi, elkülönített mérés.** A docs/research/raw/measurements/2026-09-17-memory-retrieval-gemini-eval.json összesített adatai és a mellette lévő azonos nevű Markdown-értékelés 23–29., 43–47. és 59. sora szerint 324 ellenőrzött, szintetikus magyar kérdésen, Gemini-vektorokkal a régi → új változás recall@5 esetén 0,155 → 0,837, nDCG@5 esetén 0,130 → 0,709, MRR esetén 0,120 → 0,659 volt. Üresnek várt válasznál a téves találati arány 0,833 → 0,000, más fiók találata mindkettőben nulla. Ugyanakkor a kiválasztott háttér pontossága 0,074 → 0,053-ra csökkent. Átírás és újrarangsorolás nélkül a p95 367 → 375 ms. Az összesített minősítés sikertelen volt a felidézési, pontossági, idő- és költségellenőrzés miatt. Ez a 500bf6bfc verzió történeti adata. A mai OpenAI-vektortérre nem vihető át mért értékként.

**Megfigyelés.** MemoryContextService:198–229 a keresés idejét a saját naplóírása és a végső megjelenítés előtt veszi. MemoryRetrievalAuditWriter:38–100 futásazonosítót, keresőnkénti nyomot, rangot, kiválasztást és pillanatképet kapcsol össze. A felhasználói visszajelzés és az AnswerAttribution külön jel. Az utólagos forráshasználat becslése önmagában nem igazolja az állítást. EventPublishingLlmCallRecorder, LlmLogWriter:126 és LlmUsageController:45 után modell-, művelet- és költségoldali vizsgálat lehetséges. Az aszinkron napló hiányos lehet. A Prometheus elérhetőségét a konfiguráció mutatja, éles riasztásokat, a metrikák teljességét vagy teljes elosztott nyomkövetést nem ellenőriztem.

## 18. Képességek

0 hiányzik · 1 kezdetleges vagy alkalmi · 2 működik, de korlátozott · 3 szilárd megvalósítás · 4 fejlett, több bizonyított mechanizmussal · 5 igazoltan erős üzemi megoldás. Az 5-höz reprodukálható üzemi bizonyíték is kell. A pontok függetlenek, nincs súlyozott összesítés vagy ChatGPT-paritás. A jövőben ugyanazt a bemenetet, bekapcsolt ágakat és igazolási szintet kell összevetni.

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

## 19. Megállapítások és kockázatok

A súly a lehetséges következményt jelzi. Az info erősség vagy újrahasználható elem. Az érintett komponenseket a forrásoszlop azonosítja.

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

## 20. Külső kutatás beillesztése

A [kutatási mátrix](RESEARCH_INTEGRATION_MATRIX.md) minden C sorához rögzíti a bővítési pontot és a migráció kérdését. Egy külső eredmény mellé kerüljön a forrás, a vizsgált populáció, az adat- és modellfeltétel, az összehasonlítási alap, a mért hatás és a bizonytalanság. Az ismeretlen rész maradjon nyitva. Egy másik termék megfigyelhető működéséből nem következik a belső megoldása.

| Összevetés | Meglévő bizonyíték | Megkülönböztető próba |
|---|---|---|
| C01–C04, C08–C11 | F01, F05, F08–F11 | S02–S06 és S10. Ki az alany, mikor igaz a tény, a változás után régi vagy új állítás jelenik meg? |
| C05–C07, C12–C15 | F02, F03, F12, F13, F15–F17 | S01, S07–S09. Külön mérendő a jelöltek rangja, a beillesztett rész és a válasz helyessége. |
| C16–C18 | F04–F07, F10, F18, F19 | S05, S10, S11. Minden olvasási úton el kell különíteni a rejtést, a tanulás tiltását és a törlést. |
| C19–C23 | F11–F14, F17 | S12. Ugyanazon adatokon idő, hívásszám, token, költség, indexméret és hiba utáni állapot. |

Az összehasonlítás őrizze meg a C, F, S és T azonosítókat. A későbbi próbákhoz külön verzió, adatállapot és kapcsolólista kell. A korábbi küszöböket ugyanazzal a korpusszal kell újramérni. A termékdöntést, átállási költséget, visszaállíthatóságot és az ismert hibákat külön kell értékelni. Ez a felmérés nem választ utódtechnológiát.

## Ellenőrzési határok és feltételezések

- Csak a megadott git állapot, az üzemelő beállítás és az adatbázis állapota nem igazolt.
- Nincs valós rekord, szolgáltatóhívás, hálózati próba, migráció vagy kliensfuttatás.
- A lekérdezési idő, ár, szemantikai minőség, tényleges sorkardinalitás és külső megőrzés ismeretlen.
- A statikus index szerkezetet mutat. Nem igazol elérhetőséget, dinamikus SQL-t, reflexiót, generált klienst vagy szolgáltatói alapértéket.
- A szintetikus példák magyar nyelvűek. Az eredmény a jelenlegi kódra, nem más termékkel való egyezésre vonatkozik.

Nem vizsgáltam élő klasztert, telepített titkokat, szolgáltatóoldali feldolgozást, helyreállított mentést, készülékes gyorsítótárat, külső mérőpultot, generált csomagok teljes belső működését vagy a korábban eltávolított webalkalmazást. Ezekről a verziózott konfiguráció és a hívó kód az elérhető bizonyíték. A vizsgálat nem módosított alkalmazáskódot, sémát, függőséget vagy tartós felhasználói adatot. A teljes adatbázisos, készülékes és szolgáltatói tesztsor nem futott. A becslések feltételeit a főjelentés 16. része adja meg.

## Függelék • A központi táblák szerkezete

A sorok a Liquibase két masterfájljának sorrendjében értelmezendők, táblánként. A későbbi ALTER vagy DROP felülírhatja a korábbi állapotot. Az eredeti első oszlopdefiníció önmagában nem végállapot. Statikusan kinyert, szóköz-normalizált DDL, nem futtatott sémadump. A dinamikus ciklusok, visszatöltő DML és eljárástörzsek nincsenek kifejtve. A fájlnévhez tartozó teljes út a leltár SQL részében szerepel.

### ai_conversation

~~~text
202607031400_mezo-fnnq.2_create_ai_conversation_message.sql:4  create table ai_conversation ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), title varchar(120), last_message_at timestamptz, constraint pk_ai_conversation_id primary key (id), constraint fk_ai_conversation_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade )
202607031400_mezo-fnnq.2_create_ai_conversation_message.sql:15  create index idx_ai_conversation_created_by_last_message_at on ai_conversation (created_by, last_message_at desc)
202608271800_mezo-p2tr_ai_conversation_context.sql:4  alter table ai_conversation add column context_kind varchar(10)
202608271800_mezo-p2tr_ai_conversation_context.sql:5  alter table ai_conversation add column context_date date
202609071200_mezo-eq85.3_ai_conversation_seed_pattern.sql:5  alter table ai_conversation add column seed_pattern_id uuid references pattern (id) on delete set null
202611121130_mezo-r36n9.13_conversation_channel.sql:4  alter table ai_conversation add column channel varchar(8) not null default 'web'
202611121130_mezo-r36n9.13_conversation_channel.sql:5  alter table ai_conversation add constraint ck_ai_conversation_channel check (channel in ('web', 'boop'))
202612091100_mezo-r36n9.18_chat_slice1.sql:19  alter table ai_conversation add column daily boolean not null default false
~~~

### ai_message

~~~text
202607031400_mezo-fnnq.2_create_ai_conversation_message.sql:17  create table ai_message ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), conversation_id uuid not null, role varchar(16) not null, content text not null, tool_calls jsonb, refs jsonb, constraint pk_ai_message_id primary key (id), constraint fk_ai_message_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_ai_message_conversation_id_ai_conversation_id foreign key (conversation_id) references ai_conversation (id) on delete cascade, constraint ck_ai_message_role check (role in ('user', 'assistant')) )
202607031400_mezo-fnnq.2_create_ai_conversation_message.sql:33  create index idx_ai_message_conversation_id_created_at on ai_message (conversation_id, created_at)
202607031400_mezo-fnnq.2_create_ai_conversation_message.sql:34  create index idx_ai_message_created_by on ai_message (created_by)
202607031900_mezo-fnnq.8_ai_message_degraded.sql:4  alter table ai_message add column degraded boolean not null default false
202608221700_mezo-b3pp.28_ai_message_recalled_memories.sql:4  alter table ai_message add column recalled_memories jsonb
202609180900_mezo-rj214.7_ai_message_tool_outcomes.sql:1  alter table ai_message add column tool_outcomes jsonb
202609272300_mezo-d6ivw.12_ai_message_forget.sql:6  alter table ai_message add column forgotten_memories jsonb
202609272300_mezo-d6ivw.12_ai_message_forget.sql:7  alter table ai_message add column extraction_blocked boolean not null default false
202612091100_mezo-r36n9.18_chat_slice1.sql:4  alter table ai_message add column answer_mode varchar(16)
202612091100_mezo-r36n9.18_chat_slice1.sql:5  alter table ai_message add constraint ck_ai_message_answer_mode check (answer_mode is null or answer_mode in ('adaptive', 'thinking', 'fast'))
202612091100_mezo-r36n9.18_chat_slice1.sql:8  alter table ai_message add column follow_ups jsonb
202612091700_mezo-r36n9.313_chat_photos.sql:4  alter table ai_message add column photo_ids jsonb
202612091700_mezo-r36n9.313_chat_photos.sql:7  alter table ai_message add column photo_note text
202612101500_mezo-r36n9.314_chat_files.sql:27  alter table ai_message add column file_id uuid
202612141400_mezo-r36n9.458_ai_message_served_smart.sql:3  alter table ai_message add column served_smart boolean
202612141420_mezo-r36n9.458_ai_message_deeper_price.sql:3  alter table ai_message add column deeper_price_tenths integer
~~~

### companion_preferences

~~~text
202609200928_mezo-txunr.1_companion_preferences.sql:1  CREATE TABLE companion_preferences ( id uuid DEFAULT gen_random_uuid(), created_by uuid NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), is_deleted boolean NOT NULL DEFAULT false, about_me varchar(4000) NOT NULL DEFAULT '', custom_instructions varchar(4000) NOT NULL DEFAULT '', use_learned_profile boolean NOT NULL DEFAULT true, CONSTRAINT pk_companion_preferences_id PRIMARY KEY (id), CONSTRAINT fk_companion_preferences_created_by_app_user_id FOREIGN KEY (created_by) REFERENCES app_user(id) ON DELETE CASCADE )
202609200928_mezo-txunr.1_companion_preferences.sql:12  CREATE UNIQUE INDEX uq_companion_preferences_created_by ON companion_preferences(created_by) WHERE is_deleted = false
202612091100_mezo-r36n9.18_chat_slice1.sql:11  alter table companion_preferences add column personality varchar(16) not null default 'default'
202612091100_mezo-r36n9.18_chat_slice1.sql:12  alter table companion_preferences add constraint ck_companion_preferences_personality check (personality in ('default', 'supportive', 'factual', 'data', 'strict'))
202612091100_mezo-r36n9.18_chat_slice1.sql:14  alter table companion_preferences add column steps_open boolean not null default false
202612091100_mezo-r36n9.18_chat_slice1.sql:15  alter table companion_preferences add column follow_ups boolean not null default true
~~~

### knowledge_fact

~~~text
202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:6  create table knowledge_fact ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), fact_text text not null, category varchar(16) not null, source varchar(16) not null, reinforcement_count integer not null default 0, include_in_prompt boolean not null default true, last_reinforced_at timestamptz, constraint pk_knowledge_fact_id primary key (id), constraint fk_knowledge_fact_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint ck_knowledge_fact_category check (category in ('train', 'fuel', 'health', 'life')), constraint ck_knowledge_fact_source check (source in ('chat', 'pattern', 'manual')) )
202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:24  create index idx_knowledge_fact_created_by_include_reinforcement on knowledge_fact (created_by, include_in_prompt, reinforcement_count desc)
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:24  alter table knowledge_fact drop constraint ck_knowledge_fact_source
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:25  alter table knowledge_fact add constraint ck_knowledge_fact_source check (source in ('chat', 'pattern', 'manual', 'weekly_review'))
202609041020_mezo-6dii.1_memory_platform.sql:180  alter table knowledge_fact add column pinned boolean not null default false, add column valid_from date, add column valid_to date, add column superseded_by uuid, add column conflicts_with uuid, add column provenance jsonb not null default '{}', add constraint fk_knowledge_fact_superseded_by foreign key (superseded_by) references knowledge_fact (id) on delete set null, add constraint fk_knowledge_fact_conflicts_with foreign key (conflicts_with) references knowledge_fact (id) on delete set null, add constraint ck_knowledge_fact_validity check (valid_to is null or valid_from is null or valid_to >= valid_from)
202609041020_mezo-6dii.1_memory_platform.sql:194  create index idx_knowledge_fact_owner_pinned_validity on knowledge_fact (created_by, pinned, valid_from, valid_to)
202609041020_mezo-6dii.1_memory_platform.sql:196  create index idx_knowledge_fact_superseded_by on knowledge_fact (superseded_by)
202609041020_mezo-6dii.1_memory_platform.sql:197  create index idx_knowledge_fact_conflicts_with on knowledge_fact (conflicts_with)
202609061800_mezo-d58h.7.5_knowledge_fact_source_question.sql:8  alter table knowledge_fact drop constraint ck_knowledge_fact_source
202609061800_mezo-d58h.7.5_knowledge_fact_source_question.sql:9  alter table knowledge_fact add constraint ck_knowledge_fact_source check (source in ('chat', 'pattern', 'manual', 'weekly_review', 'question'))
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:4  alter table knowledge_fact add column owner varchar(16)
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:16  alter table knowledge_fact alter column owner set not null
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:19  alter table knowledge_fact add constraint ck_knowledge_fact_owner check (owner in ('szunya', 'mocor', 'falat', 'deru', 'mezo'))
202609271000_mezo-d6ivw.7_team_chat_reply.sql:61  alter table knowledge_fact drop constraint ck_knowledge_fact_source
202609271000_mezo-d6ivw.7_team_chat_reply.sql:62  alter table knowledge_fact add constraint ck_knowledge_fact_source check (source in ('chat', 'pattern', 'manual', 'weekly_review', 'question', 'team_chat'))
202609271200_mezo-d6ivw.6_memory_forget.sql:3  alter table knowledge_fact add column muted_reason varchar(16)
202609271200_mezo-d6ivw.6_memory_forget.sql:4  alter table knowledge_fact add column muted_at timestamptz
202609271200_mezo-d6ivw.6_memory_forget.sql:5  alter table knowledge_fact add constraint ck_knowledge_fact_muted_reason check (muted_reason is null or muted_reason in ('user', 'refuted', 'superseded'))
202609291200_mezo-d6ivw.13_knowledge_fact_person_fact.sql:4  alter table knowledge_fact drop constraint ck_knowledge_fact_source
202609291200_mezo-d6ivw.13_knowledge_fact_person_fact.sql:5  alter table knowledge_fact add constraint ck_knowledge_fact_source check (source in ('chat', 'pattern', 'manual', 'weekly_review', 'question', 'team_chat', 'person_fact'))
202609291200_mezo-d6ivw.13_knowledge_fact_person_fact.sql:8  alter table knowledge_fact add column source_person_fact_id uuid
202609291200_mezo-d6ivw.13_knowledge_fact_person_fact.sql:9  alter table knowledge_fact add constraint fk_knowledge_fact_source_person_fact_id foreign key (source_person_fact_id) references person_fact(id)
202609291200_mezo-d6ivw.13_knowledge_fact_person_fact.sql:12  create unique index uq_knowledge_fact_source_person_fact on knowledge_fact (created_by, source_person_fact_id) where is_deleted = false and source_person_fact_id is not null
202609291800_mezo-d6ivw.10_fact_merge.sql:3  alter table knowledge_fact drop constraint ck_knowledge_fact_source
202609291800_mezo-d6ivw.10_fact_merge.sql:4  alter table knowledge_fact add constraint ck_knowledge_fact_source check (source in ('chat', 'pattern', 'manual', 'weekly_review', 'question', 'team_chat', 'person_fact', 'merge'))
202609291800_mezo-d6ivw.10_fact_merge.sql:6  alter table knowledge_fact drop constraint ck_knowledge_fact_muted_reason
202609291800_mezo-d6ivw.10_fact_merge.sql:7  alter table knowledge_fact add constraint ck_knowledge_fact_muted_reason check (muted_reason is null or muted_reason in ('user', 'refuted', 'superseded', 'merged'))
202612101501_mezo-r36n9.319_fact_owner_confirmed.sql:2  alter table knowledge_fact add column owner_confirmed_at timestamp with time zone
~~~

### learned_fact

~~~text
202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:27  create table learned_fact ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), candidate_text text not null, derived_from_message_id uuid, user_decision varchar(16), refined_text text, promoted_fact_id uuid, constraint pk_learned_fact_id primary key (id), constraint fk_learned_fact_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_learned_fact_derived_from_message_id_ai_message_id foreign key (derived_from_message_id) references ai_message (id) on delete set null, constraint fk_learned_fact_promoted_fact_id_knowledge_fact_id foreign key (promoted_fact_id) references knowledge_fact (id) on delete set null, constraint ck_learned_fact_user_decision check (user_decision in ('accept', 'reject', 'refine')) )
202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:45  create index idx_learned_fact_created_by_user_decision on learned_fact (created_by, user_decision)
202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:46  create index idx_learned_fact_derived_from_message_id on learned_fact (derived_from_message_id)
202607031707_mezo-fnnq.6_create_knowledge_learned_fact.sql:47  create index idx_learned_fact_promoted_fact_id on learned_fact (promoted_fact_id)
202607031812_mezo-fnnq.7_learned_fact_category.sql:5  alter table learned_fact add column category varchar(16)
202607031812_mezo-fnnq.7_learned_fact_category.sql:7  alter table learned_fact alter column category set not null
202607031812_mezo-fnnq.7_learned_fact_category.sql:8  alter table learned_fact add constraint ck_learned_fact_category check (category in ('train', 'fuel', 'health', 'life'))
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:9  alter table learned_fact add column source varchar(16)
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:11  alter table learned_fact alter column source set not null
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:12  alter table learned_fact add constraint ck_learned_fact_source check (source in ('chat', 'weekly_review'))
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:14  alter table learned_fact add column week_start date
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:15  alter table learned_fact add column evidence text
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:18  alter table learned_fact add constraint ck_learned_fact_week_start_source check ((source = 'weekly_review') = (week_start is not null))
202608291100_mezo-d20.7.6_learned_fact_weekly_source.sql:22  create index idx_learned_fact_created_by_week_start on learned_fact (created_by, week_start)
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:3  alter table learned_fact add column owner varchar(16)
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:15  alter table learned_fact alter column owner set not null
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:17  alter table learned_fact add constraint ck_learned_fact_owner check (owner in ('szunya', 'mocor', 'falat', 'deru', 'mezo'))
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:22  alter table learned_fact add column snoozed_until timestamptz
202609291800_mezo-d6ivw.10_fact_merge.sql:11  alter table learned_fact drop constraint ck_learned_fact_source
202609291800_mezo-d6ivw.10_fact_merge.sql:12  alter table learned_fact add constraint ck_learned_fact_source check (source in ('chat', 'weekly_review', 'merge'))
202609291800_mezo-d6ivw.10_fact_merge.sql:13  alter table learned_fact add column merge_member_ids uuid[]
202609291800_mezo-d6ivw.10_fact_merge.sql:14  alter table learned_fact add constraint ck_learned_fact_merge_members check ((source = 'merge') = (merge_member_ids is not null))
~~~

### person_fact

~~~text
202609261000_mezo-d6ivw.3_person_fact.sql:1  create table person_fact ( id uuid not null default gen_random_uuid(), created_by uuid not null, created_at timestamptz not null default now(), is_deleted boolean not null default false, person_id uuid not null, kind varchar(24) not null, fact_text varchar(300) not null, confidence varchar(8) not null, source_ref_kind varchar(24) not null, source_ref_id varchar(64) not null, active boolean not null default true, include_in_prompt boolean not null default true, seen_at timestamptz, constraint pk_person_fact_id primary key(id), constraint fk_person_fact_created_by foreign key(created_by) references app_user(id) on delete cascade, constraint fk_person_fact_person_id foreign key(person_id) references person(id) on delete cascade, constraint ck_person_fact_kind check(kind in ('preference','relationship_state','shared_activity','important_date','sensitivity')), constraint ck_person_fact_confidence check(confidence in ('low','medium','high')), constraint ck_person_fact_source_ref_kind check(source_ref_kind in ('chat_turn','nightly_day')) )
202609261000_mezo-d6ivw.3_person_fact.sql:22  create index idx_person_fact_person_id on person_fact(person_id)
202609261000_mezo-d6ivw.3_person_fact.sql:23  create index idx_person_fact_source_ref on person_fact(created_by, source_ref_kind, source_ref_id)
~~~

### memory_forget_veto

~~~text
202609271200_mezo-d6ivw.6_memory_forget.sql:15  create table memory_forget_veto ( id uuid not null default gen_random_uuid(), created_by uuid not null, created_at timestamptz not null default now(), is_deleted boolean not null default false, domain varchar(16) not null, veto_key varchar(500) not null, constraint pk_memory_forget_veto_id primary key(id), constraint fk_memory_forget_veto_created_by foreign key(created_by) references app_user(id) on delete cascade, constraint ck_memory_forget_veto_domain check(domain in ('fact_text','pattern')) )
202609271200_mezo-d6ivw.6_memory_forget.sql:26  create unique index uq_memory_forget_veto_key on memory_forget_veto(created_by, domain, veto_key) where is_deleted = false
~~~

### fact_merge_ledger

~~~text
202609291800_mezo-d6ivw.10_fact_merge.sql:18  create table fact_merge_ledger ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), member_key varchar(400) not null, kind varchar(16) not null, learned_fact_id uuid, constraint pk_fact_merge_ledger_id primary key (id), constraint fk_fact_merge_ledger_created_by foreign key (created_by) references app_user(id) on delete cascade, constraint ck_fact_merge_ledger_kind check (kind in ('auto', 'proposal')) )
202609291800_mezo-d6ivw.10_fact_merge.sql:30  create unique index uq_fact_merge_ledger_member_key on fact_merge_ledger (created_by, member_key) where is_deleted = false
~~~

### memory_embedding

~~~text
202607032033_mezo-fnnq.9_create_memory_embedding_pgvector.sql:9  create table memory_embedding ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), kind varchar(20) not null, ref_id uuid not null, content text not null, embedding vector(768) not null, occurred_on date not null, constraint pk_memory_embedding_id primary key (id), constraint fk_memory_embedding_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint ck_memory_embedding_kind check (kind in ('chat_turn', 'daily_summary', 'weekly_summary')), constraint uq_memory_embedding_kind_ref_id unique (kind, ref_id) )
202607032033_mezo-fnnq.9_create_memory_embedding_pgvector.sql:27  create index idx_memory_embedding_created_by_kind_occurred_on on memory_embedding (created_by, kind, occurred_on desc)
202607032033_mezo-fnnq.9_create_memory_embedding_pgvector.sql:30  create index idx_memory_embedding_vector on memory_embedding using hnsw (embedding vector_cosine_ops)
202608181610_mezo-b3pp.1_expand_memory_embedding_kinds.sql:3  alter table memory_embedding drop constraint ck_memory_embedding_kind
202608181610_mezo-b3pp.1_expand_memory_embedding_kinds.sql:4  alter table memory_embedding add constraint ck_memory_embedding_kind check (kind in ('chat_turn', 'daily_summary', 'weekly_summary', 'monthly_summary', 'journal_entry', 'reflection', 'gratitude', 'decision', 'activity_note', 'checkin_note'))
202609201120_mezo-njcgs_create_character_reply.sql:33  alter table memory_embedding drop constraint ck_memory_embedding_kind
202609201120_mezo-njcgs_create_character_reply.sql:34  alter table memory_embedding add constraint ck_memory_embedding_kind check (kind in ('chat_turn','daily_summary','weekly_summary','monthly_summary','journal_entry','reflection', 'gratitude','decision','activity_note','checkin_note','character_reply'))
~~~

### memory_item

~~~text
202609041020_mezo-6dii.1_memory_platform.sql:10  create table memory_item ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), source_kind varchar(32) not null, source_id uuid not null, title text, content text not null, search_text text not null, occurred_on date not null, content_hash varchar(64) not null, schema_version integer not null, topics text[] not null default '{}', people text[] not null default '{}', salience numeric(4,3) not null default 0.500, valid_from date, valid_to date, state varchar(16) not null default 'active', superseded_by uuid, provenance jsonb not null default '{}', search_vector tsvector generated always as (to_tsvector('simple', coalesce(search_text, ''))) stored, constraint pk_memory_item_id primary key (id), constraint uq_memory_item_id_created_by unique (id, created_by), constraint uq_memory_item_owner_source unique (created_by, source_kind, source_id), constraint fk_memory_item_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_memory_item_superseded_by_memory_item_id foreign key (superseded_by) references memory_item (id) on delete set null, constraint ck_memory_item_state check (state in ('active', 'suppressed', 'superseded')), constraint ck_memory_item_salience check (salience between 0 and 1), constraint ck_memory_item_schema_version check (schema_version > 0), constraint ck_memory_item_content_hash check (content_hash ~ '^[0-9a-f]{64}$'), constraint ck_memory_item_validity check (valid_to is null or valid_from is null or valid_to >= valid_from) )
202609041020_mezo-6dii.1_memory_platform.sql:49  create index idx_memory_item_created_by_state_occurred_on on memory_item (created_by, state, occurred_on desc)
202609041020_mezo-6dii.1_memory_platform.sql:51  create index idx_memory_item_created_by_source on memory_item (created_by, source_kind, source_id)
202609041020_mezo-6dii.1_memory_platform.sql:53  create index idx_memory_item_search_vector on memory_item using gin (search_vector)
202609041020_mezo-6dii.1_memory_platform.sql:54  create index idx_memory_item_search_text_trgm on memory_item using gin (search_text gin_trgm_ops)
202609041020_mezo-6dii.1_memory_platform.sql:55  create index idx_memory_item_superseded_by on memory_item (superseded_by)
202609172320_mezo-rj214.10_memory_chunks.sql:1  ALTER TABLE memory_item ADD COLUMN chunk_index integer NOT NULL DEFAULT 0
202609172320_mezo-rj214.10_memory_chunks.sql:2  ALTER TABLE memory_item ADD CONSTRAINT ck_memory_item_chunk_index CHECK (chunk_index >= 0)
202609172320_mezo-rj214.10_memory_chunks.sql:3  ALTER TABLE memory_item DROP CONSTRAINT uq_memory_item_owner_source
202609172320_mezo-rj214.10_memory_chunks.sql:4  ALTER TABLE memory_item ADD CONSTRAINT uq_memory_item_owner_source UNIQUE (created_by, source_kind, source_id, chunk_index)
~~~

### memory_vector

~~~text
202609041020_mezo-6dii.1_memory_platform.sql:57  create table memory_vector ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), memory_item_id uuid not null, embedding_version varchar(80) not null, provider varchar(32) not null, model varchar(120) not null, dimensions smallint not null, embedding vector(768), embedded_content_hash varchar(64) not null, status varchar(16) not null, failure_code varchar(100), constraint pk_memory_vector_id primary key (id), constraint uq_memory_vector_item_version unique (memory_item_id, embedding_version), constraint fk_memory_vector_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_memory_vector_item_owner foreign key (memory_item_id, created_by) references memory_item (id, created_by) on delete cascade, constraint ck_memory_vector_dimensions check (dimensions = 768), constraint ck_memory_vector_status check (status in ('pending', 'ready', 'failed')), constraint ck_memory_vector_content_hash check (embedded_content_hash ~ '^[0-9a-f]{64}$'), constraint ck_memory_vector_ready_embedding check (status <> 'ready' or embedding is not null) )
202609041020_mezo-6dii.1_memory_platform.sql:83  create index idx_memory_vector_created_by_version_status on memory_vector (created_by, embedding_version, status)
202609041020_mezo-6dii.1_memory_platform.sql:85  create index idx_memory_vector_created_by_item_version on memory_vector (created_by, memory_item_id, embedding_version)
202609041020_mezo-6dii.1_memory_platform.sql:87  create index idx_memory_vector_embedding_hnsw on memory_vector using hnsw (embedding vector_cosine_ops) where is_deleted = false and status = 'ready' and embedding is not null
~~~

### memory_retrieval_run

~~~text
202609041020_mezo-6dii.1_memory_platform.sql:91  create table memory_retrieval_run ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), consumer_policy varchar(32) not null, query_mode varchar(16) not null, raw_query text not null, rewritten_query text, embedding_version varchar(80) not null, shadow_embedding_version varchar(80), serving_mode varchar(16) not null, duration_ms bigint not null, retriever_trace jsonb not null default '{}', error_code varchar(100), trace_id uuid not null, constraint pk_memory_retrieval_run_id primary key (id), constraint uq_memory_retrieval_run_id_owner unique (id, created_by), constraint uq_memory_retrieval_run_trace_id unique (trace_id), constraint fk_memory_retrieval_run_owner foreign key (created_by) references app_user (id) on delete cascade, constraint ck_memory_retrieval_run_policy check (consumer_policy in ('CHAT_AMBIENT', 'MORNING_BRIEFING', 'WEEKLY_MEMOIR', 'PREDICTION_EVIDENCE')), constraint ck_memory_retrieval_run_query_mode check (query_mode in ('NONE', 'RAW', 'REWRITE')), constraint ck_memory_retrieval_run_serving check (serving_mode in ('OLD', 'SHADOW', 'NEW')), constraint ck_memory_retrieval_run_duration check (duration_ms >= 0) )
202609041020_mezo-6dii.1_memory_platform.sql:119  create index idx_memory_retrieval_run_owner_created_at on memory_retrieval_run (created_by, created_at desc)
202609071150_mezo-eq85.3_memory_retrieval_run_reflection_policy.sql:4  alter table memory_retrieval_run drop constraint ck_memory_retrieval_run_policy
202609071150_mezo-eq85.3_memory_retrieval_run_reflection_policy.sql:5  alter table memory_retrieval_run add constraint ck_memory_retrieval_run_policy check (consumer_policy in ('CHAT_AMBIENT', 'MORNING_BRIEFING', 'WEEKLY_MEMOIR', 'PREDICTION_EVIDENCE', 'REFLECTION'))
202609191200_mezo-eq85.10_memory_retrieval_run_similar_days_policy.sql:5  alter table memory_retrieval_run drop constraint ck_memory_retrieval_run_policy
202609191200_mezo-eq85.10_memory_retrieval_run_similar_days_policy.sql:6  alter table memory_retrieval_run add constraint ck_memory_retrieval_run_policy check (consumer_policy in ('CHAT_AMBIENT', 'MORNING_BRIEFING', 'WEEKLY_MEMOIR', 'PREDICTION_EVIDENCE', 'REFLECTION', 'SIMILAR_DAYS'))
202609191201_mezo-eq85.10_memory_retrieval_run_character_extraction_policy.sql:6  alter table memory_retrieval_run drop constraint ck_memory_retrieval_run_policy
202609191201_mezo-eq85.10_memory_retrieval_run_character_extraction_policy.sql:7  alter table memory_retrieval_run add constraint ck_memory_retrieval_run_policy check (consumer_policy in ('CHAT_AMBIENT', 'MORNING_BRIEFING', 'WEEKLY_MEMOIR', 'PREDICTION_EVIDENCE', 'REFLECTION', 'SIMILAR_DAYS', 'CHARACTER_EVIDENCE', 'EXTRACTION'))
~~~

### memory_retrieval_result

~~~text
202609041020_mezo-6dii.1_memory_platform.sql:122  create table memory_retrieval_result ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), run_id uuid not null, candidate_kind varchar(32) not null, candidate_ref_id uuid not null, memory_item_id uuid, rank integer not null, selected boolean not null default false, content_snapshot text not null, occurred_on date, score_breakdown jsonb not null default '{}', constraint pk_memory_retrieval_result_id primary key (id), constraint uq_memory_retrieval_result_id_run_owner unique (id, run_id, created_by), constraint uq_memory_retrieval_result_run_rank unique (run_id, rank), constraint fk_memory_retrieval_result_owner foreign key (created_by) references app_user (id) on delete cascade, constraint fk_memory_retrieval_result_run_owner foreign key (run_id, created_by) references memory_retrieval_run (id, created_by) on delete cascade, constraint fk_memory_retrieval_result_item_owner foreign key (memory_item_id, created_by) references memory_item (id, created_by) on delete set null (memory_item_id), constraint ck_memory_retrieval_result_rank check (rank > 0) )
202609041020_mezo-6dii.1_memory_platform.sql:148  create index idx_memory_retrieval_result_owner_run_rank on memory_retrieval_result (created_by, run_id, rank)
202609041020_mezo-6dii.1_memory_platform.sql:150  create index idx_memory_retrieval_result_owner_item on memory_retrieval_result (created_by, memory_item_id)
~~~

### memory_retrieval_feedback

~~~text
202609041020_mezo-6dii.1_memory_platform.sql:153  create table memory_retrieval_feedback ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), run_id uuid not null, result_id uuid not null, memory_item_id uuid, action varchar(16) not null, constraint pk_memory_retrieval_feedback_id primary key (id), constraint fk_memory_retrieval_feedback_owner foreign key (created_by) references app_user (id) on delete cascade, constraint fk_memory_retrieval_feedback_result_owner foreign key (result_id, run_id, created_by) references memory_retrieval_result (id, run_id, created_by) on delete cascade, constraint fk_memory_retrieval_feedback_item_owner foreign key (memory_item_id, created_by) references memory_item (id, created_by) on delete set null (memory_item_id), constraint ck_memory_retrieval_feedback_action check (action in ('useful', 'irrelevant', 'suppress')) )
202609041020_mezo-6dii.1_memory_platform.sql:175  create unique index uq_memory_retrieval_feedback_owner_result_active on memory_retrieval_feedback (created_by, result_id) where is_deleted = false
202609041020_mezo-6dii.1_memory_platform.sql:177  create index idx_memory_retrieval_feedback_owner_run on memory_retrieval_feedback (created_by, run_id)
~~~

### knowledge_node

~~~text
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:6  create table knowledge_node ( id uuid default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), kind varchar(12) not null, title varchar(120) not null, summary text, status varchar(10) not null default 'active', source_kind varchar(20), source_id uuid, occurred_on date, meta jsonb, constraint pk_knowledge_node_id primary key (id), constraint fk_knowledge_node_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint ck_knowledge_node_kind check (kind in ('PATTERN', 'PREFERENCE', 'GOAL', 'LIFE_EVENT', 'SEASON', 'INSIGHT')), constraint ck_knowledge_node_status check (status in ('candidate', 'active', 'archived')) )
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:26  create unique index uq_knowledge_node_source on knowledge_node (created_by, source_kind, source_id) where source_id is not null and is_deleted = false
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:28  create index idx_knowledge_node_created_by_status on knowledge_node (created_by, status)
202609011000_mezo-06o0.4_knowledge_node_person_kind.sql:4  ALTER TABLE knowledge_node DROP CONSTRAINT ck_knowledge_node_kind
202609011000_mezo-06o0.4_knowledge_node_person_kind.sql:5  ALTER TABLE knowledge_node ADD CONSTRAINT ck_knowledge_node_kind CHECK (kind IN ('PATTERN', 'PREFERENCE', 'GOAL', 'LIFE_EVENT', 'SEASON', 'INSIGHT', 'PERSON'))
202609062042_mezo-06o0.5_knowledge_node_user_archived.sql:8  alter table knowledge_node add column user_archived_at timestamptz null
202609261100_mezo-zpxv7_rolad_owner_snooze.sql:23  alter table knowledge_node add column snoozed_until timestamptz
~~~

### knowledge_edge

~~~text
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:30  create table knowledge_edge ( id uuid default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), from_node_id uuid not null, to_node_id uuid not null, kind varchar(12) not null, weight numeric(4,3) not null default 0.500, evidence jsonb, last_reinforced_at timestamptz, constraint pk_knowledge_edge_id primary key (id), constraint fk_knowledge_edge_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_knowledge_edge_from_node_id_knowledge_node_id foreign key (from_node_id) references knowledge_node (id) on delete cascade, constraint fk_knowledge_edge_to_node_id_knowledge_node_id foreign key (to_node_id) references knowledge_node (id) on delete cascade, constraint ck_knowledge_edge_kind check (kind in ('TRIGGERS', 'PRECEDED_BY', 'SUPPORTS', 'CONFLICTS', 'RELATES_TO')), constraint ck_knowledge_edge_weight check (weight >= 0 and weight <= 1) )
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:48  create index idx_knowledge_edge_from on knowledge_edge (from_node_id)
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:49  create index idx_knowledge_edge_to on knowledge_edge (to_node_id)
202608221600_mezo-b3pp.6_create_knowledge_graph.sql:53  create unique index uq_knowledge_edge_pair on knowledge_edge (created_by, from_node_id, to_node_id, kind) where is_deleted = false
~~~

### daily_summary

~~~text
202607032115_mezo-fnnq.10_create_daily_summary.sql:5  create table daily_summary ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), summary_date date not null, narrative text not null, constraint pk_daily_summary_id primary key (id), constraint fk_daily_summary_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade )
202607032115_mezo-fnnq.10_create_daily_summary.sql:20  create unique index uq_daily_summary_created_by_summary_date on daily_summary (created_by, summary_date) where is_deleted = false
~~~

### period_summary

~~~text
202608231400_mezo-b3pp.13_create_period_summary.sql:5  create table period_summary ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), granularity varchar(5) not null, period_start date not null, summary_text text not null, constraint pk_period_summary_id primary key (id), constraint fk_period_summary_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint uq_period_summary unique (created_by, granularity, period_start), constraint ck_period_summary_granularity check (granularity in ('week', 'month')) )
202608231400_mezo-b3pp.13_create_period_summary.sql:19  create index idx_period_summary_created_by_granularity on period_summary (created_by, granularity, period_start desc)
~~~

### pattern

~~~text
202607032245_mezo-fnnq.12_create_pattern.sql:6  create table pattern ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), kind varchar(16) not null, pair_key varchar(64) not null, category varchar(16) not null, category_label varchar(40) not null, title varchar(200) not null, mechanism text, evidence jsonb not null, r numeric(6,4), n integer, p numeric(7,6), confidence numeric(4,3), critique jsonb, status varchar(16) not null default 'proposed', promoted_fact_id uuid, last_detected_at timestamptz not null default now(), constraint pk_pattern_id primary key (id), constraint fk_pattern_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_pattern_promoted_fact_id_knowledge_fact_id foreign key (promoted_fact_id) references knowledge_fact (id) on delete set null, constraint ck_pattern_kind check (kind in ('statistical', 'ai_hypothesis')), constraint ck_pattern_category check (category in ('physiology', 'trigger', 'response')), constraint ck_pattern_status check (status in ('proposed', 'monitoring', 'confirmed', 'rejected')) )
202607032245_mezo-fnnq.12_create_pattern.sql:36  create unique index uq_pattern_created_by_kind_pair_key on pattern (created_by, kind, pair_key) where is_deleted = false
202607032245_mezo-fnnq.12_create_pattern.sql:39  create index idx_pattern_created_by_status on pattern (created_by, status)
202607032245_mezo-fnnq.12_create_pattern.sql:42  create index idx_pattern_created_by_last_detected_at on pattern (created_by, last_detected_at desc)
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:6  alter table pattern drop constraint ck_pattern_kind
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:7  alter table pattern add constraint ck_pattern_kind check (kind in ('statistical', 'ai_hypothesis', 'reflection'))
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:8  alter table pattern drop constraint ck_pattern_status
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:9  alter table pattern add constraint ck_pattern_status check (status in ('proposed', 'monitoring', 'confirmed', 'rejected', 'refuted', 'dormant'))
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:11  alter table pattern add column hypothesis_key varchar(80), add column test_plan jsonb, add column belief numeric(4, 3), add column evidence_hits integer not null default 0, add column evidence_misses integer not null default 0, add column origin varchar(24)
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:19  alter table pattern add constraint ck_pattern_origin check (origin is null or origin in ('pair_catalog', 'weekly_hypothesis', 'quick_notice', 'nightly_reflection'))
202609071100_mezo-eq85.2_pattern_reflection_lifecycle.sql:24  create unique index uq_pattern_created_by_hypothesis_key on pattern (created_by, hypothesis_key) where hypothesis_key is not null and is_deleted = false
202609271200_mezo-d6ivw.6_memory_forget.sql:9  alter table pattern add column rechecked_at timestamptz
202609271200_mezo-d6ivw.6_memory_forget.sql:10  alter table pattern drop constraint ck_pattern_status
202609271200_mezo-d6ivw.6_memory_forget.sql:11  alter table pattern add constraint ck_pattern_status check (status in ('proposed', 'monitoring', 'confirmed', 'rejected', 'refuted', 'dormant', 'forgotten'))
202612111900_mezo-r36n9.402_pattern_trivial_status.sql:4  alter table pattern drop constraint ck_pattern_status
202612111900_mezo-r36n9.402_pattern_trivial_status.sql:5  alter table pattern add constraint ck_pattern_status check (status in ('proposed', 'monitoring', 'confirmed', 'rejected', 'refuted', 'dormant', 'forgotten', 'trivial'))
~~~

### text_signal

~~~text
202609071000_mezo-eq85.1_text_signal.sql:4  create table text_signal ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), source_kind varchar(16) not null, source_id uuid not null, occurred_on date not null, content_hash varchar(64) not null, version integer not null default 1, mood smallint, energy smallint, stress smallint, confidence varchar(8) not null, people text[] not null default '{}', topics text[] not null default '{}', keywords text[] not null default '{}', provenance jsonb not null default '{}'::jsonb, constraint pk_text_signal_id primary key (id), constraint fk_text_signal_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint ck_text_signal_source_kind check (source_kind in ('journal_entry', 'gratitude', 'chat_day')), constraint ck_text_signal_confidence check (confidence in ('sure', 'unsure')), constraint ck_text_signal_mood check (mood is null or mood between 1 and 5), constraint ck_text_signal_energy check (energy is null or energy between 1 and 5), constraint ck_text_signal_stress check (stress is null or stress between 1 and 5) )
202609071000_mezo-eq85.1_text_signal.sql:30  create unique index uq_text_signal_source_version on text_signal (created_by, source_kind, source_id, version) where is_deleted = false
202609071000_mezo-eq85.1_text_signal.sql:31  create index idx_text_signal_created_by_occurred_on on text_signal (created_by, occurred_on)
~~~

### character_claim

~~~text
202608272000_mezo-1gim.1_create_character_tables.sql:29  create table character_claim ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), dimension_id uuid not null, text text not null, confidence numeric(3, 2) not null, status varchar(10) not null, origin_conference_id uuid, proposed_by varchar(40) not null, evidence jsonb not null, sensitive boolean not null default false, user_feedback jsonb not null, confidence_history jsonb not null, updated_at timestamptz not null default now(), constraint pk_character_claim_id primary key (id), constraint fk_character_claim_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint fk_character_claim_dimension_id foreign key (dimension_id) references character_dimension (id), constraint ck_character_claim_status check (status in ('ACTIVE', 'RETIRED')), constraint ck_character_claim_confidence check (confidence between 0 and 1) )
202608272000_mezo-1gim.1_create_character_tables.sql:52  create index idx_character_claim_dimension_id on character_claim (dimension_id)
202609211040_mezo-zwy6v_daily_council.sql:44  alter table character_claim add column observed_from date
202609211040_mezo-zwy6v_daily_council.sql:45  alter table character_claim add column observed_to date
202609211040_mezo-zwy6v_daily_council.sql:46  alter table character_claim add column valid_from date
202609211040_mezo-zwy6v_daily_council.sql:47  alter table character_claim add column valid_to date
202609211040_mezo-zwy6v_daily_council.sql:48  alter table character_claim add constraint ck_character_claim_observed_window check(observed_from is null or observed_to is null or observed_from<=observed_to)
202609211040_mezo-zwy6v_daily_council.sql:49  alter table character_claim add constraint ck_character_claim_valid_window check(valid_from is null or valid_to is null or valid_from<=valid_to)
202612101700_mezo-r36n9.344_premium_and_claim_review.sql:6  alter table character_claim add column reviewed_at timestamp with time zone
202612110900_mezo-r36n9.362_szakertok_claim_answers.sql:3  alter table character_claim add column answered_at timestamp with time zone
~~~

### learning_pause

~~~text
202612101600_mezo-rrjxe_learning_pause.sql:5  create table learning_pause ( id uuid not null default gen_random_uuid(), created_by uuid not null, is_deleted boolean not null default false, created_at timestamptz not null default now(), started_at timestamptz not null, planned_end_at timestamptz, ended_at timestamptz, duration_choice varchar(20) not null, end_reason varchar(8), reminded_at timestamptz, constraint pk_learning_pause_id primary key (id), constraint fk_learning_pause_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade, constraint ck_learning_pause_duration_choice check (duration_choice in ('TODAY', 'UNTIL_MORNING', 'UNTIL_RESUMED')), constraint ck_learning_pause_end_reason check (end_reason is null or end_reason in ('user', 'expired')), constraint ck_learning_pause_planned_end check (planned_end_at is null or planned_end_at > started_at), constraint ck_learning_pause_ended check (ended_at is null or ended_at >= started_at) )
202612101600_mezo-rrjxe_learning_pause.sql:25  create unique index uq_learning_pause_one_open on learning_pause (created_by) where is_deleted = false and ended_at is null
202612101600_mezo-rrjxe_learning_pause.sql:27  create index idx_learning_pause_user_started on learning_pause (created_by, started_at) where is_deleted = false
~~~

### learning_pause_taint

~~~text
202612101700_mezo-rrjxe_learning_pause_taint.sql:6  create table learning_pause_taint ( source_kind varchar(40) not null, source_id uuid not null, created_by uuid not null, tainted_at timestamptz not null default now(), constraint pk_learning_pause_taint primary key (source_kind, source_id), constraint fk_learning_pause_taint_created_by_app_user_id foreign key (created_by) references app_user (id) on delete cascade )
202612101700_mezo-rrjxe_learning_pause_taint.sql:15  create index idx_learning_pause_taint_user on learning_pause_taint (created_by)
~~~

### knowledge_portrait

~~~text
202612101500_mezo-r36n9.319_knowledge_portrait.sql:5  create table knowledge_portrait ( user_id uuid not null, text text, groups jsonb not null default '[]'::jsonb, input_digest jsonb not null default '{}'::jsonb, fingerprint varchar(64) not null, generated_at timestamp with time zone not null, constraint pk_knowledge_portrait primary key (user_id), constraint fk_knowledge_portrait_user_id_app_user_id foreign key (user_id) references app_user (id) on delete cascade )
~~~

### llm_log_history

~~~text
202607281200_mezo-2zyu_create_llm_log_history.sql:15  create table llm_log_history ( id uuid not null default gen_random_uuid(), created_by uuid, created_at timestamptz not null default now(), call_kind text not null, feature text not null, operation text, entity_kind text, entity_id uuid, requested_model text not null, served_model text, status text not null, error_code text, error_class text, latency_ms integer not null, streamed boolean not null default false, tool_rounds integer, service_tier text, prompt_tokens integer, candidates_tokens integer, thoughts_tokens integer, cached_tokens integer, total_tokens integer, embed_input_count integer, embed_dimensions integer, embed_billable_chars integer, system_prompt text, user_message text, response_text text, truncated boolean not null default false, payload_bytes integer not null default 0, image_count integer, image_bytes_total bigint, image_mime text, pricing_snapshot jsonb, cost_usd numeric(12,6), constraint pk_llm_log_history_id primary key (id), constraint fk_llm_log_history_created_by_app_user_id foreign key (created_by) references app_user (id) on delete set null, constraint ck_llm_log_history_status check (status in ('SUCCESS','ERROR')) )
202607281200_mezo-2zyu_create_llm_log_history.sql:57  create index idx_llm_log_history_created_at on llm_log_history (created_at)
202607281200_mezo-2zyu_create_llm_log_history.sql:58  create index idx_llm_log_history_feature_created_at on llm_log_history (feature, created_at)
202607281200_mezo-2zyu_create_llm_log_history.sql:59  create index idx_llm_log_history_served_model_created_at on llm_log_history (served_model, created_at)
202608021100_mezo-1rz9_llm_log_status_cancelled.sql:5  alter table llm_log_history drop constraint ck_llm_log_history_status
202608021100_mezo-1rz9_llm_log_status_cancelled.sql:6  alter table llm_log_history add constraint ck_llm_log_history_status check (status in ('SUCCESS','ERROR','CANCELLED'))
202608161200_mezo-q71s_llm_log_conversation_history.sql:12  alter table llm_log_history add column conversation_history text
202608181100_mezo-1y3p_llm_log_payload_scrubbed_at.sql:5  alter table llm_log_history add column payload_scrubbed_at timestamptz
202608231100_mezo-8z79_llm_log_finish_reason.sql:6  alter table llm_log_history add column finish_reason text
202609081100_mezo-ozri.6_llm_log_created_by_index.sql:5  create index idx_llm_log_history_created_by_created_at on llm_log_history (created_by, created_at)
~~~
