# ATLAS · Porcelán, 7. kör: egy karakter, egy alap, öt összehangolt szín

## Context – miért

A prototípus most öt külön színvilág: minden oldalnak saját háttere van, és egy oldalon belül is négy-öt pasztell
kártya verseng. A grafikák kis tárgyak a kártyák sarkában, nincs terük, és semmi nem köti össze az oldalakat.

Amit kértél: egyedi grafikák, köréjük épített, levegős kártyák, egy végigvonuló karakter, egy közös alapszín finom
átmenettel, és öt területszín, ami ehhez és a karakterhez is passzol.

**A válaszaid:** puha 3D ember · téged tükröz, Atlas hangja marad a gyöngy · férfi és nő is készül, a profil dönt ·
előbb hármat mutatok, és te választasz.

## A színrend (az én döntésem)

1. **Egy alap mind az öt oldalon:** melegebb fehér, bal felül nagyon halvány kékkel, jobb alul halvány barackkal.
   Sötétben ugyanez egyetlen mély kékes tintaszínnel. Ez egyezik a közös „tetszik” listáddal (kék alap, melegebb fehér).
2. **Öt területszín, azonos világossággal és telítettséggel:** Ma türkiz · Étel méz · Napló kék · Edzés korall ·
   Test levendula. Csak az árnyalat más, ezért egyik sem kiabál túl egy másikat.
3. **Arány kb. 60–30–10:** alap, fehér kártyák, szín. Egy oldalon csak a vezető kártya kap színes hátteret, az oldal
   saját színében. A többi kártya fehér, szín csak a gyűrűben, sávban és ikonban van.
4. **Más terület adata a saját színét viszi**, de csak a jelölésén (például Regeneráció türkiz, Terhelés korall). A
   fehérje, szénhidrát és zsír is az ötből kap színt, a rózsaszín kiesik. A zöld és a piros csak apró jó/rossz jelzés.
5. **A karakter ruhája** tört fehér és mély palakék: az alap sötét párja, ezért mind az öt szín mellett semleges. A
   meleget a bőr és a haj adja. Minden képen ugyanaz a ruha.

## A karakter és a jelenetkártya

Felnőtt, természetes alkatú ember nyugodt arccal, matt, porcelánszerű 3D-ben, nem rajzfilmesen. Kilenc jelenet,
mindegyik férfi és női változatban:

| Oldal | Jelenet | Hol |
|---|---|---|
| Ma | reggel nyújtózik · este pihen | a közös Ma / Tegnap kártya két fele |
| Étel | tállal a kezében | a nagy kalóriakártya |
| Napló | ülve ír | az írós kártya a check-inek alatt |
| Edzés | súlyzós edzés · röplabda · futás · pihenőnap | a napi lapozható kártyák |
| Test | nyugodtan áll, órával | nagy alak jobb oldalt, mellette balra a mérések egymás alatt, mint az első mintádon |

**A kártya a kép köré épül:** a figura a kártya jobb 40–45 százalékát kapja, kicsit kilóg a felső szélén, mögötte az
oldal színének lágy átmenete van. A szöveg és a gomb bal oldalt marad, szöveg soha nem kerül a képre. Képernyőnként
egy ilyen jelenet van, a Ma / Tegnap kártya az egyetlen páros. A tárgyak (súly, tál, cipő) kis kísérők maradnak.
Ha a profilban nincs nem megadva, a mostani tárgy látszik. Minden adat, gomb és funkció a helyén marad.

## Lépések

1. **Színrend** a közös készletben, mind az öt oldalon és az aloldalakon, világosban és sötétben.
2. **Három karakterjelölt**, mindegyik férfi–nő párban (6 kép), valódi kártyán a szimulátorban és egy összesítő képen.
   **➜ Itt megállok, te választasz.** Ez az egyetlen megállás.
3. **A kilenc jelenet** a választott párral. Mindig a kiválasztott kép a minta, hogy az arc és a ruha ugyanaz maradjon.
   Kivágás átlátszó háttérre helyben, ingyen.
4. **Jelenetkártyák** az öt oldalon, a töltő- és üres állapotokkal együtt.
5. **Ellenőrzés, mentés** a kísérleti ágra, megnyitás a szimulátorban, jelentés.

## Költség

A 2 dolláros keretből 0,27 ment el. Egy kép kb. 0,05 dollár: 6 jelölt + 18 jelenet + legfeljebb 8 javítás ≈ 1,55
dollár, összesen kb. **1,82 dollár**. A program a 2 dollárt nem engedi átlépni. Ha elfogy, a jobb képeket tartom meg,
és szólok, mi maradt ki.

## Amire most adsz engedélyt

- Legfeljebb 1,73 dollár további képkészítés a meglévő keretből, a fal.ai szolgáltatónál. A leírásokban nincs neved,
  személyes vagy egészségadatod, és a mintaképeidet sem töltöm fel, csak a most készült karakterképeket.
- Mentés és feltöltés kizárólag a kísérleti ágra (`spike/atlas-porcelan`).
- **Nincs benne:** fő ágba olvasztás, éles kiadás, telefonra telepítés, szervermódosítás, régi képek törlése.

## Technikai rész

