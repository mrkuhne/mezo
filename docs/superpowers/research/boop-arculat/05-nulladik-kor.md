# 5. A 0. generálási kör — stíluspróba

> 2026-12-12 · jegy: `mezo-r36n9.408` · keret: 0,50 $ · elköltve: **0,458 $** · az alkalmazás nem változott.
> A képeken látható számok és mondatok kitalált minták („például”), nem a te adataid.

## A lényeg

- **A grafit működik.** A legnagyobb kockázat az volt, hogy a generált grafit műanyagnak hat. Nem hat annak:
  valódi pornak, szemcsének, papírnak látszik — a legolcsóbb kipróbált modellen.
- **33 kép és 1 mozgásteszt készült 0,458 dollárból** (a keret 0,50 volt). A 9 dollárból kb. 8,54 maradt.
- **Egy fekete-fehér kép elég mindenre:** a papírt kódból leválasztom a képről, így ugyanaz a grafika megy
  világos és sötét háttérre és bármilyen színre — nem kell színenként új képet venni.
- **A vonalas grafikákat (pályák, szintvonalak, mérőlécek) nem érdemes venni:** szépek lettek, de kódból
  rajzolva élesebbek, mozgathatók és adatot is tudnak mutatni.
- **Boopra a nyitott grafitgyűrű a kis ponttal** a legerősebb jelölt: kicsiben is felismerhető, és a
  mozgásteszt megmutatta, hogy szépen „összeáll” a porból.

## Mennyibe került

| Tétel | Mivel | Darab | Egységár | Összeg |
|---|---|---|---|---|
| Modellpróba (ugyanaz a leírás négy modellen + egy vonalas próba) | FLUX.3 Klein, FLUX.2, FLUX 3.1 Fast, FLUX 3.1 | 5 kép | 0,009 – 0,030 $ | 0,081 $ |
| Első adag: minden grafikacsaládból egy-egy vázlat | FLUX.3 Klein | 18 kép | 0,009 $ | 0,162 $ |
| Második adag: hat Boop-kísérlet + négy javítás | FLUX.3 Klein | 10 kép | 0,009 $ | 0,090 $ |
| Mozgásteszt, 5 másodperc, kis felbontás | H3 Max Turbo | 1 videó | 0,025 $ / mp | 0,125 $ |
| **Összesen** | | **34 kérés, mind sikeres** | | **0,458 $** |

