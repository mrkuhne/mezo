# ATLAS Rosé — önkritika, kompromisszumok, pontozás

## Röviden a koncepcióról

**„Gyöngyház és réz.”** Egy anyag (festett gyöngyház üveg, élő elmosás nélkül a tartalmon), egy fém (réz: érmék,
peremek, az oldal egyetlen fő gombja, a kijelölés), oldalanként saját hajnali alapszín, hideg ellenpontként mély
türkiz. A fontos ikonok kis érmékre vannak verve. Sötétben ugyanez meleg, éjszakai barna szobaként jelenik meg, nem
egyszerű színfordítás. Atlas arca a délkörös rézérme. Az üzenete fölött saját rajzolt táj van (hajnal, nappal, alkony,
éjjel), kódból rajzolva, kép nélkül.

## Ami szerintem működik

- **Az egysoros fejléc és a közös hét** mind az öt oldalon ugyanaz. A kiválasztott nap az oldalak között megmarad. Ha
  múltbeli nap van nyitva, a naptár rézre vált a nap számával, és megjelenik mellette egy „Ma” gomb. Szöveg nélkül is
  látszik, melyik nap van nyitva.
- **Oldalanként egy hős és egy réz gomb.** A szem tudja, hová nézzen: Ma három pontszám-érméje, Étel pontérméje és
  makrói, Napló négy bejelentkezése, Edzés plakátja, Test egészség-ítélete.
- **Az alsó sáv behúzása:** görgetéskor a fülek az aktív fül ikonjába húzódnak, az Atlas-érme „Kérdezd Atlastól”
  mezővé nyúlik. Felfelé görgetésre vagy koppintásra visszanyílik, csökkentett mozgásnál halványítással.
- **Világos és sötét egy rendszerből:** ugyanazok a jelentések, a sötét rézgombok mélyebb színt kaptak a kontraszt miatt.
- **Funkció-paritás:** minden régi funkció elérhető. Ami máshová került, az a funkciótérképen szerepel.

## Ami gyenge vagy nincs kész (őszintén)

- **A mélyebb oldalak csak részben vannak átöltöztetve.** Közös elemeket kaptak: egysoros fejléc kis ATLAS-jellel,
  szakaszcímek, chipek, lapfejek, Atlas-érme, idővonal-elemek. A saját alapszínük és néhány régi 3D-s kép viszont
  maradt: az Alvás szoba lila, a Testadatok zöldes, a bejelentkezés narancs, „A heted” is régi. A megbízás szerint
  ezek a jóváhagyás után következnének. Teljesen új anyagban egy mintaoldal készült: a pontszámok részletoldala.
- **Hosszú oldalak:** az Étel és a Test sok blokkot visz, mert semmit nem dobtam el. A görgetés hosszú, a hős viszont
  az első képernyőn összefoglal.
- **„Boop” még sok helyen áll** a mély oldalakon (40+ fájl). Átírtam a fő oldalakat, a beszélgetés mezőjét, a
  fiókban az „Mit tud rólam Atlas” sort és az Atlas-kártyákat. A többi gépies átnevezés, külön munkaként.
- **Mozgás:** megvan a fül-váltás, a sáv behúzása, a fejléc üvegesedése, a mérők feltöltődése, a gombnyomás és a
  nagyító átmenet a pontszámoktól a részletoldalig. A 20 mozgásélményből nem mindegyik kapott külön kidolgozást,
  például az étkezés mentése és a szokás-pipa a régi animációval maradt.
- **Saját képek:** nem generáltam képet (0 USD a 0,50 USD keretből). A táj, az érmék és az ATLAS-jel kódból rajzolt.
  Emberi alak nincs a fő oldalakon, ezért férfi/női változatra nem volt szükség. Az Edzés plakát 3D súlyzója helyett
  rézérme áll. Egy generált, rézszínű edzésplakát a következő körben szebb lehetne.
- **Amit ellenőriztem (2026-12-13):** az alkalmazás 1094 automatikus tesztje és a dizájnkészlet tesztjei zöldek (a két
  színt rögzítő teszt a Rosé értékekre frissült). Valódi szimulátoros képek mindkét módban: `kepek/`. Négy felvétel a
  fő átmenetekről és egy teljes útról: `felvetelek/`.
- **Nem ellenőriztem:** a legnagyobb betűméreteket minden oldalon, VoiceOverrel végigmenve; a legkisebb iPhone-szélességet; Instruments-mérést a görgetésről. Ezeket a
  jóváhagyás utáni körre hagytam.

## Kompromisszumok

| Döntés | Miért | Ára |
|---|---|---|
| Nincs oldalcím a fejlécben | A tulaj kérése (2026-12-13), rövid fejléc | Az oldalt az alsó sáv kijelölése nevezi meg; a felolvasó kimondja |
| A mély oldalak nincsenek újrarajzolva | A megbízás: a prototípus után álljunk meg | Az aloldalakon vegyes a kép |
| Kódból rajzolt táj és érmék, nem generált képek | Éles, kis méretű, sötétben is igazodik, ingyenes | Kevésbé „fotós”, mint a referencia tájképe |
| Gyöngyház lap a Ma kártyáin a régi festett egek helyett | Egy anyag, nyugodtabb oldal | A Szakértők és a Rutin kártya kevésbé „egyedi” |

