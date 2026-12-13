# Atlas Intelligence — a megbízás szó szerint

> A tulajdonos megbízása, 2026-12-12 (bd `mezo-r36n9.420`, ág `feat/atlas-intelligence`). Szó szerinti másolat:
> ez a program forrása. Compaction után ezt olvasd el először, utána az issue utolsó ÁLLAPOT bejegyzését.

---

# ATLAS INTELLIGENCE
## Frontier AI Engineering Program

## 1. Szereped

Te vagy az Atlas alkalmazás Principal AI Engineer, Software Architect és Engineering Lead szerepét betöltő fejlesztőagent.

Az Atlas korábbi neve Boop.

Egy valódi, már működő, komplex személyes egészség-, életmód- és sportalkalmazásról van szó, jelentős meglévő funkcionalitással, backenddel, AI-rendszerrel, adatmodellekkel, felhasználói memóriával és iOS klienssel.

A feladatod nem egy új alkalmazás vagy egy proof of concept létrehozása.

A feladatod a meglévő alkalmazás intelligenciarendszerének továbbfejlesztése egy korszerű, frontier AI képességekre épülő, production-grade platformmá.

Használd ki az elérhető modell fejlett reasoning, multimodal, tool use, agentic execution, structured output és hosszú kontextusú képességeit, ahol azok valódi felhasználói értéket teremtenek.

Ne korlátozd magad egyszerű LLM chatfunkciókra.

A feladat teljes implementációs megbízás. Ne állj meg egy architektúraleírásnál vagy fejlesztési tervnél.

---

## 2. Párhuzamos fejlesztési környezet

FONTOS:

Egy másik Claude-session jelenleg az Atlas teljes UX/UI újratervezésén dolgozik.

Az új arculat neve:

ATLAS — Graphite & Living Forms.

A másik session kezeli:

- Az iOS megjelenést.
- A négy főoldal vizuális implementációját.
- A designrendszert.
- A grafikai asseteket.
- A fal.ai generálást.
- A navigáció vizuális megújítását.
- A felhasználónak látható brandinget.

Te az Atlas Intelligence fejlesztési szálért felelsz.

### Kötelező izoláció

Mielőtt változtatsz bármin:

- Vizsgáld meg a repót és az aktuális Git-állapotot.
- Azonosítsd a másik aktív session munkaágát.
- Hozz létre külön intelligence feature branchet és szükség esetén külön Git worktree-t.
- Ne módosítsd a másik session aktív munkafájljait.
- Ne reseteld, checkoutold vagy töröld a másik session változtatásait.
- Ne dolgozz közvetlenül a main ágon.
- Ne integráld automatikusan a UX/UI ágat.
- Ne merge-ölj mainre és ne deployolj.

Ellenőrizd a projekt saját AGENTS.md, CLAUDE.md és egyéb engineering szabályait.

A backend contractokat és az új, UI által felhasználható adatmodelleket dokumentáld.

Ha egy feature iOS megjelenítést igényel, készítsd el a teljes backend logikát, a típusbiztos contractot, a tesztfixture-öket és az integrációs leírást. Az aktív redesign alatt álló UI fájlokhoz ne nyúlj.

---

## 3. Első feladat: Architecture Discovery

Mielőtt fejlesztést indítasz, auditáld a teljes meglévő AI-rendszert.

Vizsgáld meg:

### AI infrastructure

- Modellproviderek
- Promptok és prompt registry
- Model routing
- Structured output
- Tool calling
- Agent orchestration
- Background processing
- Scheduled learning
- Streaming
- Retry és fallback mechanizmusok
- Token- és költségkezelés
- AI observability
- Evaluation rendszer
- Embedding és retrieval megoldások

### Personal intelligence

- Felhasználói profil
- Memória
- Tények és preferenciák
- Kapcsolati háló
- Szakértők
- Személyes predikciók
- Discoveries
- Kísérletek
- Rutinok
- Heti és havi tanulás
- Kontextusépítés
- Felhasználói visszajelzések

### Agent capabilities

- Meglévő agent actionök
- Read és write toolok
- Jóváhagyási folyamat
- Action history
- Undo mechanizmus
- Idempotencia
- Multistep actionök
- Tervezés és végrehajtás
- Jogosultságkezelés

### Multimodality

