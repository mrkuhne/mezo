# Boop — a négy főoldal funkció-összefoglalója (Ma · Napló · Edzés · Test)

> Mire való: külső tervezéshez (például ChatGPT-vel irányok kereséséhez) pontos leltár arról, mi van **ma** a négy
> főoldalon: milyen blokkok és kártyák, milyen adatot mutatnak, mit lehet rajtuk csinálni, és az hová visz.
> A tényleges kódból felmérve és a szimulátorban lefényképezve, 2026-12-12-i állapot.
> A példaszámok a beépített próbaadatokból valók („például”), nem valódi személyes adatok.

## Röviden az alkalmazásról

A Boop személyes edző iPhone-ra: alvás, étkezés, edzés, közérzet és napi szokások egy helyen, egyetlen hanggal
(Boop), aki a felhasználóhoz beszél. Alul négy fül van: **Ma · Napló · Edzés · Test**. A mélyebb funkciók
(edzéslejátszó, Kaja, Rutin-varázsló, Súly, Alvás, Szokások szoba stb.) aloldalakon élnek. Ez a dokumentum csak a
négy főoldalt írja le; az aloldalakat egy-egy sorban nevezi meg.

**Megjelenés most:** a Ma oldal a jóváhagyott *Living Atlas* arculatban készült el (kísérleti változat, még nincs
kiadva). A Napló, az Edzés és a Test ma a korábbi, világos megjelenésben van. A funkciók mindkét megjelenésben
azonosak.

## 0. Ami minden főoldalon közös

| Elem | Mit csinál |
|---|---|
| Alsó sáv | Négy fül: Ma · Napló · Edzés · Test, mellette külön kerek **„+”** gomb. |
| „Kérdezd Boopot” mező | Chatmező mikrofonnal a sáv fölött; innen indul a beszélgetés Booppal (írva vagy hanggal). |
| A sáv görgetéskor | Összehúzódik: az aktív fül ikonja, mellette a „Kérdezd Boopot” mező és a „+”. |
| „+” menü — Étkezés | Fotó · Szöveg · Vonalkód · Recept · Kamra · Ital (mind az étkezésrögzítőt nyitja, más-más belépéssel). |
| „+” menü — Gyors rögzítés | Víz · Kiegészítők · Edzés indítása · Sport · Súly · Check-in · Napló · Alvás. |
| Fejléc | Bal oldalt naptár gomb (régebbi nap választása), az oldal neve és a kiválasztott nap dátuma. |
| Heti sáv | A Napló, az Edzés és a Test fejlécében hétnapos sáv (H–V), napra koppintva az oldal arra a napra vált. A Ma oldalon nincs heti sáv, csak naptár. |
| Állapotok | Betöltés (halvány váz), üres állapot magyarázó szöveggel, „nincs net / nem frissült” jelzés. A gyorstárazott adat azonnal látszik, a friss mögötte töltődik. |

Jelenleg **el vannak rejtve** (nem érhetők el, nem részei a tervezésnek): Pénz, Levél, Évad, Energia, Forma,
Kapacitás, Emlékeztetők, heti menü.

## 1. Ma — a nap áttekintése

Egyetlen függőlegesen görgethető oldal. Felülről lefelé:

| # | Blokk | Mit mutat | Mit lehet csinálni → hová visz | Mikor látszik |
|---|---|---|---|---|
| 1 | Fejléc | A nap dátuma (pl. „Dec. 12., Szombat”). | Naptár gomb → naptárlap, múltbeli nap választható (az egész oldal arra a napra vált, és megjelenik a „Vissza a mai napra” gomb). Fiók gomb → fiók lap. | Mindig. |
| 2 | Három körmérő | **Terhelés · Regeneráció · Alvás**: egy-egy szám a körben, alatta a név és egy sor (pl. „Mai cél 20–40 %”, „jó formában”, „7 ó 12 p”). | Bármelyik mérő (és a neve) → az adott mutató részletoldala. | Mindig; adat nélkül „–” és „Nincs mai adat”. |
| 3 | Boop napi üzenete | Feladó és idő („Boop · ma 06:40”), cím (pl. „Elég jó reggel”), pár mondatos személyes üzenet a napról, napszakhoz illő rajz. | „Beszéljük meg” → beszélgetés Booppal. „Boop a tegnapodról” + egy sor → lap a tegnapi nap értékelésével. | Ha van napi üzenet. |
| 4a | „A heted” kártya | A lezárt hét összegzésének belépője: cím (pl. „A hét, ami szerdán fordult”), haladás („0/9”), „8 gyors kérdés vár”, „3 minta · 5 dolog rólad · kb. 2 perc”, sorozat („3. hét sorban”), dátumtartomány. | „Kezdjük” → A heted oldal (heti visszatekintő kérdésekkel). | Csak ha van megnyitható heti összegzés. |
| 4b | „Heti tanulás” csempe | Amit a rendszer a héten a napi kalóriaalapról tanult: nagy szám (pl. „−30 kcal”), a hét napjainak sávjai, egy mondat („Az alapod 30 kcal-lal csökkent”), régi → új érték, egy visszakérdezés. | „Megnézem” → a testadatok heti oldala. „Rendben” → a csempe eltűnik. | Csak ha nincs nyitott „A heted” kártya, és van új heti tanulság. |
| 5 | „A mai napod” lapozó | Három oldalra lapozható kártya, alatta pöttyök. **Kaja:** pontszám (pl. „74 pont”), elfogyasztott / napi keret kcal, fehérje–szénhidrát–zsír gramm és sáv. **Sport:** a mai edzés vagy sport neve, időpontja, gyakorlatszám, kb. perc, lépésszám; pihenőnapon „Ma pihenőnap”. **Egészségfigyelő:** „N/M normál” mérő és egy mondat. | Kaja kártya → Kaja oldal. Sport kártya és „Indítás” → Edzés fül (kész edzésnél „Kész” felirat). Egészségfigyelő → Test fül. | Mindig; az Egészségfigyelőnek saját állapotai vannak (betöltés, nincs Egészség-hozzáférés, nincs éjszakai mérés, még tanul). |
| 6 | Szokások | Szokásláncok csempékben (pl. Reggeli lánc, Esti lánc): kész/összes gyűrű („3/5”), sorozat napokban, pöttysor. A soron lévő lánc csempéje nagyobb: „Most jön: <lépés>”. | Cím és csempe → Szokások szoba. „Megvan” → kipipálja a soron lévő lépést. „Rögzítem” → a lépéshez tartozó rögzítést nyitja. | Ha a Szokások be van kapcsolva. További állapotok: „Minden megvan, amit most tehetsz”; „Ünneplésül: …”; üresen „Építsd fel a reggeli láncod” (→ szokásvarázsló); „Fejezd be a láncaid” + „Befejezem”; „nincs net”. |
| 7 | Rutin | A futó Rutin (hosszabb távú cél) állása: „Rutin · 7. hét / 12”, cím (pl. „Őszi fogyás”), a hetek pöttysora, aktuális súly és cél, súlygörbe a célig húzott szaggatott vetítéssel, három tény (kcal edzésnapon · alvás hossza és lefekvés ideje · heti edzésszám). | Az egész blokk → Rutin oldal. | Csak futó Rutinnál. |
| 8 | Szakértők | Címkék („Szakértők” + a megszólaló szakértő), „A <szakértő>d szerint” és egy idézet-mondat, a hét szakértő ikonsora, jóslat-mérleg sor (ha van). | Címkesor → „Boop szakértői” oldal. Idézet és gomb (pl. „Válaszolok”) → „Ma a szakértőktől” lap. „+N további ma” → az összes mai vélemény. | Ha van mai szakértői vélemény, kérdés vagy kísérlet. |
| 9 | Idővonal | A nap időrendben, egy folytonos vonalon: alvás (lefekvés, hossz, ébredés, pontszám), bejelentkezések (kész vagy „Még hátravan”), étkezések (név, kcal, fehérje g), edzés vagy sport (név, perc, gyakorlatszám), esti zárás, tervezett lefekvés. | Nincs koppintható sora, csak olvasható. | Mindig. |

