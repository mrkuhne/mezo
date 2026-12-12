# 4. Grafikaigények irányonként és a 9 dolláros fal.ai keret

> Állapot: 2026-12-12. Jegy: `mezo-r36n9.406`. Az irányok: [03-ot-irany.md](03-ot-irany.md).
> **Ebben a körben semmit nem generáltam és semmit nem költöttem.** Ez a lap a bevásárlólista és a
> költségterv; a generálást külön indítod.

## 4.1 Az alapelv: textúrát veszünk, geometriát rajzolunk

| Mit | Hogyan készül | Miért |
|---|---|---|
| **Szerves anyag:** grafitpor, szénhúzás, festékhenger-nyom, szemcsék | **fal.ai kép** | Kódból nem lehet hihetően utánozni; ettől lesz tapintható |
| **Pontos vonalak:** pályák, szintvonalak, raszter, skálák, sraffozás, ikonok | **Kódból rajzolva** (ingyen) | A képgenerátor pontatlan a vékony geometriában; kódból éles, bármekkora, és az adataidból tud születni |
| **Mozgás** | **Kódból**; videó csak mozgásminta és legfeljebb egy napi egyszeri pillanat | A videó az appban nehéz (tárhely, akkumulátor), és nem tud az adatra reagálni |

Következmény: **a keret nagy része képre megy, kevés videóra**, és a legtöbb kézjegy ingyen, kódból készül.

**Formátum az iPhone-hoz** (a próbaváltozatok a szimulátorban készülnek):
- A képek **fekete rajz fehér alapon** készülnek; az alkalmazás „rászorozza” őket a papírra, így a fehér
  eltűnik — nem kell átlátszó hátteret venni. Az éjszakai párhoz ugyanaz a kép megfordítva használható.
- A fal.ai megapixelenként számláz és **felfelé kerekít**, ezért minden kép 1 megapixel alatt készül
  (fejléc-tábla 1088 × 896, teljes képernyő 672 × 1456, csík 1536 × 512 képpont), és csak a kiválasztott
  végleges képeket nagyítjuk fel olcsón a telefon felbontására (iPhone 17 Pro Max: 1320 × 2868 képpont).

## 4.2 A közös készlet — egyszer készül, több irányt szolgál

**Képek (fal.ai)**

| Jel | Név | Mit ábrázol | Méret |
|---|---|---|---|
| G1 | Grafitpor — ritka szórás | Kevés por, az egyik sarokból szóródva, 85 % üres papír | fejléc-tábla |
| G2 | Grafitpor — sűrű kitörés | Sűrű góc, körülötte szétszóródó szemcsék | fejléc-tábla |
| G3 | Grafitpor — szélről beszóródó | Az alsó harmadban ülő por, fölötte üres papír | teljes képernyő |
| G4 | Grafitpor — vízszintes csík | Vékony porsáv | csík |
| K1 | Mozgásnyom — vízszintes húzás | Egyetlen gyors szénhúzás balról jobbra | fejléc-tábla |
| K2 | Mozgásnyom — ívelt lendítés | Íves húzás, a végén szétfutó szemcsék | fejléc-tábla |
| K3 | Mozgásnyom — becsapódás | Irányított kitörés | fejléc-tábla |
| P1 | Szemcse-készlet | 12 különálló grafitszemcse és -pehely rácsban (ebből rajzol a kód) | 1024 × 1024 |
| P2 | Ecsetnyom-készlet | 6 különálló szénvonás (a húzás-rajzolóhoz) | 1024 × 1024 |
| H2 | Festékhenger-nyom | Hengerrel felvitt, egyenetlen tinta meleg papíron | fejléc-tábla |
| O1 | Pálya-mintalap | Vékony vonalas pályarajz — csak tanulmánynak | vektor |
| C1 | Szintvonal-mintalap | Vékony vonalas szintvonal-mező — csak tanulmánynak | vektor |

**Videók (fal.ai)**

| Jel | Név | Mit mutat | Hossz |
|---|---|---|---|
| V1 | A por leülepszik | G1-ből indul, a szemcsék lassan a helyükre érnek | 5 mp |
| V2 | Húzás | K1 a semmiből végighúzódik | 5 mp |

**Kódból rajzolt grafikák (ingyen)**

