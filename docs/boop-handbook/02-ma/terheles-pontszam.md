---
cim: Terhelés — a nap terhelése és a mai cél
szint: Kis funkció
terulet: Ma
allapot: Élesben
hol: [Háttérrendszer, iPhone app]
szulo: 00-attekintes
szakasz: [S2, Világos S1]
osszefoglalo: Megmutatja, mennyire terhelt a napod a saját kemény napodhoz képest, ad egy mai célsávot a Regenerációból, és összeveti az elmúlt 7 napot a szokásos heteddel.
---

## Mit csinál
A Terhelés a három napi pontszám egyike (Terhelés · Regeneráció · Alvás). Százalékban mondja meg, mennyire volt
megterhelő a napod: **100 % a te kemény napod** az elmúlt 4 hétből, de lehet fölötte is. Mellé jön a **mai cél**, például
„Mai cél: 45–75 %”, és hogy a nap a cél alatt, a sávban vagy fölötte jár. Példa: ha a legtöbb edzésnapod nagyjából
egyforma, egy szokásos edzés vagy meccs 70–75 % körül jár, egy dupla nap (kondi és röplabda) pedig 100 % fölé mehet.

A részletes lapon **„Az elmúlt 7 nap”** kártya mutatja, hogy a heted a szokásosnál kevesebb, szokásos vagy több.

## Hogyan működik
- **Konditerem:** az elvégzett munkasorozatok száma és a nehézségük számít (hány ismétlés maradt benned). A pihenő nem:
  ugyanaz az edzés 60 és 110 perc alatt is ugyanannyi.
- **Sport:** a percek és az, hogy 1–10-ig mennyire érezted keménynek. Ugyanazon a skálán van, mint a kondi.
- **Be nem írt, órával rögzített edzés:** a nehézségét a percenkénti kalóriából becsüli; erőedzésnél levonja a pihenőt.
- **Lépések:** egyedül legfeljebb 25 %-ot adnak, így egy sokat sétálós nap nem látszik kemény edzésnek.
- **Saját skála:** a 100 % az elmúlt 28 nap legkeményebb napjaihoz igazodik, de mindig érezhetően több, mint egy
  átlagos edzésnapod. Ehhez legalább 6 edzésnap kell a 28-ból; addig egy közös skála él.
- **Heti összevetés:** az utolsó 7 nap (a maival együtt) az azt megelőző 4 hét átlagos hetéhez képest. 80 % alatt
  „kevesebb”, 130 % fölött „több”. Tájékoztatás, nem sérülésjóslás: arra nincs megbízható bizonyíték.
- **Mai cél a Regenerációból:** 85 fölött 60–90 %, 70–84 között 45–75 %, 50–69 között 30–55 %, 35–49 között
  15–35 %, 35 alatt 0–20 % (pihenő). Amíg a Regenerációt még tanulja, nincs cél („Tanulom”). Kímélő módban a cél
  legfeljebb 0–20 %.
- Ha a napról semmi adat nincs, „nincs adat”, sosem 0 %. A szám napközben élőben nő.

## Miért így
A szám rólad szóljon, ne egy átlagemberről, és a sport ugyanúgy számítson, mint a konditerem. A nagy órás alkalmazások is
a saját 4 heti szokásodhoz mérnek. Pulzusból nem számol, mert a Huawei óra az edzésekhez nem csatol pulzust, a
napi pulzusadat pedig hiányos, ha nincs rajtad az óra. A naptár és a stressz a Regenerációhoz tartozik: ha itt is számítana, kétszer büntetne.

## Beállítások
A közös skála 100 %-a és a görbe meredeksége a szerver beállításában hangolható, app-frissítés nélkül.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `workout_session`, `exercise_set` | Konditermi edzések, sorozatonként a bennmaradt ismétlés |
| `sport_session` | Sportnaplók percekkel és nehézséggel |
| `wearable_workout`, `daily_metric` | Az Egészségből jövő edzések kalóriával, lépés, aktív kalória |

## Mi jön még
A Regeneráció a tegnapi edzés percei helyett a tegnapi Terhelést veszi majd át. A pontszám napi múltja a szerverről.

## Mi marad ki
Pulzuszónák alapján számolt terhelés (amíg a pulzusadat hiányos). A naptár zsúfoltsága és a stressz.