**Oldalszintű állapotok:** betöltés váza · „Nem frissült — nincs net.” · „Nem frissült.” · üres nap („Nincs mai
adat”) · múltbeli nap nézete.

## 2. Napló — a nap rögzítése és visszanézése

Egyetlen függőlegesen görgethető oldal; nincs belső fül, szűrő vagy „továbbiak betöltése”. Minden blokk a
kiválasztott napot követi (a múltbeli napon a feliratok is átváltanak).

| # | Blokk | Mit mutat | Mit lehet csinálni → hová visz | Mikor látszik |
|---|---|---|---|---|
| 1 | Fejléc | „Napló” és a kiválasztott nap dátuma. | Naptár gomb → naptárlap bármely régebbi naphoz (jelölés azon a napon, ahol volt bejegyzés az elmúlt 90 napban). | Mindig. |
| 2 | Heti sáv | Hét nap betűvel és számmal; jelölés a bejegyzéses napokon; a mai nap aláhúzva; a jövő napjai nem választhatók. | Napra koppintás → az a nap nyílik. Oldalra húzás → előző / következő hét. | Mindig. |
| 3 | „Boop a napról” | Boop értékelése a napról: kiemelések címkékben, ami jó volt, és egy sor „Másnapra”. | Nincs rajta gomb. | Csak múltbeli napon, ha készült értékelés. |
| 4 | „A nap négy bejelentkezése” | Nagy számláló („N / 4 kész”), ha van nyitott alkalom: „A reggeli bejelentkezés most nyitva”. Négy alkalom: **Reggel · Délben · Délután · Este**, mindegyik állapottal: kész (pipa, idő, „energia N”), most (kiemelt gyűrű), kimaradt, később („10:00-tól” stb.). | „Most kitöltöm · <alkalom>” → teljes képernyős bejelentkezés (este: esti zárás). Kész alkalomra koppintva → helyben lenyíló részletek (válaszok, megjegyzés, órás adatok). Kimaradtnál „Pótlom” → pótló bejelentkezés (aznap és 7 napig visszamenőleg). „Új bejelentkezés”, ha épp nincs nyitott alkalom. | Mindig. Az este 18:00-tól számít nyitottnak. |
| 5 | „A napod átlaga” lapozó | Egy-egy lap: **Energia · Hangulat · Feszültség · Test**. Laponként a napi átlag („x,y / 10”), összevetés az előző 7 nap átlagával, és négy kis mérő a négy napszakra. | Csak lapozható, nem nyit semmit. | Csak ha volt aznap értékelt bejelentkezés. |
| 6 | „A heted” sor | A heti összegzés címe vagy állása, haladás-gyűrű („n/m” vagy „kész”), dátumtartomány. | A sor → A heted oldal. | Mindig. |
| 7 | „Kézi rögzítés” | **Víz** (mennyi / cél), **Koffein** (csésze), **Alkohol** (ital), **Kiegészítők** (mai adagok), **Sport rögzítése**. | Víz: „+2 dl”. Koffein és alkohol: − / + léptető (7 napig visszamenőleg, régebben csak olvasható). Kiegészítők → gyors rögzítőlap (csak ma). Sport → sportrögzítő lap. | Mindig. |
| 8 | „Mai bejegyzések” | Szabad szöveges naplósorok idővel, a legfrissebb felül; még nem szinkronizált sornál jelzés. Üresen: „Ma még nincs napló-sor.” | Ma: „Mi történt ma?” szövegmező + „Mentés”; „Másik napra” → hosszabb naplóíró lap. Múltbeli napon: „Hozzáírás”. | Mindig. |
| 9 | „Automatikus” | Öt sor, amit a rendszer magától gyűjt: **Lépés** (lépés / cél, gyűrű), **Edzés** (perc vagy „tervezett”), **Kardió** (perc), **Stressz** (n / 10 és a szokotthoz képest), **Kaja-pontszám** (n / 100, gyűrű). | Az Edzés sor → Edzés fül. A többi csak olvasható. | Mindig; adat nélkül „–”, „nincs adat”, „nincs bejelentkezés”, „még zárva”. |

