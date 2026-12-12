# Atlas — Graphite & Living Forms: a tulajdonos megbízása (szó szerint)

> 2026-12-12 · a hetedik kör megbízása, változtatás nélkül. A négy jóváhagyott referenciakép: [Ma](kepek-atlas-graphite/ref-ma.jpg) · [Edzés](kepek-atlas-graphite/ref-edzes.jpg) · [Napló](kepek-atlas-graphite/ref-naplo.jpg) · [Test](kepek-atlas-graphite/ref-test.jpg).
> Visszaállítási pont a kör előtt: `atlas-r5-vegleges-ma` címke.

```text
ATLAS — Graphite & Living Forms
Final Design Direction & Four Main Screens Implementation
1. Döntés és kontextus
A design exploration fázist lezárjuk.
A mellékelt négy referenciaképet jóváhagytam. A végleges vizuális irány:
ATLAS — Graphite & Living Forms
A Boop alkalmazás új neve Atlas.
Nem szeretnék további alternatív designirányokat, A/B/C kísérleteket vagy generikus kártyás dashboardokat. A négy referencia vizuális nyelve és kompozíciója az, amit szeretnék megvalósítani a valódi alkalmazásban.
Folytasd a munkát a jelenlegi sessionben, a meglévő kísérleti ágon.
Használd fel a korábban elkészült komponenseket, illusztrációs infrastruktúrát, teszteket és technikai megoldásokat. Ne kezdd nulláról a projektet.
Olvasd át különösen:

* 10-living-atlas-ma.md
* 11-living-atlas-illusztralt.md
* 13-living-atlas-elrendezes.md
* 14-living-atlas-kompozicios-rendszer.md
* 15-fooldalak-funkcio-osszefoglalo.md

A négy referencia a vizuális source of truth.
A tényleges kód, a funkcionális handover és a működő alkalmazás a funkcionális source of truth.
A referenciaképek példaszámai, dátumai és esetleg hiányzó funkciói nem írhatják felül a tényleges alkalmazás működését.
2. ART DIRECTION
Az Atlas ne wellness-, meditációs vagy természetközpontú alkalmazásnak nézzen ki.
A vizuális identitás egy modern, személyes egészség- és teljesítményatlasz, amelyben a tudományos illusztráció, a modern tipográfia és a tiszta digitális termékdesign találkozik.
Kulcsszavak:

* Modern scientific atlas
* Contemporary editorial design
* Graphite engraving
* Fine-line scientific illustrations
* Precision instruments
* Organic data visualization
* Mineral paper
* Controlled use of color
* Premium native iOS experience
* Open canvas
* Intentional asymmetry
* Functional minimalism

Kerülendő:

* Erdők és hegyvidéki tájképek dominanciája
* Zen, spa vagy meditációs vizuális nyelv
* Festményszerű, teljes képernyős hátterek
* Erős glow effektusok
* Minden szekció külön lekerekített kártyában
* Egymásba ágyazott kártyák
* Felesleges címkék és badge-ek
* Steril, teljesen monokróm megjelenés
* Generikus dashboard sablonok
* Túlzott skeuomorphism
* Emoji és generikus 3D clipart

A grafika legyen a kompozíció szerves része, ne egy kártya jobb felső sarkába helyezett matrica.
3. DESIGN SYSTEM
Színek
A referenciákból határozd meg a végleges színtokeneket.
Kiinduló paletta:

* Mineral White: #F4F4EF
* Porcelain: #FAFAF7
* Graphite: #202725
* Deep Forest: #145A42
* Deep Petrol: #12474C
* Ocean Blue: #216A83
* Sage: #789E91
* Glacier: #DCE9EB
* Mineral Gray: #D6DCD8

Ezek kiinduló értékek, a tényleges tokeneket a referencia és a kontrasztmérés alapján véglegesítsd.
A világos mód legyen ásványi, papírszerű, de ne régies.
A sötét mód legyen grafitból, sötét petrolból, mély zöldből és krétaszerű fineline grafikákból felépítve. Ne egyszerű invertált világos mód legyen.
A színek jelentése legyen következetes. Az adatok állapotjelzéseit ne cseréld dekoratív színekre, és fontos információt ne közölj kizárólag színnel.
Tipográfia

* Erős, modern címsorok.
* Nagy, könnyen leolvasható számok.
* Egységes mértékegységek.
* Tiszta hierarchia.
* Kisebb jelentőségű adatok visszafogottabb megjelenítése.
* Teljes Dynamic Type támogatás.

A referenciaképeken látható editorial jelleg legyen érezhető, de ne menjen az olvashatóság rovására.
Kompozíció
A meglévő öt kompozíciós primitívet fejleszd tovább:

1. Floating Instruments
2. Narrative Surfaces
3. Illustrated Interactive Cards
4. Organic Bento
5. Fluid Canvas

A Narrative Surface immár nem feltétlenül egy tömör, színes kártya. Lehet keret nélküli, editorial szekció is, ahogy a Ma referencián látható.
Elsődleges kompozíciós elemek:

* Nyitott felület
* Finom, vízszintes elválasztóvonalak
* Aszimmetrikus szöveg–grafika kompozíció
* Keret nélküli grafikonok
* Folytonos idővonalak
* Organikus, enyhén színezett csempék
* Funkcionális kártyák, ahol valóban indokoltak

Ne legyen minden blokk ugyanolyan konténerben.
A térközök, a tipográfia, a rajzok és a szekciók ritmusa vezessék a figyelmet.
4. FAL.AI — ÚJ ILLUSZTRÁCIÓS RENDSZER
A meglévő fal.ai integrációt és asset generation workflow-t használd.
Engedélyezem az új illusztrációs assetek generálását, legfeljebb 3 USD új költésig ebben a körben.
Először ellenőrizd a korábban használt modelleket és azok aktuális árazását. A megfelelő modellt vizuális minőség alapján válaszd ki. Ne automatikusan a legolcsóbb modellt.
Asset workflow

1. Auditáld a meglévő 46 generált illusztrációt.
2. Határozd meg, melyek használhatók fel változtatás nélkül.
3. Készíts asset manifestet a hiányzó grafikákról.
4. Generálj egy kis stíluspróba-sorozatot.
5. Hasonlítsd össze a referenciákkal.
6. Válassz konzisztens stílusú képcsaládot.
7. Csak ezután generáld a többi assetet.
8. Ne lépd túl a költési plafont. Ha nem fér bele a teljes assetlista, priorizáld a főoldalakhoz szükséges képeket, jelezd a hiányzókat.

A generált képek kizárólag illusztrációs assetek legyenek.
Ne generálj komplett appképernyőt háttérként, szövegeket, valós adatgrafikonokat vagy gombokat bitmap képként.
A valódi UI minden esetben natív, reszponzív komponensekből álljon.
Master illustration prompt
Használd az alábbi angol art direction promptot minden illusztráció alapjaként:
"Contemporary scientific atlas illustration, extremely refined graphite engraving, intricate fine-line cross-hatching, clean anatomical or botanical study, crisp intentional linework, subtle mineral paper texture, restrained deep forest green and ocean blue pigment integrated into the engraved lines, precise proportions, modern editorial art direction, elegant negative space, isolated subject suitable for a premium iOS application, no text, no labels, no border, no UI elements, no photorealism, no watercolor painting, no dramatic lighting, no 3D render, no heavy shadows, no scenery, no decorative background. Visually consistent with an entire family of modern scientific atlas illustrations."
Egészítsd ki ezt az adott tárggyal, anatómiai régióval, perspektívával, méretaránnyal és kompozícióval.
A világos és sötét módhoz szükség esetén külön képfeldolgozás vagy külön asset készüljön. A sötét változat kréta-/metszetszerű legyen, ne fotónegatív.
Használj átlátszó hátteret vagy jó minőségű háttéreltávolítást, ahol szükséges.
Az assetek legyenek méretoptimalizálva, helyben gyorsan betölthetők.
Semmilyen valódi felhasználói vagy egészségügyi adatot ne küldj a képgeneráló szolgáltatásnak. A referenciákból kizárólag a személyes adatot nem tartalmazó grafikai részleteket használd fel, ha szükséges.
Szükséges grafikai családok
Atlas — általános

* Organikus szintvonalak
* Finom topográfiai formák
* Absztrakt, tudományos áramlás
* Ginkgo vagy hasonló fineline levél
* Nautilus / spirálmetszet
* Nap és hold metszetek
* Napszakok négy illusztrációja
* Napi üzenethez való absztrakt grafikai variációk

Étkezés és napló

* Ételes tál
* Pohár víz
* Kávéscsésze
* Kiegészítők
* Borospohár, ahol a meglévő naplófunkció igényli
* Releváns élelmiszer- és táplálkozási illusztrációk

Edzés és sport

* Súlyzó
* Kettlebell
* Futócipő
* Röplabda
* Kosárlabda
* Futball
* Tenisz
* Kerékpár
* Úszás
* Túrázás
* TRX és funkcionális edzés
* Pihenőnap

Egészség és szakértők

* Szív
* Agy
* Tüdő
* Izom
* Ízület
* Emésztőrendszer
* Alvás
* Regeneráció
* Egyéb, a tényleges szakértőkhöz tartozó motívumok

A szakértői ikonok a valóban létező szakértőket reprezentálják, ne a mockup alapján hozz létre új szakértőket.
5. KÖTELEZŐ: MALE & FEMALE ANATOMICAL ASSET SYSTEM
Az Atlas férfi és női felhasználók számára egyaránt készül.
Minden olyan emberi testet ábrázoló grafikához, ahol a külső anatómia vagy a testalkat látható, készüljön egymással konzisztens férfi és női változat.
Ez nem pusztán az egész testre vonatkozik.
Assetek:

* Teljes test, elölnézet — férfi / nő
* Teljes test, hátulnézet — férfi / nő
* Felsőtest, elölnézet — férfi / nő
* Felsőtest, hátulnézet — férfi / nő
* Váll és hát — férfi / nő
* Mellkas és törzs — férfi / nő
* Kar anatomiai részletek — férfi / nő
* Alsótest — férfi / nő
* Comb és farizom — férfi / nő
* Testösszetételhez tartozó anatómiai grafikák — férfi / nő
* Egészségfigyelő emberi illusztráció — férfi / nő
* Egyéb emberi anatómiai illusztrációk — szükség szerint mindkét változat

Az internal organ grafikák, például a szív és a tüdő, maradhatnak közösek, ahol nincs szükség eltérő ábrázolásra.
Konzisztencia
A férfi és női képpárok:

* Azonos perspektívából készüljenek.
* Azonos méretarányt használjanak.
* Azonos grafikai stílust használjanak.
* Azonos vizuális részletességűek legyenek.
* Azonos kompozíciós helyet foglaljanak el.
* Anatómiailag hihető, természetes felnőtt testeket ábrázoljanak.

Ne legyenek eltúlzott testépítő vagy szexualizált testek. Ne kapcsolódjon hozzájuk ideális testalkatra vonatkozó értékítélet.
A női változat teljes értékű, önálló anatómiai illusztráció legyen, ne a férfi kép utólagos, felületes módosítása.
Runtime asset selection
Készíts központi, típusbiztos anatómiai asset resolvert.
Példa strukturális elv:

* anatomy.fullBody.front.male
* anatomy.fullBody.front.female
* anatomy.fullBody.back.male
* anatomy.fullBody.back.female
* anatomy.upperBody.back.male
* anatomy.upperBody.back.female
* anatomy.shoulder.male
* anatomy.shoulder.female

A megjelenítés a felhasználó meglévő profilbeállítására épüljön, ahol ez egyértelmű. Biztosíts semleges fallbacket és módosítható megjelenítési preferenciát, ha a megfelelő változat nem ismert.
Ne következtess a felhasználó nemére névből, fényképből vagy viselkedésből.
Az assetválasztás ne módosítsa az egészségügyi számításokat, referenciaértékeket vagy az üzleti logikát.
Izomterhelés-vizualizáció
Az izomtérkép legyen valódi, adatvezérelt vizualizáció.
A férfi és női illusztrációkhoz készíts ellenőrzött SVG/path alapú vagy más determinisztikus overlay rétegeket az izomcsoportokhoz.
A tényleges terhelési értékeket a futásidejű adatok színezzék ki.
Ne a képgeneráló modell rajzolja rá a felhasználó terhelési értékeit.
Ne használj ellenőrizetlen, AI által kitalált anatómiai régiókat adatmegjelenítéshez. Ellenőrizd a maszkok illeszkedését, és maradjon meg az olvasható izomcsoportlista számmal és jelmagyarázattal.
6. MA — PERSONAL OBSERVATORY
Kövesd a Ma referenciaképet.

* A három fő műszer nyitott felületen jelenjen meg.
* A műszerek legyenek modernebbek, vizuálisan egyszerűbbek a korábbi vésett tárcsáknál.
* Az Atlas napi üzenete legyen nagy editorial kompozíció, organikus fineline grafikával és nyitott felülettel.
* Az "Atlas a tegnapodról" külön természetes sor legyen.
* A heti összegzés és a heti tanulás ne feltétlenül legyen zárt kártya.
* A mai napod illusztrált, funkcionális csempéket tartalmazzon.
* A Szokások organikus, színezett felületeket használjon.
* A Rutin nyitott adatvizualizációként jelenjen meg.
* A Szakértők szekcióban legyen egységes, releváns illusztrációs ikonsor.
* Az Idővonal valóban folytonos, jól olvasható idővonal legyen.

Minden adat, CTA, route, állapot és feltételes megjelenítés maradjon meg.
7. NAPLÓ — FIELD JOURNAL
Kövesd a Napló referenciaképet.

* A négy napi bejelentkezés a nap ritmusát jelenítse meg, négy napszak illusztrációjával.
* A státuszok azonnal legyenek értelmezhetők.
* A napi átlag mérőszámai editorial kompozícióban jelenjenek meg.
* A heti haladás egy folytonos vonal legyen.
* A kézi rögzítés legyen rendkívül gyors és jól használható.
* A bejegyzések egyszerű szerkesztett listaként jelenjenek meg.
* Az automatikus adatok legyenek tiszta, kompakt sorok.
* A fineline illusztrációk segítsék a felismerést, de ne lassítsák a rögzítést.

A Napló funkcionális és gyors legyen, ne dekoratív dashboard.
8. EDZÉS — PERFORMANCE LAB
Kövesd az Edzés referenciaképet.

* A mai edzés legyen erős, plakátszerű nyitott hero.
* Az edzés típusa határozza meg a hozzá tartozó illusztrációt.
* Az időpont, időtartam és gyakorlatszám legyen könnyen leolvasható.
* Az Indítás gomb domináljon.
* A Másik nap funkció maradjon meg.
* A mezociklus folyamata önálló, keret nélküli szekció legyen.
* A szabad edzés és szabad sport illusztrált funkcionális csempékként jelenjen meg.
* A heti terhelés használjon precíziós műszereket.
* Az izomterhelés férfi/női anatómiai front- és back-view vizualizáció legyen, a meglévő valódi adatokkal.
* A terem és egyéb sport terhelésének megoszlása maradjon egyértelmű.

Az edzés indítása, folytatása, a pihenőnap, sportnap, múltbeli nap és mezociklus minden meglévő állapota működjön.
9. TEST — HUMAN ATLAS
Kövesd a Test referenciaképet.

* Alvás: precíziós mérő, holdmetszet, valódi 14 napos diagram.
* Egészségfigyelő: nyitott vagy organikus kompozíció, megfelelő férfi/női illusztrációval.
* Testösszetétel: nagyméretű számok, szerkesztett trendgrafikonok, fineline anatómiai részletek.
* Szív és légzés: releváns szervi illusztrációk és jól elkülönített grafikonok.
* Erőnlét és hőmérséklet: modern adatvizualizáció.
* Testadatok és célok: tiszta, egyértelmű belépési pont.

Őrizd meg a valódi időtávokat, állapotokat, mérőszámokat, lapozókat és adatforrásokat. Ne vezess be a referencia alapján kitalált egészségügyi mutatókat vagy félrevezető grafikonokat.
10. BRANDING ÉS NAVIGÁCIÓ
A felhasználónak látható új brandnév: Atlas.
Készíts közös fejléc-, tabbar-, plusz gomb- és chatbelépési designrendszert, amely a négy vizuális referenciát követi.
A referencián az Atlas középső navigációs elemként látszik.
Ezt a meglévő chatfunkció vizuális integrációjaként kezeld, ne egy új, párhuzamos oldal létrehozásaként.
Maradjon meg:

* A négy meglévő főoldal.
* A chat elérhetősége.
* A hangbevitel elérhetősége.
* A gyors rögzítés teljes menüje.
* A navigációs útvonalak és a visszanavigálás.
* A görgetéshez kapcsolódó viselkedés.

A felhasználónak szóló szövegekben egységesítsd a Boop → Atlas nevet. Ebben a körben ne változtass bundle identifieren, adatbázissémán, backend API-kon vagy más technikai azonosítókon.
11. IMPLEMENTÁCIÓS STRATÉGIA
Ez egy teljes design implementation scope a négy főoldalra.
A sorrend:

1. Meglévő állapot ellenőrzése és visszaállítható checkpoint.
2. A négy referencia részletes vizuális elemzése.
3. Végleges színtokenek és komponensrendszer.
4. Asset manifest, fal.ai stíluspróba és generálás.
5. Ma képernyő teljes implementációja és vizuális ellenőrzése.
6. Napló képernyő implementációja.
7. Edzés képernyő implementációja, férfi/női assetrendszerrel.
8. Test képernyő implementációja, férfi/női assetrendszerrel.
9. Közös navigáció, branding és konzisztencia.
10. Valódi szimulátoros ellenőrzés és tesztek.

A lépések között készíts helyi checkpointot és vizuális összehasonlítást, de ne kérj rutinszerűen újabb jóváhagyást minden részfeladathoz.
A végső jóváhagyást a négy főoldal együttes elkészülése után kérem.
Ha jelentős funkcionális változtatás lenne szükséges, vagy a költségkeretet túllépnéd, állj meg az adott változtatás előtt és jelezd.
Ne merge-ölj a főágba. Ne publikálj. Ne írj felül éles adatot és ne telepítsd az éles alkalmazás helyére.
12. QUALITY GATES
A design akkor kész, amikor a valódi appban is érvényesül a referenciák karaktere.
Kötelező ellenőrzések:
Vizuális

* Mind a négy főoldal a tetejétől az aljáig.
* Világos és sötét mód.
* A négy referencia és a tényleges szimulátorképek egymás mellett.
* Illusztrációk konzisztenciája.
* Női és férfi anatómiai változatok.
* A nyitott kompozíció megmaradt.
* Nem alakult vissza generikus kártyás dashboarddá.
* Nincs AI által generált szöveges UI.

Funkcionális

* Minden eredeti funkció és feltételes állapot megmaradt.
* Minden CTA és navigációs útvonal ellenőrizve.
* Lapozók, naptárak, rögzítések és chat működnek.
* Betöltés, üres állapot, offline, hibás és hiányzó adat.
* Mai és múltbeli nap.
* Profil szerinti assetváltás és semleges fallback.

Accessibility

* Dynamic Type.
* VoiceOver.
* Legalább 44 x 44 pontos érintési területek.
* Megfelelő szövegkontraszt.
* Csökkentett mozgás támogatása.
* Színen kívüli állapotjelzések.

Performance

* Képoptimalizálás.
* Cache-elés.
* Nincs újragenerálás futás közben.
* Nincs szükségtelen animáció görgetés közben.
* Mérd meg a görgetési teljesítményt a korábbi verzióhoz képest.
* Ne romoljon jelentősen a betöltési idő, memóriahasználat vagy interakciós sebesség.

13. VÉGSŐ HANDOVER
A munka végén készíts:

* Mind a négy főoldalról világos és sötét szimulátorképeket.
* Egymás melletti reference vs. implementation összehasonlítást.
* Az összes új assetből contact sheetet.
* Külön male/female anatomical asset contact sheetet.
* Asset manifestet fájlnevekkel, modellekkel, promptokkal és költségekkel.
* A végleges design tokenek és komponensek leírását.
* Funkcióazonossági mátrixot.
* Teszteredményeket.
* Az eltérések és fennmaradó problémák listáját.
* Frissített projekt-checklistet.

Dokumentáld azt is, amit ténylegesen nem sikerült ellenőrizni.
Ebben a körben ne kezdj hozzá új AI-feature-ök fejlesztéséhez, és ne építsd át önkényesen a mélyebb aloldalakat.
A cél a négy meglévő főoldal production-quality vizuális megvalósítása, a későbbi teljes migráció számára stabil, újrahasználható designrendszerrel.
A mellékelt négy kép nem pusztán inspiráció. A jóváhagyott vizuális célt jelenti.
Kezdd el a megvalósítást.
```
