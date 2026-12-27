# Atlas fejlesztési playbook

> Hogyan építjük az Atlast (2026-12-17-ig Boop; iPhone + Watch app és a szervere) **gyorsan, jó minőségben és tokentakarékosan**.
> A munkamenet skill része: a gép a feladat típusához tartozó fejezetet olvassa el, nem az egészet.
> Tulajdonos: a termékgazda. Utolsó frissítés: 2026-12-01 (mezo-r36n9.254).

---

## 0. Az alapelvek (minden feladatra)

| Elv | Mit jelent a gyakorlatban |
|---|---|
| **Egy munka, egy session** | Ahol elindítod a munkát, ott is fejeződik be: kérdések, leírás, próbaváltozat, terv, építés, ellenőrzés, kiadás. Ha hosszú lesz a beszélgetés, az app helyben tömöríti. Új session csak külön munkához nyílik, vagy ha te kérsz párhuzamos részt. |
| **Előbb befejezünk, aztán kezdünk** | Egyszerre legfeljebb két munka fut, és a rád váró is ide számít. Harmadik csak akkor indul, ha egy lezárult, vagy ha te külön kéred. Az megy előre, amire más munka is vár. |
| **Egy teljes ellenőrzés** | Javítás után csak az érintett részt nézzük meg újra. Szabad szemmel nem látható eltérést nem mérünk. A kisebb látható eltérésekről a gép dönt, és a végén felsorolja őket; a működési hibákat továbbra is javítjuk. |
| **Az emlékezet a jegyben van, nem a chatben** | A haladás, a döntések és a csapdák a jegyben és a tervben élnek, ezért a tömörítés után is van miből folytatni. |
| **Előbb felderítés, aztán építés** | Új képernyő, új technika vagy gyanús hiba előtt egy olcsó kutató megnézi, hogyan csinálják ma a legjobbak (8. fejezet). |
| **A UX/UI az első szempont** | Nem elég, ha működik: szépnek, gyorsnak és egyértelműnek kell lennie, minden állapotában (9. fejezet). |
| **A teljesítmény mérhető** | Gyors indulás, akadásmentes görgetés, offline is használható, kíméli az akkut (9. fejezet). |
| **Takarékos gép** | Olcsó modell a mellékmunkára, szűk olvasás, és tömörítés előtt a gép a jegybe menti az állást (10. fejezet). |

**Hol kell a te jóváhagyásod** (2026-12-17 óta a méret dönti el): apróságnál és hibánál sehol, egy képernyőnél vagy funkciónál
egyszer (②+③), nagy munkánál kétszer (①, majd ②+③).
① a leírás (mit építünk), ② a szimulátoros próbaváltozat (hogy néz ki), ③ a terv (hogyan, mikor kész).
**A ③ után a gép kérdés nélkül végigviszi a munkát** a beolvasztásig, élesítésig és telefonra telepítésig, majd szól,
ha kész. Nem kér „mehet-e” választ, kattintást vagy gombnyomást. Mindent a tervnél kérdez meg, és ott sorolja fel azt
is, **amire engedélyt adsz**. A kisebb és közepes eltérésekről maga dönt, és a végén felsorolja őket. Csak nagyon nagy
eltérésnél áll meg, vagyis ha mást kapnál, mint amit megbeszéltetek, de addig minden mást befejez. Ezenkívül csak az
„előbb mindig kérdez” listánál kérdez (például törlés vagy a tervben nem szereplő éles adatmódosítás). A részletek a
munkamenet skill „After the plan OK” részében vannak.

**Bármilyen projekten?** Az alapelvek, a menet (kezdés → ötletelés → terv → építés → ellenőrzés → lezárás), az
állapotmentés és a takarékossági szabályok bárhol működnek. Ami csak a Mezo/Atlas sajátja: az ízlés-lap, a szimulátoros kapu és a feladatkezelő részletei.

---

## 1. Melyik fejezet kell? (feladattípus-választó)