**Oldalszintű állapotok:** betöltéskor váz („Töltöm a naplódat”) · sikertelen mentésnél egy sor („Most nem sikerült
elmenteni…”).

## 3. Edzés — a mai edzés és a heti terhelés

Egyetlen függőlegesen görgethető oldal. A teljes edzésrendszer (lejátszó, mezociklus-építő, gyakorlattár, eredmény)
innen nyíló aloldalakon van.

| # | Blokk | Mit mutat | Mit lehet csinálni → hová visz | Mikor látszik |
|---|---|---|---|---|
| 1 | Fejléc | „Edzés”, alatta a kiválasztott nap („Ma · december 12., szombat”). | Naptár gomb → havi naptár (jelölés a megtartott edzésnapokon). Jobb oldali beállítás gomb → „Mi van a termemben” lap (felszerelés, kilenc kapcsoló). | Mindig. |
| 2 | Heti sáv | Naponként edzésjel: pipa = megvolt, karika = tervezett, piros szaggatott karika = kimaradt, kis pötty = nincs edzés. Alatta sport-pötty: teli kék = megvolt, halvány kék = tervezett, halvány piros = kimaradt. | Napra koppintás → a fejléc alatti kártya arra a napra vált (más napon csak olvasható: „megvolt”, „Kimaradt”, tervezett edzés idővel, vagy „nincs edzés tervezve”; indítás gomb nincs). | Mindig. |
| 3 | Mai edzés főkártya | Edzésnapon nagy plakát: „mai edzés · N. hét · M. nap”, az edzés neve (pl. „Vállak és hát”), izomcsoportok, három tény (**kezdés · kb. hossz · gyakorlatok száma**). | **„Indítás”** → eligazítás, majd teljes képernyős edzéslejátszó. „Másik nap” → másik edzésnap választása (pótlás). „Aznapi mozgás”, ha már volt mozgás. | Változatok: **fut** („Folytatom” + „NN % megvan”) · **kész** („megvolt”, „Megnézem a mai eredményt” → eredményoldal) · **pótlás** („Mégis a mai napot csinálom”) · **pihenőnap** („Pihenőnap” + a következő edzés) · **sportnap** („Ma sport van”, indítás nélkül) · nincs terv („Ma nincs edzés”) · betöltés · szerver nem elérhető. |
| 4 | Mezociklus kártya | Futó ciklusnál: „Mezociklus · N. hét / M”, név (pl. „Hypertrophy · Ősz”), felosztás és végdátum, heti oszlopok (az aktuális kiemelve, a könnyítő hét szaggatva). | Az egész kártya → mezociklus lista és részletek. | Futó ciklus nélkül helyette építő kártya: „Építsd fel a Rutinod” + „Rutin építése” → Rutin-varázsló (teljes képernyő). |
| 5 | Szabad kártyák lapozó | **„Egyedi edzés”** („Egy saját edzésed, a blokkon kívül.”) és **„Egyedi sport”** („Futás, röplabda, bármi, amit mozogtál.”). | „Választok” → saját edzések oldala (lista, indítás, szerkesztés, összeállítás). „Rögzítem” → sportrögzítő lap. | Mindig. |
| 6 | „A heted” lapozó | Három lap: **Kardió terhelés** és **Izom terhelés** (mérő a számmal, állapot: Tanulom / Alacsony / Optimális / Magas, „Optimális sáv: a–b”), valamint **Sport a héten** (megvolt / tervezett, legfeljebb három sor). | A sport lapon „Részletek” → Sport szoba, „Rögzítés” → sportrögzítő lap. A két mérős lap nem koppintható. | Mindig; kevés adatnál „Még tanulom, kell néhány hét adat”. |
| 7 | „Izmok terhelése” | Nyolc izomcsoport (Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs): kis testábra, „NN % terhelés”, tíz pöttyös sáv két színnel (terem / sport). | Nem koppintható. | Mindig; üresen: „Ezen a héten még nincs terhelés…” |

