---
cim: Sport és futás
szint: Funkció
terulet: Edzés
allapot: Részben kész
hol: [iPhone app, Apple Watch, Háttérrendszer]
szulo: 00-attekintes
szakasz: [B5]
osszefoglalo: Röplabda, kerékpár, úszás és más sportok naplója heti beosztással, valamint intervallumos futóblokkok — B5-től távolsággal és tempóval az óráról.
---

## Mit csinál
- **Sportalkalmak naplója:** 12 fajta (röplabda, cross, TRX, kerékpár, úszás, foci, kosár, tenisz, túra, futás, jóga, egyéb;
  a jóga 2026-12-18 óta),
  időtartam, megterhelés (RPE 1–10), szettek vagy körök, és egy kalóriabecslés.
- **Egy alkalom nem mentődik kétszer (2026-12-01):** ha a szerver válasza elvész, és a telefon újra elküldi az alkalmat,
  a szerver felismeri. Két valódi, egyforma alkalom megmarad, és amit töröltél, az nem jön vissza. **A védelemhez a
  telefonon is az új verzió kell.** Amit a régi verzió már elküldött, azt a frissítés utáni újraküldéskor nem lehet
  felismerni.
- **Heti sport-beosztás** (edzés vagy meccs) és **egyszeri események** — 2026-11-27-től ugyanazok a fajták kerülhetnek bele (ma 12),
  korábban csak röpi, cross és TRX.
- **A kondi és a sport két külön réteg** (2026-11-27): egy beírt röpi vagy az órán rögzített röpi csak a sportot pipálja ki,
  egy befejezett kondi vagy erősítő edzés az órán csak a kondit. Korábban egy beírt röpi a kondit is „megvolt”-nak mutatta.
  Az Edzés napja azt is tudja, ha aznap sport van, így egy sportnap nem „pihenőnap” (az app ezt a Sport területtel kapja meg).
- **Futóblokkok:** hetekre bontott terv, alkalmanként bemelegítés / munka / pihenő / levezetés szakaszokkal (sprint, piramis,
  egyenletes), cél-megterheléssel; és futásnapló.

## Hogyan működik
1. **Kalória egyetlen modellből:** minden mozgás „nettó” energiája = (MET − 1) × nyugalmi anyagcsere / 24 × órák, ahol a MET
   egy nemzetközi táblázatból jön sportáganként, a megterhelés szerint könnyű / közepes / kemény sávval. A „nettó” azt jelenti,
   hogy a nyugalmi égetést nem számolja kétszer.
2. A rögzített alkalmak energiája bekerül a napi kalóriacélba (több mozgás → több étel), és megnyitja az edzés előtti/utáni
   étkezési ablakot.
3. A heti tervezett mozgás a súlycél-motor energiaigény-számításába is bemegy.
4. **A futás ma csak időszakaszokból áll** — nincs távolság vagy tempó, és a futás-rész eddig használatlan volt.
5. **Sport hete a szerveren (2026-11-28):** a szerver hétfőtől vasárnapig (a te idődben) két sávban adja a kondit és a
   sportot (tervezett / kész / kihagyott / elmaradt), a mai sportalkalmat — ha az óra már rögzítette, de még nem írtad be,
   az óra adataival előtöltve —, a heti sportszámot (nincs, ha a hétnek nincs sportja).
6. **Egy terhelési mérce:** megerőltetés (1–10) × perc, kondira és sportra ugyanúgy. A kondinál a megerőltetés a sorozatok
   „mennyi maradt a tankban” értékéből jön. Ahol a megerőltetés vagy az idő hiányzik, azt az alkalmat külön megszámolja, nem találgat.
7. **Testtérkép:** a sportnál fajtánként rögzített, mely izmok mennyit dolgoznak (például röpinél a váll és a comb a legtöbbet);
   a kondinál az elvégzett sorozatok izmai. Külön, és egy közös skálán együtt.
8. **Pihenő a kettő között:** 3 óránál kevesebb egy napon → figyelmeztetés, 3–6 óra → jelzés; sport után másnap délelőtti
   lábnap → jelzés; ha a kemény sport után kétszer is visszaesett másnap az ismétlésszám az utolsó két hétben → jelzés.

9. **Az app Sport területe — Hét fül (2026-11-28):** felül a heti mozgás, a kondi és a sport összideje, alatta a hét
   napjai két sávban (felül kondi, alul sport; kitöltve = megvolt, körvonal = tervben, a mai nap korallszínű). Utána a
   **Terhelés · 6 hét**: hetenként egy oszlop, a sport a kondi fölé rakva, ugyanazon a mércén; ha egy alkalomnál nincs
   megterhelés, az kimarad, és ezt egy sor ki is mondja. Végül **A heti rend**: a rendszeres alkalmak (koppintásra
   szerkeszthetők: sport, nap, kezdés, hossz, edzés vagy meccs, hely; „Ez változik” doboz megmondja, hány óra lesz aznap a
   kondi és a sport között, és ha azon a napon már van egy másik alkalom), **Új rendszeres alkalom**, törlés
   visszavonással; az **egyszeri események** (például egy torna) felvétele és törlése; és a 12 beírható sport. Mentéskor a
   teljes heti rend megy el, a többi alkalom változatlanul. Ha a mentés nem sikerül (például nincs net), a lap nyitva marad
   a beírt adatokkal és egy „Újra próbálom” gombbal.
