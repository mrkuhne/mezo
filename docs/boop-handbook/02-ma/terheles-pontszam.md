---
cim: Terhelés — a nap terhelése és a mai cél
szint: Kis funkció
terulet: Ma
allapot: Élesben
hol: [Háttérrendszer, iPhone app]
szulo: 00-attekintes
szakasz: [S2, Világos S1]
osszefoglalo: A szerver minden nap kiszámolja, mennyire terhelt a napod (0–100 % fölött is), és a Regenerációdból egy mai célsávot ad hozzá.
---

## Mit csinál
A Terhelés a három napi pontszám egyike (Terhelés · Regeneráció · Alvás). Százalékban mondja meg, mennyire volt
megterhelő a napod: 100 % egy kemény nap, de lehet fölötte is. Mellé jön a **mai cél**, például „Mai cél: 45–75 %”,
és hogy a nap a cél alatt, a sávban vagy fölötte jár. Például: 4 000 lépés és egy órás konditermi edzés, ahol a
sorozatok végén átlag 2 ismétlés maradt benned, kb. 65 %; ha este még egy kétórás röplabdameccs is jön, kb. 112 %.

## Hogyan működik
- **Edzés:** minden edzés egyszer számít, súlya „milyen nehéz volt × hány perc”. Konditeremnél a nehézséget abból
  becsüli, hány ismétlés maradt benned; sportnál a beírt 1–10-es nehézségből; ha nincs, egy közepes értékből.
- **Mozgás:** erre jönnek a lépések; ha nincs lépésszám, az aktív kalória.
- **Görbe:** az első mozgás sokat ad, a nagyon kemény nap már egyre kevesebbet; nincs felső plafon.
- **Mai cél a Regenerációból:** 85 fölött 60–90 %, 70–84 között 45–75 %, 50–69 között 30–55 %, 35–49 között
  15–35 %, 35 alatt 0–20 % (pihenő). Amíg a Regenerációt még tanulja, nincs cél („Tanulom”). Kímélő módban a cél
  legfeljebb 0–20 %.
- Ha a napról semmi adat nincs, „nincs adat” — sosem 0 %.
- A szám a nap folyamán élőben nő; Boop szövegei is látják, és akkor frissülnek, amikor a nap átlépi a célsávot.

## Miért így
Ugyanaz a logika, mint a jó edzésappokban: a terhelés növeli az alvásigényt, az alvás adja a regenerációt, a
regeneráció mondja meg a mai ideális terhelést. Pulzus alapján ma még nem lehet számolni, mert az edzésekhez szinte
sosem jön pulzusadat; ezért a beírt nehézségből és a percekből számol.

## Beállítások
A 100 %-os nap és a görbe meredeksége a szerver beállításában hangolható, app-frissítés nélkül.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `workout_session`, `exercise_set` | Konditermi edzések, sorozatonként a bennmaradt ismétlés |
| `sport_session` | Sportnaplók percekkel és nehézséggel |
| `wearable_workout`, `daily_metric` | Az Egészségből jövő edzések, lépés, aktív kalória |

## Mi jön még
A gyűrű és a részletes lap 2026-12-07 óta él a Ma oldalon (**[új Ma oldal](uj-ma-oldal)**). Következik: a pontszám napi múltja a szerverről.

## Mi marad ki
Pulzuszónák alapján számolt terhelés (amíg az edzésekhez nem jön pulzus).