## 4. Test — egészségi és testadatok

Egyetlen függőlegesen görgethető oldal; nincs belső fül vagy időtáv-választó.

| # | Blokk | Mit mutat | Mit lehet csinálni → hová visz | Mikor látszik |
|---|---|---|---|---|
| 1 | Fejléc | „Test” és a kiválasztott nap dátuma. | Naptár gomb → naptárlap; múltbeli nap választásakor az egész oldal arra a napra vált. | Mindig. |
| 2 | Heti sáv | Hét nap; jelölés azon a napon, amikor volt mérlegelés. | Napra koppintás → az a nap; nyíllal előző / következő hét. | Ha van megjeleníthető hét. |
| 3 | Nagy lapozó (3 kártya) | **Alvás · tegnap éjjel:** hossz (pl. „7 ó 12 p”), lefekvés–ébredés, állapot (pl. „Normál tartomány”), pontszám, 14 éjszaka oszlopai a szokásos sávval. **Súly:** cél, nagy trendsúly, heti változás, legutóbbi mérés és eltérése a trendtől, mennyi van a célig. **Testadatok és célok:** napi kalóriaalap, cél, mai keret, heti alapok kis görbéje. | Alvás: kártya és „Részletek” → Alvás oldal; „Rögzítés” → alvás kézi rögzítése. Súly: kártya és „Részletek” → Súly szoba; „Mérés” → súlymérés rögzítése. Testadatok: kártya és „Megnyitom” → Testadatok és célok oldal; hiányzó adatnál „Kitöltöm lépésről lépésre” → vezetett beállítás. | Mindig, ebben a sorrendben. Adat nélkül magyarázó szöveg („Nincs éjszaka”, „–”, „Itt adod meg a testadataidat…”). |
| 4 | „Egészségfigyelő” kártya | Összkép: cím (pl. „Minden a megszokott tartományban”), egy mondat (pl. „9 mért érték, mind a saját szokásos sávodban”), mérő („9/9 normál”), piros címke minden sávon kívüli értékről. | Egészség-hozzáférés nélkül „Kapcsold össze” → összekapcsolás. Egyébként nincs rajta gomb. | Mindig. Állapotok: betöltés · „Nem látom az Egészség adataidat” · „Még tanulom a szokásodat” · „Ma még nincs friss mérés” · normál / eltéréslista. |
| 5 | Beállításra hívó kártya | „Pontosabb napi keret pár perc alatt”. | „Beállítom” → vezetett beállítás; a másik gomb végleg elrejti. | Csak ha hiányzik a cél vagy az aktivitási szint, és még nem válaszolt rá. |
| 6 | „Testösszetétel” lapozó | **Testzsír · 90 nap** (%), **Izomtömeg · 90 nap** (kg). | Csak lapozható. | Mérés nélkül egy csendes kártya: „A mérleged testzsír- és izomtömeg-mérései itt jelennek meg.” |
| 7 | „Szív és légzés” lapozó | **Nyugalmi pulzus** (/perc), **HRV** (ms), **Légzésszám** (/perc), **Véroxigén** (%) — mind 30 nap. | Csak lapozható. | Mérés nélkül: „Az órád éjszakai mérései itt jelennek meg.” |
| 8 | „Erőnlét és hőmérséklet” lapozó | **Csuklóhőmérséklet · 30 nap** (eltérés a szokásostól, °C), **VO₂max · 90 nap**. | Csak lapozható. | Mérés nélkül: „A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri.” |

**A mérőszám-kártyák felépítése (6–8. blokk):** ikon, név és időtáv, nagy érték mértékegységgel, állapotsor
(„Normál tartomány”, „A szokásosnál jobb”, „Magasabb / Alacsonyabb a szokásosnál”, „Még tanulom · x/y nap”, „Ma nincs
mérés”, „N napja mérve”, „Nincs mérés”), kis trendgörbe a felhasználó saját szokásos sávjával. **Ezek a kártyák ma
nem koppinthatók**, nincs részletoldaluk.

