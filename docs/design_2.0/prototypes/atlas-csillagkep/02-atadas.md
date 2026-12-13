# ATLAS · Csillagkép — átadás (első szakasz, jóváhagyási pont)

Jegy `mezo-r36n9.436` · ág `spike/atlas-csillagkep` · kiinduló pont `origin/main ebdd02570` (2026-12-13) ·
nincs összefésülve a fő ágba, nincs kiadva, nincs telefonra telepítve.

## A. Hogyan nézd meg

1. A szimulátorban (Xcode 26, iOS 26+): építsd a `Boop` sémát az ágon, majd indítsd ezekkel a kapcsolókkal:
   `-preview shell -atlas.look csillag` (+ `-boop.appearance dark` vagy `light`).
   A Csillagkép csak ezzel a kapcsolóval jelenik meg; nélküle a mostani app indul, változatlanul.
2. Hasznos áttekintő kapcsolók (csak fejlesztői építésben): `-vtab ma|etel|naplo|edzes|test` (melyik oldal),
   `-ckScrolled YES` (legörget: összecsukott alsó sáv, árnyékolt felső sor), `-previewScore terheles|regeneracio|alvas`
   (pontszám részoldal), `-ckDetail etelscore|muscles|metric` (Étel-pontszám, testtérkép, mérőszám oldal).
3. A képek: `shots/` (sötét + világos, öt oldal, részoldalak, sávállapotok). A felvételek: `video/` a munkamappában és
   `~/Applications/Personal/Mezo/atlas-csillagkep-felvetelek/` (a tárolóba túl nagyok).

## B. Mit kapsz (képek: `shots/`)

| Képernyő | Sötét | Világos |
|---|---|---|
| Ma | `shots/d-ma.jpg` | `shots/l-ma.jpg` |
| Étel | `shots/d-etel.jpg` | `shots/l-etel.jpg` |
| Napló | `shots/d-naplo.jpg` | `shots/l-naplo.jpg` |
| Edzés | `shots/d-edzes.jpg` | `shots/l-edzes.jpg` |
| Test | `shots/d-test.jpg` | `shots/l-test.jpg` |
| Alsó sáv, összecsukva + felső sor árnyéka | `shots/d-fold.jpg` | `shots/l-fold.jpg` |
| Ma → Regeneráció részoldal | `shots/d-score.jpg` | `shots/l-score.jpg` |
| Étel → pontszám részoldal | `shots/d-etelscore.jpg` | — |
| Edzés → testtérkép | `shots/d-muscles.jpg` | — |
| Test → mérőszám oldal | `shots/d-metric.jpg` | — |

Felvételek: `video/flow-dark.mp4`, `video/flow-light.mp4` (teljes bejárás), `video/fold-dark.mp4` (sáv); a kockasorok
`shots/flow-dark-kockak.jpg` és `shots/fold-kockak.jpg` a tárolóban is megvannak.

## C. A koncepció

**Csillagkép.** Az ATLAS a mennybolt hordozója. Az ember napjai szétszórt pontok; alakzattá akkor válnak, ha valaki
behúzza a vonalakat. Ezért: **fénypont = mért érték**, **vonal = felismert összefüggés**, **gömb = a mai nap**.
Sötétben maga az éjszakai ég, világosban a nyomtatott csillagatlasz (nem a sötét megfordítva). Minden oldalon
egyetlen hős műszer, minden más csendes. A referencia kép jó része (egy fénylő hős tárgy, két pólusú fény, egy
vonalnyelv) megmaradt, a gyengéi (minden csempe egyforma súlyú, mindenhol ragyogás, kártya a kártyában) nem.

Tervezési rendszer, típus, színek, felületek, adatvizualizáció: `00-irany-es-terv.md` §3; kód:
`ios/BoopKit/Sources/BoopDesign/Csillag/` (CK készlet).

**Fejléc (a tulaj döntése, 2026-12-13):** egyetlen rövid sor — ATLAS jel, „Ma” (csak ha más nap látszik), naptár,
beállítások — és rögtön alatta a napsáv. Oldalcím és dátumsor nincs, görgetéskor sem.

**Alsó sáv:** fent „Kérdezd Atlastól” + mikrofon és a „+”, lent az öt fül. Legörgetéskor a fülsor az aktív fül
csillagába hajlik balra, a kérdezőmező kinyúlik, a mikrofon és a „+” marad; felgörgetés vagy a csillag megérintése
visszaállítja. Aloldalon a sáv eltűnik.

### Mozgásrendszer

