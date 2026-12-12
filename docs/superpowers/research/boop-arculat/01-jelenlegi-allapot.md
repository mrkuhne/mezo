# 1. A mai Boop felmérése (a megbízás 14. fejezete)

> Állapot: 2026-12-12, a fő változat `57052d8c1` állása. Jegy: `mezo-r36n9.406`.
> Ez a lap azt rögzíti, **mi van ma**, mi működik jól, és mitől hat a kinézet játékosnak.
> Az alkalmazás nem változott; a számpéldák a képeken kitalált mintaadatok.

## 1.1 Hogyan készült

- **Kódtérkép:** a négy fül és a közös kinézet-készlet teljes átolvasása (a pontos kódhelyek az 1.10 táblában).
- **Friss képsor a telefon-szimulátorból** (2026-12-12, iPhone 17 Pro Max, kitalált mintaadat): mind a négy fül
  világos módban tetején, közepén és alján; sötét módban a tetején; a „tanul” állapot és a legnagyobb betűméret.

| Fül | Világos — teteje | közepe | alja | Sötét |
|---|---|---|---|---|
| Ma | [kép](kepek/ma-vilagos-1-teteje.jpg) | [kép](kepek/ma-vilagos-2-kozepe.jpg) | [kép](kepek/ma-vilagos-3-also.jpg) | [kép](kepek/ma-sotet-1-teteje.jpg) |
| Napló | [kép](kepek/naplo-vilagos-1-teteje.jpg) | [kép](kepek/naplo-vilagos-2-kozepe.jpg) | [kép](kepek/naplo-vilagos-3-also.jpg) | [kép](kepek/naplo-sotet-1-teteje.jpg) |
| Edzés | [kép](kepek/edzes-vilagos-1-teteje.jpg) | [kép](kepek/edzes-vilagos-2-kozepe.jpg) | [kép](kepek/edzes-vilagos-3-also.jpg) | [kép](kepek/edzes-sotet-1-teteje.jpg) |
| Test | [kép](kepek/test-vilagos-1-teteje.jpg) | [kép](kepek/test-vilagos-2-kozepe.jpg) | [kép](kepek/test-vilagos-3-also.jpg) | [kép](kepek/test-sotet-1-teteje.jpg) |

Állapotok: [Ma — „még tanulom a ritmusod”](kepek/ma-allapot-tanul.jpg) ·
[Ma — legnagyobb betűméret](kepek/ma-nagy-betu.jpg).

![A Ma fül ma, világos módban](kepek/ma-vilagos-1-teteje.jpg)

Korábbi képek a tárolóból (összevetéshez): [a dec. 7-i világos próbaváltozat](../../../design_2.0/prototypes/boop-ios-spike/vilagos-v2-osszkep-vilagos.jpg),
[Edzés terhelésmérők sötétben](../../../design_2.0/prototypes/boop-ios-spike/edzes-ful/v7-szamlap.png).

## 1.2 A négy képernyő ma

Az alsó sáv négy helye: **Ma · Napló · Edzés · Test**, mellette külön a **„+”** (gyors rögzítés), fölötte a
**„Kérdezd Boopot”** sáv. Mind a négy fül ugyanúgy indul: felül egy színátmenetes fejléc-tábla naptárgombbal és
dátummal, alatta a tartalom.

### Ma — a napi jelentés

| Fentről lefelé | Mit mutat | Mire visz |
|---|---|---|
| Fejléc: naptár, dátum, Fiók; **három pontszám-tárcsa** | Terhelés % (napi célsávval), Regeneráció %, Alvás % | Mindegyik a saját részletes oldalára |
| Boop üzenete (teljes szélességű jelenet arccal) | A nap egy mondatos ítélete és 3–4 soros indoklás, időponttal | A beszélgetésre; „Boop a tegnapodról” lap |
| Heti tanulás / A heted (csak ma) | Mennyivel módosult a napi alap (kcal), régi → új érték, a hét napjai pöttyökkel | Részletek |
| „A mai napod” lapozósor | **Kaja:** eddigi / cél kcal, fehérje–szénhidrát–zsír gramm · **Mozgás:** edzés neve, perc, időpont, lépés / cél · **Egészség:** hány mutató van a megszokott sávban | Kaja oldal · Edzés fül · Test fül |
| Szokások, Rutin, Szakértők (csak ma) | Reggeli / esti lánc, a futó rutin, szakértői kísérlet állása | Saját oldalak |
| Idővonal | Alvás, bejelentkezés, étkezés, edzés, sport, lefekvés időrendben | — |

