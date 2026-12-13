# Atlas · Zúzmara — őszinte önkritika

> Állapot: `spike/atlas-zuzmara`, a jóváhagyási pont előtt (master prompt §26). Nincs beolvasztva a `main`-be,
> nincs kiadva. Ami itt áll, a szimulátorban ellenőrzött állapotot írja le; ami nincs ellenőrizve, azt külön jelzem.

## 1. Súlyozott pontszám (master prompt §16)

| Szempont | Súly | Pont (1–10) | Indok |
|---|---|---|---|
| Vizuális egyediség | 15 % | 7 | Tejfehér és mély palakék csempék, fagytüske-tárcsák, oldalanként saját téli ablak: semmiben nem hasonlít a mostani sötét üveges kinézetre. A rajzolt tájképek viszont egyszerűbbek egy fotónál, és a referenciához közel maradtunk. |
| Egységesség | 15 % | 8 | Egy közös kit, egy fejléc, egy hétsáv, egy fókuszcsempe-szabály mind az öt oldalon és az öt részletoldalon. Gyenge pont: a mélyebb szobák még a régi kinézetben nyílnak, így belépéskor stílusváltás van. |
| Ösztönös használat | 20 % | 7 | Öt egyenrangú fül, közös nap, „Vissza ma”, gyakori műveletek egy koppintásra. Kézzel nem tudtam végigkoppintani (nem volt szimulátor-hozzáférés), a görgetés, a nagyítás és a fül- és napváltás csak a bemutató-útvonalon fut. Az Atlas-érme és a „+” két hasonló kör egymás mellett. |
| Információs hierarchia | 15 % | 7,5 | Minden oldal tetején egy fókuszcsempe a legfontosabbal, alatta párok, utána ablak és lista. A Ma még mindig hosszú, mert minden blokk megmaradt. |
| Mozgás | 10 % | 6,5 | A 20 mozgásélményből 18 kész (összecsukódó sáv, nagyítás csempéből oldalra, számok pörgése, felfedés görgetéskor). A beszélgetés „gondolkodó” jele és a lélegző fókuszcsempe nincs kész. A „kevesebb mozgás” beállítást kódban kezeljük, élőben nem néztem meg. |
| Érték közvetítése | 15 % | 7 | Atlas hangja oldalanként egy ablakban, a mutatók mellett szóval is. Új betekintést nem találtunk ki (szabály szerint). |
| Technikai minőség | 10 % | 7 | Kapcsoló mögött fut, kapcsoló nélkül a mostani app változatlan. Fordul, a tesztek a 6. pont szerint. Gyenge pont: az új oldalak a régiek bekötését másolják (lásd 3/1). |
| **Összesen** | | **7,2 / 10** | |

## 2. Ami jól sikerült

- **Az öt fő oldal egy családban.** Ugyanaz a ritmus mindenhol: fejléc és hétsáv, egy pala fókuszcsempe, alatta
  tejcsempe-párok, egy téli ablak Atlas hangjával, végül a részletek. Az oldalak oldalanként saját jelet tesznek a
  hétsávba.
- **Közös nap.** Egy oldalon választott nap a többin is az lesz. Minden oldal tartja a saját szabályát: a Ma, a Napló
  és a Test nem lép a jövőbe, az Étel és az Edzés igen. A videón a Napló a tegnapot mutatja „Vissza ma” gombbal, a Ma
  ezután visszaáll a mai napra.
- **Az összecsukódó alsó sáv** görgetésre az aktív fül körébe húzódik, az Atlas-érméből „Kérdezd Atlastól” mező lesz,
  a „+” végig marad. Visszagörgetésre vagy koppintásra kinyílik. Késleltetett küszöbbel működik, így nem villog.
- **Paritás.** Az öt oldal minden adata, gombja, lapja és útvonala megvan. Oldalanként tételesen:
  `03-funkcioterkep.md` 6. pont, `paritas-etel.md`, `paritas-naplo.md`, `paritas-edzes.md`, `paritas-test.md`.
- **Állapotok.** Töltés (csontváz-csempék), hiba (Újra), üres, nincs net, múlt nap, első használat, a legnagyobb
  betűméret (a párok egy oszlopba állnak): mind az öt oldalon megnézve.