| Ha ezt mondod… | Típus | Fejezet | A te OK-d |
|---|---|---|---|
| „ez a felirat rossz”, „kicsit nagyobb legyen” | Apróság | 2 | nem kell |
| „nem működik X”, „összeomlik”, „rossz számot mutat” | Hibajavítás | 3 | nem kell |
| „kéne egy képernyő…”, „szebb legyen az Étel oldal” | Új képernyő / UI-munka | 4 | egyszer: ②+③ |
| „építsük meg a B7-et”, bármi, ami több nap | Nagy szelet | 5 | kétszer: ①, majd ②+③ az egész szeletre |
| „a szerver tudja, de az app nem mutatja” | Szerverfunkció az appba | 6 | ③ (és ② ha látszik) |
| „nézd meg, hogy csinálják mások” | Felderítés | 7 | a végén döntés |
| „takarítsuk ki”, „gyorsítsuk fel” | Karbantartás / gyorsítás | 7b | nem kell, ha semmi nem változik a képernyőn |

---

## 2. Apróság (szöveg, szín, térköz, egy gomb)

**Cél:** 1 session, kevés lépés, nincs ceremónia.

1. Jegy (ha nincs) → a gép megkeresi a pontos helyet (szűk keresés, nem végigolvasás).
2. Javítás a közös elemkészlettel (`docs/IZLES.md`), nem egyedi megoldással.
3. Szimulátor-képernyőkép a legkisebb iPhone-on is → app-tesztek → beolvasztás → telepítés.
4. Jelentés egy-két mondatban, a képernyőképpel.

**Kész, ha:** a változás látszik a telefonon, és semmi más nem változott.
**Takarékosság:** nincs ötletelés, nincs felderítés, nincs alügynök.

---

## 3. Hibajavítás

**Cél:** a hiba **oka** legyen meg, ne csak a tünete, és soha ne jöjjön vissza.

1. **Megismétlés:** a gép előidézi a hibát a szimulátorban, vagy a valódi adatokon (az éles adatbázist csak
   olvassa, sosem írja engedély nélkül).
2. **Okkeresés** (`systematic-debugging`): hipotézis → bizonyíték. Ha a hiba platform-szagú (iOS-viselkedés,
   egy keretrendszer furcsasága), előbb gyors felderítés (8. fejezet): ismert hiba-e, van-e rá hivatalos megoldás.
3. **Előbb egy elbukó teszt**, ami megfogja a hibát → javítás → a teszt zöld.
4. **Rokon helyek:** ugyanez a minta máshol is elő tud jönni? Ha igen, ott is javítás, vagy új jegy.
5. Beolvasztás → (szerverhiba esetén) élesítés → telepítés → **élő ellenőrzés a telefonon**.
6. Jelentés: mi volt a baj, mi az oka, mit láthatsz most, mi a garancia, hogy nem jön vissza.

**Kész, ha:** a hiba a telefonon nem jön elő, van rá teszt, és az ok le van írva a jegyben.
**Takarékosság:** az okkeresés a munka sessionjében fut, rövid és célzott lépésekben. A hosszú naplókból csak a releváns
sorokat olvassa ki.

---

## 4. Új képernyő / UI-munka

**Cél:** **világszínvonalú, modern iPhone-élmény** az app saját világában (`docs/IZLES.md`), nem csak egy működő képernyő.

1. **Kezdés:** jegy, „Kész, ha…” lista, a terület emlékei.
2. **Felderítés** (kötelező, 8. fejezet): mit ír erről most az Apple dizájn-útmutatója, milyen friss
   iOS-lehetőség van rá (például új animációk, widgetek, Live Activity, interaktív elemek), és hogyan oldják meg a
   kategória legjobb appjai. Kimenet: egy oldal, linkekkel.
3. **Ötletelés veled**, magyarul, egyszerre egy kérdés. 2–3 irány, ajánlással (nagy munkánál → **① leírás OK**).
   **Tartalomlista (új képernyőnél, 2026-12-25):** mielőtt bármi épül, kapsz egy rövid listát arról, mi lesz a
   képernyőn: minden adat és gomb mellett az áll, hogy *kiemelt*, *elöl*, *ajtó mögött* (info gomb vagy saját oldal)
   vagy *elhagynám*, egy-egy mondat indoklással, a duplikációk és a nem világos feliratok megjelölve. Egyszer
   válaszolsz rá; nagy munkánál ez a leírás része.
4. **Szimulátoros próbaváltozat:** egy eldobható változat a valódi közös elemekből, képernyőképekkel:
   üres, töltődik, hiba, offline, legkisebb iPhone, csökkentett mozgás, nagy betűméret.
   A képi iterálás csak itt történik, weboldalon soha.
   **Mielőtt meglátod, egy független átnézés megy rajta** (2026-12-25): hibák, lapozás és visszahúzás, üres és
   hibás állapotok, akadálymentesség, legkisebb iPhone a legnagyobb betűvel. A súlyos találatok javítva vannak,
   mire eléd kerül, és pár sorban megírom, mit változtatott az átnézés.
