---
cim: Az új Ma oldal és a három pontszám lapja
szint: Funkció
terulet: Ma
allapot: Élesben
hol: [iPhone app, Háttérrendszer, Apple Health]
szulo: 00-attekintes
szakasz: [Világos S1]
osszefoglalo: A Ma fül tetején a Terhelés, a Regeneráció és az Alvás gyűrűje, alatta Boop üzenete, a kaja, a sport, az egészségfigyelő és a nap idővonala; minden gyűrű a saját részletes lapjára visz.
---

## Mit csinál
- **Fejrész:** a dátum (koppintva az elmúlt 14 nap bármelyike), köszönés, a fiók gombja, és a három gyűrű:
  **Terhelés**, **Regeneráció**, **Alvás**. A Terhelés gyűrűjén a mai célsáv is látszik, például „Mai cél 20–40 %”;
  100 % fölött egy jel a gyűrű tetején.
- **Kártyák:** Boop mai üzenete; **Kaja** (kalória és a három fő tápanyag a napi célhoz képest); **Sport** (a mai
  edzés, „Indítás” az Edzés fülre visz); **Egészség** (az Egészségfigyelő: az éjszakai értékek, az alvás és a
  friss mérleg- és VO₂max-értékek a saját normál sávodban vannak-e, és ha nem, melyik tér el; a Test fülre visz); **Idővonal** (alvás, check-in, étkezések, edzés, sport, lefekvés időrendben).
- **Pontszám lapok:** a gyűrűre koppintva nagy gyűrű, a mai értékek kártyái, egy rövid magyarázat („Miért nincs
  adat?”, ha nincs), a nap idővonala és 30 napos görbék. A Regenerációnál a pulzusváltozékonyság és a nyugalmi
  pulzus, az Alvásnál az alvásidő és a mélyalvás, a Terhelésnél a lépés és az aktív kalória.

## Hogyan működik
A gyűrűk a szerver reggeli összefoglalójából jönnek, a görbék és az Egészségfigyelő a telefon Egészség adataiból
(az utolsó 30 nap). A saját normál sáv a te értékeid középső 60 %-a; az első 7 napban „még tanulja” felirat áll.
Ha a Regenerációhoz még nincs elég éjszaka, a gyűrű „Még tanulja a szokásod” — sosem mutat kitalált számot.
Nincs adat esetén „Nincs mai adat”, nem 0 %. Egy korábbi nap kiválasztása csak azt a napot mutatja, a mai adatot
nem írja felül.

## Miért így
A tulajdonos a Bevel-irányú újrahúzást választotta: egy kezdőlap, három érthető szám, mindegyik mögött részletek.

## Beállítások
Nincs.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `boop_brief` | A napi reggeli összefoglaló, benne a három pontszám és a Terhelés célsávja |

## Mi jön még
- A pontszámok napi múltja a szerverről, hogy a görbe a pontszámot is mutassa, ne csak a mért értékeket.
- Az Egészségfigyelő a szerveren számolva.

## Mi marad ki
A szomszédos napok halvány előnézete a dátumváltóban; a pontszám napi görbéje (amíg a szerver nem adja a múltat).