- **Színek:** `ios/BoopKit/Sources/BoopDesign/Porcelan/PCTokens.swift`. Az öt `PCSkin` közös `ground`, `washA/B`,
  `tile`, `well` értéket kap, csak a `hue` eltérő; a `PCHue` készlet az öt árnyalatra szűkül (OKLCH-ban azonos L és C),
  a régi nevek (`recovery`, `sleep`, `protein`, …) ezekre mutatnak, így a hívások maradnak. `PCGround` és
  `PCHeaderShelf` (`PCSurfaces.swift`, `PCChrome.swift`) követi. A nem vezető `PCTile(tint:)` / `PCWell(tint:)` hívások
  fehérre váltanak (`PMaParts`, `PMaWeekCards`, `PTestPage`, `PEtelPage`, `PNaploParts` stb.).
- **Új elem:** `PCSceneCard` és `PCFigure` a `Porcelan/` készletben, a `PCRaised` és a `PCObject.exists` mintájára.
  Nagy betűnél a figura a szöveg fölé kerül vagy eltűnik. A nemet a `TestadatokStore.profile?.sex` adja, ahogy most a
  `PTestPage.figureName`.
- **Helyek:** `PMaAtlasCard.half`, `PEtelPage.energy`, `PNaploJournalWell`, `PEdzesDayPlate`, `PTestPage.hero`.
- **Képek:** meglévő `assets/scripts/fal.mjs` (keret, napló) és `lift.swift`. Új kötegek: `s6` (jelöltek, FLUX.3
  képkészítő), `s7` (jelenetek, `blackforestlabs/flux-3/edit-image`, 1K, 0,048 USD, a jelölt képe mint referencia).
  Előbb mindig `plan`, aztán `run`. Kimenet: `ios/Boop/Assets.xcassets/Porcelan/pc-fig-<jelenet>-<m|f>`, ~900 px.
- **A sima csúszás szabályai maradnak** (`05-szoveg-dieta.md` §Smooth sliding): nincs oldalszintű animáció, nincs
  alakzatba töltött színátmenet méretváltáskor.
- **Leírás:** `docs/superpowers/research/atlas-porcelan/06-karakter-es-szinek.md`, az állapot a `mezo-r36n9.438` jegyben.

## Kész, ha…

- [ ] Mind az öt oldal ugyanazt az alapot viseli, és egy oldalon csak a vezető kártya színes (képek, világos + sötét).
- [ ] Szövegek kontrasztja legalább 4,5 : 1 minden területszínen, mindkét módban (számolt táblázat).
- [ ] A választott karakter arca és ruhája mind a 9 jeleneten azonosnak látszik, férfi és női változatban is.
- [ ] Nincs hibás kéz, levágott végtag, vágási szegély vagy szöveg a képeken (átnézés nagyítva, mindkét módban).
- [ ] Szöveg és gomb sehol nem ér a figurára; a legnagyobb betűvel és a kisebb iPhone-on is olvasható.
- [ ] Minden korábbi adat, gomb, aloldal és felolvasott címke megvan; a figura a felolvasónak rejtett.
- [ ] Napváltás és oldalváltás nem lassabb, mint most (`-pcSlide YES`, többnyire 34–42 képkocka a 42-ből).
- [ ] Az app tesztjei átmennek (`xcodebuild test`, most 1094), `gen-codemap` és `lint-docs` 0 hiba.
- [ ] Élő végigkattintás mind az öt oldalon, a költségnapló 2 dollár alatt, minden feltöltve a kísérleti ágra.


---

# Result (2026-12-17, for the next agent)

**Owner's pick:** candidate 2 („2-es").

## Tokens
One ground for all pages (`PCSkin.page`), only `hue` differs. Five hues with the same OKLCH lightness and chroma
(0.70 / 0.115; honey 0.76), all other names (`protein`, `sleep`, `coral` …) point at them:

| Area | Strong light / dark | Text light / dark | Tint light / dark |
|---|---|---|---|
| Ma, Regeneráció — teal | 27B5A9 / 5BCDC1 | 015D56 / 9CE0D8 | D8F4F0 / 13363E |
| Étel, szénhidrát — honey | DDA741 / DBB066 | 694900 / E9CD9D | F9EBD4 / 3B2E18 |
| Napló, zsír — blue | 64A3E3 / 83BDF8 | 205282 / AFD5FE | E0EFFE / 203244 |
| Edzés, Terhelés, fehérje — rose | DB8469 / F2A086 | 7B3B27 / FBC2B0 | FFE7E0 / 422921 |
| Test, Alvás — violet | A98DDB / C2A8F1 | 58427C / D8C7F9 | F0E9FF / 332C42 |

Computed contrast on the tints, light and dark: ink ≥ 11.3, secondary ink ≥ 6.0 (4.9 where the card's glow begins), hue text ≥ 6.7.

## Rules
- A tint counts only with `lead: true` (`PCTile`, `PCWell`) or on a `PCSceneCard`: one coloured card per page, its own hue.
- `PCSceneCard` (`PCScene.swift`): words left, figure right, the numbers on a white panel in front (`foot`). The figure
  leaves at accessibility text sizes and while he writes on Napló (`figureShown`). It is hidden from VoiceOver.
- Whole-body scenes stand on the card's floor; the others are cut only by the panel or the card's lower edge.
- The sports without a picture (not volleyball, run, hike) keep the stopwatch object.

## Deviations from the plan
- Étel's scene is the approved candidate picture itself, so 16 new scenes were enough instead of 18.
- The two halves' sheets on Ma carry the figure as well.
- The sport card wears Edzés's rose (it was blue), so the page has one colour; sport stays blue in the week's dots.
- Test: the readings stand in one column instead of two.