| Token | Érték | Hol |
|---|---|---|
| micro | 140 ms ease-out | gombnyomás, kapcsoló, léptető |
| component | rugó 0,32 s / 0,86 | kártyák nyílása, „Ma” gomb megjelenése, sor árnyéka, kiemelés a testtérképen |
| navigation | rugó 0,42 s / 0,88 | sáv összecsukása, oldalváltás, hét lapozása |
| draw | rugó 0,7 s / 0,9 | pályák és görbék kirajzolódása |
| still | 180 ms áttűnés | minden fenti helyett, ha a Mozgás csökkentése be van kapcsolva |

Megvalósított mozgások: sáv összecsukása és kinyílása (megszakítható, egy rugó) · felső sor árnyéka görgetéskor ·
oldalváltás az öt fül között · hét lapozása húzással (irány szerinti beúszás) · kiválasztott nap „lencse” átcsúszása ·
nagyító átmenet a pontszámokról, az Alvás/Súly/Testadatok műszerekről és A heted sorról a részoldalra · pályák
kirajzolása · számok gördülése (edzés közbeni %) · csontváz → tartalom · forgó gömb a Ma oldalon (csak aktív fülön;
Mozgás csökkentésekor áll) · „Ma” gomb be- és kiúszása · testtérkép csoport-kiemelése · Étel tápérték g/% váltó.

### Képek és költség

`assets/README.md`: 5 generált kép, **0,108 USD** az 1,00 USD keretből; két égbolt-háttér (sötét/világos) és egy
csillagkép-alak az Edzéshez férfi és női változatban (a profil neme szerint; ha nincs megadva, nincs alak). Az első
női kép anatómiailag hibás volt (hiányzott a fej), egyszer újragenerálva. A testtérkép, minden ikon, pálya és a gömb
natív rajz.

### Összetevők

Készlet (`BoopDesign/Csillag`): `CKTokens` · `CKSky` (rajzolt ég + kép) · `CKSurface` (panel, gombok, címke,
állapot, szám, értesítő, csontváz, ATLAS jel) · `CKViz` (pálya, görbe, oszlopok, pálcák, mérő, csomópont) ·
`CKGlobe` (gömb, armilláris) · `CKHeader` (felső sor, napsáv, oldalkeret) · `CKChrome` (fülek, sáv, összecsukás) ·
`CKRitmus` (bejelentkezés részletei, útvonal-lépés) · `CKBody` (testtérkép).
Oldalak (`Boop/Csillag`): `CKShell` (öt fül, közös nap) · `CKMa` + `CKScorePage` · `CKEtel` + `CKEtelScorePage` ·
`CKNaplo` · `CKEdzes` + `CKMusclePage` + `CKFigure` · `CKTest` + `CKMetricPage`.

### Kompromisszumok (tudatos döntések)

- A régi rögzítőpanel, a bejelentkezés- és esti lapok, az edzéslejátszó, az Alvás/Súly szoba, a Testadatok és a
  beszélgetés **régi rajzzal** nyílik meg: működnek, de stílusban kilógnak. Ez a következő szakasz munkája.
- Az Étel órás rácsa (17 sor) útvonallá és órachipekké egyszerűsödött: ugyanaz a funkció, kevesebb görgetés.
- A mikrofon ugyanúgy a beszélgetést nyitja, mint a mostani appban (ott sem indít hangfelvételt).
- A hét lapozása húzásra vált, nem követi az ujjat folyamatosan.
- Néhány régi elem (vércukorgörbe, elemzés alatti ételek, izomjel, a Ma régi kártyái) a régi színekkel látszik az új
  oldalon belül.

## D. Funkcionális ellenőrzés

Funkciótérkép régi → új, megtartott útvonalak: `03-funkcioterkep.md`.

### Tesztek és ellenőrzés (2026-12-13, az ág utolsó kódján)

