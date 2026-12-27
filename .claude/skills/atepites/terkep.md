# Átépítési térkép — Atlas · Porcelán

> Az app minden területe egy sor. Egy sor = egy alkalom (`/atepites <terület>`). A sorrend ajánlás: a naponta használt
> részek előre. Állapot: **hátra** · **folyamatban** (jeggyel) · **kész** (dátum, jegy, beolvasztás).
> „Proto" = a prototípusban (ág: `spike/atlas-karakterkepek`) van Porcelán-változata, ezért ott *frissítés* a munka.
> A méret a mai kód becsült sorszáma (2026-12-18, leltár a fő változatból). Ami ~3 000 fölött van, azt az alkalom az
> elején kettébontja. `előzetes` = a kapcsolóval már látszik a prototípus változata, de még nincs a mai apphoz igazítva.
> Aki végez egy alkalommal, frissíti a sorát, és felveszi, amit leválasztott.

**Állás: 43 kész, 1 kimarad a 44-ből; már csak a Zárás van hátra**, a tulajdonos szavára. Az **Emlékeztetők visszakerült és kész** (32, #326; tulajdonos, 2026-12-25: „az emlékeztetőket vissza kéne tenni kérlek”): már nem rejtett terület, mindkét kinézetben elérhető, az elmentett emlékeztetők újra szólnak. Az **Új blokk (22) kimarad** (tulajdonos, 2026-12-24, #319). A **Widgetek és élő kijelző kész** (31, #323; a #320 kihagyását a tulajdonos még aznap visszavonta, #321). Az **Edzés aloldalai · többi kész** (17b, #317), ezzel az Edzés minden elérhető oldala új kinézetű. A **Kamra, menü, lista kész** (15, #307), a Mezociklusok kész (20, #306). Az **Étel · többi kész** (16, #308), ezzel az Étel minden oldala új kinézetű. A **Blokképítő kész** (21, #309). Hátra: a Zárás. A Receptlista és receptimport kész (14b, #305); a beszélgetésből bekapcsolt új kinézetnél az Étel minden oldala is új, a Mit tud rólam Atlas kész (6, #291), a Testadatok kész (25, #295), az Étkezés és recept oldala kész (14, #298), az Étkezés rögzítése kész (13, #303) (az öt főoldal, A2–A6, a Keret, a beszélgetés, a Keretem, az A heted, a Szokások és a varázslója, a Sport, a Súly, az Alvás, a Heti tanulás, a Bejelentkezés, az Esti zárás, a Rutin oldala, a Rutin varázsló első fele (28, 28b, #304), a Szakértők, az Edzés közben, az Edzés eleje és vége (19, #300), az Edzés aloldalai (17, #302; az aznapi mozgás és az egyedi edzések listája: 17b, #317), a Belépés és indulás, a Ma, a Napló és az Étel aloldalai kész), hármasával (tulajdonos, 2026-12-18, #266); a hiányaik oldalanként: [`2026-12-18-atepites-a1.md`](../../../docs/superpowers/plans/2026-12-18-atepites-a1.md). Az új kinézet főoldalain nincs heti napválasztó sor, napot a naptár vált (#267).

## Alap — e nélkül más nem építhető

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| A1 | Behozás és kapcsoló | A készlet (`BoopDesign/Porcelan`), az öt oldal, a 183 karakterkép, a 48 ikon és a 11 tárgy (`kepek.md`), a leírások a fő változatba; az „Új kinézet" kapcsoló a beállításokban, alapból kikapcsolva; ötfüles alsó sáv a kapcsoló mögött | ~450 mentésnyi lemaradás | igen | **kész** (2026-12-18, `mezo-r36n9.421.2`, beolvasztás: `feat/atepites-a1`) |
| A2 | Ma főoldal | `Ma/` (1 860) + napértékelés kártyája; a Szakértők sora, a Rutin és a Szokások kártyája változott 12-13 óta | ~2 000 | igen | **kész** (2026-12-18, `mezo-r36n9.421.4`, beolvasztás: `feat/atepites-a2-ma`) |
| A3 | Étel főoldal | `Kaja/KajaPage` (1 135) + munkakártyák; ma nincs külön füle, az új sávban lesz | ~1 500 | igen | **kész** (2026-12-19, `mezo-r36n9.421.5`, beolvasztás: `feat/atepites-a3-etel`; a naptár pontjai csak a megnyitott hónapban, #269) |
| A4 | Napló főoldal | `Naplo/` főoldal, négyes jelenet, napértékelés | ~1 000 | igen | **kész** (2026-12-19, `mezo-r36n9.421.8`, beolvasztás: `feat/atepites-a4-naplo`; nem kellett új blokk, 33 / 33 megvan, három apró javítás; a naptár pontjai minden hónapban látszanak, #273) |
| A5 | Edzés főoldal | `EdzesFul/` (1 510) + az `EdzesRoom` napi része | ~2 500 | igen | **kész** (2026-12-18, `mezo-r36n9.421.3`, beolvasztás: `feat/atepites-a5-edzes`; a csengő és a csevegés két Edzés-ajtaja az A2-vel jön) |
| A6 | Test főoldal | `Test/` (1 005) | ~1 000 | igen | **kész** (2026-12-19, `mezo-r36n9.421.7`, beolvasztás: `feat/atepites-a6-test`; a kártyák újra kinyílnak az oldalukba, a naptár minden hónapban jelöli a mérlegeléseket) |

## Keret és Atlas

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 1 | Keret | „+" panel és a gyors rögzítők (víz, súly, alvás, napló, kiegészítő), csengő és lapja, fiók és beállítások lapja | ~2 200 | részben (sáv, fejléc) | **kész** (2026-12-19, `mezo-r36n9.421.10`, beolvasztás: `feat/atepites-1-keret`; egy alkalom, 46 / 46 megvan; semleges szín, #274; a sport rögzítő, a check-in, az étkezés-rögzítő és a „Mit tud rólam Atlas” a saját sorukkal jön) |
| 2 | Beszélgetés · váz | `BoopChat`: szállista, beviteli sáv, csatolás, üres lap, beállítások | ~1 600 | nem | **kész** (2026-12-19, `mezo-r36n9.421.15`, beolvasztás: `feat/atepites-2-chat-vaz`, #277; 63 / 63 megvan, semleges; **az ajtó a 3. sorral nyílik**: addig bekapcsolt új kinézetnél is a mai beszélgetés látszik, `PChatDoor.opened`; a lista lebegő, lekerekített panel; két új ikon: `gallery`, `file`) |
| 3a | Beszélgetés · válaszok | válaszok, jelzők és reakciók, „Mélyebben", amit megjegyzett, minden kártya a válasz alatt (javaslat-, terv- és napi kártyák, szerkesztésük) | ~1 800 | nem | **kész** (2026-12-19, `mezo-r36n9.421.19`, beolvasztás: `feat/atepites-3-chat-valaszok`, #279; 85 / 85 megvan, semleges, a kártya jele a beíró terület színében; **megnyitotta a 2. sor ajtaját**: bekapcsolt új kinézetnél az egész beszélgetés az új kinézetben látszik; nincs új kép) |
| 3b | Beszélgetés · válaszok lapjai | a „miért / források" lap négy fajtája (utánanézett, emlékek, tudom rólad, szakértők) és belső oldala, az emlékcsoportok; a recept / heti menü oldala | ~950 | nem | **kész** (2026-12-19, `mezo-r36n9.421.20`, beolvasztás: `claude/atepites-3b-chat-lapok-780b57`, #283; 42 / 42 megvan, semleges, a forrás és a témakör csak a jelén viseli a területe színét, az Egészség lila; két új minta: összecsukható csoportok, idővonal; a 3a két maradéka javítva; nincs új kép) |
| 4 | Szakértők | sor és kártya a Ma oldalon, a Szakértők oldala, a mai lap | 1 870 | részben (Ma kártya) | **kész** (2026-12-21, `mezo-r36n9.421.30`, #294, beolvasztás: `claude/atepites-4-szakertok-2683a7`) |
| 5 | A heted | heti oldal, finomító lap, jutalomképernyő, belépő kártyák | 1 250 | nem | **kész** (2026-12-19, `mezo-r36n9.421.23`, beolvasztás: `claude/atepites-5-a-heted-b74f30`, #281; 54 / 54 megvan; Napló kék, a Napló ajtaja is kék lett; minden belépő, a Ma kártya, a Napló sor, a csengő és a beszélgetés, az új oldalra visz; nincs konfetti, a rezgés megmaradt; nincs új kép; a Heti tanulás oldala a 23. sorral jön) |
| 6 | Mit tud rólam Atlas | `Tudas`: teljes képernyő, ténykártyák, szerkesztő, szüneteltetés, átnézés | 1 400 | nem | **kész** (2026-12-21, `mezo-r36n9.421.35`, #291; semleges, a témák jele a területük színében; ténykártyák lapozható kártyákon, a tény oldala a régi minden adatával, az „Igaz még?” az A heted kérdéssora gombokkal; 71 / 71) |
| 7 | Keretem és kredit | Keretem lap, szintválasztó, kreditcsomag, feloldó lap | 830 | nem | kész 2026-12-19 (`mezo-r36n9.421.24`, #280) |

## Ma és a napi ritmus

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 8 | Ma aloldalai | pontszámoldal és magyarázó lapja, napértékelő lap | ~700 | igen (pontszámoldal) | **kész** (2026-12-19, `mezo-r36n9.421.12`, beolvasztás: `feat/atepites-ma-aloldalai`, #275; régebbi nap értékelése nincs az új kinézetben, csak a tegnapi a Ma oldalon) |
| 9 | Bejelentkezés | `Ritmus`: a kérdések, hangulat, befejező lap, ábra- és infólapok | ~2 200 | képek megvannak | **kész** (2026-12-19, `mezo-r36n9.421.22`, beolvasztás: `feat/atepites-9-bejelentkezes`, #285; Ma türkiz, a válasz a nagy tárcsa; az esti zárás a 10. sor, addig a régi) |
| 10 | Esti zárás | `Ritmus`: az esti folyamat és összegzése | ~1 300 | nem | **kész** (2026-12-21, `mezo-r36n9.421.33`, beolvasztás: `claude/atepites-10-esti-zaras-21f011`, #289; Ma türkiz, lépésenkénti teljes képernyős oldalak: esti kérdések → a nap célja → értékelés 1–5 és Mesélj → összesítő Atlas céljaival; az 1–5 a tárolt 1–10 fele, a Napló múltbeli napja is „4 / 5”-öt mutat) |
| 11 | Napló aloldalai | napok füle, egy nap részletei, pótlás, edzés-pótló | ~900 | nem | **kész** (2026-12-19, `mezo-r36n9.421.11`, beolvasztás: `feat/atepites-11-naplo-aloldalai`, #276; a napok füle és a nap lapja 12-07 óta nem nyílik, a Napló oldal a naptárral váltja ki; visszakerült a lezárt múltbeli nap esti összegzése; az Edzés sor kikerült a Naplóból; a „Más nap" naptár ikon lett; az utólagos edzésrögzítés az Edzés fülre megy: `mezo-r36n9.509`) |

## Étel

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 12 | Étel aloldalai | Napi pontszám, tényezők, keresés, célok | ~1 300 | igen (pontszám, „miért") | **kész** (2026-12-19, `mezo-r36n9.421.17`, beolvasztás: `feat/atepites-12-etel-aloldalai`, #278; a pontszám-oldalak a Ma pontszám-keretét és „i" lapját kapták; új: egy tényező oldala, keresés, célok és célszerkesztő; a tulajdonos kérésére maga az Étel oldal is rövidült: csak ami számít a célokból és a tényezőkből, az étkezések egy kártyán időpont nélkül, elöl Atlas pontszámával, a vércukorgörbe csak a saját oldalán; három makróikon) |
| 13 | Étkezés rögzítése | rögzítő lap, fotó, szöveg, vonalkód, megerősítő kártya, pillanat-lap | ~3 000 | nem | **kész** (2026-12-23, `mezo-r36n9.421.41`, beolvasztás: `claude/atepites-13-etel-rogzites-dd8c33`, #303; minden étel külön kártya négy értékcsempével, a megerősítő kártya tetején a tányér fotója teljes szélességben; a sorrend mindenhol kalória, szénhidrát, fehérje, zsír; a Kamra felvitele a régi vonalkód-lapot használja) |
| 14 | Étkezés és recept oldala | étkezés részletei, recept oldala, a tényezők és a vércukorhatás lapja | ~1 950 | nem | **kész** (2026-12-22, `mezo-r36n9.421.45`, beolvasztás: `claude/atepites-14-etel-oldalak-0f7c22`, #298; teljes szélességű fotó felül, kártya nélkül; az értékek és a tényezők csempéken az oldalon; a többi név szerinti ajtók mögött) |
| 14b | Receptlista és receptimport | a Receptek lista, a recept behozása linkből, fotóból, szövegből, az „Ezt főztem”, a recept-műhely, a hozzávalónkénti átnézés | ~1 360 | nem | **kész** (2026-12-23, `mezo-r36n9.421.61`, #305, beolvasztás: `claude/atepites-14b-receptlista-783012`; 71 elem: 41 elöl, 22 ajtó mögött, 8 elhagyva; a lista ajtaja az Étel oldalon a kereső alatt, a Kamra ajtaja mellé jön (15); a Rutin varázsló műhelye is az új lapot nyitja, a kitöltő lapja a `mezo-r36n9.421.67`-ig a régi átnézőt) |
| 15 | Kamra, menü, lista | kamra és hozzáadás, egy kamra-étel oldala, heti menü cserével, bevásárlólista a korábbi listákkal és a szokásos tételekkel | ~3 000 | nem | **kész** (2026-12-23, `mezo-r36n9.421.64`, #307, beolvasztás: `claude/atepites-15-kamra-menu-55c51c`; 201 elem: 162 elöl, 27 ajtó mögött, 12 elhagyva; a Kamra ajtaja az Étel oldalon a Receptek mellett; kamra-étel törlése ma sehol nincs az appban) |
| 16 | Étel · többi | a „Kaja beállítások” és a „Koffein-stop” („Napi ritmus”) lap; a vércukor nézetek a 12. és a 14., a kiegészítők pipálása az 1. sorban kész | ~2 500 | nem | **kész** (2026-12-23, `mezo-r36n9.421.62`, #308, beolvasztás: `claude/atepites-16-etel-tobbi-607b10`; 34 elem: 30 elöl, 4 elhagyva; az „Amit kerülök”, a kiegészítők szerkesztése és az étkezés kihagyása lapja 2026-12-07 óta egyik kinézetből sem nyílik, ezért nem épült újra: a beszélgetés kártyái végzik; a Rutin varázsló arány-lépése (28b) mindkét kinézetben átalakult) |

## Edzés és sport

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 17 | Edzés aloldalai | gyakorlatkereső és a gyakorlat oldala, csere, rekordok, terem, „Pihenő vége", technikavideó, „Másik nap" (a lejátszóból, az Edzés oldalról és a napi szerkesztőből is) | ~3 000 | részben | **kész** (2026-12-22, `mezo-r36n9.421.43`, beolvasztás: `claude/atepites-17-edzes-aloldalak-491b69`, #302; kb. 110 elemből 12 a tulajdonos jóváhagyásával elmaradt; a „Pihenő vége" a teremlap aljáról is nyílik; „A terv szerint csináltam" külön jegyben: `mezo-r36n9.509`) |
| 17b | Edzés aloldalai · többi | az „Aznapi mozgás" lap és az „Egyedi edzés" listája és szerkesztőjének belépője | ~900 | nem | **kész** (2026-12-23, `mezo-r36n9.421.75`, #317, beolvasztás: `claude/atepites-17b-edzes-tobbi-ee7777`; 42 elem: 25 elöl, 13 ajtó mögött, 4 elhagyva a tulajdonos jóváhagyásával; új: egy edzés saját oldala a napi lapról, a heti csík helyett naptár gomb; új kép nem kellett) |
| 18 | Edzés közben | a lejátszó (szettek, pihenő, súlybevitel) | ~2 500 | nem (szándékosan karakter nélkül; a pihenőn a padon ülő jelenet marad) | kész 2026-12-21 (`mezo-r36n9.421.40`, #296) |
| 19 | Edzés eleje és vége | eligazítás, „Miért ez?", zárás, a nap eredménye, záró jegyzet (a technikavideó a 17-ben) | ~2 500 | nem | **kész** (2026-12-22, `mezo-r36n9.421.42`, beolvasztás: `claude/atepites-19-edzes-eleje-vege-1ffd28`, #300; a zárás két lépése egy tagolt oldal lett, a küldetéskártyán nincs szám, az indoklás magyar mondatokban szól) |
| 20 | Mezociklusok | otthon, részletek, jelentés, heti átnézés | ~3 100 | nem | **kész** (2026-12-23, `mezo-r36n9.421.60`, beolvasztás: `claude/atepites-20-mezociklusok-42d434`, #306; 115 elem: 92 elöl, 16 ajtó mögött, 7 elhagyva; a heti javaslat kártyája a mezociklusok oldalára került, mert az új kinézetben nem volt ajtaja; az „Atlas javasol egy újat” és az „Éves terv” ajtaja bekapcsolt Rutinnál nincs; a `BlockLoadPage` („Izmok ezen a héten”) csak a régi Edzés-oldalról érhető el, nem épült át) |
| 21 | Blokképítő | Izmok · Napok · Blokk, napi szerkesztő lapok, hetek | ~3 000 | nem | **kész** (2026-12-23, `mezo-r36n9.421.63`, #309, beolvasztás: `claude/atepites-21-blokkepito-9a7854`; 58 sor, az elhagyottak a tervben; új: a gyakorlat fiókja élő hatásokkal és szabályokból számolt tanáccsal, az izom lapján a gyakorlatai naponként) |
| 22 | Új blokk | az új blokk varázslója, „miért" lapok | ~2 500 | nem | **kimarad** (tulajdonos, 2026-12-24, #319: „hagyjuk ki”): bekapcsolt Rutinnál az új kinézetben nincs hozzá ajtó (#306), a blokkot a Rutin varázslója építi; a régi oldal és a kódja megmarad, a régi kinézetben a könyvtár „Boop javasol” gombja nyitja. A Zárásnál külön dönteni kell a régi oldal sorsáról; ha ajtót kap az új kinézetben, előbb át kell építeni |
| 23 | Sport | a Sport oldala, heti lapok, rögzítő és kihagyó lap | 2 300 | részben (sportkártya) | **kész** (2026-12-19, `mezo-r36n9.421.21`, beolvasztás: `claude/atepites-23-sport-c00b4f`, #284; 146 / 146 megvan; Edzés rózsaszín, a rajzokban kondi rózsaszín, sport kék; egy jelenetkártya a mai sportnak; a fejben „Sport rögzítése" minden belső oldalon; minden belépő, az Edzés sportkártyája, az „Egyedi sport", a „+" panel és a Napló sora, az új oldalra vagy lapra visz; nincs új kép) |

## Test

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 24 | Súly | a Súly oldala három füllel (Ma · Test · Napló), magyarázó lap | 560 | igen (más alakban, türkiz) | kész 2026-12-20 (`mezo-r36n9.421.16`, #287) |
| 24b | Alvás | az Alvás oldala és lapja | ~400 | képek megvannak | kész 2026-12-20 (`mezo-r36n9.421.16`, #287) |
| 25 | Testadatok | Testadatok oldala, beállító varázsló, szerkesztő lapok | ~2 000 | igen (oldal) | **kész** (2026-12-21, `mezo-r36n9.421.31`, #295, beolvasztás: `feat/atepites-25-testadatok`; az oldal és az öt testadat-lap új kinézetben, válogatva (#292): 28 elöl, 2 ajtó mögött, 5 elhagyva; a varázsló, a cél- és az alvásidő-lap csak kikapcsolt Rutinnal nyílik, ezért régi marad (tulajdonos: „Mehet így”); a Kaja beállítások és a Koffein-stop lapja az Étel soráé (16)) |
| 26 | Heti tanulás | a Heti tanulás oldala és kártyája | ~1 000 | részben | kész 2026-12-21 (`mezo-r36n9.421.34`, #288) |

## Rutin és szokások

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 27 | Rutin oldala | a Rutin oldala és kártyája | ~2 000 | nem | kész 2026-12-21 (`mezo-r36n9.421.32`, #293) |
| 28 | Rutin varázsló | a húszlépéses felépítő: Rólad, Cél, Edzés, Jóváhagyás fejezet | ~2 000 | igen (a két bemutató lap saját képet kapott; a kérdező lépések szándékosan karakter nélkül) | **kész** (2026-12-22, `mezo-r36n9.421.44`, #297, beolvasztás: `feat/atepites-28-rutin-varazslo`; válogatva (#292): 72 elöl, 9 ajtó mögött, 18 elhagyva; a 9–11. lépés a Blokképítőé (21) és addig régi; az új varázsló a 28b-vel együtt nyílt meg) |
| 28b | Rutin varázsló: Étel, Alvás, Láncok | a 12–21. lépés: Arány, Hatás, Étel bemutató, Étkezés, Célok, Kiegészítők, Receptek, Kamra, Menü (+ kitöltő és műhely lapok), Alvás bemutató, Alvás, Láncaid | ~2 500 | igen (az Étel bemutató lap saját képet kapott, az Alvásé a `hajnal`) | **kész** (2026-12-23, `mezo-r36n9.421.47`, #304, beolvasztás: `claude/atepites-28b-rutin-varazslo-07d1fa`; 154 elem: 117 elöl, 19 ajtó mögött, 18 elhagyva; a kapcsolóval minden bejárat az új varázslót nyitja, a 9–11. lépés a Blokképítőig (21) a mai) |
| 29 | Szokások | Szokások oldala, egy szokás oldala, láncszerkesztő, „Atlas javasol" | ~1 330 | nem | **kész** (2026-12-19, `mezo-r36n9.421.25`, beolvasztás: `feat/atepites-29-szokasok`, #282; 64 / 64 megvan, türkiz (a Ma színe, a tulajdonos választása), a láncok a saját színükben; új minta: a lánc kötele, a napok rácsa; ajtó: Ma kártya, értesítés, Rutin) |
| 29b | Szokás varázsló | az új szokás hétlépéses varázslója (szerkesztés, javaslatból és kísérletből indítva is) | ~900 | nem | **kész** (2026-12-22, `mezo-r36n9.421.27`, beolvasztás: `claude/atepites-29b-szokas-varazslo-5440fe`, #299; 48 elemből 38 elöl, 2 ajtó mögött, 8 elhagyva; hét teljes oldal a 30. sor lépés-oldalán, minden bejárata az új varázslót nyitja) |

## Belépés és az appon kívül

| # | Terület | Mi van benne | Méret | Proto | Állapot |
|---|---|---|---|---|---|
| 30 | Belépés és indulás | bejelentkezés, regisztráció, indulás lépései, Egészség-összekötés, nincs net, nyitóképernyő; **nem sima átépítés: az indulás újratervezése** (tulajdonos, 2026-12-19: „a miénk hiányos szerintem"), kutatással kezdve | ~1 000 | képek megvannak | **kész** (2026-12-19, `mezo-r36n9.421.18`, beolvasztás: `feat/atepites-30-onboarding`; négy rajzolt teljes oldal 0,54 dollárért, #286) |
| 31 | Widgetek és élő kijelző | kezdőképernyő-widgetek („Következő”, „Mai nap”), a zárolt képernyő widgetje, az edzés élő kijelzője | külön célpont (`ios/BoopWidgets/`, `ios/BoopLive/`, ~560 sor) | nem | **kész** (2026-12-25, `mezo-r36n9.421.77`, #321 → #323, beolvasztás: `claude/atepites-31-widgetek-f38d81`; 54 elem: 45 elöl, 0 ajtó mögött, 9 felirat elhagyva a tulajdonos jóváhagyásával; a kapcsoló a közös Keychainen (`widget.look`) és az élő kijelző adatában (`ContentState.porcelan`) jut el a widgetekhez; képek: lekicsinyített másolatok a widget saját képtárában, új kép nem kellett). A Zárásnak: kikapcsolt kapcsolónál a régi arcok (`NextFace`, `DayFace`, `LockFace`, `WorkoutCard`) ma is a régi Napkelte készlet két darabjával rajzolnak (`Hue`, `Orb`): a régi arcokat a régi kinézettel együtt kell eltávolítani, a kapcsoló átadását (`WidgetLook.porcelan`, `ContentState.porcelan`) pedig utána lehet kivenni |
| 32 | Emlékeztetők | az Emlékeztetők oldala, a szerkesztő, „Atlas emlékeztetői” (napközbeni kitöltések, napzárás, lefekvés), „Tudnivalók”, a Ma kártyája; **visszahozás**: 2026-12-07 óta rejtett terület volt (`mezo-r36n9.288.3`), a rejtés a csengetést is kikapcsolta | ~1 300 | nem | **kész** (2026-12-27, `mezo-r36n9.421.78`, #326, beolvasztás: `claude/atlas-emlekeztetok-vissza-47b4ee`; 44 elem: 33 elöl, 7 ajtó mögött, 4 felirat elhagyva a tulajdonos jóváhagyásával; türkiz (a Ma színe, a tulajdonos választása a semleges helyett); a rejtés mindkét kinézetben megszűnt, a régi kinézet a régi oldalt kapja vissza; ajtó: „+” panel, értesítés, a Ma kártyája; új kép nem készült; terv: [`2026-12-25-atepites-emlekeztetok.md`](../../../docs/superpowers/plans/2026-12-25-atepites-emlekeztetok.md)) |
| Z | Zárás | az új kinézet alapértelmezett lesz; a régi képernyők és a régi készlet eltávolítása | 23 lépés | — | **folyamatban: jóváhagyva, fut** (tulajdonos, 2026-12-27, #328: „jóváhagyom. mehet az alap az új egyből, régit töröljük most tuti nem kell, a régi kinézettel mehetnek az ajánlások”; `mezo-r36n9.421.76`). **Az új kinézet 2026-12-27 óta az alapértelmezett** (Z1 + Z6 beolvasztva); a hat régi kinézetű hely pótolva (Z1–Z5 beolvasztva, független átnézéssel); hátravan: a zárolás (Z8), a területenkénti törlés (Z9–Z21b) és a régi készlet (Z22). Előkészítés (2026-12-25): soronkénti ellenőrzés (egy régi oldal sem kapott olyat, ami az újból hiányzik; hat hely még régi kinézetben jön elő) és leltár: [`2026-12-25-atepites-zaras-leltar.md`](../../../docs/superpowers/plans/2026-12-25-atepites-zaras-leltar.md); terv: [`2026-12-25-atepites-zaras.md`](../../../docs/superpowers/plans/2026-12-25-atepites-zaras.md). Jóváhagyásig semmi nem változik az appban |

## Nem épül át (rejtett vagy halott kód)

A rejtett területek listája a kódban: `ios/Boop/Shell/HiddenAreas.swift` (2026-12-18: Pénz, Levél, a régi Évad-oldal,
Energia, a Forma oldala, Kapacitás / átrendezés). Az Emlékeztetők 2026-12-27-án visszakerült (32. sor, `mezo-r36n9.421.78`). Halott kód: a régi gyűrűs kezdőlap. Ezek
nem kapnak sort; ha valamelyik visszakerül az appba, akkor igen. A `ios/Rpg/` egy másik app, nem része ennek.

## Megjegyzések az első alkalmakhoz

- A képes körök (`mezo-r36n9.495`) a karaktert és az ikonokat kb. száz helyen a **régi kinézetű** képernyőkre is
  bekötötték az ágon. Az A1 ezt nem dobja el, hanem a kapcsolóhoz köti: kikapcsolva a mai app látszik változatlanul,
  bekapcsolva az ikonok és a karakter ott is megjelennek, ahol az oldal még nincs átépítve.
- A mai appban négy fül van (Ma · Napló · Edzés · Test), az Étel a Ma oldalról nyílik. A végleges sáv ötfüles; ez a
  kapcsolóval együtt érkezik (A1).
- A leltár nem tudta eldönteni, él-e még a régi Étel-oldal (`EtelRoom`), az `AreaRoom` és a régi Ma-fal a `Nap/`
  mappában. Az érintett alkalom (A3, 1) nézze meg, mielőtt átépítene valamit, ami már nem látszik.
