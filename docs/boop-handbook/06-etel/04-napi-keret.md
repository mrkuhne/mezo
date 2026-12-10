---
cim: Napi keret, víz és heti kép
szint: Funkció
terulet: Étel
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [B4, B6]
osszefoglalo: A Ma fül megmutatja, mennyi fér még bele a napba és mit egyél legközelebb; a Hét fül a hét napjait a célokhoz méri.
---

> **Rutin (2026-12-09).** A cél, az étkezések száma és az étkezési mód ma a Rutinban dől el; ez az oldal azt írja le, hogyan számol belőle a napi keret. Részletek: [Rutin](../04-terv/11-rutin.md).

## Mit csinál
- **Napi keret:** a mai kalória-, fehérje-, szénhidrát- és zsírcél, mellette az eddig elfogyasztott, és hogy mennyi maradt.
- **„Következő étkezés” tipp:** a maradék keretből Boop konkrét javaslatot ad (például: „vacsorára egy fehérjedús tál fér
  bele, kb. 600 kcal”), lehetőleg a saját receptjeidből.
- **Víz:** egy koppintással rögzítesz egy pohár vizet, látod a napi vízcélt.
- **Hét fül (naptári hét, 2026-11-27 óta):** hétfőtől vasárnapig mutatja a hetet; fent nyíllal lapozhatsz az előző
  hetekre („ez a hét”, „múlt hét”, „3 hete”), a jövőbe nem. A fejléc egy mondatban mondja a hét átlagát („Napi átlag
  2 380 kalória”, például) és hogy a keret alatt vagy fölött zártál-e. Alatta egy **hős kártya**: három szám (kalória-
  és fehérje-átlag a céllal, az étkezések pontszámának átlaga) és a kalória-oszlopok a célvonallal (2026-12-02 óta az oszlopok nullától indulnak, és alulról felfelé fehérje · szénhidrát · zsír
  szerint színesek, alattuk jelmagyarázat; ha egy napnál nincs makróadat, az oszlop sima zöld; a kímélő nap üres körvonal, a
  rögzítetlen nap szaggatott csonk; a mai napot fehér keret jelzi; a célszám csak a grafikon feletti sorban áll) — oldalra húzva a
  fehérje-oszlopok; a mai nap oszlopa világít. Utána „A hét egy mondatban” (egyetlen megfigyelés). **A napok** egy
  doboz nélküli, oldalra görgethető kártyasorban jönnek, ugyanabban a sorrendben, mint az oszlopok; a sor a mai napon
  nyílik. Minden napkártyán a nap neve és dátuma, a kalória a célhoz képest egy sávval, a fehérje, a nap pontszáma,
  és ha van: kímélő nap, edzésnap, kihagyott étkezés. A napkártyák (2026-12-02 óta) színes kártyák: a mai világít, a még hátralévők halkak. A még hátralévő napok halványak („még előtted”), nem
  „kimaradt” napok, és nem lehet rájuk koppintani. Végül **A hét részletei** kártya: hány napot rögzítettél (hét pötty), a fehérje, szénhidrát és
  zsír napi átlaga a célhoz mérve, az edzésnapok, a kihagyott étkezések, a kímélő napok és hogy melyik nap zárt
  legközelebb a célhoz. Egy napra koppintva a négy makró sávval a célhoz képest és a nap étkezései pontszámmal.
- **Étrendi beállítások:** makróarány (kiegyensúlyozott, magas fehérje, sportolói, kevesebb szénhidrát, keto vagy egyéni),
  fehérjeszint, napi víz- és rostcél. Amíg a Rutinod él, a makróprofil csak olvasható, a beállítása a Rutin „Milyen arányban
  eszel?” lépésében van: az „A Rutinban módosítod” gomb oda visz (2026-12-10).

## Hogyan működik
1. **A cél a súlycélból jön.** Az aktív súlycél (lásd a Terv részt) heti szakaszokra bontja a tervet. Egy adott napra a
   háttérrendszer így számol: alap energiaigény (a megtanult érték, vagy ha az még nincs, nyugalmi anyagcsere × életmód-szorzó)
   **+ a már rögzített edzések** energiája **± a cél szerinti napi többlet vagy hiány**. Soha nem megy a nyugalmi
   anyagcsere alá. Több edzés → több megengedett étel.