### Napló — a személyes feljegyzés

| Fentről lefelé | Mit mutat | Mire visz |
|---|---|---|
| Fejléc: naptár, „Napló” + nap, heti sáv (H–V) | Melyik napot nézed | Nap váltása, hét lapozása |
| „A nap négy bejelentkezése” | Reggel · Délben · Délután · Este; mindegyiknél Energia, Hangulat, Feszültség, Test 1–10 | Kitöltés, „Pótlom”, kész elem kinyitása |
| „A napod átlaga” lapozósor | A négy érték napi átlaga az előző 7 naphoz mérve | — |
| A heted | A heti áttekintő sora | Heti oldal |
| Kézi rögzítés | Víz (dl), Koffein (csésze), Alkohol (ital), Kiegészítők, Sport rögzítése | Léptetők, lapok |
| Mai bejegyzések | Szabad szöveges napló | Szövegmező |
| Automatikus | Lépés, Edzés (perc), Kardió (perc), Stressz (x / 10), Kaja-pontszám | Edzés fül |

### Edzés — a mai edzés és a heti terhelés

| Fentről lefelé | Mit mutat | Mire visz |
|---|---|---|
| Fejléc: naptár, a nap címe, „Mi van a termemben”, heti sáv | Terem- és sportnapok jelölve | Teremfelszerelés |
| A mai edzés (plakát-jelenet vagy kártya) | Név, fókusz, kezdés, hossz, gyakorlatszám, „x % megvan” | **Indítás / Folytatom**, eredmény, másik nap |
| Mezociklus | Hányadik hét a hányból | Mezociklus-lista, építés |
| Egyedi edzés · Egyedi sport | — | Szerkesztő, sportrögzítés |
| „A heted” lapozósor | **Kardió** és **Izom** terhelés tárcsán, optimális sávval · Sport a héten (megvolt / tervezett) | Sport terület |
| Izmok terhelése | 8 izomcsoport %-ban, terem és sport külön jelölve | — |

### Test — a tested mutatói

| Fentről lefelé | Mit mutat | Mire visz |
|---|---|---|
| Fejléc: naptár, „Test” + dátum, heti sáv a mérlegelésekkel | — | Nap váltása |
| Három teljes szélességű jelenet, lapozva | **Alvás** (idők, pont, állapot) · **Súly** (kg, változás, „még x kg a célig”) · **Testadatok és célok** (napi alap kcal) | Alvás, Súly, Testadatok |
| Egészségfigyelő | Hány mutató normális, az eltérők kiemelve | „Kapcsold össze” |
| Testösszetétel | Testzsír %, izomtömeg kg | — |
| Szív és légzés | Nyugalmi pulzus /perc, HRV ms, légzésszám /perc, véroxigén % | — |
| Erőnlét és hőmérséklet | VO2max ml/kg/perc, csuklóhőmérséklet °C | — |

**Fontos a későbbi tervekhez:** a fenti táblák a teljes mutatókészletet tartalmazzák. Egy új irány ezekből
dolgozhat; ami itt nincs, azt nem találhatja ki.

## 1.3 Ami jól működik — ezt meg kell tartani

1. **A négy hely és a „+”.** Egyértelmű, hol van a nap (Ma), a rögzítés (Napló), az edzés és a test.
2. **A tartalmi sorrend a Ma oldalon:** állapot (három szám) → Boop ítélete → a nap három területe → idővonal.
   Ez már most „napi jelentés”; nem a szerkezetet kell újraírni, csak a ruháját.
3. **Boop egy mondata.** A termék legemberibb része: nem számot ad, hanem ítéletet és teendőt.
4. **Személyes viszonyítás.** A mutatók nem abszolút értéket, hanem „a szokásodhoz képest” helyzetet mutatnak
   (megszokott sáv, 30 napos átlag, célsáv). Ez tudományosan is a helyes olvasat.