## Súlyozott pontozás (saját, kritikus becslés)

| Szempont | Súly | Pont | Indok |
|---|---|---|---|
| Egyediség | 15 | 11 | Saját réz-gyöngyház nyelv, érmék, táj; de a referenciához hű |
| Koherencia | 15 | 11 | Az öt főoldal egységes, a mély oldalak vegyesek |
| Használhatóság | 20 | 15 | Rövid fejléc, közös nap, egy fő gomb; hosszú Étel/Test |
| Hierarchia | 15 | 11 | Egy hős oldalanként; a szakaszok sűrűek |
| Mozgás | 10 | 6 | Fő átmenetek megvannak, nem mind a 20 élmény |
| Értékközvetítés | 15 | 11 | Prémium, nyugodt; az adatok elöl |
| Technikai minőség | 10 | 8 | Ugyanazok az adatforrások, nincs új szerverlogika, fordul, a készlet tesztjei zöldek |
| **Összesen** | **100** | **73** | |

## Második, bátor kör (2026-12-13) — újraértékelés

**Mi változott.** Az első kör az eredeti app elrendezését színezte át. A második a referencia saját tárgyaiból
rakja össze az oldalakat:

- Ma, Étel és Test egy-egy középre állított rózsaarany ékszer-címerrel nyit.
- Napló és Edzés egy tájképes kártyával nyit, rajta fehér gombbal.
- A műveletcsoportok díszcsempék lettek.
- A listák vastag gyöngyház kapszulák, bennük csokoládé érme.
- A Napló kézi rögzítése három kiemelő kő: mélyzöld víz, réz koffein, barack alkohol.
- A betű talpas lett, és az egész képernyő egy üveglap, átlós fénysávokkal.

**Ami még gyenge:**

- A mély aloldalak (szobák, varázslók, beállítások) még az első kör anyagában vannak. Színben illeszkednek, de nem
  kaptak címert, tájképet vagy köveket.
- Az alvás oszlopai a saját levendula színükben maradtak (ez mért szín). A rózsás képen ez az egyetlen hideg folt.
- Néhány hosszú szöveg sűrű a kis csempéken, például az Egészség csempe mondata a Ma oldalon.
- A Ma oldalon a Terhelés felirata („Mai cél 20–40 %”) két sorba törik.
- A tájképek csak hangulatot adnak. Ha nincs kép, a kártya akkor is olvasható, de a rózsás hatás gyengébb.

| Szempont | Súly | Pont (2. kör) | Indok |
|---|---|---|---|
| Egyediség | 15 | 13 | Saját „ékszerdoboz” nyelv: címer, kövek, tájkép, talpas betű; már nem az eredeti vonal |
| Koherencia | 15 | 12 | Az öt főoldal és a sáv egy nyelv; a mély aloldalak még nem |
| Használhatóság | 20 | 15 | Ugyanaz a rövid fejléc és közös nap; a címerek több helyet vesznek el a tartalom elől |
| Hierarchia | 15 | 13 | Oldalanként egy erős nyitó tárgy, utána csempék és kapszulák |
| Mozgás | 10 | 6 | Az első kör átmenetei megmaradtak, újak nem készültek |
| Értékközvetítés | 15 | 13 | Prémium, nyugodt, a referencia hangulata mindenhol |
| Technikai minőség | 10 | 8 | Ugyanazok az adatforrások és műveletek; fordul, tesztek a 04-es dokumentumban |
| **Összesen** | **100** | **80** | |

## Harmadik lépés: szövegdiéta (2026-12-14)

Az öt főoldalon nagyjából a felére csökkent a kiírt szöveg. A célokat és sávokat a mérőórák és a mércék mutatják, az
irányt egy színes nyíl, a magától értetődő gombok pedig ikonok lettek. A képek a referenciához még közelebb kerültek:
kevés szó, több tárgy.

**Ami még gyenge:**
- Az ikonokat meg kell tanulni. A nyíl („részletek”) és a pipa („mentés”) egyértelmű, a naptár („másik nap”) és a
  visszanyíl („pótlom”) kevésbé.
- Néhány helyen a szám mellől eltűnt a mértékegység vagy a magyarázat. A „4×” a Rutin jelenetben szöveg nélkül
  áll, és csak az ikon mondja meg, mire vonatkozik.
- A súlycél sávja a cél szövegéből számol (03-as dokumentum, 10. szakasz).

**Változás a pontokban:** Hierarchia 13 → 14, Használhatóság 15 → 16 (kevesebb olvasnivaló, ugyanannyi funkció),
Értékközvetítés 13 → 14. **Összesen 80 → 83.**

**Szövegdiéta, második kör (2026-12-14).** A tulajdonos kérésére a Ma, az Étel és a Test főoldal tovább fogyott. A
Ma reggeli kártyája csak kép és egy gomb, a mese saját oldalra került. A heti tanulás és a Rutin egy-egy sor. Az Étel
fő blokkja ékszer, sáv és három ikon. Ami még szöveges: a Ma „A mai napod” Étel tábláján még ott a „pont” és a
„/ 2400 kcal” felirat. Egységesítésnél ezt is az Étel oldal mintájára kellene átírni.
