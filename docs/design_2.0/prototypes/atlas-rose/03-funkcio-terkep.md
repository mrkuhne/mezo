# ATLAS Rosé — funkciótérkép (régi → új)

Kiinduló állapot: `origin/main` `ebdd02570` (2026-12-13). Ág: `spike/atlas-rose`. Minden funkció, adat és útvonal
megmaradt; ami máshová került, itt szerepel. Az aloldalak (tolt oldalak, lapok) funkciója változatlan, csak a közös
elemeik (fejléc, szakaszcím, gombok, chipek, Atlas-érme) kapták meg az új anyagot.

## 0. Ami minden oldalon közös

| Régen | Most |
|---|---|
| Négy fül + külön „+” és Boop-gömb az alsó sávban | **Öt egyenrangú fül: Ma · Étel · Napló · Edzés · Test**, mellette az Atlas-érme (beszélgetés) és a „+”. Görgetéskor a fülek az aktív fül ikonjába húzódnak, az Atlas-érme „Kérdezd Atlastól” mezővé nyúlik, a mikrofon és a „+” marad; egy koppintás az ikonra vagy felfelé görgetés visszanyitja |
| Oldalanként saját fejléc (cím, dátumsor, naptár) | **Egy közös, egysoros fejléc** mind az öt oldalon: ATLAS jel és név · (más napon „Ma” gomb) · naptár (a lapján a kiválasztott nap száma) · beállítások. Nincs oldalcím és dátumsor (tulaj, 2026-12-13); a felolvasó kimondja az oldal nevét és a dátumot |
| Oldalanként saját hétsáv | **Egy közös hétsáv** közvetlenül a fejléc alatt, oldalanként saját jelölésekkel (Étel: pontszám-gyűrű, Napló: bejegyzés-pötty, Edzés: terem + sport, Test: mérés-pötty, Ma: semmi) |
| Kiválasztott nap oldalanként külön | **Közös kiválasztott nap**: ha egy oldalon másik napot választasz, a többi oldal is azt nyitja meg, ahol a meglévő szabályok engedik (jövőbeli napot egyik sem nyit meg) |
| Boop-gömb / „Napszem” arc | **Atlas-érme** (réz érme délkörökkel; gondolkodás közben forog, csökkentett mozgásnál áll) |
| „Boop” a látható szövegekben | „Atlas” a Ma, Étel, Napló oldalon és a közös kártyákon (lásd 7. pont: ahol még maradt) |

## 1. Ma

| Régen | Most |
|---|---|
| Hős: dátum, köszönés, három gyűrű | Hős: **három pontszám-érme** (Regeneráció középen, nagyobb), mindegyik a saját részletoldalát nyitja (nagyító átmenettel, mint eddig) |
| Boop üzenete kártya | **Atlas üzenete**: tájképes lap (saját rajzolt hajnal–nappal–alkony–éjjel táj), cím, szöveg, „Beszéljük meg”, alatta „Atlas a tegnapodról” |
| Nap-körhinta (Étel · Mozgás · Egészség lapozó) | Széles **Étel-lap** (pontérme, kcal, három makrómérő → megnyitja az Étel fület), alatta **Mozgás és Egészség** egymás mellett (nagy betűnél egymás alatt) |
| Idővonal üvegkártyán | Idővonal gyöngyház sorokban, kártya nélkül; minden elem saját színű érmén |
| Rutin, Szokások, Szakértők, Tanulás, A heted, Testadatok, hiba- és üres állapot | Mind megvan, ugyanabban a sorrendben (`MaSection`), új anyagban |
| Lehúzásos frissítés | Megvan |

## 2. Étel (régen: Kaja oldal az Étel szobán belül)

