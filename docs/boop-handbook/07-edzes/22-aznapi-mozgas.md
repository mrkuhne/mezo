---
cim: Aznapi mozgás
szint: Funkció
terulet: Edzés
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 21-edzes-ful
szakasz: [Újratervezés]
osszefoglalo: Egy elmúlt nap minden edzése egy oldalon — az edzőtermi és az órával mért edzések külön blokkban, felül egy közös összesítő (mozgás, égetés, izom- és szívterhelés, dolgozó izmok) és a kereszthatások (evés és égetés).
---

## Mit csinál

**Hol nyílik:** az Edzés fülön egy elmúlt napot választasz (a hét sávjából vagy a naptárból), és ha aznap volt
edzés, a kártyán megjelenik az **Aznapi mozgás** gomb. A mai napon akkor jelenik meg, ha már van lezárt edzés
(ilyenkor a „Megnézem a mai eredményt” alatt, linkként). A naptárban azok a napok is pöttyöt kapnak, ahol csak az
óra mért edzést (például egy futást a Huawei-jel), és ezek is megnyithatók.

**Az oldal felülről lefelé:**

- **Fejléc** — vissza gomb, a dátum, a hét napjai (csak az edzéses napok koppinthatók, egy koppintás átvált arra a
  napra), alatta három szám: mennyit mozogtál (például „2 ó 18 p”), mennyit égettél, hány edzés volt.
- **Összesítő** — **Izomterhelés** (szettek × ismétlés × súly, az előző négy hét napjaihoz mérve) és
  **Szívterhelés** (percek × pulzuszóna) pöttysávval és egy szóval („könnyű”, „közepes”, „erős”); a dolgozó izmok
  testtérképen és listában, edzőtermi szett-számmal vagy „sport” jelöléssel.
- **Kereszthatások** — **Evés és égetés**: mennyit ettél, mennyit égettél, mi a különbség (például „Evett 2420 ·
  égetett 1010 → +1410 kcal.”); edzőtermi napon **Fehérje**: ha a cél alatt vagy, „Ma 96 g fehérje jött össze a
  150 g-ból: egy fehérjés vacsora segít a regenerációban.”, ha elérted, „ez elég a regenerációhoz” (a számok például).
- **Egy blokk minden edzésnek**, időrendben:
  - *Edzőterem*: a lezáráskor kapott csillagok és mondat, aktív és teljes idő, kalória (az óra mérte, ha van, különben
    becslés), megmozgatott súly; kinyitva az új csúcsok, az összevetés a legutóbbi azonos edzéssel (súly, ismétlés,
    idő), „Mennyire volt kemény” 1–10 (a hagyott ismétlésekből), a gyakorlatok sorozatonként. Ha az óra nem küld
    pulzust, ezt egy csendes sor mondja ki.
  - *Sport* (rögzített vagy órával mért): táv, tempó, idő, kalória, átlag- és csúcspulzus.
  - **Pulzus** (bármelyik blokkban, ha az Egészségben vannak pulzusminták az edzés idejére): a pulzusgörbe az öt
    pulzuszóna szaggatott vonalával és három időponttal; a **pulzuszónák** 5-től 1-ig, mennyi percet töltöttél
    mindegyikben (a leghosszabb sáv teljes szélességű); és a **pulzus-visszaállás** — mennyit esett a pulzusod az edzés
    utáni első percben, egy szóval („Kiváló” 30-tól, „Jó” 20–29, alatta „lassabban nyugszik meg”). Ha vannak minták,
    a szívterhelés is ezekből számol (percek × zóna), nem az átlagpulzusból.
- **Állapotok:** betöltés közben vázlat; ha nincs net, a legutóbb látott oldal (egy csendes „régebbi adat” sorral),
  vagy ha még sosem nyílt meg, „Ez még nincs itt” lap; hibánál „Újra” gomb; edzés nélküli napon „Ezen a napon nem
  volt edzés.”

**A lezárás második oldala** (2026-12-09-től) ugyanezt az edzőtermi blokkot mutatja, a nap rövid összesítőjével
(lásd: Edzéslejátszó); a pulzus rész ott is megjelenik, ha az órád küldött mintákat.

**A lezárás csillagai:** az edzés végén kapott csillagok és mondat mostantól a szerverre is elmennek, így ugyanazt
látod, bármikor visszanézed.

## Miért így

A tulajdonos 2026-12-09-én kérte: a lezárt edzést bármikor szépen vissza lehessen nézni, a napválasztóból, egy közös
oldalon, ahol minden edzésnek saját blokkja van és van egy közös összesítő a kereszthatásokkal; amit a Bevel tud,
amit a Huawei küld és amit az Apple Watch mér. A szimulátoros mintát „Mehet így”-gyel hagyta jóvá.

## Beállítások és adatok

- Az edzőtermi edzések a szerver edzésnaplójából (sorozatok, rekordok, csillagok), a sportok a sportnaplóból.
- Az órával mért edzések az Apple Health-ből (Huawei vagy Apple Watch); ha egy órás edzés egy rögzített edzéssel
  egy időben van, nem jelenik meg kétszer — a rögzített edzés kapja meg az óra kalóriáját.
- Az evés, az égetés és a fehérje a Kaja napi összesítőjéből jön; a szívterheléshez és a pulzuszónákhoz a születési
  dátum és legalább egy mérlegelés kell (a becsült csúcspulzus 220 − életkor).
- A pulzusminták ötperces csoportokban jönnek az Egészségből; a Huawei edzőtermi edzéshez általában nem küld ilyet.

## Mi jön még

- Egy napi „AI-mondat”, ami összeköti a napot (külön szelet).
- Kereszthatás a lefekvésről és a holnapról, amint elkészül a terhelés- és a regenerációszámítás (külön jegy).

## Ami kimarad

- Alvás és pulzus-variabilitás az oldalon — ezeknek saját oldaluk van.
- Megosztható kép, heti és havi trendek, link a Naplóba — most nem része.
