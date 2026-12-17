# Atlas · Zúzmara — 2. kör: „Belső időjárás”

> **Jóváhagyás:** a tulajdonos 2026-12-13-án hagyta jóvá: a történetre „Időjárás, figurák is”, a tervre a jóváhagyó gombbal.
> **Tervezési rekord:** [`2026-12-13-atlas-zuzmara-idojaras-design.md`](../../specs/2026-12-13-atlas-zuzmara-idojaras-design.md).
> **Hol él:** a `spike/atlas-zuzmara` ágon, a `-look zuzmara` kapcsoló mögött. Kapcsoló nélkül az app változatlan.

> **3. kör (2026-12-17):** a Ma és a Test nagy képén az időjárás a fényalakban él tovább ([`09-fenyalak.md`](09-fenyalak.md));
> a táj az Étel, Napló és Edzés oldalon, a bejelentkezésnél és a bevezetőben maradt.

## A történet

A téli ablakok időjárását a saját bejelentkezéseid adják.

- **Mind az öt fő oldal ablaka** a kiválasztott nap bejelentkezéseinek összképét mutatja. A nap válaszai időrendben adódnak össze, a későbbi válasz felülírja a korábbit. Ha aznap nincs bejelentkezés, nyugodt az ég.
- **Bejelentkezés közben** a táj élőben változik a tárcsával.
- **Az eredménylapon** Atlas időjárás-jelentést mond.
- **A heti előrejelzés** a naptár terheléséből jön.

Az időjárás a saját válaszaidnak és a meglévő terhelés-ítéletnek a képe, nem új mérőszám.

| Kérdés | A táj |
|---|---|
| Energia | a nap magassága és fénye (sötétben a hold) |
| Hangulat | felhőzet és havazás (rossz hangulat: borult ég, hó; jó: tiszta ég) |
| Feszültség | szél: hófúvás, hajló fenyők, a kéményfüst iránya |
| Fejtisztaság | köd |
| Fizikai fáradtság | fagycsillogás (friss), illetve nehéz pelyhek (fáradt) |
| Kipihentség | éj holddal és csillagokkal → napkelte |
| Motiváció | kivilágított ösvény a csúcsra |
| Kapcsolódás | kigyúlnak a házikó ablakai |
| A nap mérlege | alpesi izzás a csúcsokon |
| Éhség, sóvárgás, izomláz, fájdalom, emésztés | a táj nem változik, a kis figura viszi a választ |

**Az összkép szava** (Atlas jelentésében és a jelekben): Derült · Napos, szeles · Szeles · Ködös · Borult, havazik · Szürkület · Változékony. A legerősebb eltérés dönt a nyugodt égtől, a szabály a `ZMDayWeather` leírásában áll, egységtesztekkel.

**A terhelés mint időjárás:** laza = derült, rendben = fátyolfelhő, szoros = szél, túl sok = hófúvás.

## A referencia új elemei

| Elem | Hol | Adat | Ha nincs adat |
|---|---|---|---|
| Hegygerinc gyűrűvel | Ma · „A nap íve” | Atlas várható energiagörbéje, a „most” jele, a mai bejelentkezések, a legutóbbi energia-válasz | nincs csempe |
| Időjárás-ikonsor, pala csempe | Ma · „A heted előrejelzése” | a heti terhelés napokra; koppintásra az Átrendezés oldala nyílik | naptár nélkül nincs csempe |
| Világító, lélegző gomb | Napló · fókuszcsempe | „Most kitöltöm”; a kész pillanatok érméjén a saját időjárás-jelük | — |
| 24 órás óralap mutatóval | Test · Alvás | a tegnap éjszaka íve, a mutató az ébredésen | a régi elrendezés |
| Vonalkódos jegyek | Étel · „Kamra és beolvasott” | a kamra polcán lévő termékek, a vonalkódosak elöl; a „Vonalkód” gomb a beolvasót nyitja | nincs sor |
| Szegmens és beágyazott 3 oszlopos kártya | Étel · makrók | Ma és Hét, fehérje, szénhidrát és zsír | heti adat nélkül nincs Hét fül |
| Kerek ablak és lista | Edzés · „Mi van a termemben” | a terem felszerelése; a terem-beállítást nyitja | csendes sor a beállításhoz |
| Nagy tájkép oldallistával és fülsávval | a bejelentkezés eredménylapja | a nap négy pillanata, a négy időjárás-adó válasz | — |
| Dobozos számok | eredménylap, esti zárás „A mai napod” | a meglévő számok | — |
| Pöttyös lépés-sáv, címkés csúszka, szegmens | bejelentkezés, bevezető | — | — |

