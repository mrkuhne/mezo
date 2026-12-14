# ATLAS · Tengerszem — design experiment (simulator prototype)

> Status: **prototype, waiting for the owner's verdict.** Not merged to main, not released, not installed on the phone.
> bd `mezo-r36n9.432` · branch `spike/atlas-tengerszem` · cut from main `ebdd02570` (2026-12-13).

## Röviden (a tulajdonosnak)

Az ATLAS (korábban Boop) egy új arculati kísérlete a ködös hegyi tó referenciaképből. A nap egy tengerszem körüli táj:
minden főoldalnak saját „időjárása” van (Ma hajnali zsálya, Étel okker, Napló kék óra, Edzés gránit, Test rózsás alkony),
a mutatók tó-mélységként telnek, Atlas hangja dőlt serif betű, a tények sima betűvel. Öt egyenrangú főoldal (Ma · Étel ·
Napló · Edzés · Test), egy közös fejléc hét-sávval és naptárral, és egy új alsó sáv, amely görgetéskor „Kérdezd Atlastól”
mezővé csukódik. A régi app egy kapcsolóval változatlanul visszahozható.

## Második kör (2026-12-13 este)

A tulajdonos visszajelzése után („a referencia glassosabb, áttetszőbb, puhább színek … engedd el a meglévő elemeket”) a
második kör a referenciakép elemeiből épül: egyetlen ködös tóparti fotó minden oldal mögött, minden doboz áttetsző üveg
kis nagybetűs címmel, a referencia öt puha színe, és a referencia darabjai (fotós kártya lejátszógombbal, számozott
lépések, haladás-kártya puha oszlopokkal, nagy pipa, aláhúzott fülek, festett pasztell illusztrációk). Részletek:
[08-masodik-kor.md](08-masodik-kor.md), képek: [`showcase-r2/`](showcase-r2/). Az első kör a `atlas-tengerszem-r1`
címkén megmaradt.

## The documents

| # | File | What |
|---|---|---|
| A | this file | run guide, branch, starting commit |
| C | [01-utmutato.md](01-utmutato.md) | concept, philosophy, rules, host/face architecture, IA, imagery, the old kit under the look |
| C | [02-designrendszer.md](02-designrendszer.md) | the design system as built: colour, type, spacing, motion tokens, icons, data-viz, navigation, components, states, light/dark |
| C | [04-kepek.md](04-kepek.md) + `assets/manifest/` | asset manifest, prompts, models, seeds, sizes, fallbacks, cost log (0.495 USD of the 1.00 USD cap after round 2) |
| C | [07-mozgas.md](07-mozgas.md) | the motion review: the 20 required motion experiences, what each does, recordings |
| D | [03-funkcioterkep.md](03-funkcioterkep.md) | before/after function map, every function's new place and tap count |
| D | [05-funkcionalis-audit.md](05-funkcionalis-audit.md) | verified / not verified, tests, known bugs |
| E | [06-onkritika.md](06-onkritika.md) | honest self-critique and the weighted score |
| — | [08-masodik-kor.md](08-masodik-kor.md) + `showcase-r2/` | round 2: the owner's feedback, what changed, the five pages re-laid from the reference |
| — | `audit/` | the function inventories of the shipped app the redesign started from |

## Run it (simulator)

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install booted build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch booted io.mrkuhne.boop -preview shell -look tengerszem -vtab ma -appearance light
```

Launch switches (DEBUG builds):

| Switch | Values | Effect |
|---|---|---|
| `-look` | `tengerszem` · `eredeti` | the new look or the shipped one (default `tengerszem`; tests always run `eredeti`) |
| `-preview shell` | — | fixture data, no sign-in |
| `-vtab` | `ma etel naplo edzes test` | the main page to open |
| `-appearance` | `light` · `dark` | colour scheme |
| `-maScroll` / `-naploScroll` / `-testScroll` / `-edzesFulScroll` | see the face files | open a page scrolled to a section (and its fold) |
| `-previewScore` | `regeneracio terheles alvas` | the score detail page |
| `-previewAHeted page` · `-previewTestadatok page` · `-previewRoom alvas` · `-previewLayer chat` · `-previewOpen capture` | — | detail pages, chat, the quick-capture panel |

## How it is built (one paragraph)

New kit `ios/BoopKit/Sources/BoopDesign/Tengerszem/` (tokens, shapes, surfaces, plate, charts, page, bar, states, fold)
plus ten generated plates in `Resources/Tengerszem.xcassets`. Each main page keeps its host (state, loaders,
presentations, routes) and switches only its drawing: `Group { if TSLook.on { tsFace } else { old } }`. The faces live in
`ios/Boop/Tengerszem/`. The shared day (`TSDay.shared`) drives every page's own day function. The old Világos kit answers
in the new look when `TSLook.on`, so the ~100 deeper pages follow without being redrawn. No backend, API, AI contract or
data model was changed.

- **Negyedik kör (2026-12-14):** kevesebb szöveg, a grafika mondja — mérőórák célsávval, témajelzések, ikonok szavak helyett, a gombok a koppintásba költöztek. [09-kevesebb-szoveg.md](09-kevesebb-szoveg.md), képek: [showcase-r4/](showcase-r4/).
- **Ötödik kör (2026-12-14):** nincsenek magától értetődő címek és nyilak, célok színnel (zöld felé / piros felé), irányfüggő súlykártya, edzés + sport lapozható kártyák, egységes ikonok. [09-kevesebb-szoveg.md](09-kevesebb-szoveg.md) §Round 5, képek: [showcase-r5/](showcase-r5/). Más munkamenetekbe: [10-prompt-kevesebb-szoveg.md](10-prompt-kevesebb-szoveg.md).
- **Hatodik kör (2026-12-14):** térbeli rend — egy belső margó, egy ajtó-felépítés kerek ikonokkal a sor végén, középre rendezett csoportok. [11-terbeli-rend.md](11-terbeli-rend.md), képek: [showcase-r6/](showcase-r6/).
