# 10. Living Atlas — a Ma képernyő az új arculatban (első mérföldkő)

> 2026-12-12 · jegy: `mezo-r36n9.415` · ág: `spike/boop-atlas-ma` (nincs a főágban, nincs kiadva)
> Megbízás: a „Boop Living Atlas Design & Engineering Handover” és a „Frontier Architecture Addendum” záró oldala.
> Ez a dokumentum az átadáshoz kért bizonyítékcsomag. **A tulajdonos jóváhagyására vár; a többi fül és minden
> „frontier” funkció érintetlen.**

## Mi készült el

A valódi alkalmazás **Ma** képernyője megkapta a Living Atlas arculatot. Nem készült külön próbaalkalmazás: ugyanaz
a képernyő, ugyanazokkal az adatokkal, gombokkal és útvonalakkal, csak más ruhában. Az eredeti kinézet megmaradt, a
kettő között az alkalmazásban egy kis lebegő gombbal lehet váltani (csak a fejlesztői változatban), világos és sötét
módban is.

- **Alap:** ásványszürke háttér finom szintvonalakkal, porcelánfehér kártyák kis, puha árnyékkal.
- **Három mutató:** precíziós, vonalkás műszer porcelán korongon, vékony számmal (Terhelés kék, Regeneráció zöld,
  Alvás kékeszöld).
- **Boop üzenete:** az egyetlen mély petrolszínű kártya a képernyőn, nem figurális rajzzal (korong, hegygerinc,
  lassan sodródó vonalak), krémszínű „Beszéljük meg” gombbal; benne maradt a „Boop a tegnapodról” sor.
- **A mai napod:** a lapozható kártyák nyugodt porcelán felületet kaptak vonalas rajzzal (tál, súlyzó) és
  grafitpor-textúrával; az Egészség kártyán a vonalkás műszer.
- **Szokások, Rutin, Heti tanulás, A heted, Idővonal:** ugyanaz a tartalom nyugodt felületen; a **Szakértők**
  kártya a második mély petrol felület (a képernyőn egyszerre legfeljebb egy mély kártya látszik).
- **Boop jele:** nyitott gyűrű zöld ponttal; lélegzik, nem forog.
- **Mozgás:** csak akkor fut, amikor a kártya látszik; kikapcsol „Mozgás csökkentése” és alacsony töltöttségű mód
  mellett.

## Képek és videó

Mappa: [`kepek-atlas-ma/`](kepek-atlas-ma/)

| Mit mutat | Fájl |
|---|---|
| Előtte–utána, világos (fent, közép, lent) | `elotte-utana-vilagos.jpg` |
| Előtte–utána, sötét (fent, közép, lent) | `elotte-utana-sotet.jpg` |
| Az új arculat végig, világos | `atlas-vilagos-vegig.jpg` |
| Az új arculat végig, sötét | `atlas-sotet-vegig.jpg` |
| Különleges állapotok (betöltés, nincs net, üres nap, korábbi nap, szokások üres/kész, A heted) | `allapotok.jpg` |
| Legkisebb iPhone | `kis-telefon.jpg` |
| Legnagyobb betűméret | `legnagyobb-betu.jpg` |
| Videó (27 mp): fülváltás, mutató megnyitása, Boop megnyitása, a lapozósor | `ma-atlas.mp4` |

A képeken látható adatok az alkalmazás beépített előnézeti adatai, nem a tulajdonos saját adatai.

## Megfelelőségi lista — minden meglévő funkció megvan

Az alap a [9. leltár](09-ma-leltar.md). „Kipróbálva” = a szimulátorban megkoppintva, a cél megnyílt.

| A Ma képernyő eleme | Megvan az új arculatban | Kipróbálva |
|---|---|---|
| Naptár gomb → naptárlap | igen | igen |
| Dátum a fejlécben | igen | látható |
| Fiók gomb → fióklap | igen | igen |
| Korábbi nap: „Vissza a mai napra”, halvány, nem koppintható mutatók | igen | igen |
| Három mutató → a mutató saját oldala (Terhelés, Regeneráció, Alvás) | igen | igen (Terhelés, Regeneráció) |
| Betöltési váz | igen | igen |
| „Nem frissült” kártya az „Újra” gombbal | igen | megjelenés igen; az „Újra” gomb hálózat nélkül nem próbálható |
| Boop üzenete → beszélgetés | igen | igen |
| „Boop a tegnapodról” sor → a tegnapi értékelés lapja | igen | igen |
| Heti tanulás kártya („Megnézem”, „Rendben”) | igen | látható; a két gomb kódja változatlan |
| Hétfői „A heted” kártya | igen | látható |
| „A mai napod” lapozósor, jelzőpontok | igen | igen |
| Kaja kártya → Kaja | igen | igen |
| Sport kártya → Edzés fül | igen | igen |
| Egészség kártya → Test fül | igen | a kártya látható; a koppintás kódja változatlan |
| Szokások kártya: fej → Szokások, „Megvan”/„Rögzítem”, üres és kész állapot | igen | fej igen; állapotok láthatók |
| Rutin kártya → Rutin oldal | igen | igen |
| Szakértők kártya: címkék, „Válaszolok” → mai szakértői lap | igen | igen |
| Idővonal | igen | látható |
| Üres nap kártyája | igen | látható |
| Alsó sáv: Ma · Napló · Edzés · Test | igen | igen |
| „+” → rögzítés panel | igen | igen |
| „Kérdezd Boopot” sáv → beszélgetés | igen | igen |
| A részek sorrendje | változatlan (nincs adaptív sorrend) | — |

