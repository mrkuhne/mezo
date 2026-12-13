> Tervezési rekord (mezo-r36n9.439, spike/atlas-zuzmara). A tulajdonos jóváhagyta 2026-12-13-án: a történetre „Időjárás, figurák is”, a tervre a jóváhagyó gombbal. Kísérleti ág, nem kerül a mainbe.

# Atlas · Zúzmara — 2. kör: „Belső időjárás”

## Context

A tulajdonos jóváhagyta a Zúzmara irányt („nagyon tetszik ez az irány”). Most ezt kéri:

- kapjanak helyet a referenciakép eddig hiányzó elemei, akár meglévő elemek átrajzolásával;
- kerüljön bele egy kis magával ragadó történet;
- nézzük meg a bejelentkezést vagy a bevezető néhány lépését.

**A döntése (2026-12-13):** „Időjárás, figurák is”. A történet: **a téli ablakok időjárását a saját válaszaid adják.**

- Bejelentkezéskor a táj élőben változik.
- A kedvenc kérdésfigurák (2026-12-10-i döntés) kicsiben, fehér-kékre átrajzolva a tárcsa közepén maradnak.
- A végén Atlas „időjárás-jelentést” mond.
- A heted előrejelzése a naptárad terheléséből jön.

**Keretek:**

- Továbbra is a `spike/atlas-zuzmara` ágon dolgozunk, a `-look zuzmara` kapcsoló mögött. Kapcsoló nélkül az app változatlan.
- Nincs beolvasztás a mainbe, nincs kiadás, nincs szerveroldali változás, nincs költés: a képek rajzoltak, a kiadás 0 USD.
- Csak létező adatot mutatunk. Az időjárás a saját válaszaidnak és a meglévő terhelés-előrejelzésnek a képe, nem új mérőszám.

**Heti keret:** most 78%. A 90%-os féknél megállok, elmentem az állapotot, és szólok. A keret dec. 16-án indul újra; a folytatáshoz elég egy „folytasd”. A szeletek érték szerint jönnek, így ha megállunk, a legfontosabb már kész.

## Megközelítés (saját döntés)

**A választott út:** a Zúzmara-képernyők a mostani képernyők „ajtajánál” kapcsolódnak be, kapcsoló mögött, ugyanazokkal a folyamat-modellekkel (`CheckinFlow`, `QuestionFlow`, `EsteFlow`, `OnboardingModel`). Így nincs másolt működés, és a 3/1-es önkritikai pont nem nő.

**Elvetett utak:**

- **Külön, csak bemutató-képernyők:** valódi koppintással nem érhetők el, és megkettőzik a működést.
- **A régi képernyők helyben átfestése:** a kapcsoló nélküli appot is megváltoztatná.

## A terv szeletei (sorrendben; mindegyik működő, a kísérleti ágra beolvasztható darab)

### 1. Időjárás-motor a kitben és élő ablakok (alap, minden más erre épül)

**Új kit-elemek:**

- **`ZMWeather`** (érték), mezői, mind 0–1 közötti értékek:
  - `sun`: nap magasság és fény;
  - `clouds`: felhő és havazás;
  - `wind`: szél, hajló fák, hófúvás;
  - `fog`: köd;
  - opcionálisak: `dawn` (éj, hold és csillagok → napkelte), `trail` (kivilágított ösvény a csúcsra), `lights` (kivilágított házablakok), `glow` (alpesi izzás a csúcsokon), `sparkle` (fagycsillogás, illetve nehéz pelyhek).
  - `ZMWeather.calm` az alapállapot.
- **Rétegek:** a `ZMDrawnScene` / `ZMWindowArt` kap egy `weather:` paramétert; az új rétegek `Canvas`-szal és `TimelineView`-val rajzolnak.
  - A részecskék száma felülről korlátos, és a réteg megáll, ha nem látszik.
  - „Kevesebb mozgás” beállításnál az állapot állóképként jelenik meg.
  - Az értékek közötti átmenet rugós animáció.
- **`ZMWeatherGlyph`:** derült, fátyolfelhő, szél, hófúvás, köd, havazás, csillagos éj. A kit 24 pontos rácsán, a kit vonalvastagságával.

**Tiszta függvények az appban (`ios/Boop/Zuzmara/Weather/`), egységtesztekkel:**

- a válaszokból `ZMWeather`;
- az összkép „időjárásszava”: Derült · Napos, szeles · Szeles · Ködös · Borult, havazik · Szürkület · Változékony;
- a terhelés ítéletéből ikon: laza = derült, rendben = fátyolfelhő, szoros = szél, túl sok = hófúvás.

**Élő ablakok:** mind az öt fő oldal ablaka a kiválasztott nap utolsó bejelentkezésének időjárását mutatja. Ha aznap még nincs bejelentkezés, nyugodt az ég.

