# ATLAS · Horizont — a megbízás (szó szerint)

> A tulajdonos 2026-12-13-án beillesztett megbízása ehhez a designkísérlethez, változtatás nélkül (a szöveg azonos a
> testvér-kísérletek megbízásával; innen a 11. sortól). Egy referenciakép tartozik hozzá:
> [kepek/referencia.webp](kepek/referencia.webp) — ibolya–borostyán „sci-fi produktivitás” tábla: világos levendula
> és mély éjkék panelek egymás mellett, festett más-világ tájak (kristályváros, üvegbúra alatti fa, bolygók), kör- és
> pályaábrák, szegmentált fánkdiagram, hatszög-jelvények, széles betűközű nagybetűs címkék.
>
> A tulajdonos két válasza az indulás előtt (2026-12-13):
> - **Képgenerálás: „Legfeljebb 1 dollár”.**
> - **Téma: „Minél hűbben a képhez”** — sci-fi városok, bolygók, űrhajós hangulat az egész appban. (A kérdésben
>   jeleztem: a szint/jelvény elemekhez nincs valódi adat, azokat kihagyom — kitalált mutató nem kerül be.)
>
> Zárómondata: „Ha bármi kérdésed van még most nyugodtan tedd fel, utána pedig dolgozz addig nyugodtan részletesen
> ameddig nincs teljesen kész a demo.”

---


ATLAS — Independent Design Exploration & Implementation
1. Szerepköröd
Dolgozz egyszerre Senior Product Designerként, Principal UX/UI Designerként, Creative Directorként és Senior iOS Engineerként.
A feladatod az ATLAS (korábban Boop) meglévő alkalmazásának teljes vizuális újragondolása a mellékelt designreferenciák alapján.
Nem egyszerű reskin, színcsere, kártyaátrajzolás vagy egy meglévő sablon alkalmazása a cél. Egy önálló, karakteres, prémium minőségű termékélményt kell létrehoznod.
A referencia határozza meg a vizuális irányt. A meglévő alkalmazás határozza meg a funkcionalitást.
Ne örököld automatikusan a jelenlegi alkalmazás vizuális döntéseit. Az információs architektúrát, kompozíciót, vizuális hierarchiát és interakciós mintákat újragondolhatod, amíg minden meglévő funkció, adat és felhasználói útvonal megmarad.
2. A termék megértése
Az ATLAS egy intelligens, személyre szabott egészség-, életmód- és teljesítményplatform, amely összekapcsolja:

* Az alvást és regenerációt.
* A fizikai és mentális terhelést.
* Az edzést és sportot.
* A táplálkozást.
* Az egészségügyi és testadatokat.
* A napi szokásokat.
* A közérzetet és naplózást.
* A hosszú távú rutinokat.
* Az AI-alapú személyes megfigyeléseket.
* A személyes fejlődés különböző területeit.

A termék nem elszigetelt adatok gyűjteménye. Az értéke abban rejlik, hogy értelmezi az adatokat, felismeri az összefüggéseket, és segít a felhasználónak megérteni önmagát.
Az alkalmazás neve ATLAS.
Mielőtt tervezni kezdesz, olvasd el a teljes releváns projektdokumentációt, a meglévő implementációt, a funkcióleltárt és az aktuális Intelligence program specifikációját.
3. Megváltoztathatatlan követelmény: funkcióazonosság
A redesign során egyetlen meglévő funkció sem veszhet el.
Készíts belső auditot az összes érintett képernyőről, amely tartalmazza:

* Megjelenített adatokat és mértékegységeket.
* Számított értékeket.
* Gombokat és interakciókat.
* Navigációs útvonalakat.
* Feltételesen megjelenő tartalmakat.
* Lapozókat.
* Szerkesztési és rögzítési folyamatokat.
* Betöltési és üres állapotokat.
* Hibakezelést.
* Offline működést.
* Jogosultságokat.
* Múltbeli napok megjelenítését.
* Meglévő AI-funkciókat.

A vizuális megjelenítés szabadon változtatható. A mögöttes üzleti logika, adatok és képességek nem.
Nem kell minden adatot egyszerre megjeleníteni. Használhatsz progresszív információfeltárást, összecsukható szekciókat és részletesebb nézeteket, de minden információ maradjon könnyen felfedezhető és elérhető.
Ne növeld indokolatlanul a fontos műveletekhez szükséges koppintások számát.
Ne használj kitalált egészségügyi mutatókat vagy nem támogatott AI-funkciókat azért, mert jól mutatnának a designban.
4. A vizuális referenciák értelmezése
Elemezd a mellékelt referenciákat az alábbiak szempontjából:

* Kompozíció.
* Vizuális hierarchia.
* Színrendszer.
* Tipográfia.
* Térközök.
* Információs sűrűség.
* Formanyelv.
* Grafikai stílus.
* Interaktivitás.
* Felületek és anyaghasználat.
* Érzelmi karakter.
* Márkaidentitás.

Ne pusztán a referencia látható elemeit másold. Értsd meg, mitől működik a vizuális koncepció, és alkoss belőle az ATLAS számára saját designrendszert.
Amennyiben a referencia egy létező alkalmazás, alakíts ki eredeti, vizuálisan megkülönböztethető ATLAS-identitást.
Ez egy önálló designkísérlet. Ne próbáld mindenáron ötvözni a korábbi ATLAS-koncepciókkal, hacsak a mellékelt referencia ezt nem indokolja.
Merj radikálisan eltérő kompozíciókat alkalmazni.
5. Designfilozófia
5.1. Coherence — teljes vizuális koherencia
Az alkalmazás minden képernyője ugyanahhoz a termékhez tartozónak érződjön.
Legyen egységes:

* A fejléc és navigáció.
* A tipográfia.
* Az ikonográfia.
* A gombok és vezérlők.
* A spacing rendszer.
* Az animációk karaktere.
* Az adatvizualizáció.
* A grafikai és illusztrációs rendszer.
* A sheetek, modalok és részletoldalak.
* A világos és sötét megjelenés.

A koherencia nem azt jelenti, hogy minden modulnak ugyanúgy kell kinéznie. Az eltérő funkciók kaphatnak eltérő kompozíciókat, miközben ugyanazt a designnyelvet beszélik.
5.2. Guided Attention — vezetett figyelem
Minden képernyőnek legyen egyértelmű vizuális fókusza.
A felhasználó néhány másodperc alatt értse meg:

1. Mi a legfontosabb információ?
2. Mit jelent ez számára?
3. Mit érdemes most tennie?
4. Hol találja a részleteket?

Használj tudatos méretkülönbségeket, kontrasztot, térközöket, tipográfiát, vizuális csoportosítást és kompozíciós ritmust.
Ne versenyezzen minden szekció a felhasználó figyelméért.
Kerüld a teljes képernyő egyenletes vizuális zajjal való kitöltését.
5.3. Value First — a termék értéke legyen látható
Ne egyszerűen adatokat mutass.
A felület tegye könnyen értelmezhetővé:

* Mi történik a felhasználóval.
* Mi változott.
* Milyen trend látható.
* Mihez képest jó vagy rossz egy érték.
* Miért releváns az adott információ.
* Milyen összefüggéseket ismert fel az ATLAS.
* Milyen következő lépés áll rendelkezésre.

Különböztesd meg az elsődleges értéket, a magyarázatot és a részletes bizonyítékot.
Az ATLAS ne pusztán tracking appnak érződjön, hanem személyes intelligenciának.
5.4. Intuitive by Design — intuitív működés
A vizuális eredetiség nem történhet a használhatóság rovására.
A felhasználónak ne kelljen megtanulnia egy teljesen új interakciós nyelvet.

* Egyértelműen felismerhető gombok.
* Kiszámítható navigáció.
* Egyértelmű koppintható és csak olvasható elemek.
* Következetes gesture-ök.
* Könnyű egykezes használat.
* Megfelelő érintési felületek.
* Azonnali visszajelzés a műveletekre.
* Átlátható adatbevitel.

Az első alkalommal használt képernyő is működjön magyarázat nélkül.
5.5. Distinctive, Not Generic — felismerhető saját identitás
Ne legyen stock health app, generikus SaaS-template vagy szokványos AI-builder design.
Kerüld:

* A mindent azonos kártyákba helyező kompozíciókat.
* A véletlenszerű gradienseket.
* A túlzott glassmorphismot.
* Az értelmetlen dekoratív glow-effekteket.
* A sablonos ikon- és illusztrációkészleteket.
* A túl sok egymásba ágyazott kártyát.
* A funkció nélküli látványelemeket.
* A pusztán esztétikai célból bevezetett új interakciókat.

A kártyák használata megengedett. A kártya eszköz, nem kötelező designminta.
Használj bátran nyitott kompozíciókat, fluid felületeket, aszimmetriát, editorial layoutot, adatvizualizációt vagy egyedi geometriai rendszereket, ha illeszkednek a referenciához.
Az alkalmazás legyen felismerhető akár a logó kitakarása után is.
5.6. Visual Restraint — vizuális önmérséklet
Ne váljon az alkalmazás illusztrációgyűjteménnyé, művészeti albummá vagy interaktív landing page-dzsé.
Az illusztrációk, effektek és animációk támogassák a használatot, ne akadályozzák.
Ne zsúfold tele a felületet csak azért, mert sok funkció áll rendelkezésre.
Legyenek intenzív, karakteres szakaszok és nyugodt, gyorsan olvasható szakaszok.
A prémium érzet a megtervezett részletekből és a következetességből eredjen.
6. Motion Design & Interaction Design
Az animáció a designrendszer része, nem utólagos dekoráció.
Valós, működő interakciókat implementálj.
Vizsgáld meg és alkalmazd indokolt esetben:

* Shared-element transitionöket.
* Folyamatos, megszakítható képernyőátmeneteket.
* Matched geometry animációkat.
* Komponensek közötti morphingot.
* Finom, staggered entrance animációkat.
* Gesztusvezérelt átmeneteket.
* Animált grafikonokat.
* Számértékek finom animációját.
* Progress indicator animációkat.
* Sheet transitionöket.
* Kontextusfüggő haptikus visszajelzéseket.
* Görgetésfüggő fejléc- és navigációs viselkedést.
* Finom háttérmozgást, kizárólag ahol értéket ad.
* Állapotváltozások természetes animációját.

A navigáció és az adatvizualizáció lehetőleg vizuálisan folytonosan kapcsolódjon a részletoldalakhoz.
Példa: egy állapotmérő megérintésekor a mérő vizuálisan továbbélhet a részletoldalon, miközben a kapcsolódó adatok megjelennek.
Készíts motion token rendszert:

* Mikrointerakció: körülbelül 100–180 ms.
* Komponensátmenet: körülbelül 180–300 ms.
* Komplex navigáció: körülbelül 250–400 ms.
* Egységes easing és spring karakterisztika.

Ezek kiindulási tartományok, nem kötelező értékek.
Az animáció ne késleltesse a felhasználói műveleteket. Legyen megszakítható, természetes és teljesítménybarát.
Kötelező a Reduce Motion támogatása.
7. Navigáció és közös alkalmazáskeret
A négy főoldal maradjon:

* Ma
* Napló
* Edzés
* Test

Maradjon külön ATLAS AI-belépő és külön gyorsrögzítő (+) gomb.
A Napló, Edzés és Test fejlécének struktúrája és vizuális megjelenése legyen egységes.
A fejléc oldalanként eltérő funkcionális vezérlőket tartalmazhat, de ezek nem eredményezhetnek különböző designrendszereket.
A meglévő heti sávok és dátumkezelés adatjelentése maradjon meg.
Tartsd meg az alsó navigáció meglévő intelligens viselkedését:

* Normál állapotban a négy főoldal, az ATLAS AI és a + elérhető.
* Görgetéskor a négy fül balra, az aktív fül ikonjába összecsukódik.
* Az ATLAS AI-belépő hosszú „Kérdezd Atlastól” mezővé alakul.
* A mikrofon és a + elérhető marad.
* A menü visszaállítása egyértelmű és intuitív legyen.

Az adott vizuális referencia határozza meg a navigáció stílusát, de ne veszítsük el ezt a működést.
8. Custom Artwork & fal.ai
Amennyiben a design egyedi grafikai elemeket igényel, hozz létre saját, konzisztens assetrendszert.
Használd a projektben rendelkezésre álló fal.ai integrációt és a meglévő generálási infrastruktúrát.
Generálás előtt:

1. Határozd meg a vizuális stílust.
2. Auditáld a meglévő asseteket.
3. Készíts asset manifestet.
4. Határozd meg a hiányzó grafikákat.
5. Generálj egy kis reprezentatív mintacsaládot.
6. Ellenőrizd a konzisztenciát.
7. Csak ezután generáld a további szükséges grafikákat.

Az assetekhez dokumentáld:

* Azonosító.
* Felhasználási hely.
* Prompt.
* Modell és paraméterek.
* Képarány.
* Színmód.
* Méret.
* Verzió.
* Költség.
* Fallback asset.

Használj egységes stílusreferenciákat, kompozíciós szabályokat és reprodukálható generálási beállításokat.
Ne generálj feleslegesen több száz képet.
Ha egy grafikai motívum SVG-vel vagy natív vektorral jobban elkészíthető, részesítsd előnyben azt.
Anatómiai és emberi illusztrációk
Minden releváns emberábrázoláshoz készíts:

* Férfi változatot.
* Női változatot.
* Szükség esetén semleges fallbacket.