## Ellenőrzött szélső helyzetek

| Helyzet | Eredmény |
|---|---|
| Világos és sötét mód | mindkettő végignézve |
| Legkisebb iPhone (375 pont széles) | minden kifér, semmi nem takar |
| Legnagyobb betűméret | a szövegek olvashatók; a sarokrajzok félreállnak, a Sport kártya gombja és a lépésszám egymás alá kerül |
| Mozgás csökkentése | mérve: a kiemelt kártyán 2,5 mp alatt 0 képpont változik (mozgással 1,7 %) |
| Betöltés, nincs net, üres nap, korábbi nap | megjelennek, olvashatók |
| Olvashatóság (kontraszt) | automata teszt: szövegek legalább 4,5 : 1, nagy elemek 3 : 1 |

## Amit nem ellenőriztem, vagy eleve így volt

- **Valódi telefonon nem futott**, csak szimulátorban. Akkumulátor- és hőterhelést nem mértem.
- **Alacsony töltöttségű mód:** a mozgás leállítása kódban benne van, a szimulátorban nem kapcsolható, így nem láttam.
- **Felolvasó (VoiceOver):** a feliratok és a sorrend kódja változatlan, hanggal nem hallgattam végig.
- **Az „Újra” gomb, a „Megnézem”/„Rendben”, a „Megvan”/„Rögzítem”:** a kódjuk változatlan, élő hálózat nélkül nem
  próbálhatók (a Mac tűzfala a szimulátor hívásait blokkolja).
- **Eleve meglévő gondok a legnagyobb betűméretnél, az eredeti kinézetben is:** az Egészség kártyán a mutató rálóg a
  címre, a Szokások „Rögzítem” gombja betűnként törik, a Rutin kártya három száma összezsúfolódik, Boop üzenete öt
  sor után levágódik. Ezeket nem javítottam, mert nem az arculat okozza őket; külön jegyet kaptak (`mezo-r36n9.416`).

## Eltérések a referenciaképektől — és miért

A megbízás sorrendje: meglévő működés és adat > jóváhagyott arculat > jövőbeli javaslatok. Ahol a kettő ütközött, a
működés maradt.

1. **Nincs „Összes →” és „Részletek →” link, nincs „Tegnap” számsor** — a valódi alkalmazásban ezek a célok és adatok
   nem léteznek; hamis célt vagy kitalált adatot nem tettem be. A valódi „Boop a tegnapodról” sor megmaradt.
2. **A mutató vonalkás maradt** (nem sima ív) — ez a termék saját jegye, és a kézikönyv 4. oldala is ezt mutatja.
3. **Az alsó sáv ikonjai megtartották a jelentésüket** (nap, könyv, futó, szív), csak körvonalasak lettek.
4. **Nincs metszetszerű súlyzó- és holdillusztráció** — ilyen kész kép nincs a meglévő készletben, új kép
   generálása pedig fizetős lenne. Helyettük kódból rajzolt vonalas ikonok és a meglévő grafitpor-textúrák vannak.
5. **A címsorok Avenir Next betűvel** készültek (a kézikönyv előírása), nem a referenciakép talpas betűjével.

## Technikai melléklet (angolul)

### Branch and commits

`spike/boop-atlas-ma`, cut from the earlier prototype branch `spike/boop-living-atlas` at `6be8d26a1` (same bd issue).
Not merged, not released. No backend, API, data or migration change. No paid generation; no health data left the
machine.

### How to look at it

```bash
cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl launch booted io.mrkuhne.boop -preview shell -look atlas -appearance light -lookSwitch YES
```

Launch arguments (DEBUG only): `-look eredeti|atlas`, `-appearance light|dark|system`, `-lookSwitch YES|NO` (the
floating handle on the trailing edge switches look and light/dark at run time), `-maScroll mid|rutin|szakertok|bottom`,
`-holdLoading YES`, `-previewMaState offline|failed|empty` (new), `-previewAHeted card`,
`-szokasokPreview empty|complete`, `-maCalendar YES`. The shipped look stays the default (`VKLook.eredeti`).

### Changed components

Kit, `ios/BoopKit/Sources/BoopDesign/Atlasz/` (reusable, look-independent names):

