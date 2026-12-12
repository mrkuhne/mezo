---
cim: Az új Ma oldal és a három pontszám lapja
szint: Funkció
terulet: Ma
allapot: Élesben
hol: [iPhone app, Háttérrendszer, Apple Health]
szulo: 00-attekintes
szakasz: [Világos S1, Kaja-minta C]
osszefoglalo: A Ma fül tetején a Terhelés, a Regeneráció és az Alvás gyűrűje, alatta napi fontossági sorrendben Boop üzenete, a Heti tanulás, „A mai napod” lapozósor, a Szokások, a Rutin, a Szakértők és a nap idővonala.
---

## Mit csinál
- **Fejrész:** bal felső sarokban a **naptár gomb** (bármelyik korábbi nap választható; ilyenkor „Vissza a mai
  napra” gomb hozza vissza a mát), csak a dátum nagy kezdőbetűkkel („Dec. 10., Csütörtök”, például; köszönés és „Ma” felirat nélkül, 2026-12-10), a fiók gombja, és a három pontszám számlapon (ugyanaz a
  számlap, mint a Kaja és az Edzés oldalon): **Terhelés**, **Regeneráció**, **Alvás**. A Terhelés számlapjának
  szélén a mai célsáv világít, például „Mai cél 20–40 %”; 100 % fölött egy fényes vonás a skála végén.
- **Sorrend (2026-12-11, napi fontosság szerint):** **Boop mai üzenete** teljes szélességű, keret nélküli jelenetként
  (nagy arc, nagy cím, a szöveg, „Beszéljük meg”, alatta a „Boop a tegnapodról” sor); a **Heti tanulás** nagy kártyája;
  **„A mai napod”** lapozósor három nagy lappal — **Kaja** (kalória és a három fő tápanyag), **Sport** (a mai edzés,
  „Indítás”), **Egészség** (az Egészségfigyelő számlapja) —, pöttyök alatta; a **Szokások** kártya (a két lánc és a
  következő szokás); a **Rutin** (futás közben a zöld kártyája — hányadik hét, a hetek sávja, a súly a
  célhoz képest görbével, napi kalória, alvás, edzések száma —, ha még nem indult el vagy véget ért, a kártyája); a
  **Szakértők** kártya; végül az **Idővonal** (alvás, check-in, étkezések, edzés, sport, lefekvés
  időrendben). Korábbi napon csak Boop, a lapozósor és az Idővonal látszik.
- **Egy forma (2026-12-11):** Boop üzenete az egyetlen nyitott, keret nélküli jelenet. Alatta minden blokk festett
  kártya: lekerekített, a saját színével festve, bal felül sötét címke („SZOKÁSOK”, „RUTIN · 7. HÉT / 12”,
  „SZAKÉRTŐK · SZOMNOLÓGUS”), jobb felül a saját fényes ikonja — mint a Heti tanulás. Az Idővonal üveglista marad.
- **A teljes szélességű jelenetek** fent és lent lágyan beleolvadnak a háttérbe; csak rajzok, fotó nincs.
- **Kinézet (Kaja-minta, 2026-12-08):** minden kártya fényes üveg, a saját színével halványan színezve (Kaja zöld,
  Sport narancs, Egészségfigyelő zöldeskék), a fejében rajzolt, térbeli ikon. A Kaja kártyán a láng a kalóriát, a
  csirkecomb a fehérjét, a kenyér a szénhidrátot, az avokádó a zsírt jelöli, mindegyik alatt egy vékony fénylő csík
  mutatja, mennyi van meg a napi célból (pöttymátrix és feliratok nélkül). Az **idővonal** elemei a Kaja oldal
  elemeihez hasonlók: bal oldalon az időpont, mellette üveg kártyácska a saját színével, rajzolt ikonnal; az
  étkezéseknél a kalória és a fehérje ikonnal, az alvásnál az éjszaka pontszáma kis gyűrűben. Órarács nincs
  (tulajdonosi döntés), a még csak tervezett elemek halványabbak.
- **Pontszám lapok:** a számlapra koppintva nagy számlap (0 és 100 a két végén, közepén a szám és egy szó), a mai értékek kártyái, egy rövid magyarázat („Miért nincs
  adat?”, ha nincs), a nap idővonala és 30 napos görbék. A Regenerációnál az elmúlt 7 nap alvása, a nyugalmi
  pulzus és a „Miből jött össze” kártya, az Alvásnál az alvásidő és a mélyalvás, a Terhelésnél a lépés és az aktív kalória. Az értékkártyák és a
  „Miért nincs adat?” kártya a pontszám színével színezett üveg, a fejükben rajzolt ikonnal (az aktív energiánál
  a villám); az idővonal ugyanaz a Kaja-stílus, mint a Ma oldalon.

## Hogyan működik
A gyűrűk a szerver reggeli összefoglalójából jönnek, a görbék és az Egészségfigyelő a telefon Egészség adataiból
(az utolsó 30 nap). A saját normál sáv a te értékeid középső 60 %-a; az első 7 napban „még tanulja” felirat áll.
Ha a Regenerációhoz nincs elég adat, a gyűrű „Nincs mai adat”, és a lapja megmondja, mi hiányzik — sosem mutat kitalált számot.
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