5. **Terv** a „Kész, ha…” listával, a próbaváltozattal együtt megmutatva → **②+③ egy OK**.
6. **Építés ugyanebben a sessionben:** a logikához előbb tesztek, a képernyők a jóváhagyott próbaváltozat alapján épülnek.
7. **Ellenőrzés a 9. fejezet mércéjével** (UX/UI + teljesítmény), majd friss szemű átnézés a legerősebb modellel
   arról, amit az első átnézés még nem látott (a megépített kód, a kért módosítások).
8. Lezárás: beolvasztás → telepítés a telefonra → végigjárás → jelentés képekkel → archiválás.

**Kész, ha:** a telefonon pontosan a jóváhagyott próbaváltozat látszik, minden állapotban, akadás nélkül.

---

## 5. Nagy szelet (B6, B7, B8 méretű munkák)

**A munka hosszú lehet, de egy sessionben marad.** A lépések külön beolvasztható részek, nem külön sessionök.

### 5.1 Szelet-térkép (egyszer, az elején)
1. Ötletelés + felderítés az egész szeletre → ① leírás → ② próbaváltozat → ③ **szelet-terv**.
2. A terv **lépésekre** bontja a munkát. Minden lépés egy beolvasztható egység, saját jeggyel és „Kész, ha…”
   listával, és lehetőleg önállóan is értelmes eredmény (például „a szerver tudja”, „a kísérlet lap kész”).
3. A lépések nagyságát az eredmény adja, nem a session hossza. Ne vágd kisebbre, mint amennyi önállóan értelmes.
4. A sorrend és a függőségek a jegyekben vannak, nem a chatben.

### 5.2 Egy lépés menete (végig ugyanabban a sessionben)
1. Olvasd el a tervből a **saját lépést**, és a jegyből a legutóbbi **ÁLLAPOT** bejegyzést, mást nem.
2. Építés → ellenőrzés → beolvasztás. A még be nem kapcsolt részek kapcsoló mögött várnak, így nem gyűlik egy hatalmas,
   kockázatos ág.
3. **Állapotmentés** (5.4), majd ugyanitt jön a következő lépés. A ③ terv jóváhagyása már lefedi: nincs kérdés, kattintás vagy gomb.

### 5.3 Párhuzamosság
- Párhuzamos session csak akkor indul, ha **te kéred**, és a két rész **nem nyúl ugyanahhoz a fájlhoz**. Ez is
  beleszámít a két egyszerre futó munkába.
- Ellenőrzéshez, átnézéshez és kutatáshoz nem nyílik session: ezek helyben vagy alügynökben futnak.
- **Beolvasztó csak kérésre** (2026-12-25): alapból minden munka maga olvaszt be és telepít, egymás után. Ha több
  munka fut egyszerre és egyben szeretnéd megkapni, mondd az egyiknek: „te vagy a beolvasztó”. Akkor a többi megáll
  a kész, átnézett állapotnál, a beolvasztó pedig sorrendet javasol, egy OK után egyenként beolvaszt, egy közös
  változatot telepít, és a végén táblázatban mutatja, mi van beolvasztva, élesítve és telepítve.

### 5.4 Az állapotmentés (a jegyben, legfeljebb 10 sor)
A sablon a munkamenet skill „Állapotmentés” részében van. Menteni kell minden kész lépés után, a hosszfigyelő jelzésére,
és mielőtt a session rád vár. A naplók, mérések és bizonyítékok fájlba kerülnek, a jegybe csak egy hivatkozás: az
étkezésoldal jegye 405 KB-osra nőtt.

A tömörítés részleteket veszíthet, ezért a legutóbbi ÁLLAPOT és az ág az irányadó, nem a chat emléke.
**Soha:** új session csak azért, mert a régi hosszú vagy régi, illetve egy hosszú chat „lemásolása” (fork).

---

## 6. Szerverfunkció az appba (a szerver tudja, az app nem)

1. Kezdés: a funkció sora a „Szerverfunkciók” táblában → a meglévő szerverfelület felderítése (célzott olvasás,
   a kódtérképből indulva).
