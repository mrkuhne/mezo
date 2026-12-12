---
cim: Regeneráció — mennyire pihented ki magad
szint: Kis funkció
terulet: Ma
allapot: Élesben
hol: [Háttérrendszer, iPhone app]
szulo: 00-attekintes
szakasz: [S3, Világos S1]
osszefoglalo: Napi pontszám az alvásodból, a nyugalmi pulzusodból, a tegnapi terhelésből és a reggeli válaszaidból. Megmutatja, mi mennyit adott vagy vett el, és azt is, mi hiányzik.
---

## Mit csinál
A Regeneráció a három napi pontszám egyike (Terhelés · Regeneráció · Alvás). 0 és 100 között mondja meg, mennyire
pihented ki magad. **70 egy átlagos jó nap**; ehhez adódik, ebből megy le minden más.

A részletes lapon a **„Miből jött össze”** kártya soronként mutatja a pontokat. Példa kitalált számokkal: Alvás +4,
Nyugalmi pulzus „–” (ma még nem jött az óráról), Tegnapi terhelés +2, Reggeli kérdések −4, az eredmény 72. A sorok és
a 70 összege mindig pontosan a pontszám.

## Hogyan működik
- **Alvás (legnagyobb súly):** csak az időtartam számít a célodhoz mérve. 70 %-ban a tegnapi éjszaka, 30 %-ban az előző
  hat nap ismert éjszakái. Nagyon rövid éjszaka után a pontszám nem lehet magas, akkor sem, ha a heted jó volt: 8 órás
  célnál 4 óra után legfeljebb 49.
- **Nyugalmi pulzus:** a saját elmúlt 60 napodhoz mér. Legalább 7 korábbi mérés kell; addig a sora kiírja, hol tart.
- **Tegnapi terhelés:** a tegnapi nap Terhelés-százaléka, a saját skáládon, sporttal együtt.
- **Reggeli kérdések:** a kipihentség, az energia, az izomláz, a stressz és a fájdalom legfeljebb 10 pontot mozdít. Csak
  a reggeli kör számít, a későbbiek nem.
- **Kímélő mód:** betegségnél és gyomorrontásnál legfeljebb 45, más oknál legfeljebb 65 lehet a pontszám.
- **Ami hiányzik, kimarad:** a többi viszi tovább a súlyát, a sor pedig megmondja, mi hiányzik. Kitalált érték nincs.
- **Becslés:** ha se a tegnapi éjszaka, se a mai pulzus nincs meg, de az előző napokból legalább két éjszaka igen,
  becslést ad, és ki is írja.
- **Nincs mai adat:** ha ennyi sincs, megmondja, mit tehetsz (például írd be az alvásod).
- **Több jel egyszerre:** ha a pulzusod jóval magasabb, és mellette rosszul aludtál vagy rosszul érzed magad, egy kártya
  javasolja, hogy vegyél vissza. Nem orvosi vélemény, és értesítést nem küld.
- A mai szám minden megnyitáskor friss: a később érkező pulzus is beleszámít, a reggeli válaszaid pedig rögtön, amint
  elküldted őket. Egy régi nap meglévő száma nem változik; ha aznap nem volt szám, később megjelenhet.

Állapot: 70-től jó, 50–69 átlagos, 50 alatt fáradt. Ebből jön a Terhelés mai célsávja is.

## Miért így
A korábbi számítás 14 éjszakát várt, és a tegnapi éjszaka nélkül üres maradt. Így sok napon nem volt pontszám, és nem
látszott, miért annyi, amennyi. Az új abból számol, ami tényleg megérkezik, és megmutatja a részeit. A minőség az Alvás
pontszámban marad, hogy a két gyűrű ne ugyanazt mondja.

## Beállítások
Nincs külön beállítása. Az alváscél az Alvás területen állítható.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `sleep_log`, `sleep_goal` | Az éjszakák hossza és a cél |
| `daily_metric` | A nyugalmi pulzus naponta |
| `check_in` | A reggeli válaszok |
| `recovery_period` | A kímélő mód és az oka |
| `boop_brief` | A nap elmentett pontszáma és Boop mondatai |

## Mi jön még
A pulzusváltozékonyság akkor kerül be, ha lesz eszköz, ami tényleg küldi. A lapon a kártyája is akkor jelenik meg.

## Mi marad ki
Bőrhőmérséklet és légzésszám (nincs hozzá forrás), a naptár zsúfoltsága, orvosi következtetés.
