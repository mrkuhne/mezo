# ATLAS · Harmat — átadás (mezo-r36n9.433)

Kísérleti arculat a menta–barack referenciakép alapján. **Nem kerül a main ágra, nem élesedik.** Ág:
`spike/atlas-harmat`, kiinduló commit `ebdd02570` (origin/main, 2026-12-13). Részletes irány: `01-irany.md`; a
meglévő funkciók leltára oldalanként: `audit/`; képek: `assets/README.md`.

## 0. Második kör (2026-12-14) — közelebb a referenciához

A tulajdonos a bemutató után: „hát ez közel sem úgy néz ki mint a referencia képen.” Az eltérések listája:
[`02-elteresek-a-referenciatol.md`](02-elteresek-a-referenciatol.md). Döntései: élethű sportolók a szobor-alakok helyett,
kerek ételfotók, a 90%-os fék feloldva. Ami változott:

- **Paletta és betűk:** világosabb mentás smaragd, csendesebb címek (22 / 17 / 15 pt), a főcímekben csak zöld kiemelés.
- **Tejüveg:** áttetszőbb panelek fénylő tetővel és fehér peremmel, fehér csempék a panelek belsejében.
- **Új elemek** (`HMBlocks.swift`): kapszula-választó, 2×2 gyorsgomb, fotós edzéskártya, kártyasor kerek bélyegképpel,
  egymásba ágyazott gyűrűk, nagy gyűrű listával, makró mini-gyűrű.
- **Ma:** „Mai állapot” (Regeneráció nagy gyűrűként, mellette Terhelés, Alvás, Edzés, Energia — mind ajtó),
  gyorsműveletek, fotós edzéskártya, Kalória kártya mini-gyűrűkkel, új Heti tanulás blokk, ételfotók az idővonalon.
- **Étel:** Kalóriacél kártya, makró-csempék gyűrűvel, étkezések kis kártyákon kerek ételfotóval, korall „Étel
  rögzítése” gomb.
- **Edzés:** a referencia edzéskártyája (cím, tények, sportoló a kártya alján, széles indítógomb).
- **Test:** sportolófotó lágy körön. **Alsó sáv:** minden fül alatt felirat.
- **Képek:** 23 új kép 0,345 USD-ért (összesen 0,45 USD az 1 USD-ból) — `assets/README.md`.
- **Bizonyíték:** `kepek/r2-*.jpg` (öt oldal világosban, Edzés sötétben).
- **Étel-betöltési hiba (`mezo-r36n9.433.1`):** valódi érintéssel görgetve nem jön elő, csak a fejlesztői
  görgetés-kapcsolóval — lezárva.

## 1. Megnézés (szimulátor)

Az app fordítása után két indítás, ugyanabból az appból:

```bash
xcrun simctl launch <eszköz> io.mrkuhne.boop -preview shell -atlas.look harmat -boop.appearance light -htab ma
xcrun simctl launch <eszköz> io.mrkuhne.boop -preview shell
```

Az első a Harmat (a `-htab` `ma|etel|naplo|edzes|test` választ oldalt, `-boop.appearance dark` a sötét változat), a
második a mostani, változatlan app. A kapcsoló (`atlas.look`) alapból ki van kapcsolva, ezért minden meglévő teszt és a
szállított app érintetlen. `-preview shell` kitalált adatokkal fut (a Mac tűzfala a szimulátor hálózatát tiltja).

## 2. A koncepció egy bekezdésben

**Harmat**: reggeli fény tejüvegen. A háttér „hőtérkép": menta a hűvös vég (pihenés, rendben van), barack a meleg
(terhelés, energia); a Ma oldalon a nap saját terhelés–regeneráció aránya tolja a határt, a többi oldalon az oldal
saját adata (megevett energia, napi feszültség, edzésnap, egészségfigyelő). Egy felület van (tejüveg panel, 28-as
sarok, panel panelben soha), egy mondat oldalanként (a lényeges szó színezve), két akcentus (smaragd = mehet, kész,
pihenés; korall = energia, terhelés, figyelem), grafikonon egyetlen kiemelés. Az aláírás-forma az ív (a figurák mögött,
a Napló napívén). Az Atlas jele a harmatcsepp.

## 3. Ami elkészült

