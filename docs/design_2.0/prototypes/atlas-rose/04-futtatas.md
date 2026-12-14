# ATLAS Rosé — how to run it

- Branch `spike/atlas-rose`, cut from `origin/main` `ebdd02570` (2026-12-13). Not merged, not released.
- Worktree used while building: `.claude/worktrees/modest-perlman-0d907c`.

## Build and launch in the simulator

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios
xcodebuild build -project Boop.xcodeproj -scheme Boop \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' \
  -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install booted build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch booted io.mrkuhne.boop -preview shell -vtab ma -appearance light
```

`-preview shell` opens the five-place shell on preview data (the simulator app cannot reach the server on the
owner's Mac — the LuLu firewall blocks it).

## Review switches (DEBUG builds only)

| Switch | Effect |
|---|---|
| `-vtab ma\|etel\|naplo\|edzes\|test` | opens that place |
| `-appearance light\|dark\|system` | the look |
| `-dock folded` | starts with the dock folded into the „Kérdezd Atlastól" field |
| `-atlasIntel YES` | the Intelligence programme's reserved places on Ma, with invented sample text |
| `-previewScore terheles\|regeneracio\|alvas` | opens a score's detail page |
| `-holdLoading YES` | keeps the loading state |
| `-previewOffline YES` | the offline state |
| `-maScroll …`, `-naploScroll manual\|auto\|heted`, `-edzesFulScroll loads\|muscles\|bottom`, `-testScroll …` | scrolls the page to a section |
| `-previewTest default\|off\|empty\|nohealth`, `-edzesFul active\|none\|running\|rest\|start\|plan\|custom\|calendar`, `-etelDay empty` | page states |

## Tests

```bash
cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation
cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation
```

Last run on this branch (2026-12-13): Boop app 1094 tests in 135 suites passed; `BoopDesignTests` 112 passed (the two
token tests that pin the ground and the light ink now expect the Rosé values).

## Screenshots and recordings

- `kepek/` — the five places in light and dark, the folded dock, the score detail, the „+" panel, chat, a past day,
  the Intelligence preview, a deep room, Testadatok, the account sheet (current build, iPhone 17 Pro Max simulator,
  halved and saved as JPEG).
- `felvetelek/` — `01-fulek-es-sav` (tab change, dock fold and unfold), `02-nap-es-reszlet` (pick a day → Napló
  follows → „Ma" back → score zoom into the detail → back), `03-sotet-plusz-es-atlas` (dark: „+" panel, Atlas chat,
  Étel scroll), `04-teljes-ut` (one longer walk through all of it). HEVC, 390 px wide, made with `simctl io
  recordVideo` and re-encoded to stay small.

## Második, bátor kör (2026-12-13)

- **Tesztek:**
  - az app tesztjei: `✔ Test run with 1094 tests in 135 suites passed`;
  - a készlet tesztjei: `✔ Test run with 112 tests in 9 suites passed`.

  Egy készletteszt ennek a körnek a közepén néha a sötét színt olvasta: a tesztek párhuzamosan futnak, és ez
  megzavarta a megjelenítési módot. Javítás: a teszt most mindig a világos módban olvassa a színt.
- **Képek:** `kepek/` — az új 20 képernyőkép és két áttekintő lap. Az első kör képei a `kepek/1-kor/` mappában
  maradtak.
- **Felvétel:** `felvetelek/05-bator-kor-fulek.mp4`. A Ma oldal görgetése (a sáv összecsukódik, majd visszajön),
  aztán Étel, Napló, Edzés, Test, végül görgetés a Test oldalon.
- **A bemutató fejlesztői kapcsolói** változatlanok (03-as dokumentum, 8. szakasz).

## Szövegdiéta (2026-12-14)

- **Tesztek:**
  - az app tesztjei: `✔ Test run with 1094 tests in 135 suites passed`;
  - a készlet tesztjei: `✔ Test run with 112 tests in 9 suites passed`.
- **Képek:** a `kepek/` mappában az új 20 kép és két áttekintő lap. A második kör képei a `kepek/2-kor/`, az elsőé a
  `kepek/1-kor/` mappában maradtak.
- **Felvétel:** új nem készült, mert a mozgás nem változott. A `felvetelek/05-bator-kor-fulek.mp4` mozgása most is
  érvényes, csak a feliratok fogytak.
- **Mit kell kézzel kipróbálni:** a képernyőolvasóval az ikongombok felolvasott szavát (pipa = „Mentés”,
  nyíl = „Részletek”, ceruza = „Most kitöltöm · …”).