## 3. Ismert hibák és korlátok

1. **Másolt bekötés.** A Zúzmara-oldalak a régi oldalak tárait, lapjait és útvonalait másolják (például a
   `ZMMaPage` a `MaPage` bekötését). Ha a kísérlet megmarad, a két kinézetnek egy közös nézetmodellre kell állnia,
   különben szétcsúsznak.
2. **Kézi koppintás nincs ellenőrizve.** A szimulátor-panelhez nem kaptam hozzáférést. Ezek kódból vannak ellenőrizve:
   napválasztás a naptár lapon, víz léptetése, napló mentése, Indítás → lejátszó.
3. **A mélyebb oldalak régi kinézetben nyílnak**, kivéve oldalanként egyet: a szobák (Alvás, Szokások, Rutin,
   Szakértők), az Étel aloldalai, a varázslók és a lejátszó. Az Étel aloldalain a „kész” fiók még „Boop · kész”
   feliratot visel.
4. **Képek.** A tájak kóddal rajzoltak, fotó nincs: a képgeneráló kulcsához a gép nem engedett hozzáférést (0 USD
   költés, `04-assetek.md`). Az ablakfátyol most már a havas részen is olvashatóvá teszi a fehér szöveget, de egy jó
   fotó gazdagabb lenne.
5. **A mikrofon** az összecsukott sávban a beszélgetést nyitja; közvetlen diktálás nincs.
6. **Mozgás #19 és #20** nincs kész (a beszélgetés gondolkodó jele, a lélegző fókuszcsempe).
7. **Kis felületi gyengeségek**, melyeket a segédek jeleztek:
   - Az Étel keresőablakának felső felirata világos módban halvány.
   - A vércukor-sáv inkább háttérnek hat, mint „nyugodt zónának”.
   - Az Edzés hétsávján a tervezett és a kész nap jele kicsi, nehéz megkülönböztetni.
8. **Sötét mód fókuszcsempéje.** Éjszaka a fókuszcsempe világos fagylámpa lesz (szándékos fordítás, hogy éjjel is ez
   legyen a legfényesebb pont). Az egyik segéd szerint túl erősen kiemelkedik; ez ízlés kérdése, a tulajdonos dönt.
9. **Egy javítás a kapcsolón kívül.** Az Étel régi betöltése hidegindításkor a csontváz-állapotban ragadhatott (a
   betöltés a kliens előtt futott le). A javítás (`KajaRoot` `.task(id:)`) kapcsoló nélkül is él, a régi útvonalon
   ugyanúgy viselkedik.
10. **Talált, már korábban is meglévő kockázat:** terhelt szimulátoron az app lefagyott egy értesítés-törlő hívásnál
    (alvásemlékeztető). Ez nem a kísérlet hibája, külön jegyként rögzítve: `mezo-r36n9.441`.
11. **A legkisebb iPhone-szélesség** (SE, 375 pont) egyszer meg van nézve: mind az öt oldal elfér, egy levágott
    feliratot javítottunk. A hangfelolvasót (VoiceOver) élőben nem futtattam; a feliratok és tippek kódban minden
    érintett vezérlőn megvannak.

## 4. Kompromisszumok, amelyeket tudatosan vállaltunk

- **Egysoros fejléc oldalcím nélkül** (a tulajdonos kérése, 2026-12-13, egy párhuzamos munkamenet adta át). A fejléc
  csak az ATLAS feliratot, a naptárat és a beállításokat tartja, alatta rögtön a hétsáv; az oldalt az alsó sáv aktív
  füle mutatja. Ára: másik héten a hónap neve nem látszik, csak a nap száma. Az Edzés fejlécén harmadik érmeként
  megmaradt a „Mi van a termemben” (súlyzó ikonnal), mert különben elveszne egy útvonal.

- **Öt fül a régi négy helyett.** Az Étel előlépett fő fülnek, így minden fül kisebb. Cserébe a leggyakoribb szoba
  egy koppintásra van, és a Ma rövid ételösszefoglalója ide vezet.
- **Nincs lapozó kártyasor a Ma „A mai napod” blokkjában**, mindhárom egyszerre látszik (bento). Nincs lapozás, cserébe
  kicsit hosszabb az oldal.