## 5. Ami a főoldalakról nyílik (aloldalak, egy sorban)

| Főoldal | Innen nyíló aloldalak és lapok |
|---|---|
| Ma | a három mutató részletoldala · beszélgetés Booppal · tegnapi értékelés · naptár · fiók · A heted · heti tanulás oldala · Kaja oldal · Szokások szoba és szokásvarázsló · Rutin oldal · Boop szakértői · „Ma a szakértőktől” lap |
| Napló | naptár · bejelentkezés és pótlás (teljes képernyő) · esti zárás · A heted · kiegészítők gyors rögzítése · sportrögzítő · hosszabb naplóíró lap |
| Edzés | naptár · „Mi van a termemben” · eligazítás és edzéslejátszó (teljes képernyő) · mai eredmény · „Másik nap” választó · mezociklus lista és részletek · Rutin-varázsló · saját edzések oldala · sportrögzítő · Sport szoba |
| Test | naptár · Alvás oldal · alvás kézi rögzítése · Súly szoba · súlymérés rögzítése · Testadatok és célok oldal · vezetett beállítás · Egészség-összekapcsolás |

## 6. Átjárások és ismétlődő elemek (tények a tervezéshez)

- **Átjárás a fülek között:** a Ma „Sport” kártyája és az „Indítás” az Edzés fülre visz; a Ma „Egészségfigyelő”
  kártyája a Test fülre; a Napló „Edzés” sora az Edzés fülre.
- **Egészségfigyelő két helyen:** a Ma lapozójában (rövid) és a Test oldalon (teljes kártya).
- **„A heted” két helyen:** a Ma oldalon kártyaként (ha van megnyitható összegzés), a Naplóban állandó sorként.
  Az Edzés oldalon is van „A heted” című lapozó, de az mást jelent (a heti terhelés).
- **Edzés indítása három helyről:** Ma „Sport” kártya, az Edzés főkártyája, a „+” menü.
- **Sport rögzítése négy helyről:** Napló, az Edzés két lapozója, a „+” menü.
- **Víz, kiegészítők, alvás, súly, napló-sor:** a saját főoldalukon és a „+” menüben is rögzíthetők.
- **Heti sáv és naptár:** a Naplón, az Edzésen és a Testen ugyanaz a minta, de mást jelöl (bejegyzés / edzés és
  sport / mérlegelés).
- **Csak olvasható, nem koppintható részek:** a Ma idővonala; a Napló „A napod átlaga” lapozója és az „Automatikus”
  sorok nagy része; az Edzés két terhelésmérője és az „Izmok terhelése”; a Test összes mérőszám-kártyája.
- **Lapozók száma oldalanként:** Ma 1 · Napló 1 · Edzés 2 · Test 4.

## 7. Képek

| Kép | Mit mutat |
|---|---|
| [vegleges-vilagos.jpg](kepek-atlas-ma/vegleges-vilagos.jpg) · [vegleges-sotet.jpg](kepek-atlas-ma/vegleges-sotet.jpg) | A Ma oldal végig, a jóváhagyott Living Atlas arculatban, világosban és sötétben. |
| [fooldal-naplo.jpg](kepek-atlas-ma/fooldal-naplo.jpg) | A Napló főoldal három képben, a mostani megjelenésben. |
| [fooldal-edzes.jpg](kepek-atlas-ma/fooldal-edzes.jpg) | Az Edzés főoldal három képben, a mostani megjelenésben. |
| [fooldal-test.jpg](kepek-atlas-ma/fooldal-test.jpg) | A Test főoldal három képben, a mostani megjelenésben. |

A képek a szimulátorban, próbaadatokkal készültek. A Napló, az Edzés és a Test felmérése a kód olvasásán és egy-egy
végiggörgetésen alapul; ezeken az oldalakon most nem koppintottam végig minden gombot (a Ma oldalon igen).