- Az árakat generálás előtt a fal.ai hivatalos árlistájából olvastam ki
  ([árlekérdezés](https://fal.ai/docs/platform-apis/v1/models/pricing),
  [FLUX.3 Klein](https://fal.ai/models/blackforestlabs/flux-3/klein/text-to-image),
  [H3 Max Turbo](https://fal.ai/models/minimax/h3-max-turbo/image-to-video)); a fenti összeg a fal.ai által
  visszaadott elszámolási egységekből számolt érték.
- **Amit nem tudtam ellenőrizni:** az AdForge-ból vett kulcs nem engedi lekérdezni az egyenleget és a
  számlázást. A tényleges levonást a fal.ai felületén tudod megnézni; 0,46 dollár körül kell lennie.
- Hibás vagy megismételt kérés nem volt. Új kredit, feltöltés, előfizetés nem történt.
- A tervezett vektoros próbát (0,08 $) kihagytam: a vonalas grafika kódból jobb (lásd lent).

## Melyik modell

![Modellpróba](creative-lab/contact-sheets/kor-0-modellproba.jpg)

Ugyanaz a leírás négy modellen. A **FLUX.3 Klein** (a legolcsóbb, 0,009 $) adta a legfinomabb port és a
legelegánsabb szóródást. A FLUX.2 szénrögöket és füstös elmosódást rajzolt (ez az a „műanyag” hatás, amitől
féltünk); a két FLUX 3.1 valósághű, de nehézkesebb kupac, szürkébb papíron. **A stílust a Kleinre zárom.**

## Az összes jelölt és a tíz kiemelt

![Mind a 33 jelölt](creative-lab/contact-sheets/kor-0-osszes.jpg)

![A tíz kiemelt](creative-lab/contact-sheets/kor-0-legjobbak.jpg)

| Ítélet | Képek | Miért |
|---|---|---|
| **Kiemelt (10)** | `force-arc-01`, `force-smear-01`, `force-burst-02` | Mozdulat nyoma: erő, sebesség, mégis fegyelmezett |
| | `bo-graphite-klein3`, `graphite-origin-02` | Finom por, sok üres papír; hősképnek és első indításhoz |
| | `stillness-wave-01`, `celebration-ring-01` | Nyugalom, illetve ünnep visszafogottan |
| | `bioform-contour-tall-01` | Álló „élő térkép”, test nélkül is testet sejtet |
| | `core-entity-ring-01`, `core-contour-02` | A két legjobb Boop-kísérlet |
| **Használható (17)** | pl. `graphite-hero-wide-01`, `stillness-rings-01`, `bioform-mesh-01`, `bioform-contour-01`, `nourish-seeds-01`, `print-brayer-01`, `ledger-plate-01`, `trace-marks-01`, `core-orbital-02`, `core-contour-dust-01` | Jók, de vagy van náluk erősebb, vagy kódból érdemes újrarajzolni |
| **Elvetve (6)** | `bo-graphite-flux2`, `nourish-branching-01`, `core-entity-01`, `core-entity-02`, `core-orbital-01`, `core-orbital-03` | Műanyag hatás · kellemetlen gyökérforma · jellegtelen koromkupac · maszatos · túl halvány · fekvő céltábla |

## iPhone-kompozíciók világos és sötét háttéren

Állóképek, nem prototípusok: a kiválasztott grafika, az iPhone saját betűjével (Avenir Next), kitalált
tartalommal. A valódi próbaváltozatok később a szimulátorban készülnek.

![Ma — B Graphite Atelier és A Carbon Ledger](creative-lab/previews/iphone-1-ma.jpg)

![Edzés — C Kinetic Line](creative-lab/previews/iphone-2-edzes.jpg)

![Test — D Bioform Atlas, és pihenőnap](creative-lab/previews/iphone-3-test-regeneracio.jpg)

![Boop és az edzés vége](creative-lab/previews/iphone-4-boop-unnep.jpg)

![Első indítás és Napló — E Daily Print](creative-lab/previews/iphone-5-onboarding-naplo.jpg)

Amit a kompozíciók megmutattak:

- **Nem puritán.** Egy grafika, egy nagy szám vagy cím, egy színes hangsúly képernyőnként — ez vezeti a
  szemet, és nem üres. A kártyák hiánya itt nem zavar, mert a grafika és a vonalak tagolnak.
- **A grafika szegély nélkül ül a háttérben**, nincs látható téglalap, nincs eltérő fehér.
- **Sötétben a grafit krétává válik.** Működik, de más hangulat: éjszakai, csillagporos. Erről később
  döntened kell (maradjon így, vagy sötétben halványabb legyen).
- **C a legütősebb, D a legegyedibb, B a legnyugodtabb.** Az A mérőlapja rendben van, de ott a grafika
  mellékszereplő; az E festékfoltja a fejlécben működik, hősképnek kevés.
- Az első indítás képernyőjén a szöveg rálóg a porra — ott a grafikát feljebb kell tenni vagy ritkítani.

## Boop — három kísérlet

![Boop három kísérlete három méretben](creative-lab/previews/boop-harom-kiserlet.jpg)

| Szempont | A · Grafitgyűrű | B · Pályák | C · Szintvonal |
|---|---|---|---|
| Felismerhető-e | Igen: nyitott gyűrű + egy pont | Közepesen: „gombolyag” | Igen: kavics + egy pont |
| Meleg-e | Igen, puha és élő | Hűvösebb, okos | Igen, nyugodt |
| Komoly-e | Igen | Nagyon | Igen |
| Kicsiben (28 pont) | **Olvasható** | Eltűnik | Elmosódik; vastagabb vonallal újrarajzolva megoldható |
| Mozgás | Kiváló — a teszt ezt mutatta | Jó: forgó pályák | Jó: lélegző vonalak |
| Hogyan készülne | Részecskék kódból, egy kép mintának | Teljesen kódból | Teljesen kódból |

**Ajánlásom (nem döntés):** az **A · grafitgyűrű** legyen az alap, a kis pont pedig maga a „boop” — az
állapotokat (gondolkodik, figyel, válaszol, pihen, hiba) a pont mozgása és a gyűrű nyitottsága mutatná,
kódból, nem videóból. A **C · szintvonal** jó tartalék, és a D irányhoz jobban illik. Közös kézjegy mindháromnál:
egy forma + egy pont. Boop viselkedése, hangja, emlékezete nem változik — ez csak a megjelenés.

## Mozgásteszt

![A mozgásteszt nyolc kockája](creative-lab/motion/kor-0/motion-origin-ring-01-kockak.jpg)

A videó: [`motion-origin-ring-01.mp4`](creative-lab/motion/kor-0/motion-origin-ring-01.mp4) (5 másodperc,
1,5 MB). A zárókép a kiválasztott grafitgyűrű volt; a modell az elejét maga találta ki.

- **Jó:** a kamera nem mozdul, az üres papíron a por lassan gyűrűvé áll össze, a végén megnyugszik és
  pontosan a kiválasztott képre érkezik. Nincs villódzás, nincs idegen tárgy, nincs szöveg.
- **Gyenge:** a gyűrű először kicsit kisebben és eltolva kezd kialakulni, aztán a helyére nő; a felbontás
  kicsi (480 képpont); a modell hangot is tesz a videóra, azt le kell némítani.
- **Következtetés:** a „porból összeáll” mozgás megvehető, és megéri 2–3 kiemelt pillanatra (első indítás,
  edzés vége). A folyton látszó, finom mozgást (lélegző hőskép, Boop állapotai) kódból érdemes csinálni.

## Melyik grafika melyik irányhoz illik

●● fő kézjegy · ● jól illik · ○ kiegészítőnek · – nem oda való

| Grafikacsalád | Legjobb kép | A · Carbon Ledger | B · Graphite Atelier | C · Kinetic Line | D · Bioform Atlas | E · Daily Print |
|---|---|---|---|---|---|---|
| Grafitpor (a nap állapota) | `bo-graphite-klein3` | ○ | ●● | ○ | ○ | ○ |
| Erő (mozdulat nyoma) | `force-arc-01`, `force-smear-01`, `force-burst-02` | – | ● | ●● | – | ○ |
| Élő forma (szintvonalak) | `bioform-contour-tall-01` | ○ | ○ | – | ●● | – |
| Csend (regeneráció) | `stillness-wave-01` | – | ●● | ○ | ● | ○ |
| Ünnep (gyűrű) | `celebration-ring-01` | ○ | ●● | ● | ○ | ○ |
| Nyom (a napló jelei) | `trace-marks-01` | ●● | ○ | – | ○ | ● |
| Táplálék | `nourish-seeds-01` | – | ● | – | ● | – |
| Ritmus (hullámok) — kódból | `pulse-interference-01` | ● | – | ● | ● | – |
| Mérőlap — kódból | `ledger-plate-01` | ●● | – | – | – | – |
| Nyomat (festék, raszter) | `print-brayer-01` | – | – | – | – | ●● |
| Boop | `core-entity-ring-01` | ● | ●● | ● | ● (C változat ●●) | ● |

Kiolvasható belőle: a **grafitpor–erő–csend–ünnep** négyes egy család, és B-t, C-t együtt kiszolgálja; D-nek
saját, vonalas világa van, amit jórészt kódból kell megrajzolni; A és E kevés vett grafikát kér.

## Mit javaslok az 1. körre

Rövid lista, a részletek a [grafikaigényekben](04-asset-igenyek.md) vannak; az árak a mostani tapasztalat
szerint olcsóbbak a tervezettnél.

| Mi készülne | Mennyi | Becsült ár |
|---|---|---|
| A tíz kiemelt kép 3–3 változata a szükséges képarányokban (hőskép, teljes képernyő, kis jel) | kb. 45 kép | 0,41 $ |
| A hiányzó pillanatok: betöltés, étel, alvás, heti összegzés, sport | kb. 20 kép | 0,18 $ |
| A végleges képek nagy felbontásban | kb. 15 kép | 0,21 $ |
| Három mozgás jobb felbontásban: első indítás, edzésindítás, edzés vége | 3 videó | 0,60 $ |
| **1. kör összesen** | | **kb. 1,40 $** |

Mellé, ingyen, kódból: Boop gyűrűje állapotokkal, a szintvonalas test (D), a hullámok és a mérőlécek.

## Hol van minden

| Mi | Hol |
|---|---|
| Áttekintő táblák | [`creative-lab/contact-sheets/`](creative-lab/contact-sheets/) |
| iPhone-kompozíciók | [`creative-lab/previews/`](creative-lab/previews/) |
| A 33 eredeti kép | [`creative-lab/raw-generations/kor-0/`](creative-lab/raw-generations/kor-0/) |
| A mozgásteszt | [`creative-lab/motion/kor-0/`](creative-lab/motion/kor-0/) |
| A leírások (promptok), újrahasználható formában | [`creative-lab/prompts/library.json`](creative-lab/prompts/library.json) |
| Minden kép adatlapja: modell, leírás, kérésazonosító, ár, ítélet | [`creative-lab/manifest/assets.json`](creative-lab/manifest/assets.json) |
| Költségnapló | [`creative-lab/manifest/ledger.json`](creative-lab/manifest/ledger.json) |
| A generáló és az összeállító eszközök | [`creative-lab/scripts/`](creative-lab/scripts/) |

A generáló eszköz minden kérés előtt megnézi, belefér-e a kör és a teljes keretbe, és ami nem fér bele, azt
nem küldi el; sikertelen kérést magától nem ismétel. A fal.ai-kulcs nincs a mappában: futáskor olvassa be az
AdForge projektből.

**Egy dologra figyelni kell később:** a 33 eredeti kép 21 MB. Ezen a külön ágon rendben van, de a fő
változatba csak a kiválasztott, tömörített képeknek szabad majd bekerülniük.
