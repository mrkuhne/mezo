---
cim: Check-in (kitöltés)
szint: Funkció
terulet: Napló
allapot: Ellenőrzés
hol: [iPhone app, Háttérrendszer, Apple Health]
szulo: 00-attekintes
szakasz: [B3]
osszefoglalo: Napszakhoz illő kérdések teljes képernyőn, mindegyikhez saját mozgó rajz és egy nagy tárcsa; a végén Boop hangulata, grafikonok és amit Boop tanult — net nélkül is menthető.
---

## Mit csinál
Négy bejelentkezés van egy nap: **reggel, délben, délután és este** (az esti a napzárás része, lásd ott). 2026-12-10
óta mindegyik ugyanígy néz ki:

- **Minden kérdés egy teljes képernyő**: lassan úszó színes háttér a kérdés saját színeiben, fölötte a kérdés neve és
  maga a kérdés, alatta **egy saját, kicsit mozgó rajz** (például egy telítődő elem az energiánál, egy nap és felhő a
  hangulatnál, egy süti a sóvárgásnál), és **egy nagy tárcsa**: húzod vagy koppintasz, lépésenként egy jól érezhető kattanással (a telefon rezgőmotorja; hangja nincs).
  A tárcsa két végén a két szélsőség („Üres” … „Tele”).
- **Napszakhoz illő kérdések.** Mindig: energia, hangulat, feszültség, testi fáradtság, fejtisztaság, motiváció, éhség,
  sóvárgás. Reggel még: kipihentség, izomláz, fájdalom. Délben: emésztés. Délután: emésztés, fájdalom.
- **Fájdalom**: előbb „Fáj valami?” — *Nem* / *Igen*; igennél a testtájak és az erősség.
  **Sóvárgás**: a fajtája is (Édes, Sós, Zsíros, Bármit).
- Minden kérdés a mai utolsó válaszodról indul, így ami nem változott, az egy „Tovább”.
- **Vissza**: a második kérdéstől bal felül egy nyíl visz az előző kérdésre (vagy húzd jobbra a képernyő bal széléről).
- **Kihagyom** átugrik egy kérdést; a második kérdéstől jobb felül **„Most csak ennyi”** menti, amit eddig megadtál.

**A végén** (a kitöltés jutalma):
- **Boop hangulata**: Boop kis animált arca 15 hangulat egyikében (például „Nasira vágysz”, „Feszült vagy”,
  „Lendületes vagy”), alatta egy mondat, miért — ha a heti átlagodtól eltér, azt is mondja (például: „8-as feszültség,
  magasabb a heti 5-ös átlagodnál.”). Fölötte a nap négy pillanata kis csíkokkal; ha mind a négy kész, felragyog.
- **Boop mondata** a mostani állapotodról.
- **Grafikonok, képernyőről képernyőre lapozva** (az energiánál nyit, a szomszédok kilátszanak): a mai pöttyök, a várható
  energiagörbe és a heti átlag szaggatott vonallal. Egy pöttyre koppintva látod, mit válaszoltál akkor.
- **Kártyák**: amit most kiszámoltunk (terhelés, forma, mi változott a héten a legtöbbet), amit Boop épp tanul rólad
  (milyen közel van egy megállapításhoz), és ha van, egy javaslat mára (könnyítsünk az edzésen? / a nap átrendezése),
  amit egy koppintással elfogadsz vagy elutasítasz.
- Egy opcionális mondat hanggal vagy írva, és *Kész*.

Megnyitható: az idővonal „Kitöltöm” gombjáról, a Forma gombról, a „+” lapról, a Napló „Mai négy” sávjáról vagy egy
értesítésből.

## Hogyan működik
1. A telefon dönti el a napszakot a saját órája szerint: 10 előtt reggel, 10:00–14:30 dél, utána délután.
2. A kérdések listáját a szerver adja napszakonként; ha nincs net, a telefon az utoljára kapott listát használja.
3. Ha az adott napszak már ki van töltve, egy csendes sor kérdez: „A délit már kitöltötted 12:40-kor — felülírod?”.
   Egy kitöltés sosem csúszik át másik napszakba.
4. Mentéskor a telefon kiszámolja a **biomarker-pillanatképet** (lásd külön oldal), és mindent a kimenő sorba tesz.
5. A szerver a meglévő check-in rendszerbe ír (napszakonként egy sor, felülírva), a rögzítés idejével. Legfeljebb 7
   nappal korábbi nap fogadható el; jövőbeli nem.
6. Boop hangulatát és a mondatát a telefon számolja a válaszokból (a fájdalom és a sóvárgás előbbre való, mint a
   jó közérzet); a javaslat a meglévő edzéskönnyítő és naprendező rendszerből jön, új számítás nincs.

## Miért így
- Több kérdés, de napszakhoz illesztve (tulajdonos, 2026-12-10): így minden napszakból teljes görbék lesznek, és
  Boop tanulni tud belőlük; a mai utolsó válasz miatt mégis gyors.
- A rajzok és a nagy tárcsa a szimulátoros mintán dőltek el („nagyon tetszenek … legyen mindegyiknek saját”).
- A „nap kérdése” megszűnt: minden napszak a teljes saját listáját kérdezi.
- A webes app és minden meglévő olvasó tovább működik, mert ugyanabba a táblába írunk.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.checkin.plan.slots` | Napszakonként milyen kérdések tartoznak hozzá (a négy fix napszak: 06:30, 10:00, 14:00, 20:00) | lásd a konfigurációt |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `check_in` | A kitöltések: napszak, a 14 lehetséges kérdés válaszai, mi lett megkérdezve, „Most csak ennyi” volt-e, a rögzítés ideje, megjegyzés |

## Mi jön még
- Kitöltés widgetből és értesítésből az app megnyitása nélkül — fizetős fiókkal.
- Kitöltés az Apple Watch-ról — B5.

## Pótlás (2026-11-24)
Egy kimaradt pillanat a Napló napjának lapjáról pótolható („Check-in pótlása: dél”): a nap és a pillanat rögzített,
a fejléc „PÓTLÁS · TEGNAP · DÉL”, a kérdések fölött „Ahogy akkor voltál.” A kitöltés a pillanat saját idejére kerül
(reggel 6:30 · dél 10:00 · délután 14:00), hogy az energiavonalon a helyére essen, és a pulzus, a lépés is aznapi
legyen. A mai elfelejtett reggeli check-in is pótolható a Napló „Ma” sorából, 10 óra után. Egy hétre visszamenőleg.

## Mi marad ki
- A terhelés és a regeneráció számítása nem változott ezzel (tulajdonos, 2026-12-10).
- A napszakok kézi kiválasztása a mai kitöltésnél — a telefon órája dönt; a pótlásnál a Napló napja és pillanata.
