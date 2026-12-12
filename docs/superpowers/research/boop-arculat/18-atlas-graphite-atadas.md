# 18 · Atlas — Graphite & Living Forms: átadás a négy főoldalról

> A 7. kör („Final Design Direction & Four Main Screens Implementation”, megbízás szó szerint: `16-atlas-graphite-megbizas.md`,
> munkaterv: `17-atlas-graphite-terv.md`) zárása. Kísérleti ág: `spike/boop-atlas-ma`, jegy: `mezo-r36n9.419`.
> **Semmi nem került a fő ágra, nem lett kiadás, a telefonodon semmi nem változott, éles adathoz nem nyúltam.**

## 1. Mi készült el

A négy főoldal — **Ma, Napló, Edzés, Test** — az új, jóváhagyott arculatban működik a szimulátorban, világos és sötét
módban, a valódi alkalmazás adataival és gombjaival. Nem új alkalmazás épült: minden oldal ugyanazt az adatot és
ugyanazokat a műveleteket kapja, mint eddig, csak az új formákban rajzolja ki.

- **Az arculat alapja:** ásványfehér vászon, grafitszínű betű, mélyzöld és petrol hangsúly, finom szintvonalak, kevés keret.
  A blokkok többsége nyitottan áll a vásznon; kártya csak ott van, ahol egy lapozható egységet össze kell fogni.
- **Rajzok:** 65 grafitmetszet-jellegű illusztráció, mindegyik világos és sötét (krétarajz) változatban. A rajzok a
  kompozíció részei: kifutnak a lap szélén, a cím mögé nyúlnak, nem matricák egy kártya sarkában.
- **Férfi és női alakrajz:** minden testet ábrázoló rajz párban készült. A megjelenítés a profilod szerint áll be, ha az
  egyértelmű; különben semleges rajz látszik. Bármikor átállíthatod („Alakrajz”: A profilom szerint · Női · Férfi · Semleges).
  Ez csak a képet választja ki — számítást, viszonyítási értéket, a szervernek küldött adatot nem érint.
- **Izomtérkép:** a heti terhelést a gép festi rá az alakrajzra a valódi adatokból (kék: edzőterem, zöld: sport, minél
  nagyobb a terhelés, annál mélyebb a szín). A régiókat kézzel írtam meg és ellenőrző lapon néztem meg mind a négy
  alakon; a képgenerátor semmilyen adatot nem rajzolt.
- **Név:** a látható szövegekben mindenhol **Atlas** áll (ragozott alakokkal és névelővel együtt, 270 helyen), az
  alkalmazás ikon alatti neve és az engedélykérő szövegek is. Technikai azonosító, szerver, adatbázis nem változott.
- **Navigáció:** öt elem az alsó sávban, középen az **Atlas** — ez a meglévő beszélgetést nyitja, nem új oldal.
  A „+” lebegő gomb a teljes gyorsrögzítő menüt nyitja, mint eddig.

## 2. A négy főoldal képei (szimulátor, iPhone 17 Pro Max)

| Oldal | Világos | Sötét |
|---|---|---|
| Ma | `kepek-atlas-graphite/vegso-ma-vilagos.jpg` | `kepek-atlas-graphite/vegso-ma-sotet.jpg` |
| Napló | `kepek-atlas-graphite/vegso-naplo-vilagos.jpg` | `kepek-atlas-graphite/vegso-naplo-sotet.jpg` |
| Edzés | `kepek-atlas-graphite/vegso-edzes-vilagos.jpg` | `kepek-atlas-graphite/vegso-edzes-sotet.jpg` |
| Test | `kepek-atlas-graphite/vegso-test-vilagos.jpg` | `kepek-atlas-graphite/vegso-test-sotet.jpg` |

Minden kép négy állást mutat az oldal tetejétől az aljáig. A képeken **mintaadat** áll (a szimulátor beépített
példái), nem a saját adataid. Az Edzés és a Test képein a férfi és a női alakrajz is látszik.

