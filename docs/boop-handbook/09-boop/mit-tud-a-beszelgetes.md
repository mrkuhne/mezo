---
cim: Mit tud a beszélgetés
szint: Funkció
terulet: Boop
allapot: Élesben
hol: [Háttérrendszer, AI, Apple Health, Naptár]
szulo: 00-attekintes
szakasz: [B3, B8]
osszefoglalo: Boop minden kérdésnél megkapja a mai nap összefoglalóját, a rólad tanult tényeket, és ha kell, maga néz utána a régebbi adatoknak. A napi dolgaidat el is intézi: kártyát készít, te egy koppintással jóváhagyod.
---

## Mit csinál
Amikor Boopot kérdezed, három rétegből tudja a választ:
1. **Ami mindig ott van:** a fiókod alapadatai (kor, magasság, utolsó súly), az aktív súlycél és a mai kalória/fehérje
   célja, a „Rólam” szöveged, a saját kommunikációs kéréseid, a tanult beszédstílusod, és **minden megerősített tény**,
   amit rólad tud.
2. **A mai nap blokkja (B3, Boop-csatorna):** tegnap éjjeli alvás (és az előző), nyugalmi pulzus és HRV a 14 napos
   szokásoshoz képest, mai lépések, a mai kitöltések (energia, hangulat, feszültség és az akkori pulzus/HRV), a nap célja,
   mai és holnapi edzés vagy sport (típus, idő, hossz), eddigi evés a célhoz képest, a hátralévő naptárblokkok, a
   lefekvési cél.
3. **Amit maga hoz elő:** ha a kérdéshez kell, Boop lekéri például az edzésnaplót, a súlytrendet, az étkezéseket, a
   receptjeidet, a hosszú távú emlékezetből a hasonló napokat — B3-tól az Apple Health heti adatait és a mai naptárt is.

## Amit el is intéz
Boop a válasza alá kártyát tesz arról, amit beírna. **Semmi nem íródik be, amíg nem koppintasz rá.**

| Kártya | Mit végez el |
|---|---|
| Étkezés | Megbecsüli a kalóriát és a tápanyagokat abból, amit leírtál, és rögzíti |
| Víz, testsúly, naplóbejegyzés | Beírja a megfelelő napra |
| Kitöltés, esti zárás | Rögzíti az értékeléseidet, illetve lezárja a napot |
| Edzés áthelyezése, időpontja, kihagyása | A hét egy szabad napjára teszi, átírja a kezdést, vagy kihagyja |
| Étkezés kihagyása, kímélő mód | Átrendezi a napot, illetve be- vagy átállítja a kímélő módot |
| Megnyitom | Amihez még nincs kártya, ahhoz a megfelelő képernyőt nyitja meg |

- **Ha bizonytalan vagy,** Boop előbb megnézi az adataidat, és egyszerre egy dolgot kérdez. Kártya csak akkor jön, ha már
  eldőlt, mit szeretnél. Ha mást javasolna, egyszer elmondja.
- **Ha pontosan tudod,** nem kérdezget. Egy mondatból több tétel is lehet, egy közös kártyán, egy koppintással.
- **Minden szám átírható a kártyán** a *Módosítom* gombbal. A becsült mennyiség előtt „kb.” áll. Szóban is javíthatsz:
  új kártya jön, a régit Boop lezárja.
- **24 óráig visszavonható.** Ha közben máshol módosítottad a tételt, Boop nem írja felül, hanem szól.
- A beírt „igen” nem elég: a kártyára kell koppintani. Net nélkül a kártya látszik, de nem koppintható.

## Hogyan működik
- A napi blokkot a háttérrendszer állítja össze a meglévő adatokból, határozottan rövidre (célja: kb. 1 200 egység
  szöveg alatt), és minden körben elküldi — nem kell kérni.
- **A naptárból csak az idő és a hossz megy az AI-hoz, a címek soha** (B3-ban). Hogy a címek mehetnek-e, azt a B7 kérdezi
  meg a tulajdonostól.
- A „Boop látja” sáv ugyanebből a blokkból készül, így pontosan azt látod, amit a modell is.
- A válasz szabálya: ha számot mond, nevezze meg, honnan van, egy tagmondatban.

## Miért így
A korábbi kutatás (2026-11-10) szerint a webes chat nem látta az óra és a naptár adatait, és a mai napot sem kapta meg
magától. A B3 ezt pótolja. A naptárcímek magánszféra-ok miatt maradnak ki.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.companion.facts.prompt-cap` | Legfeljebb hány megerősített tény megy be minden kérdéshez (biztonsági plafon) | 200 |
| `mezo.companion.tools.max-window-days` | Egy adatlekérés legfeljebb hány napra nézhet vissza | 30 |
| `mezo.companion.actions.enabled` | Készíthet-e Boop kártyákat a beszélgetésben | be |
| `mezo.companion.actions.undo-window` | Meddig vonható vissza egy beírt kártya | 24 óra |
| `mezo.companion.conversation.results-max-chars` | Az előhozott adatok összes szövegének felső korlátja egy kérdésnél | 40 000 karakter |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `knowledge_fact` | A megerősített tények rólad, amik minden kérdéshez bemennek |
| `chat_action` | Boop kártyái: mit ajánlott, mi lett belőle, és mi kell a visszavonáshoz |
| `ai_message` | A válaszhoz használt adatlekérések nyoma (90 nap után a részletek törlődnek) |

## Mi jön még
- **Nagy tervek végigvezetve:** súlycél, heti menü, recept, edzésblokk, évad, rutin, kísérlet (2. kör).
- **A többi terület:** kamra, kiegészítők, sport rögzítése, beállítások, emberek, Pénz (3. kör).
- **B6:** a Terv szabályai (engedett receptek, edzésblokk) minden AI-szövegbe bekerülnek.
- **B8:** a chat mindent lát, a Tervet is, és az emlékezetben strukturált napi adatok is lesznek.

## Mi marad ki
A naptáresemények címe (B7 döntéséig). Gyógyszeradagot, jelszót, fiókok összekötését és
teljes előzmény törlését Boop a beszélgetésből nem intézi; a sorozatokat edzés közben az edzéslejátszóban rögzíted.