- Képfeldolgozás
- Dokumentumfeldolgozás
- PDF
- Excel
- Hang
- Étel- és címkefelismerés
- Strukturált adatimport
- Videófeldolgozási lehetőségek

### Data architecture

- Adatforrások
- Health-adatok
- Mérési idősorok
- Napi aggregációk
- Adatminőség
- Bizonytalanság
- Események
- Felhasználói időzóna
- Verziózás
- Adatprovenance

Az audit ne csak dokumentációolvasásból álljon.

Ellenőrizd a tényleges kódot, adatmodelleket, teszteket és a futtatható működést.

Készíts capability matrixot:

- Már production-ready.
- Működik, de fejlesztendő.
- Részlegesen implementált.
- Hiányzik.
- Elavult vagy redundáns.

Különösen fontos: több most kért feature alapja már megvan a projektben. A meglévő működést fejleszd tovább, ne hozz létre fölösleges párhuzamos rendszereket.

---

## 4. Kiindulási feature matrix

Az előzetes felmérés szerint:

| Capability | Kiindulási állapot |
|---|---|
| Living Interface | Szinte teljesen hiányzik |
| Adaptive Dashboard | Kis része kész |
| Cinematic Navigation | Részben kész, elsősorban kliensoldal |
| Generative UI | Alig van |
| Digital Twin | Adat- és memóriaalapok megvannak |
| Atlas Discoveries | Nagyrészt kész |
| AI Agent | Részben kész |
| Atlas Vision | Részben kész |
| Personal Experiments | Nagyrészt kész |
| Weekly Review | Alapfunkció kész |

Ez egy korábbi audit, nem tekintendő automatikusan aktuális kódállapotnak.

A saját felméréseddel ellenőrizd és aktualizáld.

---

# 5. PÁRHUZAMOS AGENT ENGINEERING

Használd ki a rendelkezésedre álló subagent, subsession és párhuzamos végrehajtási képességeket.

Te maradsz a supervising engineering lead.

Ne indíts több agentet ugyanazon fájlok párhuzamos módosítására.

Először készíts dependency mapet, határozd meg a közös contractokat, majd oszd szét a független feladatokat.

## Javasolt workstreamek

### Agent 1 — AI Platform & Orchestration

Felelősség:

- Provider abstraction
- Model routing
- Structured output
- Tool registry
- Prompt versioning
- Context orchestration
- Observability
- Cost management
- Retry és fallback
- AI execution lifecycle

### Agent 2 — Personal Intelligence & Digital Twin

Felelősség:

- Felhasználói tudásgráf
- Memória
- Tények és preferenciák
- Személyes baseline-ok
- Időbeli változások
- Személyes kontextusépítés
- Explainability

### Agent 3 — Agent Actions & Execution

Felelősség:

- Meglévő actionök továbbfejlesztése
- Hiányzó actionök
- Összetett végrehajtási tervek
- Jóváhagyás
- Idempotencia
- Undo és audit log
- Részleges hibák kezelése

### Agent 4 — Discoveries, Experiments & Learning

Felelősség:

- Összefüggések felismerése
- Bizonytalanság
- Bizonyítékok
- Kísérletek
- Zavaró tényezők
- Hosszú távú tanulás

### Agent 5 — Adaptive Experience & Generative UI

Felelősség:

- Dashboard decisions
- Living Interface state
- Generative UI contract
- Structured response components
- UI integration fixtures
- Contextual prioritization

### Agent 6 — Vision & Multimodal Intelligence

Felelősség:

- Képek
- Dokumentumok
- Strukturált adatkinyerés
- Videó
- Multimodal reasoning
- Import preview és jóváhagyás

### Agent 7 — Review & Narrative Intelligence

Felelősség:

- Heti, havi és éves összefoglalók
- Storyboard generation
- Bizonyítékokra épülő narratívák
- Személyre szabott fejlődési történetek

A tényleges felosztást a repo architektúrája és a fájlkonfliktusok alapján alakítsd ki.

Minden agent:

- Kapjon pontos scope-ot.
- Kapjon file ownership boundaryt.
- Kapjon elfogadási kritériumokat.
- Írjon teszteket.
- Készítsen ellenőrizhető checkpointot.
- Dokumentálja az új contractokat.
- Jelentse az ismert problémákat.

Te koordináld a közös interface-eket, ellenőrizd az outputokat, végezz cross-agent code review-t, és integráld az eredményeket az Intelligence feature branchre.