Ez vonatkozik a teljes testre, testrészletekre, izomcsoportokra, edzésillusztrációkra és minden olyan képre, amelynél ez releváns.
A párok legyenek azonos stílusúak, minőségűek, perspektívájúak és kompozíciójúak.
Az asset kiválasztása a meglévő profiladat vagy explicit felhasználói preferencia alapján történjen. Ne következtess vizuális megjelenésre névből vagy profilképből.
A funkcionális anatómiai vizualizáció legyen ellenőrzött. Az AI-generált illusztráció önmagában nem használható pontos izomterhelési térképként vagy orvosi adatforrásként.
Költségkezelés
Használd újra a megfelelő meglévő asseteket.
Kerüld az ismétlődő generálást. Vezess költségnaplót, és használj kis felbontású próbákat, ahol támogatott.
Csak a rendelkezésre álló és engedélyezett generálási kereten belül dolgozz. Ha nincs ismert költségkeret, készíts előnézeti mintákat és kérj jóváhagyást a nagyobb fizetős batch indítása előtt.
9. Intelligence program kompatibilitás
Az ATLAS Intelligence program fejlesztése külön munkaszálon zajlik.
A designnak kompatibilisnek kell lennie az aktuális Intelligence specifikációval, beleértve a következő irányokat:

* Adaptive Dashboard
* Living Interface
* Cinematic Navigation
* Generative UI
* Digital Twin
* Discoveries
* Agent-alapú műveletek
* Vision
* Personal Experiments
* Intelligent Review

A projektdokumentációban szereplő legfrissebb contractok és implementációk az irányadók.
A redesign során teremts helyet az intelligens tartalmak számára, de ne hozz létre párhuzamos backend-logikát, ne duplikáld az agent-rendszert, és ne változtasd meg a külön fejlesztés alatt álló AI-contractokat önállóan.
Ha valamelyik AI-képesség még nem működik:

* Tervezd meg a kompatibilis vizuális komponenst.
* Használj egyértelműen megjelölt mock adatot kizárólag a design preview-ban.
* A valós alkalmazásban tartsd feature flag mögött.
* Biztosíts megfelelő fallbacket.

Az ATLAS intelligenciája ne kizárólag a chatben jelenjen meg. Ahol a meglévő vagy tervezett adatkontraktus támogatja, természetesen épüljön be a napi áttekintésbe, megfigyelésekbe, grafikonokba és döntési helyzetekbe.
10. Designrendszer
Ne képernyőnként különálló designokat készíts.
Hozz létre közös, újrahasználható designrendszert:

* Color tokens.
* Typography tokens.
* Spacing tokens.
* Radius és shape tokens.
* Elevation és surface tokens.
* Motion tokens.
* Icon system.
* Illustration system.
* Data visualization system.
* Navigation system.
* Interactive component library.
* Loading és skeleton system.
* Empty state system.
* Error state system.

A designrendszer támogassa az összes főoldalt és később az összes aloldalt.
A világos és sötét mód ugyanazon designrendszerből épüljön, ne pusztán egymás invertált változatai legyenek.
11. Technikai és minőségi követelmények
A meglévő alkalmazás architektúrájára építs.
Ne készíts működésképtelen statikus UI-t a meglévő funkciók helyére.

* Használd a létező adatforrásokat és view modeleket.
* Tartsd meg a state managementet.
* Ne duplikáld az üzleti logikát.
* Ne hardcode-olj próbaadatokat a valódi működésbe.
* Őrizd meg a meglévő teszteket.
* Kövesd a projekt AGENTS.md és egyéb repository-szintű szabályait.
* Használd a meglévő technológiai stacket.

Kiemelt minőségi célok:

* Fluid görgetés.
* Stabil frame rate.
* Alacsony animációs overhead.
* Minimális felesleges újrarenderelés.
* Asset caching és optimalizált képméretek.
* Accessibility.
* Dynamic Type.
* VoiceOver.
* Reduce Motion.
* Megfelelő kontraszt.
* Legalább 44 × 44 pontos érintési felületek.
* Kis és nagy iPhone-kijelzők támogatása.

Különösen ellenőrizd, hogy a dekoratív animációk és grafikák nem rontják-e a görgetés teljesítményét.
12. Párhuzamos designkísérletek izolációja
Ezzel párhuzamosan más sessionök is eltérő vizuális koncepciókat készítenek.
Ezért:

* Hozz létre saját, egyedi nevű Git branchet és izolált worktree-t.
* A közösen kijelölt aktuális baseline-ból indulj.
* Dokumentáld a kiindulási commitot.
* Ne dolgozz másik designkísérlet branchén.
* Ne módosíts közös, párhuzamosan fejlesztett backend-funkciókat.
* Ne merge-elj a main branchbe.
* Ne publikálj vagy adj ki éles verziót.
* Ne töröld a korábbi designkísérleteket vagy asseteket.