5. **Őszinte hiányállapotok.** „Még tanulja a szokásod 9/14”, „9 napja mérve”, „Nincs mai adat” — sosem nulla
   a hiányzó adat helyén.
6. **Egy tárcsa-nyelv minden pontszámra** és **egyféle oldalváltás** (kártyáról nagyítás, sorból belépés,
   húzással vissza).
7. **Gyors rögzítés a Naplóban:** léptetők, egy érintéses víz, pótlás.
8. **Akadálymentesség alapjai:** a szövegek nagy része követi a rendszer betűméretét, a jelenetek egy
   elemként olvashatók fel, a díszítés rejtve van a felolvasó elől, a mozgáscsökkentés a közös készletben
   érvényesül.
9. **A világos/sötét kettősség technikai alapja:** minden szín egy helyen, mindkét módra megadva.

## 1.4 Mitől hat játékosnak — a kinézet kritikája

| # | Mi látszik | Miért gyengíti a komolyságot |
|---|---|---|
| 1 | **Fényes, 3D-s ikonok** (hold felhővel, céltábla, 43 darab) | Játék- és matricahangulat; a szem a díszre megy, nem a számra |
| 2 | **Izzás és ragyogás** a tárcsákon, görbéken, kártyák mögött | A „ragyogó műszerfal” a fogyasztói fitneszkarkötők nyelve |
| 3 | **Párnás, erősen lekerekített kártyák** (24–28 pontos sarok), kapszula alakú címkék és gombok | Minden puha és kerek: barátságos, de nem precíz |
| 4 | **Nagyjából nyolc szín egyszerre** (narancs, zöld, lila, lime, rózsaszín, sárga, kék, korall) + piros/zöld állapot | A szín itt hangulat, nem jelentés; egy képernyőn 4–5 is megjelenik |
| 5 | **Színátmenetes fejléc és színes mosások** minden fülön és több kártyán | Dekoráció: nem hordoz adatot, mégis a legnagyobb felület |
| 6 | **Három betűhang rendszer nélkül:** talpas jelenetcímek, lekerekített számok, rendszerbetű a szövegben | Nincs közös méretskála; a lekerekített számjegy önmagában is játékos |
| 7 | **Boop narancs gömbje és arca** | Szerethető, de kabalaszerű; a legerősebb színfolt a képernyőn |
| 8 | **Tárcsa mindenre** (pontszám, terhelés, egészség, átlag) | Egy oldalon 3–5 kör: pont az a fitneszalkalmazás-séma, amitől el akarsz távolodni |
| 9 | **Rajzos, színvilágonként más jelenetek** | Minden jelenet külön kis világ; együtt tarkák |

Hol látszik: 1 — [Ma közepe](kepek/ma-vilagos-2-kozepe.jpg), [Napló teteje](kepek/naplo-vilagos-1-teteje.jpg) ·
2 — [Test közepe](kepek/test-vilagos-2-kozepe.jpg), [Edzés sötétben](kepek/edzes-sotet-1-teteje.jpg) ·
3 — [Napló közepe](kepek/naplo-vilagos-2-kozepe.jpg) · 4 — [Ma alja](kepek/ma-vilagos-3-also.jpg),
[Edzés alja](kepek/edzes-vilagos-3-also.jpg) · 5 — [Test teteje](kepek/test-vilagos-1-teteje.jpg) ·
6 — [Ma teteje](kepek/ma-vilagos-1-teteje.jpg) (talpas cím, lekerekített számok, rendszerbetű egy képernyőn) ·
7 — [Ma teteje](kepek/ma-vilagos-1-teteje.jpg) · 8 — [Edzés közepe](kepek/edzes-vilagos-2-kozepe.jpg) ·
9 — [Test teteje](kepek/test-vilagos-1-teteje.jpg), [Edzés teteje](kepek/edzes-vilagos-1-teteje.jpg).
A legnagyobb betűméretnél a tárcsák nem nőnek, a szöveg viszont kitölti a képernyőt:
[kép](kepek/ma-nagy-betu.jpg).

Röviden: a mostani kinézet **meleg, barátságos és gazdag**, de a komolyság három jelét nélkülözi —
visszafogott színhasználat, egységes tipográfia, díszítés helyett adat.