| Régen | Most |
|---|---|
| Vissza nyíl, lebegő „+” | Fülként nincs vissza nyíl; aloldalként (Ma-ból megnyitva) megmarad. Az aloldalak saját „+”-a megmaradt |
| Pontszám-tárcsa, szó, felirat | Hős: **pontszám-érme** („pont”), a szó, a felirat pontosan a régi szabályokkal („Rögzíts még N kcal-t…”), kcal / cél, **három makrómérő**. Az egész pontszám-rész egy gomb a pontszám-oldalra |
| Étkezés-rögzítés gombjai (a „+” lapon) | **Rögzítés** rács az oldalon is (Fotó, Szöveg, Vonalkód, Ital…, ugyanaz a láthatósági szabály, mint a „+”-nál) |
| Elemzés alatti étkezések kártyái (öt állapot) | Megvannak, minden gombbal és a megerősítéssel |
| Idővonal (legalul) | **Étkezések** — feljebb került, közvetlenül a rögzítés után; órarács, most-vonal, „+” minden órán (44 pt) |
| Minőség, Vércukorhatás kártyák | Két lap egymás mellett mérővel |
| Nettó energia, makrók (g / %), célok, vércukorgörbe | Megvannak (makróknál pöttyrács helyett mérő) |
| 24 minőségi tényező listája | **„Minőségi tényezők”** lenyitható, alapból csukva, összegzéssel („N pozitív, M negatív”); mind a 24 megnyitható |
| Kereső gomb, Heti menü, Bevásárlólista | „Tervezés és keresés” szakasz az oldal alján, ugyanazokkal a feltételekkel |
| „Kaja” cím, „Kaja-célok”, „Kaja-pontszám”, „Boop elemzi” | „Étel”, „Étel-célok”, „Étel-pontszám”, „Atlas elemzi” |

## 3. Napló

| Régen | Most |
|---|---|
| Négy bejelentkezés jelenete | Hős: „N / 4 kész”, négy érme (kész: energia-érme; most nyitva: réz; kimaradt: szaggatott, „Pótlom” 7 napig; később: halvány). Egy fő gomb: „Most kitöltöm · …” |
| Kész alkalom válaszai | Koppintásra külön lapon a hős alatt |
| Boop a napról (múltbeli nap) | **Atlas a napról** a hős alatt, ugyanazokból az adatokból |
| Napod átlaga körhinta | 2×2 csempe (nagy betűnél egy oszlop), hét-összehasonlítás iránynyíllal is (nem csak színnel) |
| Kézi rögzítés (víz, koffein, alkohol, kiegészítők, sport) | Gyöngyház sorok, ugyanazokkal a gombokkal és írási szabályokkal |
| Bejegyzések | Egy lap: szövegmező, „Mentés”, „Másik napra”, „Hozzáírás”, bejegyzések időponttal |
| Automatikus sorok, A heted sor | Megvannak |
| „Vissza a mai napra” | Új: múltbeli napon a fejléc „Ma” gombja |

## 4. Edzés

| Régen | Most |
|---|---|
| Mai kártya / plakát, tíz állapot | Hős-plakát: címke, cím, három adat, futó edzés mérője, **egy** réz fő gomb (Indítás / Folytatom / Megnézem a mai eredményt), másodlagos és csendes gombok a régi szabállyal |
| „Mi van a termemben” a fejlécben | Külön sor az oldalon (a fejléc egysoros lett) |
| Mezociklus kártya | „Mezociklus” szakasz, heti oszlopokkal (aktuális: réz, könnyítő hét: szaggatott) |
| Szabad edzések körhinta | Két csempe egymás mellett |
| A heted körhinta | „Heti terhelés”: terhelés-érmék sávval és állapottal, alatta a sportlap minden sorral (régen 3 látszott) és a „Részletek” / „Rögzítés” gombokkal |
| Izmok terhelése | Lap a jelmagyarázattal, két oszlop (nagy betűnél egy) |

## 5. Test

| Régen | Most |
|---|---|
| Egészségfigyelő kártya (lent) | **Hős a tetején**: „n / m normál” érme, mondat, eltérő értékek címkéi; „Kapcsold össze” az egyetlen fő gomb |
| Javaslat-kártya | Változatlanul a hős alatt |
| Alvás jelenet | „Alvás” szakasz: széles lap, utolsó éjszaka, 14 éjszaka oszlopai, „Részletek” és „Rögzítés” |
| Súly és Testadatok jelenetek | „Súly és testadatok” szakasz: két csempe egymás mellett, minden adat és gomb megvan |
| Három mérőszám-körhinta | Szakaszonként gyöngyház sorok; koppintásra a sor alatt nyílik a görbe (egyszerre egy) |
| Lehúzásos frissítés | Új: frissíti az egészség-, testadat- és súlyadatokat |

## 6. Részletoldalak és lapok (a közös elemeken keresztül)

| Elem | Változás |
|---|---|
| Minden tolt oldal fejléce | Kis ATLAS jel a cím fölött, Outfit betűs cím |
| Pontszám-részletoldal (Terhelés, Regeneráció, Alvás) | Nagy pontszám-érme a hős lapon, értékcsempék gyöngyház lapon, „Miért nincs adat?” lap — **teljesen átdolgozva, mintaoldal** |
| „+” panel | Gyöngyház üveg, réz étkezés-érmék, gyöngyház gyors-rögzítő érmék, réz csoportcímek |
| Lapok fejléce, választó chipek | Réz felső címke, Outfit cím; bekapcsolt chip réz |
| Szakaszcímek, idővonal-elemek, kártyafejek | Rosé címbetű, érmés ikonok |

