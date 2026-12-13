# Atlas Gleccser — design-kísérlet (mezo-r36n9.430)

Független vizuális újratervezés a megbízás (ATLAS master prompt §1–27) alapján. **Nincs összefésülve a fő ággal,
nincs kiadva, nincs telefonra telepítve.**

- Ág: `spike/atlas-gleccser` · kiinduló pont: `origin/main ebdd02570` · worktree: `.claude/worktrees/hungry-satoshi-426ee3`
- Kód: `ios/BoopKit/Sources/BoopDesign/Gleccser/` (kit), `ios/Boop/Gleccser/` (oldalak), képek
  `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets`

## Dokumentumok

| Fájl | Tartalom |
|---|---|
| `00-kreativ-irany.md` | a koncepció és a referencia értelmezése |
| `audit/00-05` | a régi oldalak funkció-auditja (kiinduló leltár) |
| `10-design-rendszer.md` | színek, betűk, felületek, elemek, fej és navigáció, mozgás |
| `11-ia-terkep.md` | információs architektúra, három mélység, áthelyezések előtte → utána |
| `12-paritas.md` | funkció-paritás oldalanként |
| `13-assetek.md` | saját grafikák: utasítások, modell, ár, fájlok (0,108 / 0,50 USD) |
| `14-onkritika.md` | önkritika, súlyozott pontszám |
| `media/` | szimulátor-képek és mozgásfelvételek |

## Futtatás

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios && xcodebuild -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=<saját szimulátor>' -derivedDataPath build/atlas build
xcrun simctl install <udid> build/atlas/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch <udid> io.mrkuhne.boop -preview shell -vtab ma -appearance light
```

Indítási kapcsolók (csak fejlesztői build):

| Kapcsoló | Hatás |
|---|---|
| `-look eredeti` | a régi (Világos) kinézet; nélküle az új |
| `-vtab ma\|etel\|naplo\|edzes\|test` | melyik fül nyíljon |
| `-appearance light\|dark` | világos / sötét |
| `-glDay yyyy-MM-dd` | a közös kiválasztott nap |
| `-glScroll <szakasz>` | az oldal adott szakaszra görgetve (például `loads`, `muscles`, `comp`, `blokk`) |
| `-previewScore terheles\|regeneracio\|alvas` | pontszám-oldal |
| `-glCapture YES` | a „+” panel nyitva |
| `-glDemo YES` | automatikus mozgásbemutató (görgetés, lencse → pontszám-oldal, fülek, „+”) |
| `-preview shell` | előnézeti adatok (minden kép előnézeti, kitalált adat) |