2. Ha a szervert módosítani kell: előbb a szerződés (a végpont leírása), utána a tesztek, csak aztán a kód. Az
   architektúra-teszt is fut.
3. Az app oldala a 4. fejezet szerint, ha új képernyő kell; ha csak adat kerül egy meglévő képernyőre, a 2. szerint.
4. **Offline és gyorsítótár:** az app azonnal mutassa az utolsó ismert adatot, és a háttérben frissítsen.
5. Élesítés → ellenőrzés, hogy az éles verzió fut → telepítés → élő ellenőrzés → a tábla sorának frissítése.

---

## 7. Felderítés (önálló kutatási feladat)

1. Egy olcsó kutató ügynök, **egy kérdéssel** és kerettel: legfeljebb kb. 10 forrás, egyoldalas jelentés.
2. Források rangsora: Apple hivatalos dokumentáció és az idei fejlesztői konferencia anyagai → Apple dizájn-útmutató
   → elismert szakmai blogok és fórumok → a kategória legjobb appjai.
   Mindig a **legfrissebb** állapotot keresi, és jelzi, ha valami egy újabb iOS-verziót igényel.
3. Kimenet: a jegybe vagy a kutatási tudástárba (`docs/research/`), hogy legközelebb ne kelljen újra keresni.
4. A végén döntés neked, a szokásos szerkezetben (helyzet, gond, lehetőségek, ajánlás).

### 7b. Karbantartás / gyorsítás
1. Előbb mérés (mi lassú, mennyire), csak utána módosítás. A végén újramérés, előtte-utána számokkal.
2. Ha semmi nem változik a képernyőn, nem kell a jóváhagyásod. A jelentés a mért javulást mondja el.

---

## 8. Felderítés minden építés előtt (a „scout”)

| Mikor | Mit keres | Mennyi |
|---|---|---|
| Új képernyő vagy új interakció | Apple dizájn-útmutató, friss iOS-lehetőségek, 3–5 kiváló app megoldása | 1 kutató, kb. 10 forrás |
| Új technika (értesítés, widget, Watch, egészségadat, háttérfrissítés) | a hivatalos, legújabb módszer; a régi, elavult megoldások elkerülése | 1 kutató |
| Platform-szagú hiba | ismert hiba-e, van-e hivatalos javítás vagy kerülőút | gyors, 3–5 forrás |
| Teljesítménygond | az Apple ajánlott mérési és optimalizálási módszere | gyors |

- A felderítést mindig **olcsó modell** végzi, a háttérben, a munkával párhuzamosan.
- Eredménye kötelező fejezet a leírásban (*Prior art*, vagyis „így csinálják mások”), hogy lásd, honnan jön az ötlet.
- Ha a legfrissebb megoldás újabb iOS-t kíván, mint amit az app támogat, a gép szól, és felajánl egy tartalék
  megoldást a régebbi rendszerre.

---

## 9. A minőségi mérce: UX/UI és teljesítmény

### UX/UI — minden képernyőn, minden alkalommal
- **A kinézet és az ízlés egy helyen van leírva: `docs/IZLES.md`.** Minden látható változás előtt olvasd el, és mielőtt
  megmutatod, ellenőrizd vele. A közös elemkészletből építünk, nem egyedileg.