| Jel | Név | Mit tud |
|---|---|---|
| PR1 | Papírszemcse | Finom, ismétlődés nélküli papírfelület |
| PR2 | Adatvezérelt szemcsemező | A P1 szemcséiből a nap adatai szerint szór port / pontfelhőt |
| PR3 | Pályamező-rajzoló | Egymást metsző pályák; metszett vonalháló változat |
| PR4 | Szintvonal- és áramlásmező | Szintvonalak forma fölött; gerincvonal |
| PR5 | Húzás-rajzoló | Szénhúzás egy útvonal mentén, a P2 vonásaiból |
| PR6 | Raszter és felülnyomás | Raszterpont-mező; két tintaréteg egymásra nyomása — **Boop jeléhez mind az öt iránynak kell** |
| PR7 | Skálák és mércék | Napvonalzó, sávos mérce, beosztások |
| PR8 | Sraffozás-minták | Tömör / sraffozott / pontozott kitöltés kategóriákhoz |
| PR9 | Vonalikon-próbakészlet | Ugyanaz a 12 jel öt stílusban (négy fül, „+”, naptár, fiók, nyíl, pipa, mikrofon, lejátszás, csere) |

## 4.3 Irányonkénti lista, fontossági sorrendben

Fontosság: **1** = nélküle az irány nem mutatható meg · **2** = sokat hozzátesz · **3** = ráér.

### A · Carbon Ledger

| Fontosság | Képek | Videók | Kódból |
|---|---|---|---|
| 1 | — | — | PR7 napvonalzó és sávos mérce · PR8 sraffozás · PR9 ikonok (szögletes, 1,25 pontos) · PR6 Boop jele |
| 2 | G3 az üres állapotokhoz | — | Meredekségvonal, 7 napos mini oszlopsor |
| 3 | G1 az indítóképhez | — | PR1 papírszemcse |

Saját, csak ide készülő kép: nincs. **fal.ai-költsége: 0.**

### B · Graphite Atelier

| Fontosság | Képek | Videók | Kódból |
|---|---|---|---|
| 1 | G1, G2, G3 (a napi lap alapjai) · P1 szemcse-készlet | — | PR2 adatvezérelt szemcsemező · PR1 papírszemcse · PR9 ikonok (hajszálvonal, megszakítással) · PR6 Boop jele |
| 2 | K1 (Edzés tábla) · G4 (Napló csík) · **B-1** nyugodt nap lapja · **B-2** kemény nap lapja · **B-3** grafitfelület a Test pályái alá | V1 a por leülepszik | PR3 pályák a Test táblájához · pontfelhő-ábra |
| 3 | **B-4** pihenőnap lapja · **B-5** üres állapot · **B-6** indítókép | — | PR4 csík |

Saját kép: 6 darab (B-1 … B-6). **Ez a legtöbb képet kérő irány.**

### C · Kinetic Line

| Fontosság | Képek | Videók | Kódból |
|---|---|---|---|
| 1 | K1, K2, K3 · P2 ecsetnyom-készlet | — | PR5 húzás-rajzoló · PR7 vastag mércék és tömbök · PR9 ikonok (döntött, 2 pontos) · PR6 Boop jele |
| 2 | G2 (becsapódás a rekordnál) · **C-1** átlós húzás · **C-2** teljes szélességű hosszú csík | V2 húzás | PR3 ismétlés-hurkok |
| 3 | **C-3** rövid lökés · **C-4** krétahúzás fekete alapra | — | Aktív/pihenő megfordítás |

Saját kép: 4 darab (C-1 … C-4).

### D · Bioform Atlas

| Fontosság | Képek | Videók | Kódból |
|---|---|---|---|
| 1 | P1 szemcse-készlet (a pontfelhőhöz) | — | PR4 szintvonal · PR3 pályák · PR2 pontfelhő · mutatóvonalak és képaláírások · PR9 ikonok (csomópontos) · PR6 Boop jele |
| 2 | — | — | PR8 sraffozás · PR1 papírszemcse |
| 3 | O1, C1 és **D-1 … D-4** vonalas mintalapok (csak tanulmánynak) | — | — |

Saját kép: 4 vektoros mintalap, mind ráér. **Szinte teljesen kódból készül.**

### E · Daily Print

| Fontosság | Képek | Videók | Kódból |
|---|---|---|---|
| 1 | H2 festékhenger-nyom | — | PR6 raszter és felülnyomás · PR3 metszett vonalháló · PR8 sraffozás · PR9 ikonok (bélyegző-folttal) · PR1 újságpapír-szemcse |
| 2 | **E-1** durva raszterszemcse · **E-2** papírrost közelről | — | PR4 atlasz-tábla · táblázatos ábrák |
| 3 | **E-3** tintafolt-szél · **E-4** felülnyomás-mintalap | — | „Kinyomódás” mozgás |

Saját kép: 4 darab (E-1 … E-4). Videó nem kell.

## 4.4 Mi közös — ki mit használ

● = az irány alapja · ○ = kiegészítő · – = nem használja