**A kérdések és az időjárás párjai (saját döntés):**

| Kérdés | Mit csinál a táj |
|---|---|
| Energia | a nap magassága és fénye (alacsony: a gerinc mögött, tompa; magas: fényes, udvarral) |
| Hangulat | felhőzet (rossz: borult ég és havazás; jó: tiszta kék) |
| Feszültség | szél (nyugodt: egyenes kéményfüst; feszült: hófúvás, hajló fenyők) |
| Fejtisztaság | köd (köd → éles látás) |
| Fizikai fáradtság | fagycsillogás a friss levegőben, illetve nehéz, lassú pelyhek |
| Kipihentség | éjszaka holddal és csillagokkal → napkelte |
| Motiváció | kivilágított ösvény fut fel a csúcsra |
| Kapcsolódás | kigyúlnak a ház ablakai |
| A nap mérlege | alpesi izzás a csúcsokon |
| Éhség, sóvárgás, izomláz, fájdalom, emésztés | a táj nem változik, a kis figura viszi a választ |

### 2. A bejelentkezés kérdés-képernyője és eredménylapja

**Kérdés-képernyő** (`ZMCheckinQuestionScreen`, ugyanazokkal a bemenetekkel, mint a `CheckinQuestionScreen`):

- Felül nagy téli ablak. A tárcsa mozgatására élőben változik, és viszi a már megadott válaszok időjárását is: a végére „összeáll az időjárásod”.
- Haladás-pöttyök (a referencia pöttyös lépés-sávja).
- Alatta a címke, a kérdés, és a fagytüske-tárcsa (ugyanaz a húzás és koppintás, mint most).
- A tárcsa közepén a kérdés saját figurája kicsiben, fehér-kékre színezve. Ahol a színezés rosszul olvas, ott a figura saját színeit tompítjuk.
- Megmarad: a két végpont felirata, a fájdalom Nem/Igen kérdése a tájakkal és az erősséggel, a sóvárgás fajtái, Kihagyom, Tovább, vissza (gomb és húzás a bal szélről), bezárás, „Most csak ennyi”, a felülírás-figyelmeztetés, a pótlás felirata, a mentési hiba.

**Eredménylap** (`ZMCheckinDone`, a referencia nagy tájképes csempéje):

- Nagy ablak az összeállt időjárással. Rajta a meglévő hangulat-cím (a 15 állapot változatlan) és Atlas időjárás-jelentése, például „Szeles délután · 8-as feszültség, magasabb a heti 5-ös átlagodnál.”
- Az ablak oldalán az időjárást adó négy válasz pipával.
- Az ablak alján a négy pillanat fülsávja (Reggel, Délben, Délután, Este). Egy kész pillanatra koppintva az ablak annak az időjárását mutatja.
- Alatta, mind megtartva, Zúzmara-bőrben:
  - Atlas rövid szövege, amikor megérkezik;
  - a diagram-lapozó (két színben);
  - az infó-lapozó, ahol az „Amit most kiszámoltunk” dobozos számokkal jelenik meg (a referencia dobozos listája);
  - „Mondj hozzá egy mondatot” (hang vagy írás) és Kész.
- Boop napszem-arca ebben a kinézetben nem jelenik meg, az arc szerepét az ablak veszi át (saját döntés).

**Bekötés:** a `CheckinView` (és a kérdés-képernyőn keresztül az esti zárás kérdései) a kapcsoló szerint választ.

### 3. Esti zárás Zúzmarában

- **Éjszakai ablakfej:** „ESTI ZÁRÁS · EGY PERC”, „Zárjuk le a napot”. A nap mérlegére alpesi izzás jön, a kapcsolódásra kigyúlnak az ablakok.
- **A négy számozott lépés tejcsempéken:**
  - energia tíz fokozatú fagysávon;
  - a nap célja Sikerült / Részben / Nem szegmenssel (a referencia szegmens-gombja), alatta Atlas saját céljai;
  - a nap mérlege;
  - Mesélj (hang vagy írás);
  - végül a Lezárom a napot gomb.
- **Lezárt állapot:** csillagos éj a nap összképével, „LEZÁRVA · 21:33”, „Jó éjszakát”, Atlas mondata, „A MAI NAPOD”, a lefekvés sora, Kész és Módosítom.
- Megmarad a „nincs net” és az „Újra” sor is.

### 4. A referencia elemei az oldalakon

