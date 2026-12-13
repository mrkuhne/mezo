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
| `audit/` | a kiinduló app funkcióleltára (oldalanként) |
| `kepek/` | szimulátoros képernyőképek és videók |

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

`-preview shell` kitalált, valósnak látszó mintaadatokkal fut (nincs valós egészségadat).