| Elem | A | B | C | D | E |
|---|---|---|---|---|---|
| G1 ritka szórás | ○ | ● | – | – | – |
| G2 sűrű kitörés | – | ● | ○ | – | – |
| G3 szélről beszóródó | ○ | ● | – | ○ | – |
| G4 porcsík | – | ● | ○ | – | – |
| K1–K3 mozgásnyomok | – | ○ | ● | – | – |
| P1 szemcse-készlet | – | ● | ○ | ● | ○ |
| P2 ecsetnyom-készlet | – | ○ | ● | – | ○ |
| H2 festékhenger-nyom | – | – | ○ | – | ● |
| O1, C1 mintalapok | – | ○ | – | ● | ○ |
| V1 a por leülepszik | – | ● | – | – | – |
| V2 húzás | – | – | ● | – | – |
| PR1 papírszemcse | ○ | ● | ○ | ○ | ● |
| PR2 szemcsemező | – | ● | ○ | ● | – |
| PR3 pályamező | – | ● | ○ | ● | ● |
| PR4 szintvonal | – | ○ | – | ● | ○ |
| PR5 húzás-rajzoló | – | – | ● | – | – |
| PR6 raszter, felülnyomás (Boop jele) | ● | ● | ● | ● | ● |
| PR7 skálák, mércék | ● | ○ | ● | ○ | ○ |
| PR8 sraffozás | ● | – | ○ | ○ | ● |
| PR9 ikon-próbakészlet | ● | ● | ● | ● | ● |

**Amit ebből érdemes kiolvasni:** a 12 közös kép (G, K, P, H) négy irányt szolgál ki; a kódból rajzolt
kilenc elemből hat legalább három irányban kell. Ha a közös készlet megvan, az irányonkénti külön képek már
csak finomítások.

## 4.5 A 9 dollár beosztása

**Árak** (a fal.ai oldalairól, 2026-12-12; költés előtt a felületen még egyszer megnézendők):