- **Az Edzés küldetései** az áttekintésen függőleges listában vannak, nem lapozóban.
- **Lehúzásos frissítés** került az Edzés és a Test oldalra. Ez új, de csak a meglévő betöltéseket hívja.

## 5. Mi jönne a jóváhagyás után

1. A mélyebb oldalak átrajzolása a kitből (szobák, aloldalak, varázslók, lejátszó), oldalanként egy szeletben.
2. Közös nézetmodell a két kinézet alá (3/1), hogy a kapcsoló ne kettőzze a kódot.
3. A segédek kit-jelöltjei a közös kitbe: több soros gomb, tervgörbe, trendnyíl, hőmérő és villám ikon, léptető csempe,
   osztott mérő, ablakfátyol.
4. Fotók a tájakhoz (ha a képgenerálás engedélyt kap), a beszélgetés gondolkodó jele, a lélegző fókuszcsempe.
5. Kézi végigjárás a telefonon (VoiceOver, kevesebb mozgás, kis kijelző), utána egy javítókör.

## 6. Tesztek

Lásd a `README.md` „Ellenőrzés” részét (kit és app tesztek, eredményekkel).

## 7. A 2. kör után („Belső időjárás”, 2026-12-13)

Részletek: [`06-belso-idojaras.md`](06-belso-idojaras.md).

| Szempont | Súly | 1. kör | 2. kör | Miért változott |
|---|---|---|---|---|
| Vizuális egyediség | 15 % | 7 | 8 | Élő, a saját válaszokból összeálló téli időjárás minden ablakban. Ilyen történetet egyik korábbi kinézet sem mesélt. |
| Egységesség | 15 % | 8 | 8 | A bejelentkezés, az esti zárás és a bevezető négy lépése is Zúzmara lett. A szobák és a varázslók még nem. |
| Ösztönös használat | 20 % | 7 | 7 | A kérdés-képernyő ugyanúgy működik, mint eddig. Kézzel továbbra sincs végigkoppintva. |
| Információs hierarchia | 15 % | 7,5 | 7,5 | Az új csempék (A nap íve, A heted előrejelzése, Kamra) valós adatot mutatnak, de a Ma oldal még hosszabb lett. |
| Mozgás | 10 % | 6,5 | 7,5 | Rugós időjárás-átmenetek, élő tárcsa, és kész a lélegző gomb (a 20. mozgás). A beszélgetés gondolkodó jele (a 19.) még hiányzik. |
| Érték közvetítése | 15 % | 7 | 7,5 | Az időjárás-jelentés egy szóban mondja el a bejelentkezést; az előrejelzés megmutatja a hét terhelését. |
| Technikai minőség | 10 % | 7 | 6,5 | Több a másolt kód: a tárcsa húzás-logikája, a hangfelvétel kezelése, három saját kis szegmens-, pötty- és csúszka-változat. |
| **Összesen** | | **7,2** | **7,5** | |

**Új ismert hibák és korlátok:**

1. **Másolt kód** (lásd 3/1): a `CheckinDial` húzás-logikája és a hangfelvétel kezelése két helyen él. A szegmens, a lépés-pöttyök és a csúszka háromszor (kit, bejelentkezés, bevezető). Ha a kísérlet megmarad, egy közös darabba kell vonni őket.
2. **A kipihentség 1–2-es válasza** nappal is éjszakát rajzol az ablakba. Ez erős hatás, a tulajdonos döntse el, kell-e tompítani.
3. **Az eredménylapon** egy másik pillanatra koppintva a „miért” mondat heti átlag nélkül készül.
4. **A „beolvasott” termékek** a kamra vonalkódos polcsorai: az app nem tart külön beolvasási előzményt. Egy jegyre koppintva a Kamra-kereső nyílik, nem maga a termék.
5. **Nincs megnézve:**
   - a legnagyobb betűméret a bejelentkezésen és a bevezetőn;
   - a „kevesebb mozgás” élőben;
   - a bevezető Health engedély, háttér-olvasás és elutasítás állapota;
   - a fájdalom-tájak és a sóvárgás-fajták képernyője.
6. **Az esti ablakfej** felső felirata az éjszakai tájon halvány.
