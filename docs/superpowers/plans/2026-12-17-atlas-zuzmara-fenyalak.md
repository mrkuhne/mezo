# Atlas · Zúzmara, 3. kör: fényalak és meleg színek

## Context (miért)

A hangulat tetszik, de két gond van:
1. **Steril.** Hideg fehér kártyák ülnek hideg fehér alapon, és a kék mellett alig van más szín.
2. **A hegyek nem illenek** egy okos egészségapphoz: ugyanaz a táj ismétlődik, és semmit nem mond rólad.

**A döntéseid (2026-12-17):**
- A test a főszereplő, **fényalakként**: kékben derengő sziluett, arc nélkül.
- Minden kék és árnyalata marad, és a kék marad a domináns.
- A fehér melegebb lesz.
- 5 pasztell jön be, **témánként egy**.
- Első körben a **Ma és a Test** kap alakot, a színek mind az öt oldalon megjelennek.

## Mit fogsz látni

### Színek (mind az öt oldal)
- **Alap és kártyák:** hófehér helyett meleg törtfehér. A sötét mód kék éjszakája marad.
- **Kék:** minden mostani árnyalat változatlan. Kék marad a gomb, a sötét kártya, a menü és a kijelölt nap.
- **Pasztellek:**

| Szín | Téma | Hol köszön vissza |
|---|---|---|
| Levendula | alvás | Ma: alvás-fény · Test: alvás-kártya · Alvás oldal |
| Barack | étel | Ma: Étel-kártya · Étel: minőség, vércukor, étkezések |
| Menta | mozgás | Ma: terhelés-fény, edzés-jel · Edzés: edzésterv, egyedi edzés és sport |
| Rózsa | hangulat, napló | Ma: Napló-kártya · Napló: könyv, események |
| Vajsárga | energia | Ma: a nap íve · Napló: energiagörbe |

- **Mérték:** egy képernyőn legfeljebb két-három pasztell felület látszik, a többi meleg fehér vagy kék. A víz, a súly és az egészségérték kék marad.
- **Jelzőszínek:** a cél felé zöld, a határ felé **piros**. A mostani figyelmeztető szín barnás-barack, az összekeveredne az étellel, ezért pirosabb lesz.

### Ma
- A nagy képen a hegyek, a fák és a faház helyén a fényalak áll (fej és felsőtest), mögötte az ég.
- Három ponton világít, és a fény ereje a meglévő pontszám: **fej = alvás, szív = regeneráció, váll és törzs = terhelés.**
- Atlas mondata és a három számlap marad, ugyanúgy koppinthatók.
- **A belső időjárás megmarad, csak az alakba költözik,** továbbra is a bejelentkezéseid válaszaiból: energia = a fény ereje, hangulat = meleg vagy hűvös derengés, feszültség = nyugodt vagy hullámzó vonalak, fejtisztaság = pára a fej körül, kipihentség = éjszakai vagy nappali ég.

### Test
- **Felül a fényalak, rajta a mért értékeid a helyükön:** pulzus és HRV a szívnél, légzés a mellkasnál, hőmérséklet a csuklónál. Legfeljebb négy szám, és csak az, amit tényleg mértél.
- Ha valami eltér a szokásostól, az a pont pirosan világít. Rákoppintva annak az értéknek a grafikonja nyílik.
- A „9/9” jelzés az alak sarkába kerül, így a külön egészségfigyelő kártya megszűnik. Az oldala ugyanúgy megnyílik.
- **Az alvás saját, levendula kártyát kap az alak alatt,** a mostani alvásórával, a 14 éjszakával, a pontszámmal és a „+” gombbal, de táj nélkül, kisebben.

### Ami most még nem változik
- Az Étel, a Napló, az Edzés, a bejelentkezés és az Első lépések képein **marad a hegy**. Ha az alak tetszik, ezek jönnek a következő körben: Étel = a nap energiája tölti az alakot, Napló = a négy bejelentkezés íve az alak körül, Edzés = a gyakorlatok számai az izmokon.
- A mostani változat megmarad, egy kapcsolóval visszahozható az összehasonlításhoz.

## Amire most adsz engedélyt
- Munka, mentés és feltöltés **csak a kísérleti ágon** (`spike/atlas-zuzmara`).
- A friss változat telepítése az „Atlas · Zúzmara” szimulátorodra, a végén egyszer.
- **Nincs benne:** éles kiadás, telefonra telepítés, szerver- vagy adatmódosítás, költség (0 USD).

## Hogyan (technikai rész)

