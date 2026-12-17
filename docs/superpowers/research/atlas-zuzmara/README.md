# Atlas · Zúzmara — kísérlet (indítási útmutató)

| | |
|---|---|
| Ág | `spike/atlas-zuzmara` (nincs beolvasztva a `main`-be, nincs kiadva) |
| Kiindulás | `origin/main` @ `ebdd0257081ae4a6ffa772e7c34511cc2d076101` |
| Jegy | `mezo-r36n9.439` |
| Bekapcsolás | indítási kapcsoló `-look zuzmara` (csak erre az indításra; kapcsoló nélkül a mostani app fut változatlanul) |

## Dokumentumok

| Fájl | Tartalom |
|---|---|
| [`00-kreativ-irany.md`](00-kreativ-irany.md) | a referencia olvasata, a koncepció, a kánon, a szabályok |
| [`01-designrendszer.md`](01-designrendszer.md) | színek (világos/sötét), betűk, tér, komponensek, ikonok, adatmegjelenítés, állapotok, hozzáférhetőség |
| [`02-mozgas.md`](02-mozgas.md) | mozgástokenek, a 20 mozgásélmény állapota, Reduce Motion |
| [`03-funkcioterkep.md`](03-funkcioterkep.md) | teljes információs térkép, előtte → utána, útvonalak, közös nap, intelligencia-helyek, Ma paritás |
| `paritas-*.md` | oldalankénti tételes paritás |
| [`04-assetek.md`](04-assetek.md) | képek és ikonok leltára, költségnapló |
| [`05-onkritika.md`](05-onkritika.md) | őszinte önkritika, súlyozott pontszám, ismert hibák |
| [`06-belso-idojaras.md`](06-belso-idojaras.md) | 2. kör: a „Belső időjárás” történet, a referencia új elemei, bejelentkezés, esti zárás, bevezető |
| [`09-fenyalak.md`](09-fenyalak.md) | 3. kör: fényalak a Ma és a Test oldalon, meleg fehér, öt téma-pasztell |
| [tervezési rekord](../../specs/2026-12-13-atlas-zuzmara-idojaras-design.md) | a 2. kör jóváhagyott terve |
| `audit/` | a kiinduló app funkcióleltára (oldalanként) |
| `kepek/attekintes-2.png` | 2. kör egy táblán: bejelentkezés (nyugodt, vihar), eredménylap, esti zárás nyitva és lezárva; Ma előrejelzés, Napló lámpás, Test óralap, Étel jegysor, Edzés terem; időjárás-tábla és a bevezető négy lépése |
| `kepek/attekintes.png` | egy táblán: az öt oldal világosan, sötéten és az öt részletoldal |
| `kepek/` | szimulátoros képernyőképek: mind az öt oldal világos / sötét / legörgetve, öt részletoldal (`*-reszlet.png`), „+” panel, az öt ablakkép nappal és éjjel |
| `videok/idojaras-bemutato.mp4` | 2. kör, 27 mp: bejelentkezés borult, havazó égből, bejelentkezés derült égből kivilágított ösvénnyel, lezárt esti zárás csillagos éjjel |
| `kepek/idojaras-*`, `elem-*`, `bejelentkezes-*`, `bevezeto-*` | 2. kör: időjárás-tábla és élő ablakok, a referencia új elemei, bejelentkezés és esti zárás, a bevezető négy lépése |
| `videok/` | `bemutato-vilagos.mp4`, `bemutato-sotet.mp4`: egy teljes végigjárás (töltés → görgetés és összecsukódó sáv → nagyítás a részletoldalra → mind az öt fül → múlt nap kiválasztása, ami a többi oldalon is érvényes → vissza ma → „+” panel) |

## Futtatás a szimulátorban

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios
xcodebuild build -project Boop.xcodeproj -scheme Boop -destination 'id=<SZIMULÁTOR>' \
  -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install <SZIMULÁTOR> build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch <SZIMULÁTOR> io.mrkuhne.boop -preview shell -look zuzmara -appearance light -zmtab ma