## 3. Referencia és megvalósítás

Egymás mellett: `kepek-atlas-graphite/osszevetes-ma.jpg`, `…-naplo.jpg`, `…-edzes.jpg`, `…-test.jpg`
(balra a jóváhagyott referencia, jobbra a működő oldal).

| Oldal | Ami egyezik a referenciával | Ami szándékosan más, és miért |
|---|---|---|
| **Ma** | Márkasor és fiókjel; három nyitott műszer (Regeneráció, Terhelés, Alvás); keret nélküli üzenet az áramló rajzzal; színezett napi csempék a rajzokkal; szokáscsempék; szakértők és heti blokkok nyitottan a vásznon | Nincs külön „Kérdezd…” sor: a beszélgetés a sáv közepén az Atlas. A számok és napok a valódi adatból jönnek, nem a mintaképből. |
| **Napló** | Márkasor, cím, egy mondat; naptár és dátum; hétcsík állapotgyűrűkkel; a nap négy bejelentkezése egy áramló vonalon; átlagkártyák; nyitott sorok metszetekkel; napló zöld sávval | Napléptető nyilak kerültek a dátum mellé (a meglévő napválasztást használják). A múltbeli napon megmarad az „Atlas a napról” összefoglaló. |
| **Edzés** | „ATLAS \| EDZÉS” fejléc dátummal és teremfelszereléssel; hétcsík jelekkel; keret nélküli mai edzés a kifutó súlyzóval; Mezociklus szegmensekkel; Szabad edzés két kártyán; „A heted” félkörműszerekkel; Izmok terhelése alakrajzzal, táblázattal, megoszlással | A heti kártyákból egyszerre másfél látszik (a referencián két és fél), mert így a sportkártya két gombja is elfér. Az izomtérkép egész alakot mutat (a combok és a farizom miatt), nem derékig vágottat. A mezociklus szegmensei a hét tervezett terhelését is jelzik (magasabb = nehezebb hét, szaggatott = pihenőhét) — ez a régi oldalon is megvolt, nem akartam elveszíteni. |
| **Test** | Márkasor, cím, egy mondat; dátum; hétcsík; alváskártya holddal, pontgyűrűvel és az utolsó 14 éjszakával; keret nélküli Egészségfigyelő az alakrajzzal; Testösszetétel, Szív és légzés, Erőnlét és hőmérséklet kártyák a saját sávoddal; záró „Testadatok és célok” csempe | A „GRAPHITE & LIVING FORMS” felirat kimaradt (angol dísz, funkciója nincs). A grafikonok alatt nincs dátumfelirat, mert a mérési sorokhoz az alkalmazás nem kap napot — kitalált dátumot nem írok ki. A sáv neve „Szokásos sávod” (ez a te saját szokásos tartományod, nem orvosi referencia). A „Testadatok és célok” a lapozható felső sorban is megmaradt (két napja te kérted oda), és a referencia szerint az oldal alján is ott van. |

## 4. Az új illusztrációk

- Áttekintő lapok: `kepek-atlas-graphite/assetek-vilagos.jpg` és `assetek-sotet.jpg` (43 tárgy és élő forma, 3 áramló forma).
- **Férfi / női anatómia külön lapon:** `kepek-atlas-graphite/anatomia-ferfi-noi.jpg` és `anatomia-ferfi-noi-sotet.jpg`
  (11 nézet, mindegyik párban: egész alak elölről és hátulról, felsőtest, váll-hát, mellkas-törzs, kar, alsótest,
  comb-far, testösszetétel, egészségfigyelő). Hihető, nem eltúlzott, nem szexualizált alakok, arc nélkül.
- **Az izomtérkép illeszkedése:** `kepek-atlas-graphite/izomterkep-ellenorzes.jpg` — a nyolc izomcsoport régiói mind a
  négy alakon, a rajzra festve. Ezt a lapot ugyanabból a táblázatból rajzolja a gép, amiből az alkalmazás dolgozik.