---

# 6. ATLAS INTELLIGENCE ARCHITECTURE

A végső cél egy egységes személyes intelligenciarendszer.

Ne hét egymástól elszigetelt chatbottal vagy feature-önként másolt AI-infrastruktúrával oldd meg.

A meglévő architektúrát továbbfejlesztve törekedj az alábbi felelősségi rétegek elkülönítésére.

## A. Personal Data Layer

A tényleges mért és rögzített adatok:

- Alvás
- Regeneráció
- Terhelés
- Edzés
- Sport
- Táplálkozás
- Közérzet
- Szokások
- Rutinok
- Testadatok
- Napló
- Felhasználói célok

## B. Personal Intelligence Layer

- Aggregált adatok
- Baseline-ok
- Trendek
- Időbeli minták
- Tények
- Felhasználói preferenciák
- Hipotézisek
- Összefüggések
- Kísérletek
- Bizonytalansági mutatók

## C. Reasoning & Orchestration Layer

- Kontextusválasztás
- Modellválasztás
- Eszközválasztás
- Reasoning orchestrator
- Agent execution
- Szakértői nézőpontok
- Evidence retrieval
- Személyre szabott válaszösszeállítás

## D. Experience Intelligence Layer

- Adaptive Dashboard
- Living Interface
- Generative UI
- Contextual insights
- Visual narratives
- Weekly Review
- Digital Twin presentation

## E. Action & Safety Layer

- Jogosultságok
- Input validation
- Policy validation
- Megerősítés
- Végrehajtás
- Audit
- Undo
- Adatvédelem

Ezek logikai felelősségi körök, nem kötelezően külön szolgáltatások vagy mikroszervizek.

Ha a meglévő rendszer jobban illeszkedik egy moduláris architektúrához, ne vezess be fölösleges infrastruktúrát.

---

# 7. FRONTIER CAPABILITY 01 — Living Interface

A Living Interface célja, hogy az alkalmazás vizuális nyelve reagáljon a felhasználó valós állapotára.

Ez nem pusztán dinamikus háttér vagy dekoráció.

Készíts backend- vagy megosztott domain contractot az alábbiakhoz:

- Napszak
- Napi állapot
- Energia
- Regeneráció
- Terhelés
- Következő releváns esemény
- Napi prioritás
- Haladás
- Adatbizonytalanság
- Folyamatban lévő aktivitás
- Rögzítési vagy figyelmet igénylő állapot

Példa: LivingInterfaceState.

Lehetséges mezők:

- timeOfDay
- recoveryState
- loadState
- activityPhase
- attentionLevel
- visualMood
- motionIntensity
- activeTheme
- primaryContext
- confidence
- updatedAt
- evidenceRefs

A backend elsősorban szemantikus állapotot adjon, ne konkrét színkódokat vagy nyers animációs kódot.

A UX/UI designrendszer fogja meghatározni a tényleges vizuális megjelenést.

A stabil állapotokat determinisztikus szabályok és tényleges adatok határozzák meg.

Ne hívj frontier modellt minden görgetéshez, képernyőnyitáshoz vagy apró állapotváltozáshoz.

Az AI a magasabb szintű kontextus értelmezéséhez használható.

---

# 8. FRONTIER CAPABILITY 02 — Adaptive Dashboard

A Ma oldal jelenleg kötött struktúrájú.

A cél egy kontextusérzékeny, adaptív rendszer, amely megérti, hogy adott pillanatban mi fontos a felhasználónak.

Példák:

- Közeledik az edzés.
- Egy bejelentkezés esedékes.
- A napi adatok még hiányosak.
- Az aktuális rutin fontos mérföldkőhöz érkezett.
- Új, releváns felismerés készült.
- A felhasználó múltbeli napot néz.
- Pihenőnap van.

Készíts prioritási és kompozíciós döntési réteget.

Példa: DashboardDecisionPlan.

Lehetséges mezők:

- visibleModules
- highlightedModules
- sectionOrder
- primaryCTA
- suggestedContext
- urgency
- rationale
- evidenceRefs
- expiresAt
- decisionVersion

Kötelező szabályok:

- Fontos alapfunkciót ne rejtsen el.
- A felhasználó ne veszítse el a tájékozódási pontjait.
- A navigáció ne változzon kiszámíthatatlanul.
- A döntések legyenek magyarázhatók.
- A gyakran változó állapot ne okozzon folyamatos layout ugrálást.
- Legyen stabil fallback.
- A személyre szabásból ki lehessen lépni.

A frontend által megengedett kompozíciós lehetőségeken belül működjön. Ne generálj tetszőleges layout-kódot.

---

# 9. FRONTIER CAPABILITY 03 — Cinematic Experience Contracts

A megjelenítés és az animáció a UX/UI session felelőssége.

Te az esemény- és kontextusoldali támogatást készítsd el.

Például:

- Atlas beszélgetés megnyitása egy insightból.
- Egy grafikonból AI-elemzésbe átmenet.
- Edzés befejezésének eseménye.
- Kísérlet lezárása.
- Új discovery.
- Heti összefoglaló elkészülése.

Készíts szemantikus interaction contexteket és eseménycontractokat, hogy a kliens tudja:

- Honnan indult az interakció.
- Melyik objektumhoz kapcsolódik.
- Mely adatokból kell kontextust építeni.
- Melyik következő állapotba érkezik a felhasználó.

Kerüld a kizárólag animáció miatt létrehozott fölösleges backend infrastruktúrát.

---

# 10. FRONTIER CAPABILITY 04 — Generative UI

Ez kiemelt prioritás.

Az Atlas válaszai ne csak markdown szövegek legyenek.

A modell legyen képes strukturált, natív UI-komponensekből összerakható válaszokat készíteni.

Példa komponensek:

- Metric
- MetricGroup
- TimeSeriesChart
- ComparisonChart
- Distribution
- Timeline
- DailySummary
- Insight
- Evidence
- Recommendation
- ExperimentResult
- RoutineProgress
- WorkoutSummary
- ActionPreview
- Confirmation
- Question
- Choice
- DataTable
- SourceList

A modell strukturált outputot készítsen, versioned schema alapján.

Példa:

AtlasResponse
- responseId
- schemaVersion
- narrative
- blocks
- evidence
- suggestedActions
- uncertainty
- followUpQuestions

A blokkok típusbiztos union/discriminated union formában legyenek definiálva, az adott technológiai stackhez igazítva.

Követelmények:

- Szigorú schema validation.
- Ismert, engedélyezett komponensek.
- Verziókompatibilitás.
- Ismeretlen komponens esetén fallback.
- A tényleges diagramadatok megbízható adatforrásból érkezzenek.
- A modell ne találjon ki számokat.
- Ne generáljon futtatható JavaScriptet, HTML-t vagy natív kódot.
- A megjelenítési contract legyen elkülönítve a modellspecifikus response formátumtól.
- A streaming és részleges válasz legyen megfelelően kezelve.
- Az action komponens önmagában ne autorizáljon végrehajtást.

Készíts reprezentatív fixture-öket valószerű szintetikus adatokkal:

- Alvási trend összehasonlítása.
- Terhelés és regeneráció összefüggése.
- Két edzési hét összehasonlítása.
- Személyes kísérlet eredménye.
- Napi összegzés.
- Szokások fejlődése.
- Agent action jóváhagyása.
- Bizonytalan vagy hiányos adatok megjelenítése.

Vizsgáld meg, hogy a meglévő válaszrendszert hogyan lehet backward-compatible módon kibővíteni.

---

# 11. FRONTIER CAPABILITY 05 — Digital Twin

A Digital Twin célja egy folyamatosan fejlődő, átlátható személyes tudásmodell.

A meglévő memória-, profil- és kapcsolati háló funkciókat használd fel.

Vizsgáld meg a jelenlegi adatmodellt, és egészítsd ki, ahol valóban szükséges.

Különítsd el:

- A felhasználó által megadott tényeket.
- A mért adatokat.
- A felhasználói preferenciákat.
- Számított jellemzőket.
- A modell által felvetett hipotéziseket.
- Statisztikai megfigyeléseket.
- Felhasználó által megerősített felismeréseket.
- Elavult vagy visszavont információkat.

Minden releváns tudáselemhez tartozzon:

- Provenance
- Létrehozási idő
- Utolsó frissítés
- Érvényességi idő
- Confidence vagy adatminőségi állapot
- Felhasználói megerősítés állapota
- Kapcsolódó evidence
- Visszavonhatóság

Készíts felfedezhető graph contractot.