Az asseteket és generálási manifesteket is különítsd el koncepció szerint.
A feladat végén a designnak önállóan megtekinthetőnek, futtathatónak és összehasonlíthatónak kell lennie.
13. Első fejlesztési fázis — valódi, összehasonlítható design prototype
Az első körben ne alakítsd át rögtön az egész alkalmazás összes mély aloldalát.
Építsd meg magas vizuális és interakciós minőségben:

1. Ma — teljes főoldal.
2. Napló — teljes főoldal.
3. Edzés — teljes főoldal.
4. Test — teljes főoldal.
5. Közös fejléc és navigáció.
6. ATLAS AI-belépő.
7. Legalább egy reprezentatív részletoldal főoldalanként.
8. Legalább egy adatbeviteli folyamat.
9. Világos és sötét mód.
10. A legfontosabb animációk és transitionök.

A négy főoldal teljes meglévő funkcionalitása maradjon elérhető.
A még át nem designolt aloldalak működjenek tovább a meglévő implementációból.
A cél egy olyan működő prototípus, amely megmutatja, hogyan érződne az ATLAS ebben a designirányban, anélkül, hogy az összes párhuzamos designkísérletben feleslegesen újraépítenénk a teljes alkalmazást.
14. Vizuális és UX ellenőrzés
Vizsgáld meg a teljes designkoncepciót az alábbi kérdések alapján:

* Felismerhető saját márkája van?
* Következetes az egész alkalmazás?
* Egy pillantással megérthető a legfontosabb információ?
* Megmutatja az ATLAS valódi értékét?
* Túlzsúfolt valahol?
* Feleslegesen terheli a felhasználót?
* Egyértelműek a műveletek?
* A vizuális elemek támogatják a funkcionalitást?
* A grafika és a tartalom megfelelő egyensúlyban van?
* Animáció közben is használható az app?
* Napi többszöri használat mellett is kellemes maradna?
* Világos és sötét módban is prémium érzetet kelt?

Ne csak a statikus screenshotok szépsége alapján értékelj.
Az alkalmazás napi használata fontosabb, mint egy látványos prezentációs kép.
15. Kötelező átadandók
A munka végén add át:
A. Működő implementáció

* Kísérleti branch neve.
* Kiindulási commit.
* Futó alkalmazás a szimulátorban.
* Megtekintési és indítási útmutató.

B. Vizuális bemutató

* A négy főoldal teljes, világos és sötét módú screenshotjai.
* A reprezentatív aloldalak.
* Az alsó navigáció minden állapota.
* A fő transitionök képernyőfelvétele.
* Legalább egy teljes felhasználói folyamat videója.

C. Design documentation

* A koncepció neve.
* A vizuális filozófia.
* A referencia értelmezése.
* A designrendszer.
* A motion rendszer.
* Az asset manifest.
* A generálási költségek.
* A komponensrendszer.
* A legfontosabb design trade-offok.

D. Funkcionális audit

* Meglévő funkciók.
* Meglévő és új kompozíciók megfeleltetése.
* Megőrzött navigációs útvonalak.
* Az ellenőrzött állapotok.
* A még nem ellenőrzött állapotok.
* Teszteredmények.
* Ismert hibák és korlátok.

E. Önálló kritikai értékelés
Ne próbáld automatikusan sikeresnek beállítani a saját designodat.
Mutasd meg őszintén:

* Miben erős a választott irány?
* Hol lehet gyengébb?
* Milyen felhasználóknak lehet vonzó?
* Hol lehet használhatósági kompromisszum?
* Milyen kockázattal járna a teljes alkalmazásra való kiterjesztése?

16. Értékelési rendszer
Értékeld a kész koncepciót az alábbi súlyok szerint, rövid indoklással.

* Vizuális egyediség és márkaidentitás — 15%
* Vizuális koherencia — 15%
* Intuitív használhatóság — 20%
* Információs hierarchia és vezetett figyelem — 15%
* Motion design és interakciós minőség — 10%
* Az ATLAS értékének kommunikációja — 15%
* Technikai minőség és hosszú távú skálázhatóság — 10%

A funkcióazonosság nem pontozható extra. Az kötelező belépési feltétel.
17. Végrehajtás
Dolgozz önállóan, a projekt dokumentációját és meglévő szabályait követve.
Amennyiben a környezet támogatja, használj párhuzamos subagenteket a funkcióaudit, designrendszer, assetgenerálás, implementáció és minőségellenőrzés feladataira.
Egy egységes creative direction alapján koordináld őket. Ne engedd, hogy a négy főoldal négy különböző designkoncepcióvá váljon.
Ne állj meg egy elméleti tervnél, szöveges javaslatnál vagy statikus wireframe-nél. Készíts működő, vizuálisan tesztelhető prototípust.
A rutin design- és implementációs döntéseket hozd meg önállóan. Dokumentáld a feltételezéseket.
A prototípus elkészítése és ellenőrzése után állj meg a jóváhagyási pontnál. Ne kezdd el automatikusan az összes mély aloldal redesignját, a main branchbe történő merge-et vagy az éles kiadást.
A cél nem egy szebb dashboard. A cél egy eredeti, intelligens, intuitív, prémium és naponta örömmel használható ATLAS-élmény.
Kezdd a mellékelt vizuális referenciák elemzésével és a meglévő alkalmazás funkcionális auditjával, majd valósítsd meg a koncepciót.