- **Jegyzék fájlnévvel, modellel, prompttal, költséggel:** `creative-lab/manifest/kor-7-assetek.md`
  (gépi források: `creative-lab/manifest/assets.json`, `ledger.json`, `kor-7-export.json`).
- **Költség:** ebben a körben 86 kép készült, **1,335 USD** (a keret 3,00 USD volt). Az alkalmazásba 65 rajz került.
  Modell: a korábban használtak aktuális árát megnéztem, hármat kipróbáltam ugyanazzal a hat rajzzal, és minőség
  alapján a középső árú lett a nyerő (0,015 USD / kép) — nem a legolcsóbb.
- A generálónak csak rajzleírás ment: sem terméknév, sem személynév, sem egészségadat. A képeken nincs szöveg, gomb,
  grafikon vagy kész képernyő; minden felület natív, a rajz csak illusztráció.

## 5. Színek, betűk, építőelemek

**Színek** (világos · sötét — a sötét nem a világos megfordítása, hanem saját grafit-éjszaka paletta):

| Szerep | Világos | Sötét |
|---|---|---|
| Vászon | Mineral White `#F4F4EF` | `#121817` |
| Kártya (ahol indokolt) | Porcelain `#FAFAF7` | `#1A2221` |
| Betű | Graphite `#202725` | `#ECEFEA` |
| Másodlagos betű | `#46514E` · `#5C6764` | `#BAC2BD` · `#98A29D` |
| Zöld (regeneráció, kész, megerősítés) | Deep Forest `#145A42` | `#74CDA3` |
| Petrol (elsődleges, alvás) | Deep Petrol `#12474C` | `#6FC0C4` |
| Kék (terhelés, mozgás) | Ocean Blue `#216A83` | `#74BAD9` |
| Csendes zöld kitöltés | Sage `#789E91` | `#8DB3A5` |
| Figyelmeztetés (mindig jellel vagy szóval együtt) | `#9C3D24` | `#F0A088` |
| Lágy mezők | Glacier `#DCE9EB`, zöld `#E3EDE6`, kő `#EBEEE9` | `#18282D`, `#1A2B26`, `#1D2524` |
| Műszer vájata, üres szegmens | Mineral Gray `#D6DCD8` | `#2B3534` |

A szöveg- és gombszínek olvashatóságát gépi teszt ellenőrzi mindkét módban, minden alapon (lásd 7. pont).
Állapotot soha nem csak szín jelez: mindig van mellette pipa, jel vagy szó.

**Betűk:** címek a kerek, erős címbetűvel (34 / 27 / 22 pt), számok külön számbetűvel, törzsszöveg a rendszer
betűjével; minden méret követi a telefon betűméret-beállítását.

**Építőelemek** (a közös készletben, bármelyik további oldal ezekből épülhet):
vékony elválasztó vonal · márkasor · szakaszcím vonallal · kapszulagombok (indítás zöld, megnyitás petrol, körvonalas,
csendes) · nyomásra finoman süllyedő gomb · szintvonalak · színezett csempe és porcelán kártya · állapotjelek
(kész, nyitott, később, kimaradt) · nyitott körműszer, félkörműszer sávval, kis gyűrű · szegmenssor (hetek) ·
pontsor (lépések) · hétcsík · megoszlássáv (edzőterem / sport) · vonaldiagram sávval · oszlopok sávval ·
hullámvonalas dombormű · rajztár (világos / sötét) · alakrajz-választó · izomtérkép.

## 6. Funkcióegyezés — minden megmaradt

