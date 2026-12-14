# ATLAS · Fényasztal — átadás

> Önálló designkísérlet (`mezo-r36n9.434`) · ág: `design/atlas-fenyasztal` · alap: `ebdd02570` (main, 2026-12-13)
> · **nincs main-be olvasztva, nincs kiadva** · a megbízás: [`00-megbizas.md`](00-megbizas.md) · a munkakánon (angol,
> technikai): [`01-kreativ-irany-es-terv.md`](01-kreativ-irany-es-terv.md).

> **Második kör (2026-12-13 este):** a tulajdonos visszajelzése után az oldalak teteje újraépült — a hologram most
> maga az oldal funkciója, a bal menü kikerült, az ajtók hologram-modulok lettek. Ami ebben a dokumentumban az első
> körről szól (színpad gyűrűvel, sín, pontszám-cellák, fényképes csempék), az **felülírva**; a második kör leírása:
> [`03-masodik-kor.md`](03-masodik-kor.md), az eredménye és az új önértékelés: [13. fejezet](#13-második-kör--eredmény).

> **Harmadik kör (2026-12-14):** szövegdiéta az öt főoldalon és könnyű, hologramos üvegdobozok — lásd
> [14. fejezet](#14-harmadik-kör--szövegdiéta-és-hologram-üveg).

## 1. Hogyan nézd meg

1. Szimulátor: **„Atlas · Fényasztal”** (iPhone 17 Pro Max). Az app ott van telepítve; ha nem fut, a kezdőképernyőn
   a Boop ikon indítja.
2. Újraépítés és indítás ebből a munkapéldányból:
   ```bash
   cd ios && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project Boop.xcodeproj \
     -scheme Boop -destination "platform=iOS Simulator,name=Atlas · Fényasztal" -derivedDataPath build/app
   xcrun simctl install "Atlas · Fényasztal" build/app/Build/Products/Debug-iphonesimulator/Boop.app
   xcrun simctl launch "Atlas · Fényasztal" io.mrkuhne.boop -preview shell -appearance dark
   ```
3. Kapcsolók az indításhoz: `-appearance dark|light` · `-fatab ma|etel|naplo|edzes|test` (melyik oldal nyíljon) ·
   `-faScroll <rész>` (az oldal egy részéhez görget) · `-faFolded YES` (összecsukott alsó sáv) · `-look eredeti`
   (a régi kinézet, összehasonlításhoz). A `-preview shell` kitalált, de valódinak látszó mintaadatot mutat; a
   szimulátorból a gép tűzfala miatt nincs élő szerver.

**Második kör képei.** Az öt főoldal sötétben: [`kepek/masodik-kor-sotet.jpg`](kepek/masodik-kor-sotet.jpg),
világosban: [`kepek/masodik-kor-vilagos.jpg`](kepek/masodik-kor-vilagos.jpg); a hologramok közelről:
[`kepek/masodik-kor-hologramok.jpg`](kepek/masodik-kor-hologramok.jpg); görgetve (Ma idővonal, Napló, Edzés):
[`kepek/masodik-kor-gorgetve.jpg`](kepek/masodik-kor-gorgetve.jpg).

**Első kör képei és felvételek** (összehasonlításhoz). Az öt főoldal sötétben: [`kepek/otoldal-sotet.jpg`](kepek/otoldal-sotet.jpg), világosban:
[`kepek/otoldal-vilagos.jpg`](kepek/otoldal-vilagos.jpg); görgetve, összecsukott alsó sávval:
[`kepek/gorgetve-osszecsukott-dokk.jpg`](kepek/gorgetve-osszecsukott-dokk.jpg); öt részoldal sötétben és világosban
(Terhelés, bejelentkezés, Alvás, beszélgetés, étkezés-rögzítő):
[`kepek/reszoldalak-sotet-vilagos.jpg`](kepek/reszoldalak-sotet-vilagos.jpg). Két felvétel a `felvetelek/` mappában
(a méretük miatt csak ezen a gépen, nincsenek feltöltve): `fo-mozgasok.mp4` — görgetés és alsó sáv, fülváltás, mutató
→ részletoldal és vissza húzással, hétváltás, „Vissza a mai napra”; `etkezes-rogzites.mp4` — „+” → Szöveg → leírás →
Kiszámolom → visszajelzés → Étel oldal.

## 2. A koncepció

**Fényasztal.** A referencia egy sötét szobában világító műszerfal: középen egy talapzaton álló gyűrű, ami
hologramot vetít, körülötte keretezett, egymáshoz illesztett műszerpanelek. Ebből három dolgot vettem át, és
semmi mást: **(1) a színpadot** — minden főoldal egy talapzatos fénygyűrűvel nyílik, ami az oldal tárgyát vetíti
(Ma: forgó földgömb, Étel: tál, Napló: nyitott jegyzetfüzet, Edzés: kettlebell, Test: emberalak); **(2) a
műszerfalat** — az adatok nem kártyák egymás alatt, hanem sűrű, egymáshoz illesztett, vékony fénykeretes panelek,
párban, ahol a tartalom rövid; **(3) az egyetlen fényszínt** — egy hideg ciánkék fény minden, ami „élő”; más szín
csak jelzés (meleg = figyelj, zöld = rendben, piros = hiba), és a makrók saját színe.

A világos mód nem a sötét megfordítása: **ugyanaz az asztal felkapcsolt alsó világítással** — világos rajzlap, a
fény tusvonallá válik, a hologramokból tusrajz lesz (ugyanaz a kép, fénymaszkként használva).

Ami a referenciából **nem** jött át: az okosotthon-tartalom, az orosz szöveg, a fényképes eszközkártyák szerepe
(nálunk a csempék „ajtók” a szobákba), a sűrű kis ikonok tömege a fejlécben.

## 3. A közös keret

- **Fejléc — egyetlen rövid sor** (a te kérésed, a Horizont kísérletből továbbítva): ATLAS jel és név · naptár ikon
  · beállítások ikon. Nincs oldalcím, nincs dátumsor, görgetéskor sem. Ha nem a mai napot nézed, a naptár ikon
  kivilágosodik és kap egy meleg pöttyöt; a felolvasó (VoiceOver) kimondja az oldal nevét és a kiválasztott napot.
- **Napválasztó** közvetlenül alatta: a hét hét napja hétfőtől, a kiválasztott világít, a mai alá van húzva, a
  napokon az oldal saját jelei (pl. edzésnap, kitöltött nap). Oldalra húzva hetet lép; jövőbeli nap csak ott
  választható, ahol eddig is.
- **Színpad**: balra egy sín az oldal részeihez (koppintásra odaugrik), középen a hologram, jobbra három mutató.
- **Ajtók**: fényképes csempék a szobákhoz, amiket az oldal birtokol.
- **Műszerfal**: a nap adatai panelekben.
- **Alsó sáv**: felül a hosszú „Kérdezd Atlastól” mező mikrofonnal és mellette a kerek „+”, alatta az öt fül
  (Ma · Étel · Napló · Edzés · Test). Lefelé görgetve az öt fül balra összecsúszik az aktív fül ikonjává, és a sor
  `[ikon] [Kérdezd Atlastól … mikrofon] [+]` lesz; felfelé görgetve, a tetejére érve vagy az ikonra koppintva
  visszanyílik. Egy rugós mozgás, közben is megszakítható. Ha egy oldal ráborul (részletoldal), a sáv eltűnik.

## 4. Designrendszer (röviden — a teljes táblák a kánon §3-ban)

| Réteg | Sötét | Világos |
|---|---|---|
| Alap | majdnem fekete kék (#02070D) finom rácsvonalakkal | hideg rajzlap (#EDF3F6) ugyanazzal a ráccsal |
| Panel | mélykék üveg, 1 pt fénykeret, sarokjelek | fehér lap, tuskeret |
| Fény | cián #3FE0FF (kiemelt #A6F4FF) | mély cián tus #00708F |
| Jelzés | meleg #FFB547 · rendben #4ADE9B · hiba #FF6B6B | ugyanezek tompítva |
| Szöveg | fehér 100 / 72 / 48 % | majdnem fekete 100 / 70 / 50 % |

- **Betűk**: számok, címek, apró feliratok Outfit (vékony, nagy számok — ahogy a referencián); folyó szöveg a
  rendszerbetű, hogy a még át nem épített aloldalak ugyanúgy olvassanak.
- **Forma**: panel 14 pt sarok, cella 12, címke 8; 10 pt hézag, 14 pt margó; mélység = fény, nem árnyék.
- **Elemek** (`BoopDesign/Fenyasztal`): panel és panelfej, pár, csempe, címke · ívmérő, gyűrű, glória, oszlopok,
  vonaldiagram sávval, szint, adat, nagy kijelző, állapotsor, pöttysor · gombok (fő, keretes, szöveg), kerek
  ikongomb, választó, léptető · színpad, talapzat, gyűrűkapu, földgömb, hologram, sín, mutatócella · fejléc,
  napválasztó, alsó sáv · váz, üres és hiba állapot.
- **Az egész app egyszerre öltözik át**: a régi elemkészlet színei és kártyaüvege a Fényasztal palettájával és
  panelkeretével válaszol, ha az új kinézet be van kapcsolva — ezért a még át nem épített aloldalak és lapok is az
  új világban jelennek meg. A régi kinézet egy kapcsolóval (`-look eredeti`) érintetlenül visszahozható.

## 5. Mozgás

Egy rugócsalád az egész appban (gyors: 0,28 s · navigáció: 0,38 s · mutató: 0,75 s, mind túllövés nélkül), minden
mozgás megszakítható, és a „Mozgás csökkentése” beállításnál halványításra vagy azonnali váltásra cserélődik. A
megbízás 20 pontja:

| # | Mozgás | Itt így működik | Állapot |
|---|---|---|---|
| 1 | Főoldalak közti váltás | a tartalom 28 pt-t csúszik a fül irányába és áttűnik; minden fül megtartja a saját helyét és görgetését | kész |
| 2 | Alsó sáv összecsukása | görgetésre az öt fül az aktív ikonba csúszik, a mező kitágul; visszafelé ugyanaz, közben is megfordítható | kész |
| 3 | Dátum- és hétváltás | a napsáv a hét irányába tolódik ki és be; napváltáskor a falak a helyükön frissülnek | kész |
| 4 | Görgetésfüggő fejléc | az egysoros fejléc alá tömör alap és fénycsík kerül, ahogy a tartalom alácsúszik | kész |
| 5 | Mutató → részletoldal | a Ma három mutatója a rendszer „zoom” átmenetével nyílik a saját részletoldalába, és oda zárul vissza | kész |
| 6 | Kártyák, beágyazott oldalak | ajtók és panelek a rendszer tolásával nyílnak; a dokk eltűnik, visszatéréskor visszajön | kész |
| 7 | Visszalépés húzással | a rendszer szélhúzása minden ráborított oldalon | kész (rendszer) |
| 8 | Lapok, felugrók | rendszer-lapok (a „+” panel, rögzítők, naptár) | kész (rendszer) |
| 9 | Grafikonok, mérőszámok változása | ívmérők és gyűrűk rugóval töltődnek, oszlopok lépcsőzetesen nőnek; napváltáskor az új értékre mozdulnak | kész |
| 10 | Szokás teljesítése | a régi szokáskártya visszajelzése, új keretben | régi, átöltöztetve |
| 11 | Étkezés rögzítése | a régi eredménylap (csillagok) | régi, átöltöztetve |
| 12 | Edzés indítása / vége | a régi lejátszó és záróceremónia | régi, átöltöztetve |
| 13 | AI-válaszok megjelenése | a régi beszélgetés; az Intelligence keretei csak helyként vannak kijelölve | nincs új |
| 14 | Váz → tartalom | fénycsík fut át a vázpaneleken, utána a panelek lépcsőzetesen beúsznak | kész |
| 15 | Mentés / hiba visszajelzés | hiba sor „Újra” gombbal; a régi mentési jelzések maradtak | részben |
| 16 | Kinyíló részek | a Napló bejelentkezés-cellái helyben nyitják a részleteket | részben |
| 17 | Húzásos frissítés | minden főoldalon, az oldal saját újratöltésével (az Edzésen nincs mit újratölteni) | kész |
| 18 | Üres ↔ aktív állapot | üres állapot saját panellel; az átmenet áttűnés | részben |
| 19 | Billentyűzet | a rendszer kezeli (Napló írás, beszélgetés) | rendszer |
| 20 | Lapozók, interaktív grafikonok | a választók rugóval váltanak; a színpad gyűrűje és hologramja 30 kép/mp-vel él, háttérben és csökkentett mozgásnál áll | kész |

**Nincs megmérve**: a 60/120 kép/mp-t mérőprogrammal nem mértem; a szimulátoron szemre folyamatos.

## 6. Saját képek

Részletek és költség: [`assets/README.md`](assets/README.md). Röviden: 31 kép készült **0,279 USD**-ért (keret:
1,00 USD), 26 került az appba: hat hologram (tál, kettlebell, jegyzetfüzet, férfi / női / semleges alak) és húsz
ajtócsempe. A kérésekben nem szerepelt név, termék vagy személyes adat. Az emberalak csak illusztráció, az
izomterhelést továbbra is az app ellenőrzött izomjelei mutatják.

## 7. Oldaltérkép (IA)

```
Fejléc (minden főoldalon): ATLAS · naptár · beállítások (fiók, értesítések, kinézet)
Napválasztó (minden főoldalon) ─ a kiválasztott nap minden falat átállít

Ma ─ színpad: földgömb · Terhelés / Regeneráció / Alvás mutató → részletoldal (zoom)
   ├ ajtók: Szokások · Rutin · Szakértők · A heted
   └ fal: Atlas üzenete (→ beszélgetés, „Atlas a tegnapodról”) · Étel | Mozgás pár · Egészségfigyelő → Test
          · Heti tanulás · Rutin · Idővonal · Rutin kártya · Szakértők · Szokások · (múlt nap: „Vissza a mai napra”)
Étel ─ színpad: tál · Keret / Fehérje / Pontszám (→ pontszám oldal)
   ├ ajtók: Keresés · Heti menü · Bevásárlólista (ha van futó Rutin)
   └ fal: futó feldolgozások · A nap pontszáma · Minőség | Vércukorhatás · Kaja-célok (→ célok) · Makrók g/%
          · Nettó energia · Vércukor-görbe (étkezés-pöttyökkel) · Minőségi tényezők (→ tényező) · Étkezések
          (rögzítés, 06–22 óra gyorsgombok, étkezés → saját oldal) · Heti menü
Napló ─ színpad: jegyzetfüzet · Energia / Hangulat / Feszültség átlag
   ├ ajtók: Bejelentkezés · Esti zárás · A heted · Naplóírás
   └ fal: (múlt nap: Atlas a napról) · Négy bejelentkezés (pótlás, részletek helyben) · A napod átlaga
          · A heted · Kézi rögzítés (víz, koffein, alkohol, kiegészítők, sport) · Bejegyzések · Automatikus
Edzés ─ színpad: kettlebell · Kardió terhelés / Izom terhelés / Heti edzések; fejléc: „Mi van a termemben”
   ├ ajtók: Mezociklus · Egyedi edzés · Egyedi sport
   └ fal: Mai edzés (indítás / folytatás / eredmény / másik nap / aznapi mozgás) · Mezociklus (→ blokk)
          vagy Rutin építése · A heted (kardió, izom sávval) · Sport a héten (→ Sport szoba, rögzítés)
          · Izmok terhelése (8 izomcsoport, az app saját izomjeleivel)
Test ─ színpad: alak (férfi / női / semleges a profil szerint) · Alvás / Súlytrend / Egészség
   ├ ajtók: Alvás · Súly · Testadatok
   └ fal: Egészségfigyelő · Beállítási javaslat · Alvás (14 éjszaka) · Súly · Testadatok és célok
          · Összetétel · Szív · Egyéb mérések

Alsó sáv: Ma · Étel · Napló · Edzés · Test │ Kérdezd Atlastól (→ beszélgetés, mikrofon) │ + (gyors rögzítés:
étkezés fotó/szöveg/vonalkód/recept/kamra/ital · víz · kiegészítők · edzés indítása · sport · súly · bejelentkezés
· napló · alvás)
```

## 8. Funkciók helye — régi → új

Elv: **semmi nem tűnt el**. Minden oldal régi logikája érintetlen; az új oldal ugyanazokat a műveleteket hívja.
Amit valami több helyre is kitesz, az új út, nem új funkció.

| Oldal | Régi blokk | Új helye |
|---|---|---|
| mind | oldalcím, dátumsor, saját naptár gomb | egysoros fejléc naptár ikonja; cím és dátum nincs (kérésed szerint) |
| mind | saját hétsáv | közös napválasztó, ugyanazokkal a napjelekkel |
| Ma | festett napkártyák (Étel, Mozgás, Egészség) | Étel / Mozgás panelpár + Egészségfigyelő panel |
| Ma | Boop üzenete | „Atlas üzenete” panel (ugyanaz a szöveg és gombok) |
| Ma | Szokások / Rutin / Szakértők | ajtók + a régi kártyák a falon |
| Étel | pontszám-tárcsa a fejben | színpad „Pontszám” mutató + „A nap pontszáma” panel |
| Étel | órás idővonal-rács | Étkezések panel: lista + 06–22 óra gyorsgombok (minden óra elérhető, de nincs „most” vonal a rácson) |
| Étel | heti menü kártya | két ajtó + Heti menü panel |
| Étel | vissza gomb | megszűnt: az Étel főoldal lett, a fül viszi |
| Étel | jövőbeli nap a hétsávon (csendben a mára rögzített) | jövőbeli nap nem választható, mint a naptárban |
| Napló | négy bejelentkezés jelenet | Négy bejelentkezés panel + ajtó + sín |
| Napló | A napod átlaga | színpad három mutatója + átlag panel |
| Napló | (új út) | Bejelentkezés és Esti zárás ajtó a mai napon (eddig csak a „+” vagy a nyitott esti sáv vitt oda) |
| Edzés | mai edzés kártya + plakát | Mai edzés panel (minden állapot: pihenő, sport, kész, múlt, jövő) |
| Edzés | Egyedi körhinta | két ajtó: Egyedi edzés, Egyedi sport |
| Edzés | (új út) | Mezociklus ajtó is (ugyanaz, mint a panel) |
| Test | Alvás / Súly jelenetek | mutató + ajtó + teljes panel |
| Test | összegző kártya | panel a színpad után |

**Szándékosan nem bekötött, ma sem elérhető dolgok az Étel szobából** (nem kerültek új ajtóra, hogy ne nőjön a
felület döntés nélkül): receptimport, „Ezt főztem”, kamra hozzáadás, kiegészítő-szerkesztő, kihagyás / kímélő,
érzékenység-szerkesztő. A víz és a kiegészítők a „+” panelben maradtak.

## 9. Mit ellenőriztem, mit nem

**Ellenőrizve (szimulátor, saját képernyőképek):**
- mind az öt főoldal sötét és világos módban, felül és görgetve; összecsukott alsó sáv görgetéskor; a fejléc tömör
  alapja görgetéskor; a múlt napi állapot a Ma oldalon;
- részoldalak: Terhelés részletoldal, „+” gyors rögzítő, étkezés-rögzítő (adatbevitel), bejelentkezés kérdés
  (adatbevitel), Alvás szoba, beszélgetés;
- a teljes app lefordul; az öt oldal kódját egyetlen javítás nélkül sikerült összefésülni.

**Nem ellenőrizve / ismert gyengeségek:**
- a legnagyobb betűméretek (Dynamic Type) és a VoiceOver végig nincs kipróbálva — a címkék kódban megvannak;
- kis iPhone (SE méret) nincs lefotózva; a színpad mutatóinak feliratai ott szűkek lehetnek;
- a `-faScroll` (görgetés egy részhez) csak kicsit görget — ez csak fejlesztői segéd;
- élő szerver nincs (a gép tűzfala), mindent mintaadaton néztem;
- a mélyebb aloldalak a régi szerkezetükben, csak átöltöztetve jelennek meg (a megbízás szerint itt állok meg).

**Záró átnézés (friss szemmel, a legerősebb elérhető modellel) — mit talált, mi lett vele:**

| Talált gond | Mi lett |
|---|---|
| A csevegésből vagy a Ma falról nyitott heti menü / bevásárlólista egy második Étel oldalt rakott a régire, vissza gomb és alsó sáv nélkül | javítva: az Étel fül saját oldala nyitja meg, vissza az Étel oldalra visz |
| A háttérbe került Étel fül tovább figyelte a feldolgozásokat, és a „Kész a naplózás” lap felugorhatott egy másik fülön | javítva: az Étel csak elöl fut, elhagyáskor leáll (a görgetési helyét nem őrzi meg) |
| A rejtett fülek színpada tovább animált (akkumulátor) | javítva: csak az elöl lévő fül színpada mozog |
| A felolvasó (VoiceOver) nem tudott hetet lépni | javítva: „Előző hét” / „Következő hét” művelet minden napon |
| Világos módban két szövegszín (halvány szürke és a meleg jelzés) kontrasztja 4,5 : 1 alatt volt — ezt az automata teszt is megfogta | javítva: sötétebb árnyalat, a teszt zöld |
| Az Étel oldal sínjének sorrendje nem egyezett a panelekével; a progress-sávok nem tisztelték a „Mozgás csökkentése” beállítást; a Napló írásmezője görgetésre nem engedte el a billentyűzetet | javítva |
| Néhány megjelenítési szabály (makró-százalék, nettó energia, célsáv, vércukor-arány, idővonal-címkék) **másolva** van az új oldalakba a régiekből, nem közösítve | **nyitva**: működik, de ha a régi szabály változik, az új oldalon kézzel kell követni — közös segédekbe kell emelni, mielőtt ez a kinézet alapértelmezett lenne |
| Kisebbek: a Rutin ajtó sima tolással nyílik (nem „zoom”), az Edzés hétlapozója a blokk végén túl is lép, a Test egy-két állapotot szövegből olvas | **nyitva**, apróság |

**Automata tesztek:** a közös elemkészlet 2090 tesztjéből a kinézetre vonatkozók közül kettő bukott (a fenti
kontraszt, és egy, ami a régi háttérszínt várta — az új kinézethez igazítva). Egy harmadik, időzítésen alapuló
teszt (tanulási szünet lejárta) a gép terhelése alatt bukott; újrafuttatva átment, nem a kinézethez tartozik. A
javítások után: az elemkészlet kinézet-tesztjei (112) zöldek, az alkalmazás 1094 tesztje zöld.

## 10. Atlas Intelligence — kijelölt helyek

Részletek: [`audit/intelligence-kapcsolodas.md`](audit/intelligence-kapcsolodas.md). A Ma szakaszsorrendje, az
„Atlas üzenete” panel, a színpad élő mozgása és a panelkeretek azok a helyek, ahová a külön fejlesztett
Intelligence program elemei illeszkednek. **Egyik szerződéshez sem nyúltam**, mintaadat nincs élesítve.
Névütközés: az Intelligence szerződései szerint a társ neve „Boop”, a kísérletben „Atlas” — a látható szövegek az
új kinézetben „Atlas”-t mondanak, a szerver felől érkező szövegek nem változtak.

## 11. Önkritika

**Ami működik.** A közös keret erős: egy sor fejléc, ugyanaz a napválasztó és ugyanaz a színpad–ajtók–műszerfal
rend minden oldalon, ezért az öt oldal egy appnak érződik, és a szem mindig tudja, hol keresse a nap számait. A
hologramok egy képpel szolgálják ki a sötét és a világos módot. A régi logika érintetlen, a régi kinézet egy
kapcsolóval visszahozható.

**Ami gyenge.**
- **A színpad sok helyet eszik**: a képernyő felső harmada minden oldalon ugyanaz a gyűrű-talapzat. Látványos, de
  a harmadik oldalnál már ismétlés, és a fontos panel a hajtás alá kerül. Javítás: görgetésre összezsugorodó
  színpad, vagy csak a Ma oldalon teljes méretű.
- **A színpad három mutatója apró** (9–10 pt felirat), nagy betűméretnél nem fér el.
- **A falak hosszúak**: a régi tartalom mind megmaradt, ezért egy-egy oldal 8–10 panel. A rangsor (mi legyen
  felül) ma kézzel van beállítva; ide jönne az Intelligence „melyik panel számít most” jelzése.
- **A mélyebb aloldalak csak átöltöztetve**: a régi elrendezésük maradt, ezért ott érezhető a két világ varrata
  (pl. a „+” panel színes ikonjai, a pontszám-oldal narancs gyűrűje).
- **Két színfolt maradt jelzésként**: a Terhelés / Alvás saját színe a részletoldalakon — a megkülönböztetés
  miatt hagytam, de az „egy fényszín” elvet gyengíti.
- A Napló és az Étel kézi rögzítő sorai sima ikonsorok, nem használják a már elkészült csempeképeket.

## 12. Súlyozott pontszám (saját becslés, 1–10)

| Szempont | Súly | Pont | Miért |
|---|---|---|---|
| Egyediség | 15 % | 8 | saját „fényasztal” nyelv: színpad, hologram, műszerfal; nem a referencia másolata |
| Koherencia | 15 % | 8 | egy keret, egy fény, egy rugócsalád öt oldalon; az aloldalak varrata levon |
| Használhatóság | 20 % | 6 | a fontos dolgok elérhetők, semmi nem veszett el, de a színpad lejjebb tolja őket, a mutatók aprók |
| Hierarchia | 15 % | 6 | a színpad mindig első, akkor is, ha ma nem az a legfontosabb |
| Mozgás | 10 % | 7 | a fő mozgások készek és megszakíthatók; a mentés / AI-válasz pillanatai a régiek |
| Értékközvetítés | 15 % | 7 | látszik, hogy egy „rendszer” figyeli a napot; a „miért fontos ma” még nem elég erős |
| Technikai minőség | 10 % | 7 | nincs logika-másolás, egy kapcsoló, lefordul; tesztek és nagy betűméret nincs ellenőrizve |
| **Összesen** | | **6,95** | |


## 13. Második kör — eredmény

A tulajdonos visszajelzése: „nem az igazi … a bal menü felesleges … a design nem rossz, csak a funkciókkal nem ér
össze … szabad kezet adok”. A teljes indoklás és az elemek leírása: [`03-masodik-kor.md`](03-masodik-kor.md).

**Mi változott (mind az öt oldalon):**

- A bal menü, a gyűrűs színpad és a három pontszám-doboz **kikerült**. A helyén `FAHoloStage` áll: középen
  az oldal saját műszere a talapzaton, két oldalt 2+2 vezetővonalas felirat. Minden felirat arra a pontra
  mutat, amiről szól, és koppintásra azt nyitja, amit a régi doboz.
  - **Ma:** napóra.
  - **Étel:** tányér a makró-pályák között.
  - **Napló:** a nap íve a négy bejelentkezéssel.
  - **Edzés:** izom-hologram.
  - **Test:** testszkenner.
- A pontszám → részletoldal nagyítós átmenet megmaradt, mert a felirat viszi tovább a forrást.
- Az ajtók **hologram-modulok** lettek: 21 új hologram-tárgy, 0,168 USD. A képköltés összesen 0,447 USD az 1,00-ból.
- **Ma:** az idővonal egy fénypálya. Atlas üzenetének fejléce beérkező adásként jelenik meg.
- **Napló:** új „Napi átlag” panel fényoszlopokkal, ha van adat.
- **Edzés:** a mezociklus hetei szakaszsávon látszanak.
- **Test:** a mért értékek szakaszsávon látszanak.
- A közös készlet egy új fájl: `ios/BoopKit/Sources/BoopDesign/Fenyasztal/FAHoloKit.swift`. Az öt oldal a saját
  fájljában épült át. A régi oldalak, az adatok és a szerver nem változtak.

**Menet közben javítva:**

- Egy hiba a közös készletben miatt a vezetővonalak a teljes színpad méretével számoltak, ezért elcsúsztak.
- A Ma oldalon a „Következő” kétszer szerepelt (középen és feliratként). A felirat most a nap pontjait számolja.
- A Ma közepe „kész”-t írt kimaradt pontok mellett. Most, ha nincs több teendő, az órát mutatja.
- A középső felirat ráfutott a belső gyűrűre.
- A bal oldali vonalak keresztezték egymást.
- A Ma idővonal a még meg nem jelölt pontokat „kimaradt”-nak festette. A régi oldal ezt soha nem ítélte meg,
  ezért ez is javítva.
- A blokk heteinek számozása kétszer jelent meg.

**Önkritika — második kör:**

- **A Ma napórája sűrű.** 24 órás sáv, alvássáv, a nap pontjai és három belső gyűrű van rajta. Telefonon olvasható,
  de egy kisebb iPhone-on zsúfolt lehet. A gyűrűk nevét csak a feliratok adják.
- **Étel:** a három makró-pálya vége jobb oldalt egymás közelében ér véget, a vonalak ott összefutnak. A tál kicsi.
- **Napló:** a négy bejelentkezés panelje lent megmaradt (tömörítve), mert a kész bejelentkezés válaszai ott nyílnak
  ki. Ez részben ismétlés.
- **Edzés:**
  - A „Mai edzés” felirat egy rögzített pontra mutat, mert az adat nem mondja meg izomcsoportokban, mi a mai edzés.
  - A gyakorlatok haladása nincs kirajzolva, mert az adat nem tudja, hány gyakorlat kész.
- **Test:** a testpontok a képhez vannak igazítva, nem orvosi pontossággal.
- **A felső rész még mindig nagyjából 300 pont magas**, a többi tartalom ez alatt kezdődik. Cserébe most adatot
  mutat, nem díszletet.
- **Nem ellenőriztem:**
  - a legkisebb iPhone-szélességet;
  - egy teljes felolvasós bejárást;
  - a képkocka-sebességet;
  - élő szervert.
- **A legnagyobb betűméreten** a felső rész átvált egymás alatti elrendezésre. Ezt egy képen megnéztem
  (lásd lent).

**Tesztek a második kör végleges kódján:** a kinézet-készlet 112 tesztje és az alkalmazás 1094 tesztje zöld. Képek:
öt oldal sötétben és világosban, a hologramok közelről, görgetve és a legnagyobb betűméreten
([`kepek/masodik-kor-gorgetve.jpg`](kepek/masodik-kor-gorgetve.jpg) utolsó két képe).

**Új súlyozott pontszám (saját becslés):**

| Szempont | Súly | Első kör | Második kör | Miért |
|---|---|---|---|---|
| Egyediség | 15 % | 8 | 8,5 | a hologram most maga a funkció; nincs másik egészség-app, ami így mutatja a napot |
| Koherencia | 15 % | 8 | 8,5 | öt oldal ugyanazzal a mondattal: talapzat, műszer, vezetővonalas feliratok; az aloldalak varrata még levon |
| Használhatóság | 20 % | 6 | 7 | a felső rész most adat és koppintható; a magassága és a kis feliratok még levonnak |
| Hierarchia | 15 % | 6 | 7 | a fő szám a műszeren van, nem egy dobozban mellette; a napóra sűrűsége levon |
| Mozgás | 10 % | 7 | 7,5 | minden mozgás jelent valamit: „most” jel, pályán futó fény, szkenner, berajzolódó vonalak |
| Értékközvetítés | 15 % | 7 | 8 | egy pillantásra látszik, hol tart a nap, az étel, az edzés és a test |
| Technikai minőség | 10 % | 7 | 7,5 | egy közös készlet, nincs adat- vagy logikamásolás, a tesztek zöldek; egy készlethibát menet közben kellett javítani |
| **Összesen** | | **6,95** | **7,70** | |

## 14. Harmadik kör — szövegdiéta és hologram-üveg

A tulajdonos kérése (2026-12-14): a filozófiát hozzuk át az öt főoldalra — tűnjenek el a fölöslegesen kiírt
szövegek; ahol lehet, mérőóra, sáv és szín mondja el az érték irányát és mércéjét; ami egyértelmű, azt ne írjuk ki;
gombnál ikon (mentés helyett pipa). Mellé: „holografikus irány, hologram feeling + nagyon light glass box”.

**A szabályok, amelyek szerint mind az öt oldal átment:**

| Ami eddig szöveg volt | Ami most mondja el |
|---|---|
| ítélet („jó formában”, „Optimális”, „Alacsony”, „normál”, „jó nap”, „a keret fölött”) | az érték és a sáv színe (zöld / narancs / piros) |
| cél („Mai cél 20–40 %”, „/ 150 g”, „cél 10 000”) | célzóna a sávon két jellel, vagy kis „/150 g” közvetlenül a szám után |
| ismétlés („9 esemény”, „pont kész” a 0/8 alatt, „N / 4 kész”, ajtó-alcím, ami egy felirat másolata) | törölve |
| magyarázó mondat („Koppints egy kész bejelentkezésre…”, „Ezen a héten még nincs terhelés. Az első…”) | törölve, vagy 1–3 szó |
| egyértelmű szöveges gomb (Mentés, Hozzáírás, Másik nap, Részletek, Rögzítés, Beszéljük meg, Most nem) | kerek üveg ikongomb (pipa, ceruza, nyilak, nyíl, plusz, buborék, x) |
| kezdés / hossz / gyakorlatszám feliratai | óra, stopper, lista ikon a szám előtt |

Minden kivett szót a képernyőolvasó továbbra is felolvas, és egyetlen szám, időpont, név, gomb vagy lap sem tűnt el.
Szándékosan megmaradt: Atlas üzenetének szövege (ez maga a tartalom; három sorra csukva, koppintásra kinyílik), a
„becsült” és a „Becslés” szó (őszinteség), az alvás hossza (mért adat), és az étkezés-sorokon a „fehérje” szó (a
„22 g” magában nem mondaná meg, melyik makró).

**Hologram-üveg (a közös készletben, így minden oldalon):** a doboz most egy vékony, áttetsző üveglap, amelyen
átlátszik a háttér három halvány fénye (cián fent, ibolya jobbra, menta lent). A sarkában fénybeesés, rajta egy
vékony átlós tükröződés, nagyon halvány pásztázó vonalak, a peremén fent fényes él, körben pedig lassan színt váltó
szivárványos hologram-csík. Elmosás továbbra sincs, ezért a görgetés olcsó marad. Ha a telefonon be van kapcsolva az
„Átlátszóság csökkentése”, a régi tömör lap jön vissza. A kerek ikongombok, az alsó sáv fülei és a „Kérdezd Atlastól”
mező ugyanezt a peremet kapták.

Képek: [`kepek/harmadik-kor-sotet.jpg`](kepek/harmadik-kor-sotet.jpg) ·
[`kepek/harmadik-kor-vilagos.jpg`](kepek/harmadik-kor-vilagos.jpg) ·
[`kepek/harmadik-kor-uveg-kozel.jpg`](kepek/harmadik-kor-uveg-kozel.jpg) (az üveg közelről, sötét és világos) ·
[`kepek/harmadik-kor-gorgetve.jpg`](kepek/harmadik-kor-gorgetve.jpg) (görgetve és a legnagyobb betűméreten).

**Amit én döntöttem el (kis eltérések):**
- Az Étel pontszáma, a minőség és a vércukor sávja színt kapott. A sávhatárok ugyanazok, mint az eddigi szöveges
  ítéleté („jó nap” 65-től), új ítélet nem született.
- Az Edzés terhelésénél az „alacsony” is narancs lett (eddig semleges volt), mert a sávon kívül esik. A sáv maga
  az optimális tartomány.
- Az „A heted” ajtón a „vár rád” helyett az „új” szó jelenik meg, ha a heti összegzés nyitva van.

**Amit nem néztem meg:** a legkisebb iPhone-szélességet, egy teljes képernyőolvasós végigjárást, a múltbeli napok
nézetét és az élő szervert.