Kit: `ios/BoopKit/Sources/BoopDesign/Zuzmara/`, app: `ios/Boop/Zuzmara/`.

1. **Színek — `ZMTokens.swift`, `ZMSurface.swift`**
   - Világos módban melegítendő: `ground1` (~F6F1EA), `ground2` (~E7E6E5), `milk` (~FFFCF7), `sunk` (~F0EBE3). A `glacier`, `slate*`, `frost`, `steel`, `ink*` nem változik. `ZMGround` felső fénye meleg.
   - Új `ZMTopic` (`sleep, food, move, mood, energy`) `wash` / `ink` / `glow` színnel, világos és sötét párral; új `ZMTileStyle.topic(ZMTopic)`. A nem használt `ZM.dusk` helyét a levendula veszi át.
   - `watch` pirosabb, világos és sötét párral.
   - `ZMLook.classic` (`-zmClassic YES`): a régi paletta és a régi nagy képek.
   - Az oldalak csempéin a stílus és az ikon színe cserélődik a fenti táblázat szerint: `ZMMaTiles`, `ZMMaHero`, `ZMEtelFactorTiles`, `ZMEtelTiles`, `ZMNaploTiles`, `ZMNaploBoard`, `ZMEdzesTiles`, `ZMTestTiles`, `ZMTestAlvasRoom`.
2. **Fényalak — új `ZMFigure.swift`**
   - A meglévő testrajzból (`NKBodyPaths.shapes/viewBox`, `NKBodyMapShapes`): az alakzatok egybeolvasztva, a fej egyetlen sima forma, belül finom szintvonalak (a `ZMEtch` mintájára), kívül derengés.
   - Bemenet: kivágás (`bust`, `full`), `lights: [(hely, erő, szín)]`, `ZMWeather?`. `ZMFigureAnchor` adja a fej, szív, mellkas, gyomor, csukló helyét a mért dobozból.
   - A sziluett egyszer rajzolódik ki és gyorsítótárazott, csak a fény lélegzik. Csökkentett mozgásnál áll. Felolvasónak rejtett.
   - Új `ZMFigureWindow`: ég a `ZMWeather.swift` színeiből, táj nélkül, a `ZMWindow` keretével.
3. **Ma — `ZMMaPage.swift` `hero(_:)`:** `ZMWindow(.ma)` helyett `ZMFigureWindow`; a fények a `dailyScores(brief)` értékei. Ha nincs pontszám, az a pont sötét. A vezérlők és a feliratok érintetlenek.
4. **Test — `ZMTestPage.swift`, új `ZMTestFigureHero.swift`:** a `TestState.hero` és `groups` értékeiből (`rhr`, `hrv`, `resp`, `temp`). A `ZMTestWatchTile` állapotai (összekapcsolás, töltés, nincs adat, tanulás) átkerülnek ide. A `ZMTestVitalsPage` kap egy kezdő értéket (`picked`). A `ZMTestSleepTile` levendula csempe lesz, ugyanazokkal a vezérlőkkel.
5. **Dokumentáció:** `docs/superpowers/research/atlas-zuzmara/09-fenyalak.md`, frissítés a `01-designrendszer.md` és `06-belso-idojaras.md` fájlban, képek a `kepek/` mappába, állapot és *Kész, ha…* lista a `mezo-r36n9.439` jegyen.

## Ellenőrzés (Kész, ha…)
- [ ] Új tesztek: minden pasztell felirat kontrasztja legalább 4,5:1 világosban és sötétben; a horgonypontok a testen belül vannak; hiányzó értéknél nincs pont és nincs szám.
- [ ] Az app és a készlet tesztjei lefutnak. A készlet már ismert, időzítésre érzékeny tesztjeit külön is futtatom, és megnevezem.
- [ ] Képek mind az öt oldalról, világosban és sötétben, a mostani változat mellett; a Ma és a Test végiggörgetve.
- [ ] A Ma és a Test kis iPhone-on, a legnagyobb betűmérettel, üres, töltő, offline és „eltér a szokásostól” állapotban, valamint múltbeli napon.
- [ ] A Ma és a Test minden mostani gombja és adata megvan; a felolvasó szövegei a helyükön.
- [ ] A görgetés sima a Ma és a Test oldalon, csökkentett mozgásnál nincs animáció.
- [ ] A kapcsoló visszahozza a mostani változatot, a Zúzmara nélküli app változatlan.
- [ ] Feltöltve a kísérleti ágra, telepítve a szimulátorodra, összehasonlító kép elküldve.

A teszteket és a próbákat külön szimulátoron futtatom, hogy a tiédet közben ne zavarjam.