| Oldal | Funkció | Megvan? |
|---|---|---|
| Ma | Fiók megnyitása a fejlécből | igen |
| Ma | Három mutató, koppintásra a részletek | igen |
| Ma | Atlas üzenete, koppintásra beszélgetés | igen |
| Ma | „Atlas a tegnapodról” összefoglaló | igen |
| Ma | Heti tanulás: Megnézem / Rendben | igen |
| Ma | A heted: Kezdjük / Folytatom | igen |
| Ma | Napi csempék (étel, mozgás, regeneráció) → a területek | igen |
| Ma | Szokások kipipálása | igen |
| Ma | Rutin blokk | igen |
| Ma | Szakértők kártyája a válaszgombokkal | igen |
| Ma | A nap idővonala | igen |
| Ma | Betöltés, üres, kapcsolat nélküli és hibás állapot | igen (lásd 10. pont) |
| Napló | Naptár, nap választása a hétcsíkon, hétlapozás | igen |
| Napló | Előző / következő nap nyíllal | **új** (a meglévő napválasztásra épül) |
| Napló | Négy bejelentkezés: kitöltés most, pótlás, részletek, új bejelentkezés | igen |
| Napló | Átlagok lapozható kártyái | igen |
| Napló | A heted sora | igen |
| Napló | Kézi rögzítés: víz, kávé, alkohol, étrend-kiegészítő és a többi sor léptetővel / megnyitással | igen |
| Napló | Naplóbejegyzés írása, mentése, másik napra | igen |
| Napló | Automatikus sorok (lépés, edzés, pulzus stb.) | igen |
| Napló | Múltbeli nap összefoglalója | igen |
| Edzés | Naptár, nap választása a hétcsíkon | igen |
| Edzés | „Mi van a termemben” | igen |
| Edzés | Mai edzés: Indítás / Folytatom / Megnézem a mai eredményt | igen |
| Edzés | Másik nap · Másik napot csinálok ma · Mégis a mai napot csinálom · Aznapi mozgás | igen |
| Edzés | Futó edzés jelzése és haladása | igen |
| Edzés | Mezociklus megnyitása; ha nincs: Rutin építése | igen |
| Edzés | Egyedi edzés · Egyedi sport | igen |
| Edzés | Kardió- és izomterhelés a saját optimális sávoddal | igen |
| Edzés | Sport a héten: Részletek · Rögzítés | igen |
| Edzés | Izmok terhelése listában, megoszlással | igen, plusz az alakrajzos térkép |
| Test | Naptár, hétcsík, hétlapozás, múltbeli nap | igen |
| Test | Alvás: részletek, rögzítés | igen |
| Test | Súly: részletek, mérés | igen |
| Test | Testadatok és célok: megnyitás / vezetett kitöltés | igen (két helyről) |
| Test | Egészségfigyelő: összegzés, eltérő értékek, „Kapcsold össze” | igen |
| Test | Beállítási emlékeztető kártya: Beállítom / Most nem | igen |
| Test | Mérési csoportok a saját szokásos sávoddal, állapotszöveggel | igen |
| Közös | Beszélgetés az Atlas elemről, hangbevitel a beszélgetésben | igen |
| Közös | „+” gyorsrögzítő menü teljes tartalma | igen |
| Közös | Útvonalak, visszalépés, lapváltás | igen |

## 7. Ellenőrzések és eredményük

> **A kör végén azt kérted, hogy a további szimulátoros ellenőrzést, teszteket és méréseket hagyjam ki, mert látni
> akarod, milyen lett.** Ami addig lefutott, az itt áll; ami kimaradt, a 10. pontban.