## 7. Ismert maradványok (nem a fő oldalak része)

- A „Napértékelés” lap belül még „Boop a napról” feliratú, és régi színeket használ (a Napló saját Atlas-lapot kapott).
- Az étkezés-részletoldal morzsája még „Kaja”; a mély Étel-aloldalak (étkezés, recept, kamra) a régi Étel-színvilágban maradtak.
- A Ma oldal Szokások kártyáján a „Megvan” gomb még a régi lila kitöltött gomb (a többi gomb már réz vagy gyöngyház).
- Az Alvás szoba és a Napló régi kézi-rögzítő lapjai saját régi színüket hozzák (lila, narancs) — a fejlécük már egysoros.
- A beszélgetés-oldal fejléce és a mélyebb szobák (Rutin, Szokások, Testadatok varázsló) nincsenek újrarajzolva — a
  megbízás szerint a jóváhagyás után következnének.

## 8. Fejlesztői kapcsolók a bemutatóhoz (csak fejlesztői változatban)

`-preview shell` mellett: `-vtab ma|etel|naplo|edzes|test` · `-appearance light|dark` · `-dock folded` ·
`-atlasIntel YES` (az intelligencia-helyek mintája a Ma oldalon: egy fő gomb a hősben „Miért látom ezt?”-tel és egy
„Atlas észrevette” kártya; kitalált minta-szöveg, szerverhívás nélkül).

## 9. Második, bátor kör (2026-12-13): hová került a funkció

Az oldalak ugyanazokat az adatokat és műveleteket hívják. Csak a megjelenés és az elrendezés változott. Ahol egy
funkció máshová került:

- **Ma.**
  - A három pontszám közül a Regeneráció középen áll, nagy ékszerként.
  - A Terhelés és az Alvás alatta két kis kapszula. Mindhárom ugyanúgy a saját részletoldalát nyitja.
  - Atlas üzenete tájképes kártya lett: a „Beszéljük meg” gomb nyitja a beszélgetést, a teljes szöveg a kártya alján
    olvasható. A kép maga nem gomb.
  - „Atlas a tegnapodról” a kártya alján, kapszulaként.
  - Az idővonal sorait egy vékony rézszál köti össze.
- **Étel.**
  - A pontszám ékszer-címer; koppintásra ugyanúgy a pontszám aloldalát nyitja.
  - A három makró egy-egy kis érme.
  - A rögzítés hat díszcsempe.
  - Az óránkénti „+” rács helyett egyetlen „Étkezés egy adott órára” sor van, amely 06 és 22 óra közötti
    választót nyit. A rács „most” vonala megszűnt.
  - A keresés tájképes kártya lett.
- **Napló.**
  - A négy bejelentkezés a tájképes kártya alján négy érme: kész, kimaradt + „Pótlom”, most.
  - A kész érmére koppintva továbbra is látszanak a válaszok.
  - A víz, a koffein és az alkohol kő-csempék, ugyanazokkal a gombokkal.
- **Edzés.**
  - A mai edzés tájképes kártya: Indítás, Folytatás vagy az eredmény a képen, „Másik nap” alatta.
  - A blokk hetei érmék.
  - A szabad edzések két csempe; a teljes leírásuk a felolvasó szövegében maradt.
  - A sportok kapszulák, kész vagy tervezett jellel.
  - Az izmok egyenként kis csempék.
- **Test.**
  - Az Egészségfigyelő ékszer-címer.
  - Az Alvás tájképes kártya, a „Részletek” gomb nyitja az éjszakát.
  - A Súly és a Testadatok két tábla nagy számokkal.

Egyetlen funkció sem maradt ki.

## 10. Szövegdiéta az öt főoldalon (2026-12-14)

A tulajdonos kérése: ki a fölösleges szövegekkel. Ahol lehet, mérőóra, sáv és szín mondja el az értéket, az irányát
és a mércéjét; ami magától értetődő, azt ne írjuk ki; a szöveges gombok helyére ikon kerül. Funkció nem veszett el.
**Minden kivett szót a képernyőolvasó továbbra is felolvas.**

**Új közös elemek:**
- kerek ikongomb (pipa = mentés vagy kész, ceruza, +, nyíl = megnyitás, lejátszás = indítás, naptár = másik nap,
  visszanyíl = pótlás);