| Elem | Oldal | Valós adat |
|---|---|---|
| Hegygerinc-profil gyűrűvel (`ZMRidge`) | Ma · „A nap íve” | Atlas várható energiagörbéje (`brief.energy.hourly`) gerincként; a „most” jele; a mai bejelentkezések pontjai; a gyűrűben a legutóbbi energia-válasz (pl. 7/10 · 14:02) |
| Időjárás-ikonrács, pala csempe | Ma · „A heted előrejelzése” | a heti terhelés napokra (`GET /api/capacity/week`), ikon és ítéletszó; naptár nélkül a csempe nem jelenik meg |
| Világító, lélegző gomb (`ZMLantern`) | Napló fókuszcsempe | „Most kitöltöm” lámpás-gombként (ez a hiányzó 20-as mozgás); alul a négy pillanat, a kész pillanatok a saját időjárás-ikonjukkal; a 0/4, a Pótlom és a többi szöveg marad |
| Mutatós 24 órás óralap (`ZMClockFace`) | Test · Alvás fókuszcsempe | a tegnap éjszaka íve (lefekvés → ébredés), a mutató az ébredésen; a számok, az ítélet, a 14 éjszaka sávjai, a Részletek és a Rögzítés marad |
| Vonalkódos jegyek (`ZMBarcodeTicket`) | Étel · „Kamra és beolvasott” | a kamra és a beolvasott termékek; lapozó, alatta pöttyök, nem kártyában; vonalkód gyorsgomb a meglévő beolvasóhoz. A vonalkód rajza díszítés, a felolvasó nem olvassa fel |
| Szegmens-fülek és beágyazott 3 oszlopos kártya (`ZMSegment`) | Étel · makró-csempe | Ma és Hét; fehérje, szénhidrát és zsír a kerettel. A Hét fül csak akkor jelenik meg, ha van heti makró-adat |
| Kerek ablak és lista (`ZMRoundWindow`) | Edzés · „Mi van a termemben” | kerek ablakban a terem rajza, alatta a felszerelés sorai rajzolt ikonokkal; a meglévő terem-beállítás nyílik |

### 5. A bevezető négy lépése: „Atlas megrajzolja a tájadat”

A lépések: Rólad, Első súly, Health-kapcsolás, Köszönés. A felső ablak lépésenként rajzolódik ki:

1. ég és távoli gerinc;
2. közeli gerincek és fenyők;
3. a ház kigyúló ablakai és csillagok, ahogy „felgyúlnak az adataid”;
4. napkelte és Atlas köszönése.

**Elemek:** lépés-pöttyök. A nem szegmensben. A magasság címkés csúszkán (a referencia csúszkája). A súly fagy-vonalzón (a mostani vonalzó működésével). A Health-lépésen sorok mutatják, mit olvas az app, a valódi engedélyt továbbra is a rendszer ablaka kéri.

**Ami régi kinézetben marad:** a vezetett beállítás és a Rutin-varázsló (20 lépés). Ezt a jelentésben megnevezem.

### 6. Ellenőrzés, anyagok, tracker

- Képek, új áttekintő tábla, a bejelentkezés bemutató-videója.
- A dokumentumok frissítése. A tervezési rekord: `docs/superpowers/specs/2026-12-13-atlas-zuzmara-idojaras-design.md`, és két új paritáslista (bejelentkezés, bevezető).
- Az önkritika frissített pontszámmal.
- Tracker és a Notion jegysor egyszer, a végén.

## Munkamegosztás (saját döntés, a heti keret miatt)

- **1. szelet:** egy segéd a legerősebb modellen (ez a legtöbb rajzolói munka), külön munkafán.
- **Utána párhuzamosan három segéd az olcsóbb modellen, mindegyik külön munkafán:**
  - 2. és 3. szelet (közös kérdés-képernyő);
  - 4. szelet;
  - 5. szelet.
- Én egyenként olvasztom be őket a kísérleti ágba, fordítok, tesztelek, képet készítek. Formális záró kódátnézés nincs, mert kísérleti ág.

## Fontos fájlok

- **Kit:** `ios/BoopKit/Sources/BoopDesign/Zuzmara/`
  - új: `ZMWeather.swift`, `ZMWeatherGlyph.swift`, `ZMInstruments2.swift` (ridge, clock face, lantern, barcode ticket, segment, round window, slider, step dots, value box);
  - bővül: `ZMScenes.swift`, `ZMStates.swift` (`ZMWindowArt(scene:weather:)`).
- **App, új:** `ios/Boop/Zuzmara/`
  - `Weather/ZMDayWeather.swift` (tiszta leképezések és a nap időjárása a naplóból — a `RitmusEnvironment.ledger`);
  - `Checkin/ZMCheckinQuestionScreen.swift`, `ZMCheckinDone.swift`, `ZMEsteView.swift`;
  - `Onboarding/ZMOnboardingFrame.swift` és a négy lépés.