| Mit néztem | Eredmény |
|---|---|
| Az alkalmazás saját tesztjei | **1102 / 1102 rendben** |
| A közös készlet tesztjei | 2083 teszt; három ismert, időzítésre érzékeny teszt a nagy futásban elbukott, külön futtatva mindhárom rendben van (nem ehhez a körhöz tartoznak) |
| Új tesztek ebben a körben | színek olvashatósága mindkét módban, minden alapon (betű ≥ 4,5:1, főszöveg ≥ 7:1, gombfelirat a gombon ≥ 4,5:1); az alakrajz-szabály (profil → rajz, választás felülírja, semleges sosem mutat nemhez kötött testet); az izomtérkép táblázata (minden régió a kép látható részén belül, a férfi és a női térkép ugyanazokat az izomcsoportokat fedi) — mind rendben |
| Névcsere | a látható szövegekben nem maradt „Boop”; a ragozott alakok és a névelők kézzel átnézve |
| Fordítás és telepítés a szimulátorba | rendben |
| A négy oldal világos és sötét módban, szemmel | rendben (2. pont képei) |
| Állapotok szemmel: kapcsolat nélkül, nem frissült, üres nap, betöltés, nincs blokk, pihenőnap, üres Test, nincs Egészség-kapcsolat, kikapcsolt mérések, múltbeli nap | lefotózva: `kepek-atlas-graphite/allapotok-1.jpg`, `allapotok-2.jpg`; az első lapot átnéztem (rendben), a másodikat a kérésedre már nem |
| Legnagyobb betűméret | első kör lefotózva, öt helyen szó tört ketté (szakaszcím, dátumsor, jelmagyarázat, naplósor); kijavítottam és újra lefotóztam (`nagy-betu-1.jpg`, `nagy-betu-2.jpg`), de a javított képeket a kérésedre már **nem néztem át** |
| Érintési méret | a gombok legalább 44 pont magasak vagy ekkora érintési területet kapnak (kódból ellenőrizve) |
| Kódtérkép | naprakész |

## 8. Akadálymentesség

- Minden új gombnak, műszernek és kártyának van felolvasható neve; a díszítő rajzok és szintvonalak a felolvasó elől rejtve vannak.
- Az állapotot mindig jel vagy szó is hordozza (pipa, „Kimaradt”, „Magas”, „Normál tartomány”), nem csak a szín.
- Az izomtérkép mellett megmarad a számokkal írt izomcsoportlista és a jelmagyarázat; a térkép maga dísz a felolvasónak, az adatot a lista mondja el.
- A betűméret a telefon beállítását követi; a legnagyobb méreteknél a díszítő rajzok egy része eltűnik, hogy a szöveg kapjon helyet.

## 9. Eltérések a megbízástól és a referenciától

1. **Nincs „Kérdezd…” sor** a Ma oldalon: a beszélgetés a sáv közepén az Atlas (a megbízás 10. pontja szerint).
2. **A „+” lebeg** a tartalom felett, a sáv fölött jobbra; görgetéskor néha rátakar egy gomb szélére.
3. **Napléptető nyilak** a Naplón (a referencián nincs; hasznos, és a meglévő napválasztást használja).
4. **Izomtérkép:** letölthető kész térképet nem használtam (külső fájl letöltéséhez külön engedélyed kellene); a saját metszeteken kézzel megírt, ellenőrző lapon megnézett régiók vannak.
5. **Edzés:** a heti kártyákból másfél látszik egyszerre; az izomtérkép egész alakos; a mezociklus szegmensei a tervezett heti terhelést is mutatják.
6. **Test:** nincs angol díszfelirat; a grafikonok alatt nincs dátum; „Szokásos sávod” a felirat; a „Testadatok és célok” két helyről nyílik.
7. **A számok, napok, hetek a valódi működésből jönnek**, nem a referenciaképek példáiból.
8. **A szerver által írt szövegekben még előfordulhat a régi név** (például egy korábban elmentett üzenetben), mert ebben a körben a szerverhez nem nyúlhattam.
9. **A mélyebb aloldalak** (részletek, rögzítő lapok, beszélgetés, beállítások) a korábbi illusztrált megjelenésben maradtak — a megbízás szerint ezeket most nem építettem át. Az átmenet a négy főoldal és ezek között ezért érezhető.
10. Néhány exportált rajzon halvány szürke folt maradt a kivágás szélén; a női egészségfigyelő-rajz vonalai lazábbak a többinél.
11. A dokumentáció-ellenőrző három régebbi leírást elavultnak jelez (a kísérleti ágon a kód előrébb jár a leírásnál); ezeket a fő ágra kerüléskor kell frissíteni.

## 10. Amit nem ellenőriztem