| Terület | Állapot |
|---|---|
| Közös keret | Öt fül egyenrangúan (Ma · Étel · Napló · Edzés · Test), fülenként megtartott navigáció; **egysoros fejléc** minden oldalon: ATLAS név, az oldal saját gombja (Étel: keresés, Edzés: terem), naptár, beállítások — oldalcím és dátumsor nélkül, görgetés után sem (a tulaj 2026-12-13-i kérése); alatta a közös hétsáv az oldal saját jeleivel; a kiválasztott nap a fülek között közös (ahol a szabály engedi: jövő nap nem választható). |
| Alsó navigáció | Egy sor: fülek kapszulája · Atlas (kérdés) · „+". Görgetéskor a fülek az aktív ikonjába húzódnak, az Atlas-gomb hosszú „Kérdezd Atlastól" mezővé nyúlik mikrofonnal, a „+" marad; visszagörgetésre vagy érintésre kinyílik. Belső oldalon a dokk elbújik. |
| Ma | Atlas mondata (→ beszélgetés), három pontszám-gyűrű (→ részlet, nagyító átmenettel), Atlas üzenete, a nap három területe (Étel → Étel fül, mozgás → Edzés fül, egészség → Test fül), idővonal. A heti tanulás, szokások, Rutin és Szakértők blokk a régi rajzolatban, de az új színekben ül (lásd 7.). |
| Étel (új főoldal) | A nap szava, energia-keret sávval, pontszám-gyűrű (→ miből áll), makrók (g/% váltó), **a mai étkezések felkerültek**, órasáv „+"-szal (06–22, a most középen), elemző-kártyák, minőség és vércukor, célok, nettó energia, vércukorgörbe, 23 tényező (5 látszik, „Mind a 23" kinyitja), kereső / heti menü / bevásárlólista ajtók. Állapotok: töltés-csontváz, hiba „Újra"-val, offline-jelzés, zárolt nap, múltbeli nap. |
| Napló | A négy bejelentkezés a nap ívén (kész / most / kimaradt + „Pótlom" / később), kész pontra koppintva a válaszok, „Most kitöltöm", átlagok a négy pont oszlopaival, kézi rögzítés (víz +2 dl sávval, koffein/alkohol léptető 7 napig, kiegészítők, sport), napló beírás + „Másik napra", automatikus sorok, A heted, múltbeli napon „Atlas a napról". |
| Edzés | A mai edzés mondatként, tényekkel (kezdés, hossz, gyakorlatszám) és a **férfi/női figurával** a profil neme szerint; Indítás / Folytatom / Eredmény, Másik nap, Aznapi mozgás; mezociklus heti oszlopokkal (a mostani kiemelve); a hét terhelés-gyűrűi az optimális sávval; sport a héten; izmok terhelése a testtérképpel (terem/sport arány); két szabad belépő. |
| Test | Egészségfigyelő mondata, **figura három kiírással** (Alvás, Súly, Testadatok — ide nőhet később a „digitális iker"), alvás éjszaka-oszlopokkal, **súly 30 napos trendvonallal** (eddig kiszámolva, de nem rajzolva), testadatok, minden trend csoportosítva, két oszlopban vonallal. |
| Képek | 4 figura (Edzés és Test, férfi + női), 0,075 USD tényleges költség az 1 USD-ból. |
| Sötét mód | Ugyanabból a rendszerből: fenyő-éjszaka háttér, parázs-barack. |

## 4. Designrendszer (röviden; kód: `ios/BoopKit/Sources/BoopDesign/Harmat/`)

- **Színek** (`HMTokens`): tinta 3 fokozat; smaragd + korall (szín, kitöltés, szöveg, lágy); alvás indigó, víz égkék,
  szénhidrát borostyán, fehérje rózsa; panel, panelél, csempe, sín, hajszálvonal, króm; hőtérkép 3 tónus. Mind
  világos/sötét párban.
- **Betű**: Outfit (számok, címek, mondat) + rendszer (szöveg); Dynamic Type-hoz kötve.
- **Térköz/forma**: margó 20, rés 14, panel 28, csempe 20, chip 14; minden érinthető elem ≥ 44 pt.
- **Felületek** (`HMSurface`): háttér, tejüveg panel, csempe, króm (az egyetlen élő elmosás: dokk, összecsukott fej).
- **Komponensek**: mondat-sor, szakaszfej ajtóval, pirula-gomb (mehet / meleg / csendes), kerek gomb, chip, ikon,
  sor, elválasztó, gyűrű, mérő, egykiemeléses oszlopok, trendvonal, stat, ív, csepp, csontváz, értesítő blokk, hétsáv,
  fejléc-sor, oldalkeret, belső oldal keret, dokk.
- **Régi oldalak**: a szállított készlet alapszínei és kártyafelülete a kapcsoló alatt Harmat-színre váltanak, így a
  még át nem rajzolt mélyebb oldalak (részletek, lapok) is ugyanabban a fényben ülnek.

## 5. Mozgás (`HMMotion`)

mikro 0,14 s (érintés), komponens rugó 0,32 s (kinyitás, váltók), navigáció rugó 0,42 s (fülváltás, fej
összecsukása, dokk), kitöltés rugó 0,7 s (gyűrűk, sávok), lépcsőzetes érkezés 45 ms blokkonként. Számok
`numericText` átmenettel. Reduce Motion: érkezés csak elhalványulás, a „most nyitva" pont nem lélegzik, kinyitás
egyszerű áttűnés. Minden átmenet megszakítható (rugó).

## 6. Funkciótérkép — mi hová került

| Régi helye | Új helye | Megjegyzés |
|---|---|---|
| Kaja: Ma kártyáról nyíló belső oldal | **Étel főfül** | ugyanaz a tartalom és minden aloldal; a Ma étel-összefoglalója átvált az Étel fülre |
| Kaja: idővonal a lap alján, 17 soros órarács | Étel: „Mai étkezések" a 2. helyen + egysoros órasáv | ugyanaz a „+ adott órára" funkció, kevesebb görgetés |
| Kaja: 23 tényező mindig nyitva | 5 látszik, „Mind a 23" kinyitja | progresszív felfedés, egy érintéssel minden ott |
| Kaja-pontszám | Étel-pontszám | csak név |
| Oldalcím + dátum a fejlécben | nincs kiírva; a hétsáv és a naptár mutatja a napot; VoiceOver kimondja | a tulaj kérése |
| Ma: fiók gomb | fejléc beállítás gombja, minden oldalon | |
| Test: súlytrend kiszámolva, nem rajzolva | Súly panel trendvonala | nincs új adat |
| Test: Alvás/Súly/Testadatok körhinta | figura három kiírással + három panel | mind a három belépő megmaradt |
| Napló: négy rajzolt pont | négy pont a nap ívén | ugyanazok az állapotok és gombok |
| Edzés: poszter / mai kártya kétféle | egy „mai edzés" blokk | minden gomb és link megmaradt |

Nem került máshova, és minden útvonal (chat-kártyák, értesítés, „+" panel, belső oldalak, zoom-átmenetek) ugyanaz.

## 7. Ellenőrzés

- Fordítás: hibátlan. Szimulátorban mind az öt oldal fut világosban; Ma és Étel sötétben is (szemre). Képek: `kepek/*-vilagos.jpg`, `*-sotet.jpg`.
- Görgetés: a Ma oldalon felvéve (`kepek/mozgas-gorgetes-ma.mp4`, kocka: `kepek/gorgetve-osszecsukott-dokk.jpg`): a fej egy sorrá húzódik (név, naptár, beállítás, oldalcím nélkül), a fülek az aktív ikonba csukódnak, az Atlas „Kérdezd Atlastól” mezővé nyúlik mikrofonnal, a „+” marad; visszagörgetésre minden visszanyílik. Érintéses görgetésre nem volt hozzáférésem, ezért egy csak fejlesztői indítási kapcsolóval (`-hm.demoScroll 700`) görgettem.
- **Talált hiba (mezo-r36n9.433.1)**: ugyanezzel a kapcsolóval az Étel első betöltése nem fejeződik be (csontváz marad); kapcsoló nélkül rendben betölt. Valódi érintéssel ellenőrizni kell, mielőtt bármi tovább épül.
- Tesztek: app 1094-ből 1093, csomag 2090-ből 2083 elsőre; mind a 8 elbukott (időzítéses, más munkamenet párhuzamos tesztje mellett) egyedül újrafuttatva átment. Egyik sem érinti a kísérlet fájljait.
- Tesztek: lásd a záró jelentést (a kapcsoló alapból ki, a szállított felület változatlan).
- **Nem ellenőriztem / nincs kész**: teljes felhasználói út videó, Étel-görgetés (lásd a hibát); a legnagyobb betűméret és VoiceOver végigjárása; kis iPhone szélesség; a Ma négy
  beágyazott régi blokkja (heti tanulás, szokások, Rutin, Szakértők) még a régi rajzolatban; a részletoldalak (pontszám-,
  tényező-, bejelentkezés-, súlyrészlet) csak átszínezve, nem újrarajzolva; a női figura csak kódból (a minta-felhasználó férfi).

## 8. Őszinte önkritika

- Erős: egy rendszer, öt oldal ugyanazzal a nyelvvel; az Étel főoldalként sokkal használhatóbb (étkezések fent);
  a fejléc rövid; a háttér színe jelent valamit; a figurák egységesek és olcsók voltak.
- Gyenge: a Ma oldal alsó fele még kevert (régi blokkok új színben) — ez a legnagyobb törés; a Test figura nem
  „élő" (nem mutat adatot, csak keret a három kiíráshoz); a hőtérkép-háttér a sok panel mögött kevéssé látszik; a
  hétsáv nem mutatja a hónapot, régebbi hetekben ez zavaró lehet; a felvétel-alapú mozgás-átnézés hiányzik.
- Pontozás (saját becslés, 10-es skála): identitás 7, koherencia 7, használhatóság 8, hierarchia 7, mozgás 6,
  értékközlés 7, technika 8 → súlyozva ≈ 7,2.

## 9. Ami a jóváhagyás után jöhet (nem kezdtem el)

A Ma négy régi blokkjának átrajzolása, a részletoldalak átrajzolása, a mozgás-felvételek és finomítás, a hétsáv
hónapjelzése, kis képernyő és nagy betű teljes körű ellenőrzése.