```

Kapcsolók (mind csak fejlesztői buildben):

| Kapcsoló | Hatás |
|---|---|
| `-look zuzmara` / `-look eredeti` | a kísérlet be / ki |
| `-appearance light\|dark\|system` | világos / sötét |
| `-zmtab ma\|etel\|naplo\|edzes\|test` | induló fül |
| `-zmScroll 0.5` | minden oldal ennyire legörgetve nyílik (0 = teteje, 1 = alja) |
| `-zmFolded YES` | összecsukott alsó sávval indul |
| `-zmDay 2026-12-10` | közös kiválasztott nap |
| `-previewScore terheles\|regeneracio\|alvas` | a pontszám-részletoldal nyitva |
| `-zmGallery YES` | az öt ablakjelenet és a műszerek egy táblán |
| `-holdLoading YES`, `-previewOffline YES` | töltés / nincs net állapot |
| `-zmDemo YES` | magától lejátszott bemutató-útvonal (a videókhoz) |
| `-previewRoom alvas\|suly\|…` | egy szoba nyitva (a Súly szoba a Test részletoldala) |
| `-zmEtelSub score\|search\|goals` | Étel aloldal nyitva (a `score` az Étel részletoldala) |
| `-naploSlot 10:00` | Napló: egy kész bejelentkezés válaszai nyitva |
| `-zmEdzesState problem\|offline` | Edzés: hiba / nincs net állapot |
| `-zmWeather "sun=0.2,clouds=0.9,wind=0.8,fog=0.3"` | 2. kör: az ablakok időjárása kézzel (mezők: sun, clouds, wind, fog, dawn, trail, lights, glow, sparkle; 0–1) |
| `-zmGallery YES -zmGallerySection ablakok\|jelek` | az időjárás-tábla: öt jelenet több időjárásban, és az időjárás-jelek |
| `-preview shell -previewOpen checkin\|checkinDone\|este\|esteDone` | a bejelentkezés kérdése / eredménylapja, az esti zárás nyitva / lezárva (`-previewCatchup YES` pótlás, `-previewOffline YES`, `-previewRefuse YES`) |
| `-zmCheckinAt 3 -zmCheckinAnswers 8,3,7 -zmCheckinValue 2` | a bejelentkezés a 4. kérdésen, az első hármat megválaszolva (a táj ezekből áll össze) |
| `-preview onboarding -previewStep profile\|weight\|connect\|hello` | a bevezető egy lépése (Rólad, Első súly, Health, Köszönés) |

`-preview shell` kitalált, valósnak látszó mintaadatokkal fut (nincs valós egészségadat).

## Ellenőrzés (2026-12-13)

| Mi | Eredmény |
|---|---|
| App fordítás (kapcsolóval és nélküle) | sikeres |
| App tesztek (`xcodebuild test`, Boop) | 1094 teszt, mind zöld |
| Kit tesztek (`xcodebuild test`, BoopKit) | 2090 teszt; két időzítéses teszt terhelt gépen elbukott, külön futtatva mindkettő zöld (a kísérlet nem érinti a kódjukat) |
| Öt oldal világos + sötét, teteje és alja | szimulátorban (iPhone 17 Pro), képek a `kepek/` mappában |
| Legkisebb szélesség (iPhone SE, 375 pont) | mind az öt oldal elfér; egy levágott feliratot javítottunk |
| Töltés, hiba, üres, nincs net, múlt nap, legnagyobb betűméret | oldalanként, lásd `paritas-*.md` |
| Kapcsoló nélkül | a mostani app fut változatlanul (oldalanként ellenőrizve) |
| 2. kör: app tesztek | 1116 teszt (136 csomag), mind zöld; ebből 22 új az időjárás-leképezésekre |
| 2. kör: képek | időjárás-tábla világos és sötét; Ma előrejelzés; Napló lámpás; Test óralap; Étel jegysor és makró; Edzés terem; bejelentkezés kérdés (nyugodt, vihar, este), eredménylap, esti zárás nyitva és lezárva, SE-szélesség; bevezető négy lépése |
| Nincs ellenőrizve | 2. kör: a legnagyobb betűméret a bejelentkezésen és a bevezetőn, a bevezető Health-engedély és háttér-olvasás állapotai, a Napló pillanat-időjárásjelei élő adattal (az előnézetben aznap nem volt kész bejelentkezés); továbbá: kézi koppintás (nem volt szimulátor-hozzáférés), hangfelolvasó élőben, „kevesebb mozgás” élőben, telefonon |