## 1.5 Állapotok: betöltés, üres, tanul, hálózat nélkül, hiba

| Állapot | Ma | Napló | Edzés | Test |
|---|---|---|---|---|
| Betöltés | Álló helykitöltő kártyák | Álló helykitöltő kártyák | Van külön állapota | Szürke tábla „Betöltés” felirattal |
| Üres / tanul | Van (nincs összekötve, tanul, x/14) | — | „Nincs terhelés” szöveg | Tanul / régi mérés / nincs |
| Hálózat nélkül, hiba | „Nem frissült… Újra” | Kis ikon a naplósor mellett | „2 órája” jelzés | „9 napja mérve” |
| Hiányzik | Elmentett utolsó állapot | Saját hibanézet, engedélyhiány | — | Saját hibanézet |

Egységes, mozgó betöltési váz ma nincs — ezt a párhuzamos „egységesítés” munka pótolja (1.8).

## 1.6 Akadálymentesség

- **Betűméret:** a szövegek többsége nő a rendszerbeállítással; a nagy fejlécszámok (34–72 pont) rögzítettek,
  és több helyen felső korlát van. A lapozósorok rögzített magassága (300–450 pont) nagy betűnél levághat.
- **Felolvasás:** a jelenetek és kártyák címkézettek; a Napló négy bejelentkezése érintésre reagál, de nem
  gombként van megjelölve — ez hiány.
- **Mozgáscsökkentés:** a közös elemek tiszteletben tartják; az Edzés, Napló és Test oldalak saját mozgásai
  nem ellenőrzik külön.
- **Szín mint egyetlen jel:** a terem/sport megkülönböztetés az izomtérképen csak szín (narancs/kék).

## 1.7 Mennyire nehéz átöltöztetni?

- **Egy helyen van:** a színek, a kártyafelület, a fejléc-tábla, a tárcsák, a jelenet-lapozó, az ikonok
  hozzárendelése. Egy új paletta itt néhány fájl cseréje.
- **Szét van szórva:** a betűk és méretek (nincs központi skála, kb. 50 kézzel megadott méret), az
  oldalankénti színmosások, a kézzel beállított sarkok, három-négy gombmásolat.
- **Nincs több arculat közti kapcsoló**, csak világos/sötét. Egy próbaarculat ezért külön, elszigetelt
  próbaoldalakon fér el a legolcsóbban — az éles oldalak érintése nélkül.
- **Az első fájlok egy valódi átöltöztetésnél:** a színek, a fejléc-tábla, a kártyafelület, a gombok és
  ikonkorongok, a jelenet, a tárcsa, az alsó sáv jelei, plusz oldalanként 1–2 fájl és az ikonkészlet.

## 1.8 A párhuzamos „egységes kinézet és mozgás” munka

Az a munka a **mostani** kinézetet egységesíti (jegy: `mezo-r36n9.405`, a jóváhagyásodra vár).

| Túlélné az arculatváltást (viselkedés) | Újra kellene csinálni (ruha) |
|---|---|
| Egyféle oldalfejléc és vissza-gomb hely | A vissza-gomb üveges kinézete, címméret |
| Egyféle oldalváltás kivétel nélkül | A mozgásgörbék finomhangolása |
| Betöltési váz csak első betöltéskor, elmentett tartalom fölé soha; a Ma megjegyzi az utolsó állapotot | A váz csillogása |
| Gombviselkedés (foglalt állapot, rezgés, érintési terület) | Kapszulaforma, benyomódás mértéke |
| Egységes felugró lapok | A lap sarka, fogantyúja |

**Javaslat:** a bal oszlop mehet tovább, mert bármelyik új iránynak is kell. A jobb oszlopra ne menjen sok
finomítás, amíg nem döntöttél az arculatról.

## 1.9 Mely friss döntéseidet írná felül egy új arculat