| Mire | Eszköz | Ár | Forrás |
|---|---|---|---|
| Gyors vázlat | FLUX.2 Flash | 0,005 $ / megapixel | [fal.ai/pricing](https://fal.ai/pricing) |
| Végleges textúra | FLUX.2 | 0,012 $ / megapixel | [modelloldal](https://fal.ai/models/fal-ai/flux-2) |
| Egy kép javítása, változata | FLUX.2 szerkesztés | 0,012 $ / megapixel | [fal.ai/pricing](https://fal.ai/pricing) |
| Vonalas mintalap (vektor) | Recraft V3 | 0,08 $ / kép | [modelloldal](https://fal.ai/models/fal-ai/recraft/v3/text-to-image) |
| Nagyítás | SeedVR2 | 0,001 $ / megapixel | [fal.ai/pricing](https://fal.ai/pricing) |
| Videó, kezdő- és zárókép megadásával | PixVerse V6 | 0,035 $ / mp (540p) → **0,175 $ / 5 mp** | [modelloldal](https://fal.ai/models/fal-ai/pixverse/v6/transition) |
| Videó, legjobb minőség | Veo 3.1 Fast | 0,10 $ / mp → 0,50 $ / 5 mp | [modelloldal](https://fal.ai/models/fal-ai/veo3.1/fast/first-last-frame-to-video) |

Bizonytalanság: a PixVerse árát a fal.ai két oldala eltérően írja (az árlistán olcsóbb szerepel); a
drágábbal számoltam. A szerverhibás kérést nem számlázzák; a többi sikertelen kérésről nincs adat — ezért
kell tartalék.

**Három kör, tartalékkal**

| Kör | Mi készül | Tétel | Költség |
|---|---|---|---|
| **0. Próba** | Kiderül, jó-e a stílus és stimmelnek-e az árak | 12 gyors vázlat (4 leírás × 3 változat) | 0,06 $ |
| | | 6 végleges minőségű próba a legjobb leírásokkal | 0,07 $ |
| | | 1 vektoros vonalrajz-próba | 0,08 $ |
| | | 1 videópróba a legkisebb felbontáson | 0,13 $ |
| | | **0. kör összesen** | **0,34 $** |
| **1. Közös készlet** | G1–G4, K1–K3, P1, P2: 9 kép, egyenként 4 próbálkozás | 36 kép | 0,43 $ |
| | Javítások, hogy egy sorozatnak hassanak | 12 szerkesztés | 0,14 $ |
| | H2 festékhenger-nyom, 4 próbálkozás | 4 kép | 0,05 $ |
| | A 12 végleges kép felnagyítása | 12 nagyítás | 0,05 $ |
| | V1 és V2, mindkettő 2 próbálkozás | 4 videó | 0,70 $ |
| | O1 és C1 mintalap | 2 vektor | 0,16 $ |
| | | **1. kör összesen** | **1,53 $** |
| **2. Irányonkénti kiegészítés** | B-1 … B-6, egyenként 4 próbálkozás + nagyítás | 24 kép | 0,32 $ |
| | C-1 … C-4 | 16 kép | 0,19 $ |
| | D-1 … D-4 | 4 vektor | 0,32 $ |
| | E-1 … E-4 | 16 kép | 0,19 $ |
| | Még 2 videóváltozat | 2 videó | 0,35 $ |
| | 1 csúcsminőségű videó a legjobb pillanatról (elhagyható) | 1 videó | 0,50 $ |
| | | **2. kör összesen** | **1,87 $** |
| | **A három kör együtt** | | **3,74 $** |
| **Tartalék** | Újrapróbálkozás, árkülönbség (a keret 25 %-a) | | **2,25 $** |
| **Félretéve** | A kiválasztott irány második köre, a döntésed után | | **3,01 $** |
| | **Összesen** | | **9,00 $** |

**Javasolt sorrend és megállási pontok**

1. **0. kör (0,34 $), aztán megállok és megmutatom.** Ha a grafit nem elég „kézzel fogható”, a leírásokon
   változtatunk, mielőtt többet költenénk.
2. **1. kör (1,53 $).** A közös készlet négy irányt szolgál ki — ez a legjobb ár-érték.
3. **2. körből csak az, amelyik irány még versenyben van.** Ha egy irányt a közös készlet alapján
   elengedsz, a kiegészítése megspórolható (B: 0,32 $ · C: 0,19 $ · D: 0,32 $ · E: 0,19 $).
4. **A videó az első, amin spórolni lehet:** az 1,68 dollárnyi videó a legkevésbé szükséges tétel, mert a
   mozgás a végén kódból készül.

## 4.6 Leírások a generáláshoz (angolul, kiindulásnak)

Közös zárás mindegyikhez: *monochrome, black and grey on white paper, large negative space, no objects,
no figures, no text, no border, no gradient background, top-down flat lay, soft even light.*

| Jel | Leírás |
|---|---|
| G1 | Crushed graphite powder scattered sparsely from the top-right corner across pristine white cotton paper, fine charcoal dust thinning out, 85 % empty paper. |
| G2 | A dense cluster of crushed graphite on white paper, bursting outward into fine dust and a few larger flakes, off-centre to the left, 65 % empty paper. |
| G3 | Graphite dust settled along the bottom third of a tall sheet of white paper, drifting upward into nothing, upper two thirds empty. |
| G4 | A thin horizontal band of fine graphite dust across the middle of a wide white sheet, irregular edges, everything else empty. |
| K1 | One fast horizontal charcoal smear across white paper, dry-brush streaks, fine particles trailing left to right, strong sense of velocity. |
| K2 | A single arcing charcoal swing mark on white paper, like the trace of a rotating arm, particles flung outward at the end of the arc. |
| K3 | A directional burst of charcoal dust on white paper, as if struck from the left, spray fanning to the right. |
| P1 | A 4 × 3 grid of twelve separate small graphite specks and flakes, each isolated with generous white space, sharp macro detail. |
| P2 | Six separate charcoal strokes of different lengths and pressures laid out in rows, each isolated on white paper. |
| H2 | Black ink rolled with a brayer on warm uncoated paper, uneven coverage, dry broken edges, visible paper fibre. |
| O1 | Precise thin-line orbital diagram, intersecting ellipses and concentric paths, even hairline black on white, scientific plate. |
| C1 | Fine contour-line field like a topographic map of a soft organic form, even hairlines, no labels. |
| V1 | Kezdőkép: G1 szétszórtabb változata; zárókép: G1. Mozgás: *fine graphite dust slowly settling onto paper, almost still, no camera movement.* |
| V2 | Kezdőkép: üres papír; zárókép: K1. Mozgás: *a charcoal smear being drawn across the paper in one stroke, no camera movement.* |

## 4.7 Amitől ez a terv borulhat

- **A generált grafit „műanyagnak” hat.** Ezt szűri ki a 0. kör; ha nem javítható, a szerves textúrákat
  érdemes valódi papíron, valódi grafittal lefényképezni — az ingyen van és utánozhatatlan.
- **Az árak mások, mint az oldalakon.** A 0. kör után a tényleges levonásból újraszámolom a tervet.
- **Öt irányra szétforgácsolódik a keret.** Ezért van félretéve 3 dollár a kiválasztott irányra.
