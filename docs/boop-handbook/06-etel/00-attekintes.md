---
cim: Étel
szint: Fő szekció
terulet: Étel
allapot: Tervezve
hol: [iPhone app, Háttérrendszer, AI]
szulo:
szakasz: [S3, B2, B4, B6]
osszefoglalo: Egy teljes étkezés-app a Boopon belül — fotóból, szóból vagy vonalkódból rögzített étkezések, pontozás a súlycélhoz mérve, receptek, kamra és heti kép.
---

## Mit csinál
Az Étel szoba a Boop „teljes konyhája”. Nem egy lecsupaszított oldal, hanem egy egész étkezés-app a Boopon
belül (a tulajdonos döntése, 2026-11-11: „teljes étel-app és teljes edzés-app”). Négy belső füle lesz:

- **Ma** — a mai étkezések, a napi keret (mennyi fér még bele), a víz és a kiegészítők.
- **Receptek** — a saját receptek, a receptműhely (AI-val együtt összerakott receptek), recept behúzása egy weboldalról.
- **Kamra** — az alapanyagok és termékek, behúzás termékoldalról, címkefotóról vagy vonalkódról.
- **Hét** — a hét napjai a célokhoz mérve, felül a heti menü és a bevásárlólista kártyája (menüoldal, listaoldal, korábbi listák, szokásos tételek; 2026-11-28 óta itt él, döntés #133).

Étkezést rögzíteni a szobából és a globális **„+”** gombról is lehet: fotóval, szabad szöveggel (szóval is),
vonalkóddal, receptből, alapanyagból vagy a „szokásosak” közül. Boop egy vázlatot készít, amit jóváhagysz —
jóváhagyás nélkül semmi nem kerül be.

## Hogyan néz ki (2026-12-02 óta)
Az Étel szoba minden oldala saját, színes arcot kapott (a tulajdonos 2026-11-29-i kérésére: az oldalak „nagyon sötétek és
élettelenek és színtelenek” voltak). Az ég zöld marad, de a kártyák az étkezés színét viselik: a reggeli mézszínű, a
tízórai őszibarack, az ebéd zöld, az uzsonna korall, a vacsora rózsaszín, az italok mentazöldek; a már kihagyott vagy
még előtted álló étkezés halkabb, de szintén színes. A makrók mindenhol ugyanazt a színt viselik, és mindig ott áll mellettük
a nevük: a kalória zöld, a fehérje korall, a szénhidrát méz, a zsír menta. Ahol nincs fotó, rajzolt étel látszik, színes
alapon. Az apró szövegek világosabbak, hogy jól olvashatók legyenek. Ez az egyetlen szoba, ahol a színek a kártyákra is
kerülnek; a többi szoba változatlan. Semmi nem lett több vagy kevesebb: ugyanazok a gombok, mezők és sorrend maradtak.
Pontos leírás oldalanként: [Ma](01-etel-szoba-ma.md), [Receptek](05-receptek.md), [Kamra](06-kamra.md),
[Hét](04-napi-keret.md).

## Hogyan működik
A Boop nem talál ki új étkezés-motort: a webes Mezo app **meglévő, kipróbált háttérrendszerére** épül
(étkezés-mentés, AI-vázlat, pontozás, receptek, kamra, behúzások). Ezek ma is élesben futnak a webes appnak.
A Boop ezekre rajzol natív iPhone-felületet, és néhány dolgot, ami ma csak a webes felület logikájában él
(napi étkezési terv, „szokásosak” rangsor, vércukor-sáv), átköltöztet a háttérrendszerbe.

**Ma a Boopban (B2 után):** a Ma oldalon a „Fuel” gömbre koppintva megnyílik egy egyszerű szoba: a mai elfogyasztott
kalória a célhoz képest, a napi útvonal étkezés-állomásai. A „+” lapon már ott az „Étkezés” csempe (Fotó · Szöveg ·
Vonalkód · Recept), de még „hamarosan” választ ad — a valódi rögzítés a B4 szakaszban jön.

## Miért így
- Egy appot akarunk, nem öt külön appot: az Étel szoba ugyanazt a szobavázat követi, mint a többi (ítélet → szint →
  a napok mögötte → teendők), csak belső fülei vannak.
- A háttérrendszer a „agy”: a számokat soha nem az AI adja (az AI csak szöveget ír), így a Boop ugyanazokat a
  számokat mutatja, mint bármelyik másik felület. (Spec §4 újrahasznosítási térkép.)
- A tulajdonos jellemzően fotóval és szöveggel rögzít, ezért ez a fő út.

## Beállítások
Az egyes funkcióoldalak tartalmazzák (rögzítés, pontozás, keret, kamra, receptek).

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `meal`, `meal_item` | Az étkezések és tételeik (befagyasztott tápérték-pillanatképpel) |
| `water_log` | Vízfogyasztás bejegyzései |
| `recipe`, `recipe_ingredient` | Receptek és hozzávalóik |
| `pantry_catalog`, `pantry_item` | Közös termékkatalógus és a saját kamra |
| `diet_settings`, `fuel_settings` | Étrendi beállítások (makróarány, fehérje, víz, rost; étkezésszám, koffein) |
| `protocol`, `protocol_item`, `supplement_intake` | Táplálékkiegészítő-stack és bevételek |

## Mi jön még
- **B4 Étel**: a teljes szoba a négy füllel, minden „megtartott” funkció natívan, plusz az újak: vonalkód, allergének,
  szerveroldali napi keret és „következő étkezés” tipp, recept behúzása weboldalról.
- **B6 A Terv**: étrendi terv („csak ezek a receptek N hétig”) és bevásárlólista.
- **B7**: élő javaslatok („egyél ma +300 kalóriát”) a napi keret alapján.

## Mi marad ki
Gyógyszer-ciklus, kamra árak és készlet, étkezési idősáv-sablon szerkesztő, „Hogy tanultam?” oldal — lásd
[Ami kimarad az Étel szobából](10-ami-kimarad.md).