| Dátum | Döntés | Az új irányban |
|---|---|---|
| 2026-12-07 | Sötét az alap, izzó gyűrűkkel | Világos lenne az alap, izzás nélkül |
| 2026-12-07 | Egy tárcsa minden pontszámra | A tárcsa helyett más ábranyelv |
| 2026-12-08 | A Kaja-oldal színei, üvege, 3D ikonjai kötelezők mindenhol | Megszűnne mint általános szabály |
| 2026-12-08 | Világos mód kapcsoló, párnás kártyák | A kártya ritka kivétel lenne |
| 2026-12-09 | Boop „Napszem” arca, rajzolt reakció-arcok | Boop megjelenése újragondolandó |
| 2026-12-10 | Teljes szélességű jelenetek és lapozósorok | A ritmus maradhat, a rajzos világ nem |
| 2026-12-11 | Boop a főszereplő, minden más kártya festett | Festett kártyák helyett tipográfia |
| 2026-11-26/27 | „Nincs puritán, csupa-szöveg oldal”; a kártya nélküli irány kétszer elutasítva | **Ez a legfontosabb figyelmeztetés** — lásd a kritika 5. pontját |

Ezek nem akadályok, csak tudnod kell: öt nap friss munkáját cserélné le a váltás, és kétszer mondtad már
ki, hogy a csupasz, kártya nélküli oldalon „egybefolyik, nincs vezetve a szemem”.

## 1.10 Hol van a kódban (a gépnek)

| Terület | Hely |
|---|---|
| Alsó sáv, fülek | `ios/BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4-13`, `ios/Boop/Shell/VilagosShell.swift` |
| Színek | `ios/BoopKit/Sources/BoopDesign/Vilagos/VKTokens.swift` (színek, `gap` 14, `cardRadius` 24; betűskála nincs) |
| Ma | `ios/Boop/Ma/MaPage.swift:48-60,130-147`, `MaSections.swift:12-22`, `MaScenes.swift`, `MaNapCarousel.swift:6-30,88-110`, `MaCards.swift:25,64` |
| Napló | `ios/Boop/Naplo/NaploPage.swift:35-48,213-251`, `NaploFourScene.swift:34,153`, `NaploDayAverages.swift:27`, `NaploCards.swift:117,127` |
| Edzés | `ios/Boop/EdzesFul/EdzesFulView.swift:19-45`, `EdzesFulScenes.swift:98`, `EdzesFulModel.swift:41`, `ios/Boop/Edzes/EdzesRoom.swift:507,676` |
| Test | `ios/Boop/Test/TestPage.swift:144-175`, `TestData.swift:194-258`, `TestState.swift:61-71`, `TestScenes.swift:180` |
| Pontszámok | `ios/BoopKit/Sources/BoopCore/Scores/DailyScores.swift:48` |
| Ábrák | `Vilagos/VKDialRing.swift`, `VKGauges.swift`, `VKTimeline.swift`, `VKScene.swift:8`, `VKHero.swift:71` (3×3 színháló), `VKMuscleMark.swift` |
| Ikonok | `ios/Boop/Assets.xcassets/Ikon` (43 fényes 3D, világos változattal), `BoopDesign/Resources/Glyphs.xcassets` (57 lapos), rendszerjelek az alsó sávban |
| Mozgás | `Vilagos/VKTransition.swift:84,110-127`, `VKDialRing.swift:187`, `VKBoopFace.swift` |
| Világos/sötét | `Vilagos/VKAppearance.swift`, `Color.vk(dark, light:)` |
| Döntések | `docs/boop-handbook/_dontesek.json`; kinézet-leírás: `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §11–13 |

Csapdák egy átöltöztetésnél: a rögzített magasságú lapozósorok levághatnak; a felugró lapok külön kérik a
világos/sötét beállítást; az alsó sáv a rendszer saját üveges sávja (külön „+” hellyel), fölötte a Boop-sáv
helye minden fülön ki van hagyva; a múltbeli nap nézete más tartalmat mutat; látható szövegben sosem lehet
emoji vagy „Mezo”.

## 1.11 Amit a képsor nem fed le

- **Legkisebb iPhone:** nem készült kép; egy második szimulátor-telefonhoz újabb engedélykérés kellett volna.
  A legkisebb méret a prototípus-körben lesz ellenőrizve.
- **Üres és hálózat nélküli állapot a Ma fülön:** a próbakapcsolók a mostani Ma oldalon nem adnak látható
  különbséget, ezért ezekről nincs külön kép; az állapotok leírása az 1.5 táblában a kódból származik.