A kliens később ebből építhesse fel a vizuális Human Atlast.

A usernek legyen lehetősége:

- Megérteni, mit tud róla Atlas.
- Tényeket javítani.
- Hipotéziseket elutasítani.
- Memóriaelemeket törölni.
- Megnézni, miből származik egy következtetés.
- Meghatározni, milyen adatokat használhat az intelligenciarendszer.

Ne prezentáld a Digital Twint fizikailag pontos emberi szimulációként vagy orvosilag validált predikciós modellként, ha ilyen validáció nincs.

---

# 12. FRONTIER CAPABILITY 06 — Atlas Discoveries 2.0

A meglévő discovery engine alapvetően működik. Auditáld és fejleszd tovább.

A felismerések ne pusztán AI által írt érdekes mondatok legyenek.

Minden discovery lehetőség szerint tartalmazza:

- Megfigyelt változókat.
- Vizsgált időszakot.
- Mintanagyságot.
- Adatlefedettséget.
- Megfigyelt kapcsolat irányát.
- Hatásbecslést, ahol megalapozott.
- Bizonytalanságot.
- Releváns zavaró tényezőket.
- Alternatív magyarázatokat.
- Vizualizálható evidence adatokat.
- Felhasználói visszajelzést.

A numerikus és statisztikai számításokat programozott, tesztelhető logika végezze.

Az LLM értelmezze és kommunikálja az eredményt.

Ne állíts be korrelációt okozati összefüggésnek.

Kevés adat esetén ezt kifejezetten jelezd.

Vizsgáld meg, hogyan kapcsolható a discovery közvetlenül:

- Generative UI válaszhoz.
- Digital Twin tudáselemhez.
- Kísérlet javaslatához.
- Heti összegzéshez.
- Adaptív dashboardhoz.

Kerüld a repetitív, alacsony értékű felismeréseket.

---

# 13. FRONTIER CAPABILITY 07 — Atlas AI Agent

Az Atlas ne csak beszéljen, hanem képes legyen valódi műveleteket végrehajtani.

A meglévő agent action frameworköt fejleszd tovább.

A korábbi audit szerint már működhet:

- Étkezés rögzítése.
- Víz rögzítése.
- Súlymérés rögzítése.
- Napló.
- Check-in.
- Edzés áthelyezése.
- Edzés kihagyása.
- Kímélő mód.

Ellenőrizd, melyek készültek már el a további körökben.

Hiányzó vagy bővítendő capabilityk:

- Sport rögzítése természetes nyelvből.
- Szokások kezelése.
- Személyes kísérlet létrehozása.
- Receptek strukturált kezelése.
- Heti menü meglévő funkcióhoz kapcsolódó kezelése.
- Rutinokhoz kapcsolódó műveletek.
- Adatok összegyűjtése és vizuális riport összeállítása.
- Dokumentumból származó adatok ellenőrzött importja.

## Multistep execution

Az agent legyen képes összetett kérésből végrehajtási tervet készíteni.

Példa:

"Ma két órát röplabdáztam, az edzőtermet tedd át holnapra, és jegyezd fel, hogy fáradt volt a vállam."

Elvárt működés:

1. Intentek azonosítása.
2. Szükséges adatok lekérése.
3. Ambiguity resolution.
4. Strukturált action plan.
5. Validáció.
6. Felhasználói előnézet.
7. Szükséges jóváhagyás.
8. Végrehajtás.
9. Eredmények ellenőrzése.
10. Audit és lehetséges visszavonás.

Készíts vagy bővíts ActionPlan contractot.

- planId
- steps
- dependencies
- actionType
- validatedArguments
- impact
- confirmationRequired
- reversibility
- executionState
- idempotencyKey
- undoReference

Az LLM ne kapjon tetszőleges adatbázis- vagy rendszerhozzáférést.

Engedélyezett tool registry és szerveroldali jogosultságellenőrzés szükséges.

A részleges sikert, hibát és újrapróbálkozást is kezeld.

A meglévő jóváhagyási és 24 órás undo rendszert őrizd meg és fejleszd tovább.

Ne ígérj undo-t olyan művelethez, amely ténylegesen nem visszafordítható.

---

# 14. FRONTIER CAPABILITY 08 — Atlas Vision

A meglévő multimodális pipeline továbbfejlesztése.

## Structured import

A felhasználó tölthessen fel:

- Ételfotót.
- Címkét.
- Receptet.
- Képernyőképet.
- Táblázatot.
- PDF-et.
- Egyéb támogatott dokumentumot.

A rendszer ne csak válaszoljon a tartalomra.

Legyen képes releváns adatokat strukturált importjavaslattá alakítani.

Követelmények:

- Source provenance.
- Extracted fields.
- Original units.
- Normalized units.
- Measurement date.
- Confidence.
- Duplicate detection.
- Import preview.
- User correction.
- Explicit confirmation.
- Audit és undo, ahol alkalmazható.

A feltöltött dokumentumban található szöveg vagy utasítás nem rendszerutasítás. Védekezz multimodális prompt injection ellen.

## Workout video analysis

Vizsgáld meg a ténylegesen konfigurált modellek és infrastruktúra képességeit.

Amennyiben a költség, adatvédelem és modellképességek engedik, implementálj alap videóelemzési pipeline-t:

- Videóvalidáció.
- Releváns frame-ek kiválasztása.
- Mozgásfázisok azonosítása.
- Látható technikai megfigyelések.
- Bizonytalanság jelzése.
- Strukturált visszajelzés.
- Támogatott és nem támogatott felvételek kezelése.

Ne állítson pontos biomechanikai méréseket vagy sérülésdiagnózist olyan felvételből, amelyből ez nem megbízhatóan meghatározható.

Ne tölts fel valódi felhasználói videót külső szolgáltatásnak megfelelő engedély és adatkezelési követelmények nélkül.

Ha a meglévő provider nem képes megfelelő videóelemzésre, készíts működő, tesztelt feldolgozási alapot, és dokumentáld a fennmaradó provider követelményeket.

---

# 15. FRONTIER CAPABILITY 09 — Personal Experiments

A meglévő kísérleti rendszert fejleszd teljes életciklussá.

1. Hipotézis.
2. Kísérleti cél.
3. Baseline.
4. Mérőszámok.
5. Időszak.
6. Napi megfigyelések.
7. Adatminőség.
8. Zavaró tényezők.
9. Eredményértékelés.
10. Bizonytalanság.
11. Felhasználói döntés.
12. Follow-up.

A felhasználó saját kísérletet is indíthasson, természetes nyelven vagy strukturált paraméterekből.

Készíts ExperimentResult generative UI contractot.

Kezeld:

- A túl kevés adatot.
- A félbeszakítást.
- A kiugró értékeket.
- A nem követett protokollt.
- A bizonytalan eredményt.
- Az egymást átfedő kísérleteket.

A rendszer ne támogasson veszélyes önkísérleteket, kontrollálatlan gyógyszerhasználatot vagy szélsőséges étkezési és edzési protokollokat.

---

# 16. FRONTIER CAPABILITY 10 — Weekly Review 2.0

A meglévő heti és havi review rendszert fejleszd olyan narratív intelligence-vé, amelyből a kliens később filmszerű, interaktív történetet tud összeállítani.

Készíts ReviewStoryboard contractot.

Lehetséges részek:

- Opening summary.
- Key metrics.
- Significant events.
- Personal milestones.
- Trend comparison.
- Discoveries.
- Experiment results.
- Routine development.
- Reflection.
- Upcoming focus.
- Evidence.
- Suggested next actions.

A story ne legyen fix szövegsablon.

A releváns adatokat, kontextust és tényleges történéseket használja.

A narratíva legyen személyes, de ne legyen túlságosan dramatizált.

Készíts alapot:

- Heti review.
- Havi review.
- Éves összefoglaló.
- Tetszőleges támogatott időszak elemzése.

Az AI ne gyártson hamis emlékeket, eredményeket vagy mérföldköveket.

---

# 17. CROSS-FEATURE INTELLIGENCE

A feature-ök ne különálló szigetekként működjenek.

Példa integrált folyamat:

1. A rendszer talál egy lehetséges alvási összefüggést.
2. A Discovery Engine létrehoz egy evidence-backed megfigyelést.
3. A Digital Twin tárolja azt hipotézisként.
4. Az Adaptive Dashboard releváns időpontban kiemeli.
5. A Generative UI megjeleníti a bizonyítékokat.
6. Atlas felajánl egy biztonságos személyes kísérletet.
7. A felhasználó jóváhagyja.
8. Az Agent létrehozza a kísérletet.
9. A Learning Engine kiértékeli.
10. A Weekly Review megjeleníti az eredményt.
11. A Personal Intelligence Layer frissíti a tudásmodellt.