| Ellenőrzés | Eredmény |
|---|---|
| App tesztjei (`xcodebuild test`, séma Boop) | **zöld**: 1094 teszt, 135 csoport |
| Készlet tesztjei (BoopKit-Package) | 2090 tesztből 3 bukott elsőre, mind időzítés-érzékeny az alapcsomagban (reggeli betöltés, tanulási szünet lejárta, sport hét gyorsítótára), amihez ez az ág nem nyúlt (az alapcsomag eltérése a kiinduló ponthoz képest: 0 sor). A gép terhelése a futás alatt 300–550 volt; a három csoport újrafuttatva **zöld** (26 + 5 teszt). |
| Fordítás | sikeres, figyelmeztetés a Csillagkép fájlokban nincs |
| Kódtérkép (`gen-codemap`) | naprakész |
| Dokumentáció-ellenőrző (`lint-docs`) | PASS (0 hiba, 0 elavult) |
| Szemmel: öt oldal sötétben és világosban, 4 részoldal, sáv kinyitva és összecsukva | `shots/` — mind megnézve |
| Felvételek | `video/flow-dark.mp4`, `video/flow-light.mp4` (öt oldal, napváltás, pontszám részoldal oda-vissza), `video/fold-dark.mp4` (sáv összecsukása és kinyílása); kockasorok: `shots/flow-dark-kockak.jpg`, `shots/fold-kockak.jpg`. A videók nagyok (7–28 MB), ezért nincsenek a tárolóban: a munkamappában és a `~/Applications/Personal/Mezo/atlas-csillagkep-felvetelek/` mappában vannak. |
| Nem ellenőrzött | Mozgás csökkentése és legnagyobb betűméret képen, kis iPhone (SE), VoiceOver végigjárás (a címkék a kódban megvannak), valódi adatok (a szimulátor a hálózatot nem éri el, mintaadatokkal fut), telefonra telepítés (nem kérted). |

### Ismert hibák és hiányok

- A régi rajzú mély folyamatok (rögzítőpanel, bejelentkezés, esti zárás, edzéslejátszó, szobák, Testadatok,
  beszélgetés) a Csillagkép oldalakról nyílnak, de a régi kinézetben (lásd Kompromisszumok).
- Az Étel részoldalain a régi lebegő „+” gomb látszik (a mostani appban is ott van); a Csillagkép sávja ott rejtve.
- A Mozgás csökkentése és a legnagyobb betűméret kódból kezelt (minden mozgás a `CK.motion(_, reduce:)` úton megy,
  a szövegek rendszer-betűstílusokat használnak), de felvétel / képernyőkép nem készült róluk.
- Kis iPhone szélességen (SE) nem készült kép; a kód rugalmas szélességű, de a Ma hős (három szám + gömb) ott szűk
  lehet.
- Az Edzés alakja csak akkor jelenik meg, ha a profilban meg van adva a nem (F/M); semleges változat nincs, akkor
  nincs alak (tudatos döntés, lásd `assets/README.md`).

## E. Önkritika és pontszám

**Ami sikerült.** Egy gondolat (fénypont = mért érték, vonal = összefüggés, gömb = ma) tényleg végigmegy az öt
oldalon: a Ma gömbje, az Étel pontszám-pályája, a Napló útvonala, az Edzés csillagkép-alakja és a Test pálcás
műszerei ugyanazt a nyelvet beszélik. A tulaj kérte egysoros fejléc rövidebb és nyugodtabb, mint bármelyik eddigi
változat. Minden adat a meglévő tárolókból jön, egyetlen funkció sem veszett el, a régi kinézet egy kapcsolóval
visszaáll.

**Ami gyenge.** (1) A mély folyamatok még a régi rajzzal nyílnak: aki a „+”-ra vagy az Indításra bök, stílustörést
lát. (2) A sötét, kozmikus üveg műfaja ismerős; a saját karaktert a csillagkép-vonalak és az alak adják, nem az
alapszín. (3) A Test oldal kártyasora hosszú és egyforma súlyú, a hős alatt kevés a ritmus. (4) A mozgás jó rugókkal
megy, de nem követi az ujjat (a hét lapozása és az oldalváltás nem „húzható”). (5) A Ma Atlas-szövege hosszú, a
kártya teteje sok olvasnivaló a 2. képernyőn.

| Szempont | Súly | Pont (10-ből) | Súlyozott |
|---|---|---|---|
| Egyediség | 15 | 7,5 | 11,3 |
| Egység | 15 | 7,0 | 10,5 |
| Használhatóság | 20 | 7,0 | 14,0 |
| Hierarchia | 15 | 7,5 | 11,3 |
| Mozgás | 10 | 6,5 | 6,5 |
| Érték átadása | 15 | 7,0 | 10,5 |
| Technikai minőség | 10 | 7,5 | 7,5 |
| **Összesen** | 100 | | **71,5 / 100** |

**Mit csinálnék következőnek (ha jóváhagyod az irányt):** a rögzítőpanel és az edzéslejátszó Csillagkép-rajza
(ott a legnagyobb a stílustörés), a Test oldal ritmusa (összevont műszerek), húzásra követő hét- és oldalváltás,
kis iPhone és legnagyobb betűméret végigjárása.