MASTER PROMPT ADDENDUM — ATLAS Information Architecture & Navigation
18. Új információs architektúra
A korábban meghatározott négy főoldalas struktúra helyett az ATLAS mostantól öt egyenrangú főoldallal rendelkezik, az alábbi sorrendben:

1. Ma
2. Étel
3. Napló
4. Edzés
5. Test

Mind az öt főoldalt teljes értékű, önálló termékélményként tervezd meg.
Ez felülírja a master prompt minden korábbi, négy főoldalra vonatkozó követelményét.
19. Az Étel főoldal
A jelenlegi Kaja / táplálkozási funkciórendszer önálló főoldallá válik, Étel néven.
Végezz teljes funkcionális auditot a meglévő táplálkozási modulról és minden kapcsolódó útvonaláról.
Az összes már implementált táplálkozási funkciót tartsd meg, beleértve a kapcsolódó funkciókat, amennyiben azok valóban rendelkezésre állnak a jelenlegi alkalmazásban:

* Napi táplálkozási összkép.
* Energia- és makróadatok.
* Ételminőség és pontszámok.
* Rögzített étkezések.
* Étkezési idővonal.
* AI-alapú ételfelismerés.
* Fotós, szöveges és vonalkódos rögzítés.
* Receptek.
* Élelmiszerek.
* Kamra.
* Italok.
* Táplálkozási célok.
* Személyes megfigyelések.
* Táplálkozási trendek.
* Kapcsolatok az edzéssel, regenerációval és közérzettel.

A felsorolás nem új feature-ök implementálására vonatkozó utasítás. A tényleges scope-ot a meglévő kód és az elfogadott Intelligence roadmap határozza meg.
Az Étel ne egyszerű kalóriaszámláló dashboard legyen. Mutassa meg a táplálkozási adatok értelmét és szerepét a felhasználó egész életében.
A Ma oldalon maradjon meg a táplálkozás releváns napi összefoglalója, ahonnan közvetlenül elérhető az Étel főoldal.
Ne legyen szükségtelenül duplikálva az Étel oldal teljes tartalma a Ma oldalon.
20. Egységes globális fejléc
Mind az öt főoldal ugyanazt a közös header komponenst használja.
A fejléc kötelező elemei:

* ATLAS márkanév, mindig láthatóan.
* Az aktuális főoldal neve.
* Kiválasztott dátum.
* Egységes naptár- és napválasztó.
* Egységes vizuális hierarchia.
* Azonos tipográfia, margók és alapméretek.
* Kontextusfüggő funkcionális vezérlők, ahol szükséges.

Az öt főoldal fejléce ne öt különálló design legyen.
Az adott vizuális referencia határozza meg a fejléc pontos kompozícióját, de az ATLAS márkanév minden főoldalon jelenjen meg.
A dátumkezelés legyen konzisztens mind az öt főoldalon.
A kiválasztott nap lehetőség szerint legyen szinkronizált a főoldalak között, amennyiben ez nem sérti a meglévő működési szabályokat.
Ahol heti sáv szükséges, ugyanazt a közös komponenst használd, oldalanként eltérő, funkcionálisan releváns jelölésekkel.
A mélyebb aloldalak, modalok és teljes képernyős munkafolyamatok örököljék a közös fejléc vizuális rendszerét. Ahol a teljes napválasztó nem releváns vagy zavarná az elsődleges műveletet, használj konzisztens, kompakt változatot.
21. Új alsó navigáció
A fő navigáció öt tabot tartalmaz:
Ma | Étel | Napló | Edzés | Test
Emellett külön maradjon:

* Az ATLAS AI-belépő.
* A globális gyorsrögzítő (+).

Tervezd újra az alsó navigáció kompozícióját úgy, hogy hét interaktív elem mellett se legyen zsúfolt, és minden érintési felület megfelelő maradjon.
Nem kötelező a hét elemet egyetlen sorba zsúfolni, ha az adott designreferencia alapján létezik jobb megoldás.
A meglévő görgetésfüggő működés maradjon meg:

* Normál állapotban a főoldalak navigációja hozzáférhető.
* Görgetéskor a tabok balra, az aktív tab ikonjába összecsukódnak.
* Az ATLAS-belépő hosszú „Kérdezd Atlastól” mezővé alakul.
* A mikrofon és a + elérhető marad.
* A normál navigációs állapot egyszerűen visszaállítható.

Az átmenet folytonos, természetes és megszakítható legyen.
22. Teljes kreatív szabadság az információs architektúrában
Nem kötelező megtartani a jelenlegi főoldalak szekciósorrendjét, kártyastruktúráját vagy tartalmi elosztását.
Felhatalmazást kapsz az alkalmazás információs architektúrájának újragondolására.
Amennyiben egy funkciónak jobb helye lenne:

* Helyezd át a megfelelő főoldalra.
* Csoportosítsd össze a kapcsolódó funkciókkal.
* Hozz létre beágyazott aloldalt.
* Használj másodlagos navigációt.
* Használj kontextusfüggő részletnézeteket.
* Használj expandálható szekciókat.
* Hozz létre logikus funkcionális központokat.
* Alkalmazz progresszív információfeltárást.
* Cseréld le a felesleges kártyákat más kompozíciós mintákra.

A meglévő főoldalak jelenlegi struktúrája nem szentírás.
Az egyetlen megváltoztathatatlan feltétel: minden meglévő funkció, adat, üzleti képesség és fontos felhasználói útvonal maradjon elérhető, az eredeti funkcionalitással.
A gyakran használt funkciókat ne rejtsd mély navigációs hierarchiába.
Minden strukturális áthelyezést dokumentálj egy előtte–utána funkciótérképen.
23. Progressive Disclosure & Cognitive Load
Az egyik legfontosabb tervezési kihívás, hogy az ATLAS nagyon sok értékes információval rendelkezik.
Nem az információt kell eltávolítani, hanem az egyszerre feldolgozandó információ mennyiségét kell csökkenteni.
Minden főoldalt három információs mélység mentén gondolj újra:
1. Glance Layer
A felhasználó számára most legfontosabb információk. Néhány másodperc alatt értelmezhető napi összkép és elsődleges műveletek.
2. Explore Layer
A témához tartozó magyarázatok, releváns mutatók, grafikonok, részletesebb összefüggések és további funkciók.
3. Deep Dive Layer
Teljes adatok, történeti elemzések, szerkesztési lehetőségek, speciális beállítások és mély szakmai részletek.
Nem kötelező ezeket konkrét UI-rétegként vagy három külön képernyőként implementálni. Ez az információs hierarchia megtervezésére szolgáló modell.
Minden képernyőnek legyen egy jól megfogalmazható elsődleges célja.
Ne próbáljon minden főoldal egyszerre mindent elmondani.
24. A főoldalak szerepe
Kiindulási termékfilozófia:

* Ma: Mit kell ma tudnom, és mire érdemes figyelnem?
* Étel: Hogyan táplálkozom, és hogyan illeszkedik ez az életemhez?
* Napló: Hogyan vagyok, és mi történt velem?
* Edzés: Mit edzek, hogyan teljesítek, és hogyan fejlődöm?
* Test: Mit mondanak rólam a testem adatai és hosszú távú trendjei?

Ezek nem kötelező szekciólisták. Ezek az oldalak elsődleges szerepét határozzák meg.
Szabadon alakíts ki jobb információs felépítést, amennyiben az a meglévő funkciókon alapul.
25. Autonomous Execution — Fable 5.2
Ezt a feladatot Claude Fable 5.2 végzi.
Használd ki az elérhető hosszú kontextust, autonóm végrehajtást és párhuzamos agent-capabilityket.
Amennyiben támogatott, szervezd a munkát az alábbi specializált szerepkörökre:

* Creative Director — vizuális irány és koherencia.
* Information Architect — tartalomstruktúra és funkcióelhelyezés.
* Product Designer — képernyők és interakciók.
* Design System Engineer — közös komponensek és tokenek.
* Asset Artist — egyedi grafikák és fal.ai.
* Motion Designer — animációk és transitionök.
* iOS Engineer — működő implementáció.
* UX Auditor — használhatóság és funkcióazonosság.
* Quality Engineer — tesztelés, accessibility és performance.

Ne oszd fel úgy a munkát, hogy minden agent önálló vizuális irányt hozzon létre. A közös kreatív irány és az információs architektúra rögzítése előzze meg a párhuzamos képernyőimplementációt.
Kerüld a szükségtelen köztes jóváhagyási pontokat. A rutin, visszafordítható design- és implementációs döntéseket hozd meg önállóan.
Dolgozz végig a működő prototípusig.
26. Módosított Definition of Done
A korábbi átadási követelmények az alábbiakra módosulnak:

* Öt teljes főoldal.
* Öt reprezentatív részletoldal vagy beágyazott folyamat.
* Egységes ATLAS fejléc.
* Konzisztens dátumválasztás.
* Új öttabos navigáció.
* Működő navigációs morphing.
* Teljes információs architektúra-térkép.
* Dokumentált funkcióáthelyezések.
* Egységes designrendszer.
* Egyedi assetek, ahol szükségesek.
* Világos és sötét mód.
* A fontosabb animációk működő implementációja.
* Funkcióazonossági ellenőrzés.
* Valódi szimulátoros screenshotok és képernyőfelvételek.

A különálló designkísérlet végén ne merge-elj és ne adj ki éles verziót.
Ne az előző alkalmazás szebb változatát készítsd el. Tervezd meg azt az alkalmazást, amelyet az ATLAS-ból ma építenél, ha már ismernéd az összes meglévő funkcionalitását, de nem lennél kötve a korábbi vizuális és információs döntésekhez.

27. Native iOS Motion & Premium Interaction Experience
Az ATLAS mozgásminősége ugyanolyan fontos termékkövetelmény, mint a statikus vizuális design.
A cél egy Apple-szintű, fizikailag természetes, közvetlenül reagáló alkalmazásélmény, nem egy mobilalkalmazásnak álcázott weboldal.
Kiemelt követelmények:

* Continuous Motion: a felületek között legyen vizuális folytonosság, ne egymást váltó statikus képernyőknek érződjenek.
* Gesture Fidelity: a felület valós időben, késlekedés nélkül kövesse az ujj mozgását.
* Momentum Preservation: a mozgások őrizzék meg a gesztus lendületét, ahol ez természetes.
* Spatial Consistency: a felhasználó mindig értse, honnan érkezett és hová navigál.
* Interruptibility: minden releváns animáció megszakítható és visszafordítható legyen.
* Native Spring Physics: használj természetes rugókarakterisztikát az indokolt interakciókhoz.
* Immediate Feedback: minden érintésre azonnal reagáljon a felület.
* State Continuity: az adatfrissítés, dátumváltás és navigáció ne eredményezzen szükségtelen vizuális ugrásokat.

Kötelezően megtervezendő motion élmények

1. Főoldalak közötti váltás.
2. Alsó navigáció összecsukódása és chatmezővé alakulása.
3. Dátum- és hétváltás.
4. Görgetésfüggő fejléc.
5. Mutatók és részletoldalaik közötti shared-element transition.
6. Kártyák és beágyazott oldalak megnyitása.
7. Interaktív visszanavigálás swipe gesture-rel.
8. Bottom sheetek és modalok természetes mozgása.
9. Grafikonok és mérőszámok változása.
10. Szokások teljesítésének vizuális visszajelzése.
11. Étkezés sikeres rögzítése.
12. Edzés indítása, szüneteltetése és befejezése.
13. AI-válaszok és generatív UI-komponensek megjelenése.
14. Skeleton állapotból valódi tartalomba történő átmenet.
15. Sikeres mentések és hibák visszajelzése.
16. Expandálható szekciók és progresszív információfeltárás.
17. Pull-to-refresh.
18. Üres és aktív állapotok közötti átmenet.
19. Billentyűzet megjelenése és eltűnése.
20. Lapozók, grafikonok és interaktív adatvizualizációk.

Performance
Cél a stabil 60 FPS, illetve támogatott ProMotion készülékeken a lehető legfolytonosabb, akár 120 Hz-es élmény.
Ne használj indokolatlanul költséges animációkat. Optimalizáld a layout invalidationt, az újrarenderelést, a képfeldolgozást és a scroll-driven effektusokat.
A képernyő ne akadjon meg adatfrissítés, képgenerálás vagy AI-válasz közben.
A dekoratív animáció soha ne élvezzen prioritást az interaktivitással szemben.
Motion Quality Gate
A prototípust ne tekintsd késznek pusztán azért, mert statikus screenshotokon jól néz ki.
Készíts külön motion review-t, vizsgáld végig az alkalmazást valós használati folyamatokban, és rögzíts képernyőfelvételeket.
Az animációk legyenek finomak, elegánsak, kontextusfüggők és funkcionálisak.
Ne animálj mindent. A jó motion design jelentős része annak eldöntése, hogy mikor nem szükséges mozgás.
Az ATLAS ne csak prémium alkalmazásnak nézzen ki. Prémium alkalmazásnak is érződjön.

Ha bármi kérdésed van még most nyugodtan tedd fel, utána pedig dolgozz addig nyugodtan részletesen ameddig nics teljesen kész a demo.