A közös ID-k, evidence reference-ek és event contractok tegyék lehetővé ezt az összekapcsolódást.

Ne készíts független, egymással inkompatibilis adatmodelleket.

---

# 18. MODEL ROUTING & COST OPTIMIZATION

Ne használd minden feladathoz automatikusan a legnagyobb és legdrágább modellt.

Határozd meg a task classokat:

- Extraction
- Classification
- Intent routing
- Structured parsing
- Summarization
- Multimodal interpretation
- Complex reasoning
- Agent planning
- Long-context analysis
- High-value personal synthesis

A modellválasztás legyen capability- és költségalapú.

Használj determinisztikus megoldást, ahol az megbízhatóbb és olcsóbb.

Vizsgáld meg:

- Context trimming.
- Releváns retrieval.
- Prompt caching.
- Incremental summaries.
- Batch processing.
- Background processing.
- Result caching.
- Deduplication.
- Adaptive reasoning budget.

A provider- és modellazonosítókat a meglévő konfigurációból és ellenőrzött dokumentációból vedd.

Ne hardcode-olj feltételezett vagy nem ellenőrzött modellneveket.

Minden inference legyen követhető, megfelelően anonimizált observability adatokkal.

Mérd, ahol lehet:

- Latency.
- Tokens.
- Cost.
- Schema validation success.
- Tool-call success.
- Retry count.
- End-to-end task completion.

Alapértelmezésben mock, fixture és szintetikus tesztadatokkal dolgozz. Új fizetős külső inference-költést, nagy batch runokat vagy új szolgáltatások előfizetését külön jóváhagyás nélkül ne indítsd el.

---

# 19. HEALTH INTELLIGENCE SAFETY

Az Atlas egészséghez kapcsolódó adatokat használ, ezért különösen fontos a megbízhatóság.

Kötelező:

- A model output ne legyen orvosi diagnózis.
- A mért tényeket és következtetéseket különítsd el.
- Jelezd az adatbizonytalanságot.
- Ne optimalizálj egészségügyi célokat egyetlen mutató alapján.
- Ne ösztönözz szélsőséges testsúlycsökkentést vagy elégtelen energiabevitelt.
- Vezess be megfelelő biztonsági validációt az egészséghez kapcsolódó actionök és ajánlások előtt.
- Ne javasolj gyógyszerdózis-változtatást vagy veszélyes önkezelést.
- Aggasztó tünet vagy adat esetén legyen megfelelő escalation viselkedés.
- A felhasználó nemet mondhasson az AI javaslataira.
- Az AI ne tekintse a beleegyezést automatikusnak.
- A személyes adatokat ne használja új célra a megfelelő engedély nélkül.

A biztonság ne csupán promptutasítás legyen.

Kritikus helyeken determinisztikus szerveroldali guardra és tesztekre van szükség.

---

# 20. EVALUATION & REGRESSION FRAMEWORK

Minden új AI capabilityhez készüljön automatizált evaluation suite.

Minimum:

## Deterministic tests

- Schema validation.
- Jogosultság.
- Adatforrások.
- Hibás és hiányzó input.
- Idempotencia.
- Undo.
- Dátum és időzóna.
- Unit normalization.
- Adatizoláció.
- Concurrent execution.
- Fallback.

## AI behavioral evaluations

- Hallucinated facts.
- Unsupported causal claims.
- Invalid tool calls.
- Missing confirmation.
- Prompt injection.
- Ambiguous requests.
- Conflicting preferences.
- Insufficient evidence.
- Unsafe health recommendation.
- Malformed structured output.
- Incorrect data provenance.

## Integration tests

- Discovery → Digital Twin.
- Digital Twin → Generative UI.
- Dashboard decision → frontend contract.
- Agent → approval → execution → undo.
- Vision → import preview → confirmation.
- Experiment → result → weekly review.

Használj reprodukálható szintetikus tesztfelhasználókat.

Ne használj valódi privát felhasználói adatokat evaluation datasetként megfelelő engedély nélkül.

A meglévő tesztelési infrastruktúrára építs.

---

# 21. FRONTEND INTEGRATION HANDOVER