- **Valódi telefonon semmit** — a megbízás szerint nem telepítettem a telefonodra. Teljesítmény (görgetés simasága, memória), a felolvasó (VoiceOver) végigjárása és a csökkentett mozgás beállítás csak készüléken mérhető hitelesen; ezek kiadás előtti követelmények maradnak (a Ma oldalnál ugyanígy döntöttél).
- **A kérésedre kihagyva:** a javított nagybetűs képek és a második állapotlap átnézése; a koppintásos végigjárás a szimulátorban (Atlas elem → beszélgetés, „+” menü minden sora, visszalépések, a sáv viselkedése görgetéskor) — ezek kódja nem változott, csak a megjelenés, de szemmel most nem jártam végig.
- A közös készlet teljes tesztfutását a legutolsó apró javítások (szótörések) után nem ismételtem meg; az alkalmazás fordul és elindul.
- Valódi adatokkal (a saját fiókoddal) nem néztem meg az oldalakat: a szimulátorból a hálózati hívásokat a géped tűzfala blokkolja, ezért mintaadatokkal dolgoztam.
- A referenciaképekkel való egyezést szemmel, normál méretben vetettem össze, nem képpontra.

## 11. Ellenőrzőlista

| Pont | Állapot |
|---|---|
| Visszaállítási pont a kör előtt | kész (a jóváhagyott Ma állapota címkézve) |
| Referenciák elemzése, terv | kész |
| Színek, betűk, építőelemek | kész |
| Rajzok: jegyzék, stíluspróba, generálás a kereten belül | kész (1,335 / 3,00 USD) |
| Férfi és női alakrajzok, központi választó | kész |
| Ma · Napló · Edzés · Test az új arculatban | kész |
| Adatvezérelt izomtérkép, ellenőrzött illeszkedéssel | kész |
| Atlas név a látható szövegekben | kész |
| Navigáció, „+” menü, beszélgetés megtartva | kész (koppintásos végigjárás nélkül, lásd 10. pont) |
| Világos és sötét képek, összevetés, rajzlapok, jegyzék | kész |
| Tesztek | az alkalmazásé rendben; a készleté a három ismert kivétellel |
| Valódi készülékes teljesítmény, felolvasó, csökkentett mozgás | **nyitva — kiadás előtt** |
| Fő ágra kerülés, kiadás, telepítés a telefonra | **nem történt meg — a döntésedre vár** |

## 12. Hol találod a kódban (technikai függelék)

- Közös készlet: `ios/BoopKit/Sources/BoopDesign/Grafit/` — `GRTokens` (színek, betűk), `GRKit` (elemek), `GRInstruments`
  (műszerek), `GRCharts` (diagramok), `GRArt` (rajztár, alakrajz-szabály), `GRMuscleMap` (izomtérkép).
- Oldalak: `ios/Boop/Ma/MaGrafit.swift`, `ios/Boop/Naplo/NaploGrafit.swift`, `ios/Boop/EdzesFul/EdzesGrafit.swift`,
  `ios/Boop/Test/TestGrafit.swift`, közös: `ios/Boop/Grafit/GrafitShared.swift`. Minden oldal a `VKLook.current.grafit`
  kapcsolón ágazik el; a régi megjelenés érintetlenül megvan mellette.
- Rajzok: `ios/BoopKit/Sources/BoopDesign/Resources/Grafit/` (`gr-<név>.heic`, `gr-<név>-d.heic`, maszkok `…-mask.heic`).
- Eszközök: `docs/superpowers/research/boop-arculat/creative-lab/scripts/` — `atlas7-batches.py` (generálás),
  `atlas7-export.py` (exportálás az alkalmazásba), `atlas7-musclemap.py` (maszkok + ellenőrző lap), `atlas7-nev.py` (névcsere).
- Indítás a szimulátorban az új megjelenéssel: `-look grafit` (részletek: `ios/README.md`).
- Tesztek: `ios/BoopKit/Tests/BoopDesignTests/GRTokensTests.swift`, `ATLookTests.swift`.