- **Kapcsoló-sorok a kísérleti ágon:** `ios/Boop/Ritmus/CheckinView.swift`, `EsteView.swift` (vagy a hívóik), `ios/Boop/Onboarding/OnboardingFlow.swift`, `ProfileStep.swift`, `WeightStep.swift`, `ios/Boop/Connect/ConnectFlow.swift`.
  - A minta: `ZMLook.isOn ? ZM…(ugyanazok a bemenetek) : régi`, ahogy a `KajaRoot` / `SulyRoom` horgoknál.
- **Újrahasznosított darabok:**
  - `CheckinFigure` (`hue:` paraméterrel színezve);
  - `CheckinDial` húzás- és koppintás-logikája;
  - `CheckinMood.pick` és a „miért” mondat;
  - `CheckinChartPager` és `CheckinInfoPager` adatai;
  - `EnergyCurveGeometry`;
  - a meglévő Zúzmara kit (`ZMDial`, `ZMTickRing`, `ZMWindow`, `ZMPair`, `ZMButton`, `ZMChip`).
- **Tesztek:** a tiszta időjárás-leképezésekhez a Boop app teszt-célpontjában.
- A `mezo-r36n9.439` „Owns:” listája kibővül a fenti kapcsoló-sorokkal.

## Amire most adsz engedélyt

- Commit és push a `spike/atlas-zuzmara` ágra, a segédek munkafáinak beolvasztása ide. A mainbe nem olvasztok be.
- Kapcsoló-sorok a fent felsorolt régi fájlokban, csak ezen az ágon.
- A mainre csak tracker-adat kerül: a bd-mentés és a Notion-állapot, a jegysor egyszer a végén.
- A saját „Atlas · Zúzmara” szimulátor használata. Nincs telefonos telepítés, nincs kiadás, nincs költés.

## Kész, ha…

- [ ] Kapcsoló nélkül az app változatlan: a régi bejelentkezés és bevezető nyílik (kép mutatja).
- [ ] **Bejelentkezés:** `-look zuzmara -preview shell -previewOpen checkin`.
  - [ ] A reggeli 11 kérdés végigjárható. A táj láthatóan változik az energiára, a hangulatra, a feszültségre és a fejtisztaságra.
  - [ ] Működik: vissza, Kihagyom, „Most csak ennyi”, a fájdalom Nem/Igen kérdése tájakkal, a sóvárgás fajtái, a pótlás (`-previewCatchup YES`) és a nincs net (`-previewOffline YES`).
- [ ] **Eredménylap:** `-previewOpen checkinDone` mutatja:
  - [ ] az időjárás-jelentést és a négy pillanat fülsávját;
  - [ ] a diagram- és infó-lapozót, a mondatot és a Kész gombot.
- [ ] **Esti zárás:** `-previewOpen este` és `esteDone`, nyitott és lezárt állapotban.
- [ ] **A 4. szelet hét eleme** a helyén, világosan és sötéten, valós előnézeti adattal. Az üres állapotok nem hazudnak: naptár nélkül nincs előrejelzés, heti makró nélkül nincs Hét fül.
- [ ] **Bevezető:** `-previewStep profile|weight|connect|hello` mind a négy lépést mutatja kibontakozó tájjal.
- [ ] Mind az öt fő oldal ablaka a nap utolsó bejelentkezésének időjárását mutatja, mai és múlt napon.
- [ ] **Akadálymentesség és kis kijelző:**
  - [ ] a legkisebb iPhone (SE), a legnagyobb betűméret és sötét mód megnézve;
  - [ ] a „kevesebb mozgás” beállításnál a táj áll;
  - [ ] minden új vezérlőn van felolvasó-felirat; a tárcsa továbbra is léptethető.
- [ ] **Paritás:** a régi bejelentkezés, eredménylap, esti zárás és a négy bevezető-lépés minden vezérlője és adata megvan. Tételesen: `paritas-bejelentkezes.md`, `paritas-bevezeto.md`.
- [ ] **Tesztek és ellenőrzések:**
  - [ ] Boop és BoopKit `xcodebuild test` zöld; a két ismert időzítési teszt külön futtatva;
  - [ ] új egységtesztek a leképezésekre;
  - [ ] `node scripts/lint-docs.mjs`: 0 hiba.
- [ ] **Anyagok:** képek, áttekintő tábla, bejelentkezés-videó; README, 01–05 dokumentumok és a tervezési rekord frissítve; 0 USD költés.
- [ ] **Tracker:** bd `mezo-r36n9.439` ÁLLAPOT; mentés (`check-beads-backup`); Notion jegysor szinkron. Nincs beolvasztás a mainbe, nincs kiadás.

## Nincs benne

- a szobák, aloldalak, a lejátszó és az óra;
- a vezetett beállítás és a Rutin-varázsló;
- fotók;
- szerveroldali változás;
- új mérőszám;
- telefonos telepítés.