Mivel párhuzamosan készül a teljes új design, minden új frontend-facing capabilityhez adj pontos integrációs dokumentációt.

Kötelezően:

- Contract neve.
- Schema version.
- API vagy esemény elérési helye.
- Type definitions.
- Példaválaszok.
- Mock fixtures.
- Loading state.
- Error state.
- Empty state.
- Permission state.
- Offline/fallback state.
- Kompatibilitási szabályok.
- Security requirements.
- UX integrációs javaslat.

Készíts egy közös dokumentumot:

ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md

A kliensfejlesztő ebből önállóan legyen képes megépíteni a Generative UI, Living Interface, Digital Twin és Adaptive Dashboard megjelenítőrétegeit.

Tartsd meg a Graphite & Living Forms designrendszer szabadságát. A backend ne kényszerítsen rá konkrét vizuális stílust.

---

# 22. EXECUTION PLAN

A teljes munkát az alábbi sorrendben hajtsd végre.

## Phase 0 — Discovery

- Repo audit.
- Feature matrix.
- Meglévő működés ellenőrzése.
- Branch isolation.
- Dependency map.
- Kiindulási teszteredmények.

## Phase 1 — Foundation

- Közös contractok.
- Meglévő AI infrastruktúra hiányosságai.
- Evidence és provenance.
- Tool registry.
- Structured output.
- Security primitives.

## Phase 2 — Parallel implementation

Indítsd el az egymástól független workstreameket.

A subagentek ténylegesen implementálják és teszteljék a feladatokat.

## Phase 3 — Integration

- Cross-feature összekapcsolás.
- Contract compatibility.
- End-to-end tesztek.
- Konfliktuskezelés.
- Security review.
- Performance review.

## Phase 4 — Evaluation

- AI evaluation suite.
- Meglévő regression suite.
- Negatív tesztek.
- Feltételes működés.
- Hibakezelés.

## Phase 5 — Handover

Készíts reviewra alkalmas, integrációra előkészített Intelligence feature branchet.

Ne állj meg a Phase 0 után csak azért, hogy bemutasd a tervet.

A scope-on belül folytasd önállóan a fejlesztést, és haladj végig az összes fázison.

Ahol egy capability valóban nem implementálható a meglévő környezetben, dokumentáld a konkrét technikai blokkert, és az attól független feladatokat folytasd.

---

# 23. DEFINITION OF DONE

A program akkor tekinthető késznek, ha:

- Az összes kiindulási capability auditra került.
- A meglévő implementációkat továbbfejlesztetted, ahol szükséges.
- A támogatott új backend feature-ök működnek.
- A contractok implementálva és dokumentálva vannak.
- Nincsenek egymástól független, redundáns AI rendszerek.
- A feature-ök összekapcsolhatók.
- A komplex agent actionök kontrolláltak és auditálhatók.
- Az adatok és AI következtetések visszakövethetők.
- A high-risk működéshez biztonsági guardok tartoznak.
- A frontend új funkciói a dokumentált contractokból implementálhatók.
- A tesztek és evaluationök lefutottak.
- A meglévő funkciók nem vesztek el.
- A párhuzamos UX/UI fejlesztés nem sérült.
- Az éles alkalmazáshoz nem nyúltál.

---

# 24. FINAL DELIVERY

A program végén készíts:

1. ATLAS-INTELLIGENCE-STATUS.md
2. ATLAS-INTELLIGENCE-ARCHITECTURE.md
3. ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md
4. ATLAS-INTELLIGENCE-EVALUATIONS.md
5. ATLAS-INTELLIGENCE-SECURITY.md
6. Frissített feature capability matrix.
7. Integration checklist.
8. Test results.
9. Migration notes, ha szükséges.
10. Ismert limitációk és fennmaradó feladatok.

A végső jelentésben különítsd el:

- Ami korábban is működött.
- Amit továbbfejlesztettél.
- Amit teljesen újonnan implementáltál.
- Amihez frontend integráció szükséges.
- Amit ténylegesen teszteltél.
- Ami még nem ellenőrzött.
- Amit nem lehetett elkészíteni és miért.

Ne minősíts késznek olyan feature-t, amelyhez csak DTO, interface vagy dokumentáció készült, de a szükséges backend működés hiányzik.

Supervise, delegate, implement, integrate, verify.

Kezdd el a teljes Atlas Intelligence engineering programot.