Az ikonrács (a „+” panel) már az 1. körben elkészült.

## Bejelentkezés

- **Kérdés-képernyő:**
  - felül a téli ablak, amely a már megadott válaszokból és az aktuális tárcsaértékből áll össze; a sarkában az összkép szava;
  - pöttyös haladás-sáv;
  - fagytüske-tárcsa ugyanazzal a húzással, koppintással, rezgéssel és felolvasással;
  - a tárcsa közepén a kérdés saját figurája kicsiben, fehér-kék tónusban.
  - Minden régi vezérlő megmaradt (`paritas-bejelentkezes.md`).
- **Eredménylap:**
  - nagy ablak a hangulat-címmel (a 15 állapot változatlan) és Atlas jelentésével: „<szó> · <a meglévő miért-mondat>”;
  - az ablak oldalán a négy időjárás-adó válasz;
  - az ablak alján a négy pillanat fülsávja: egy kész pillanatra koppintva annak az időjárása jelenik meg;
  - alatta, változatlan tartalommal: Atlas szövege, a diagram- és az infó-lapozó, egy mondat hozzáírása, Kész.
  - Boop napszem-arca itt nem jelenik meg, az ablak veszi át a szerepét.
- **Esti zárás:**
  - éjszakai ablakfej;
  - négy számozott lépés: energia, a nap célja szegmenssel és Atlas saját céljaival, a nap mérlege, Mesélj;
  - Lezárom a napot;
  - lezárva csillagos éj, Atlas mondata, „A mai napod” dobozos számokkal.

## Bevezető: „Atlas megrajzolja a tájadat”

A négy lépés: Rólad, Első súly, Health, Köszönés. Az ablak lépésenként rajzolódik ki:

1. távoli gerinc;
2. közeli gerincek és fenyők;
3. éjszaka kigyúló házablakokkal; a háttér-olvasás haladásával együtt gyúlnak;
4. napkelte, alpesi izzás és Atlas köszönése („Szia, Atlas vagyok”).

A vezetett beállítás és a Rutin-varázsló a régi kinézetben maradt (`paritas-bevezeto.md`).

## Bekötés

A Zúzmara-képernyők a régi képernyők ajtajánál kapcsolódnak be, ugyanazokkal a folyamat-modellekkel: `CheckinFlow`, `EsteFlow`, `QuestionFlow`, `OnboardingModel`, `ConnectFlow`.

- **Kapcsoló-sorok:** `CheckinView`, `EsteView`, `OnboardingFlow`, `ConnectFlow`.
- **Másolt kód:**
  - A tárcsa húzás-logikája a `CheckinDial` azonos másolata.
  - A hangfelvétel és az átirat kezelése az eredménylapon és az esti zárásban a régiből másolt.

  Ha a kísérlet megmarad, ezeket közös darabba kell kiemelni (lásd `05-onkritika.md` 3/1).

## Nincs ellenőrizve

- kézi koppintás és telefon;
- a legnagyobb betűméret a bejelentkezésen és a bevezetőn;
- a „kevesebb mozgás” beállítás élőben;
- a Health engedély, a háttér-olvasás és az elutasítás állapota a bevezetőben.

A kód mindegyiket kezeli; a képek a `kepek/` mappában vannak.