- mérce a célsávval: a sávon egy rézkeretes szakasz mutatja a célt.

| Oldal | Kivett szöveg | Mi mondja el most |
|---|---|---|
| Ma | „Mai cél 20–40 %” a Terhelésnél | a célsáv a kis mérőórán |
| Ma | az Egészség csempe két mondata | a 9/9 mérőóra és a „normál” szó |
| Ma | „Indítás”, „Megnézem”, „Rendben”, „Megvan”, „Rögzítem” | lejátszás, nyíl, pipa és + ikon |
| Ma | „Még hátravan” és társai az idővonalon | a szaggatott és a teli kapszula |
| Ma | makrónevek, gyakorlatszám és perc szövege | színes pötty, illetve lista- és órajel ikon |
| Étel | „ÉTEL · MA”, „MIT ETTÉL?”, „cél 150 g” | a fül és a naptársáv; a mérőóra íve |
| Étel | „Legtöbbet ad… Legtöbbet von le…” | két címke fel- és lefelé mutató nyíllal, zöld és piros színnel |
| Étel | „/ 2400 kcal” | mérce a kalóriaszám alatt, a végén a cél apró számmal |
| Napló | „A nap négy bejelentkezése”, „A esti bejelentkezés most nyitva” | a „0/4” felirat és a négy érme |
| Napló | „kimaradt”, „most”, „Pótlom”, „Mentés”, „Másik napra” | az érme stílusa; visszanyíl, pipa és naptár ikon |
| Napló | „500 ml / 2,5 l”, „– csésze” | a víz csempéje vízszintként telik; puszta darabszám |
| Edzés | „kezdés / kb. hossz / gyakorlat” | óra, stopper és lista ikon a számok mellett |
| Edzés | „3. hét / 8”, „Optimális sáv: …” | a hetek érmesora; a sáv a mérőórán és egy ikonos címke |
| Edzés | „Részletek”, „+ Rögzítés”, „Másik nap” | nyíl, + és naptár ikon |
| Test | „Minden a megszokott tartományban” és alcíme | a 9/9 ékszer és a „Rendben” szó |
| Test | „Normál tartomány”, „Cél: 82 kg”, „Még 2,1 kg a célig”, „Trend · …” | színes jel; mérce a cél felé zászlóval; irány-nyíl és szám |
| Test | „a szokásos sávban” a mért értékeknél | mérce a szokásos sávval |

**Szövegként maradt:**
- Atlas üzenete és a szakértő idézete;
- a „Beszéljük meg”, a „Válaszolok”, az „Indítás” és a „Keresés” gomb, rövid szóval és ikonnal;
- a hiányt magyarázó hiba- és üres állapotok, rövidítve;
- a valódi adatok: számok, időpontok, nevek.

**Ismert kompromisszum:** a Test oldalon a súlycél felé haladás sávját a cél szövegéből számoljuk, mert az adatok
között nincs külön célszám. Éles bevezetéshez az adatoknak kell számként adniuk a célt és a kiinduló súlyt.

## 11. Szövegdiéta, második kör (2026-12-14)

| Hol | Mi lett | Hová került a funkció |
|---|---|---|
| Ma, Atlas reggeli kártyája | csak a kép, a „Ma” felirat és a nyíl nélküli „Beszéljük meg” gomb | A kártyára koppintva új oldal nyílik: Atlas a mai napról. Itt a teljes üzenet, és „A tegnapod” sor, amely a tegnapi értékelést nyitja. |
| Ma, Heti tanulás | csak „Nézzük meg a hetet” és a hét napjai | A gyanús nap kérdése a heti oldalon van. A „Rendben” (elrejtés) hosszú nyomásra érhető el, és a képernyőolvasóval. |
| Ma, Rutin | csak „Rutin”, a cím (pl. „Őszi fogyás”) és egy érme az aktuális héttel | Súly, cél és oszlopok a Rutin oldalon. |
| Étel, fő blokk | csak a 74-es ékszer, a zöld kalóriasáv és a három makró saját rajzolt ikonnal (comb, kalász, avokádó) | A minősítés és a „legtöbbet ad / von le” a pontszám-aloldalon és a képernyőolvasóban. |
| Étel, rögzítés | a hat rögzítőkocka eltűnt | Ugyanaz a hat lehetőség a „+” gomb alatt. |
| Étel, étkezések | a lap legaljára került | — |
| Test, Súly és Testadatok | szám, célsáv, trend, ikongombok | A többi adat a képernyőolvasóban és a részletoldalakon. |