10. **Sport terület — Ma fül, „Ezen a héten” (2026-11-28):** a hét napjai lapozható kártyasorként, a mai napon nyitva
   (kondi és sport soronként, kitöltve = megvolt). A sor szabadon áll a fejléce alatt, nincs kártyába zárva, alatta
   pöttyök mutatják, melyik napnál tartasz; nagy betűmérettel egy kártya szinte a teljes szélességet kapja.

10. **Napló fül (2026-11-28):** felül az elmúlt négy hét: hány alkalom volt, mennyi az átlagos megterhelés és a váll
   átlaga, egy vonal az utolsó alkalmak megterheléséről, és egy mondat arról, hányszor ért el a vállad 7-et két hét alatt.
   Alatta az elmúlt 12 hét minden alkalma kártyán: dátum, sport, terhelés, hossz, megterhelés, szettek, váll, kalória
   (mért, vagy „kb. — becslés”) és a jegyzet. **Egy kártyára koppintva javíthatod** (sport, hossz, megterhelés, szettek,
   váll, jegyzet) **vagy törölheted** az alkalmat — ehhez net kell, törlés előtt rákérdez. Utána a heti szám és a Test fül
   is frissül. Egy még el nem küldött rögzítés „a telefonon vár” jelzéssel látszik.
11. **Test fül (2026-11-28):** az Edzés izomtérképe a hétre, három nézetben: **Együtt** (a kondi és a sport együtt, soha
   nem több a teljesnél), **Kondi** és a sport (például **Röpi**). Alatta egy mondat, melyik izom kap mindkettőből; ha egy
   sportalkalom nem ad terhelést a térképre (hiányzik a megterhelés vagy a hossz, vagy ahhoz a sporthoz nincs izomtérkép),
   ezt kimondja. **A vállad · 6 hét:** hetenkénti váll-átlag a 7-es figyelmeztető vonallal. **Pihenő a kettő között:**
   napokra bontva, mikor van kondi és sport, és hány óra jut köztük. **Amire figyelek:** a jelzések, mellettük egy
   „miért?”, ami megmutatja, mit látott Boop és mit gondol róla a Mozgás és a Szkeptikus — a tervet magától nem változtatja.
12. **A sport az app többi részén is külön dolog (2026-11-28):** a **nap oldalán** (A napod sorai, az idővonal és az esti
   zárás céljai) a kondi és a sport két külön sor — ha az egyiket rögzíted, a másik nyitva marad; a sport állomásán egy
   „Megnyitom” gomb a Sport területre visz. A **Ma falon** a sportnak saját kártyája van: este meccs („Ma röpi 18:00”,
   két órával előtte „90 perc múlva röpi”), „Az órád felvette a röpit — egészítsd ki” (a gomb egyenesen a rögzítő lapra
   visz, az óra adataival kitöltve), „Röplabda megvolt” és „Röplabda ma kimarad”. Az **Edzés szoba** olyan napon, amikor
   csak sport van, nem ír „pihenőnapot”, hanem „Ma sport van — röpi 18:00” és egy „Sport megnyitása” gombot. A **„+”
   lap Sport gombja** ugyanazt a rögzítő lapot nyitja, mint a Sport terület (az óra edzésével kitöltve, ha van), és
   megmaradt a „Mikor sportoltál?” sor is a korábbi alkalmakhoz.

## Miért így
A spec szerint a sport és a futás megmarad; a futás az órával kap értelmet (távolság, tempó, pulzus), ezért a B5 ott építi újra.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.train.energy.met.*` | MET-értékek sportáganként, könnyű/közepes/kemény sávval (például röplabda 3,0 / 4,0 / 6,0) | lásd konfiguráció |
| `mezo.train.run-default-minutes` | Intervallumos futás feltételezett hossza | 45 perc |
| `mezo.train.sport-session-max-span-days` | Legfeljebb ekkora időszakot kérhetsz le egyszerre a sportnaplóból | 400 nap |

### Az új sötét kinézet (2026-12-07)
A Sport szoba és a lapjai (rögzítés, kihagyás, heti rend, esemény, javítás, „Miért?”) az új sötét kinézetet viselik: világító fejléc a heti haladás számlapjával és a két fő gombbal (Sport rögzítése, Heti rend), alatta a Ma · Hét · Napló · Test fülek. A sport kék, a kondi narancs, ahogy az Edzés fülön. A választások (sportág, kihagyás oka, napok) egy-egy kártyán belüli gombok. A Test fül test-térképe a régi rajz maradt. Működés változatlan.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `sport_session` | Sportalkalmak: fajta, időtartam, RPE, szettek/körök, kalória |
| `sport_schedule_slot` | Heti sport-beosztás (hétköznaponként több is lehet, edzés vagy meccs) |
| `sport_event` | Egyszeri sportesemények |
| `sport_slot_skip` | Egy beosztott sportalkalom kihagyása egy adott napon |
| `running_block` | Futóblokk: hetek → alkalmak → szakaszok |
| `run_session_log` | Futásnapló (tényleges megterhelés) |

## Mi jön még
B5: futás az óráról távolsággal, tempóval, pulzussal. Egy kijavított vagy törölt sportalkalom ma még nem igazítja újra a napi
terhelhetőséget (csak az új rögzítés) — ez külön jegyen van. Egy egyszeri esemény ma még nem
változtat a kondin (például nem teszi könnyebbé az előtte lévő lábnapot) — ez egy későbbi döntés.

## Mi marad ki
Nincs.

A fejléc heti sport-mutatója és a Ma fül kártyáján a kis mutató számlap (a heti alkalmak kész része világít, közepén „kész/tervezett”), ugyanaz, mint az app többi pontszámánál.