- **Soha nem puritán szöveg + lista** (tulajdonos, 2026-11-26, `mezo-r36n9.177`): minden oldalnak legyen vizuális
  rangsora és saját grafikája — üvegkártyák, a dolog alakját mutató mini-grafikon (hetek íve, gyűrű, izomtérkép,
  idősáv), egy kiemelt „hős” elem felül, lapozható kártyasorok. **A „kevés kártya, sok egymondatos tény” irány
  végleg kivezetve** (tulajdonos, 2026-11-27, `mezo-r36n9.184`, #119): újratervezéskor soha ne javasold újra. Egy csupa-sor lista csak keresés- vagy
  beállításszerű oldalon elfogadható. A próbaváltozat első köre is így készül, nem utólag szépítve.
- **Előbb megnézi, aztán dönt:** amit elindíthat vagy felülírhat (sablon, terv, mezociklus), azt előbb meg tudja
  nyitni átnézésre, és a döntés gombjai (Indítás · Szerkesztés) ott vannak alul — koppintás soha nem indít el
  azonnal semmit.
- **Minden állapot megtervezve:** üres, töltődik, hiba, offline, első használat, sok adat.
- **Egy pillantás alatt érthető:** egy fő cselekvés képernyőnként, egyhüvelykujjas elérés, legalább ujjnyi
  érintési felület.
- **Élő és finom:** értelmes animáció, rezgés-visszajelzés ott, ahol segít; csökkentett mozgás beállításnál
  nyugodt változat.
- **Mindenkinek:** nagy betűméretnél sem esik szét, felolvasóval is használható, elég a kontraszt.
- **Szöveg:** magyar, emberi, szakzsargon nélkül. Soha nincs emoji, és sosem jelenik meg a „Mezo” szó.
- **Legkisebb iPhone-on is** hibátlan, és a Watch-on is, ha érinti.

### Teljesítmény — mérve, nem érzésre
- **Azonnali kép:** a képernyő a tárolt adattal azonnal megjelenik, a friss adat a háttérből jön.
- **Akadásmentes görgetés és animáció**, nehéz képernyőnél műszeres méréssel ellenőrizve.
- **Gyors indulás:** semmi nehéz munka az app indulásakor.
- **Takarékos:** kevés hálózati hívás, nincs fölösleges háttérmunka, kíméli az akkut.
- **Offline:** a fő dolgok net nélkül is mennek, és a változások később szinkronizálódnak.

---

## 10. Takarékossági szabályok (a gépnek)

| Szabály | Miért |
|---|---|
| Egy munka, egy session; kb. 267 ezer tokennél az app helyben tömörít | Egy új session is kb. 90 ezerről indul, és a megnézett öt már 6–8 lépés után kb. 150 ezernél járt. A 16 mért tömörítés után 94–117 ezer maradt. |
| A hossz és az életkor soha nem ok átadásra | A régi határ 85 sessionből 73-ban jelzett, és „+” sessionök sorát nyitotta. |
| Legfeljebb két munka egyszerre | Az étkezésoldalra két másik munka várt, közben újak indultak. |
| Záró blokk csak akkor, ha a munka kész, vagy rád vár | Így látod, mi a teendő, és nem kell minden lépés után hosszú összefoglalót olvasnod. |
| A hosszfigyelő jelzésére a gép ment a jegybe, majd folytatja a munkát | A tömörítés részleteket veszíthet. |
| Az alügynökök olcsó modellen futnak; a drága csak a végső átnézésre és a nehéz tervezésre | A nagy sessionökben az alügynökök vitték a tokenek felét. |
| Egy teljes ellenőrzés, javítás után csak az érintett rész | Az étkezésoldal sorozatához 30 alsession készült, sok ismételt ellenőrzéssel. |
| Végrehajtás alapból egy sessionben; alügynök-sor csak nagy, független részekre | A soros alügynökök (feladatonként építő és ellenőrző) a legdrágábbak. |
| Szűk olvasás: célzott keresés, csak a kellő sorok; hosszú kimenetből csak a vége | A nagy fájlok és naplók a beszélgetésben ragadnak. |
| A Notion nem frissül (2026-12-18 óta befagyasztva) | Napi hat frissítés és a mentések harmada ment rá, és nem olvastad. Az állást tőlem kérdezed. |
| Emlékek: célzott keresés a területre, nem a teljes lista | A teljes emléklista minden lépésben ott ült. |
| Heti takarítás („takarítás”) | Ne maradjanak félkész vagy elfelejtett sessionök. |

---

## 11. Hogyan kérj munkát (a te oldalad)

- **Új munka:** `/flow`, utána szabad szöveggel, amit szeretnél. A gép eldönti a típust. Ha már két munka fut, megmutatja őket, és javaslatot tesz, melyiket fejezzük be előbb.
- **Folytatás:** írj abba a sessionbe, ahol a munka fut. Ha nem tudod, melyik az, kérdezd meg: „hol tartok?”
- **Vége:** „zárjuk le”. Beolvasztás, telepítés, jelentés, archiválás.
- **Rend:** „takarítás” vagy „hol tartok?”, hetente egyszer. Munkánként egy sort kapsz: hol tart, mire vár, melyik session folytatja, és mi zárható le.
- **Ha elveszted a fonalat:** a munka sessionjében kérdezd meg, hol tart. Az állás a jegyben is megvan.
- **Ha valami túl drágának tűnik:** „mennyit fogyasztottunk?”. A gép ugyanúgy megméri, mint 2026-11-25-én.