| File | What it holds |
|---|---|
| `ATLook.swift` | `VKLook` (`eredeti`, `atlasz`), `VKLook.parse`, the canonical palette `AT` (handover §04) and its dynamic inks |
| `ATSurface.swift` | `ATSurfaceKind` (`calm`, `tinted`, `deep`), `.atCard`, `ATCapsuleLabel`, `ATChip` |
| `ATGauge.swift` | `ATDialFace`: the precision tick gauge on a porcelain plate (tick arithmetic shared with `VKDialRing`) |
| `ATScenery.swift` (new) | `ATRidgeArt`, `ATDiscArt`, `ATPressStyle`, `atLivelyMotion` (on-screen + Reduce Motion + Low Power gate) |
| `ATBackground.swift` | mineral ground, contour layer with a small scroll offset, `ATFlowLines` |
| `ATBoopMark.swift` | Boop's mark, seven states, paused off screen |
| `ATType.swift` | Avenir Next display faces, `Font.vkDisplay` / `vkFigure` by look |
| `ATIcons.swift`, `ATInk.swift`, `ATFields.swift` | line icons, the 44 reused graphite textures, contour and dust fields |

Kit, `Vilagos/` (each reads `VKLook.current`; the shipped branch is untouched): `VKTokens`, `VKGlass` (atlas pillow
paint, smaller shadow), `VKDialRing`, `VKBoopFace`, `VKBoop`, `VKChrome` (outline tab symbols), `VKCalendar`,
`VKAppearance`, `VKHero`, `VKMacro`, `VKScene`.

App, `ios/Boop/`: `Ma/MaAtlasz.swift` (hero card and its art, slide art), `Ma/MaPage.swift`, `Ma/MaNapCarousel.swift`,
`Ma/MaScenes.swift`, `Ma/MaPaintedCard.swift`, `AHeted/AHetedEntry.swift`, `AHeted/AHetedParts.swift`,
`Szakertok/SzakertokMaCard.swift`, `Szakertok/SzakertokExperts.swift` (line icon per expert), `BoopApp.swift`
(launch arguments, the handle), `Shell/VilagosShell.swift` (tab symbols, tint), `Shell/LookSwitcher.swift` (DEBUG),
`ReviewSwitch.swift` (`-previewMaState`), `Naplo/NaploFourScene.swift` (one token: ink on a white pill).

Tests: `BoopKit/Tests/BoopDesignTests/ATLookTests.swift` (look parsing, canonical palette, contrast floor).

### Assets reused

The 44 graphite textures and the paper texture in `BoopDesign/Resources/Atlasz/` (optimized from the earlier
creative-lab run), the existing SF Symbols, the shipped preview data. Nothing new was generated or downloaded.

### Gates

Run on 2026-12-12, iPhone 17 Pro simulator, iOS 27.2.

- **App build:** `xcodebuild build` — succeeded, installed and walked through.
- **BoopKit, `BoopDesignTests`:** 117 tests in 10 suites passed, including the new `ATLookTests`. Its contrast test
  first failed on the Atlas meta ink over the mineral canvas (4.4 : 1); the ink was darkened (`#5F6C73`, 4.9 : 1).
- **BoopKit, `BoopCoreTests`:** 2083 tests; this branch does not touch `BoopCore`. One timing test fails under
  full-suite load (`LearningPauseTests.storeStopsReadingPausedWhenTheTimedPauseEnds`, a 0.3 s window) and passes on
  its own (4/4); two others failed once and passed on the rerun. Known flakes: `mezo-r36n9.217`, `mezo-izh93`.
- **Boop app tests:** `xcodebuild test -scheme Boop` — 1094 tests in 135 suites passed.
- **`node scripts/lint-docs.mjs`:** 0 errors; `docs/features/boop-ios.md` is reported stale because `ios/` changed on
  this branch. Left as it is on purpose: the feature doc describes `main`, and this spike is not merged. It is
  updated when the look is approved and built for real.
- **Not run:** backend tests (no backend change), `gen-codemap` (no merge), phone install (not part of this
  milestone).

### Extension points for the Frontier roadmap (nothing of it is built)

| Roadmap system | Where it would connect | Why this is enough for now |
|---|---|---|
| Boop Visual Intelligence (visual answers in chat) | `ATSurfaceKind` + `.atCard`, `ATDialFace`, `ATChip`, `ATCapsuleLabel` are look-level parts with no Ma dependency; a chat renderer can compose them from validated data | no schema, renderer or tool-call contract was added |
| Living Atlas Engine (data-driven artwork) | `ATRidgeArt(horizon:seed:)`, `ATFlowLines(centre:spread:rise:)`, `ATDiscArt` and `ATBoopMark(state:)` take plain parameters; `atLivelyMotion` is the one motion gate | today the parameters are constants; a scene-state mapper can feed them later without touching the views |
| Health Constellation, Daily/Weekly Stories, Context Engine, Health Twin, Family Layer | separate screens/services; the Ma section list (`maSections`) and the shell routes are unchanged, so a new section or route is additive | no navigation, storage or permission change was made for them |