2. A fehérje a szakaszból jön (testsúly-kilogrammonként, a választott fehérjeszint szerint), a zsír a választott arányból,
   a szénhidrát kapja a maradékot.
3. **Ha nincs Rutin (aktív cél),** a saját fenntartó keret érvényes: alap energiaigény (a megtanult érték, ha van és a
   tanulás be van kapcsolva, különben nyugalmi anyagcsere × életmód-szorzó) + a heti beütemezett edzések napi átlaga.
   Fehérje testsúlykilónként 1,8 g, a zsír a keret 27%-a, a többi szénhidrát. A rögzített tartalék szám csak akkor
   jön elő, ha nincs testadat vagy testsúly.
4. Kímélő módban (betegség, utazás) a cél enyhül vagy eltűnik — lásd [Kihagyás és kímélő mód](08-kihagyas-kimelo.md).
5. **A napi étkezési terv** (idősávok az ébredés, lefekvés és az edzések köré, kerettel sávonként, recept-javaslattal) a
   háttérrendszerben él, és onnan jön a „következő étkezés” tipp is.
6. **A heti megfigyelés** szabályból jön, nem az AI-tól: csak a lezárt, nem kímélő napokat nézi (a mai nap és a kímélő
   napok az átlagokba sem számítanak), és két értékelt nap alatt nem mond semmit.
   **Az évad második szakasza óta (2026-11-21)** azt, hogy egy nap számít-e, a háttérrendszer dönti el — ugyanaz az ítélet
   jelenik meg az Évad oldal „Hogy megy” blokkjában és Boop válaszaiban is, így sehol nem mondanak mást. Internet nélkül
   a telefon ugyanazzal a szabállyal maga dönt, így a fül akkor sem üres.
7. Az étrendi beállítások mentése újraszámolja az aktív célt; mentés előtt élő előnézet mutatja az új számokat — Rutin
   nélkül is ugyanazt a számot, amit a napi oldal (2026-12-10 óta).

## Miért így
- „Egy kiszolgált cél” szabály: a hős-szám, a pontozás, az AI és a Boop összefoglaló ugyanazt a napi célt látja.
- A „következő étkezés” logikának a szerveren a helye, mert a későbbi élő javaslatok (B7) is erre épülnek (kutatás 02 §5).

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.nutrition.*` | Végső tartalék napi kalória- és makrócél, ha nincs se cél, se testadat/testsúly | konfigurációban rögzített |
| `mezo.feature.diet-settings.enabled` | Be/ki kapcsolja az étrendi beállításokat | be |
| `mezo.diet-settings.default-split-preset` | Alapértelmezett makróarány | kiegyensúlyozott |
| `mezo.diet-settings.default-protein-tier` | Alapértelmezett fehérjeszint (1,6 / 2,0 / 2,2 g/testsúly-kg) | közepes |
| `mezo.diet-settings.default-water-ml` | Alapértelmezett napi vízcél | 4000 ml |
| `mezo.diet-settings.default-fiber-g` | Alapértelmezett napi rostcél | 30 g |
| `mezo.goal.diet.fat-share-*` | Zsír aránya az energiából a választott makróarány szerint | 0,20–0,40 |
| `mezo.goal.diet.fat-floor-g-per-kg` | Zsír alsó határa testsúly-kg-onként | 0,5 g |
| `mezo.feature.fuel-settings.enabled` | Be/ki kapcsolja az étkezési beállításokat | be |
| `mezo.fuel-settings.default-meals-per-day` | Alapértelmezett napi étkezésszám | 4 |
| `mezo.fuel-settings.default-caffeine-cutoff` | Eddig az időpontig javasolt koffein | 14:00 |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `diet_settings` | Felhasználónként egy sor: makróarány, fehérjeszint, víz- és rostcél |
| `fuel_settings` | Napi étkezésszám, koffein-határidő |
| `water_log` | Vízfogyasztás bejegyzései |
| `goal` | Az aktív súlycél és heti szakaszai, ebből jön a napi cél |
| `meal` | Az elfogyasztott étkezések, ebből jön az „eddig” |

## Mi jön még
- B7: élő javaslatkártyák („Egyél ma +300 kalóriát — hosszabb lesz az edzés”), mindig jóváhagyással.

## Mi marad ki
Az étkezési idősáv-sablon szerkesztő nem kerül át — lásd [Ami kimarad](10-ami-kimarad.md).
