---
cim: Az Edzés fül (új kinézet)
szint: Funkció
terulet: Edzés
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [Világos újrahúzás]
osszefoglalo: Az alsó sáv Edzés füle egy oldalon mutatja a hetet, a mai edzést, a mezociklust, a heti terhelést és az izmok terhelését; innen indul az edzés, a heti terv, a saját edzés és a sport rögzítése.
---

## Mit csinál

**Kaja-minta kinézet (2026-12-08):** az Edzés fül és minden mögötte lévő oldal (eligazítás, lejátszó, ünneplés,
eredmény, heti terv, mezociklus- és blokképítő) a Kaja-oldal üvegkártyáit és 17 kézzel rajzolt, térbeli ikonját
kapta. A működés nem változott.

**Az Edzés fül** (2026-12-07, a Világos újrahúzás S4 lépése). Felülről lefelé:

- **A hét napjai fent** — hétfőtől vasárnapig, mindegyiken a jele: kipipált kör = megvolt az edzés, üres narancs kör =
  tervezett, piros szaggatott kör = kimaradt, kis pötty = pihenőnap; alatta egy kék pötty, ha aznap sport is van.
  Egy napra koppintva a mai kártya azt a napot mutatja (múlt: mi volt / mi maradt ki; jövő: mi lesz). **Bal fent a
  naptár gomb** egy havi naptárt nyit, abból bármelyik nap kiválasztható (a mezociklus vége utáni napok zárva).
  Edzéses napon a kártyán az **Aznapi mozgás** gomb a nap teljes oldalát nyitja (lásd: Aznapi mozgás).
- **Mai edzés kártya** — fejében „3. hét · 2. nap” (például), a nap neve, a dolgoztatott izmok, három kis mező
  (kezdés · kb. hossz · gyakorlatok száma), alatta **Indítás** és **Másik nap**. Futó edzésnél „Folytatom”, kész
  edzésnél az eredmény. Az Indítástól minden ugyanúgy megy, mint eddig (eligazítás, lejátszó, ünneplés, eredmény).
- **Mezociklus kártya** — a futó mezociklus neve, hol tartasz („3. hét / 8”), a hetek oszlopai; koppintásra a
  mezociklus részletes oldala. Ha nincs futó mezociklus: „Mezociklus építése / indítása” kártya → a kezdőoldal
  (Új építése · Tervezett · Sablonok · Korábbiak, újra).
- **Heti terv készítése · Egyedi edzés · Egyedi sport** gombok (lent részletezve).
- **Terhelés a héten** — két narancs számlap (az app közös számlapja): **Kardió** (a hét sportterhelése) és **Izom** (a hét edzőtermi
  terhelése). A sáv az előző négy, terheléssel rendelkező hét átlagának 0,8–1,3-szorosa: alatta „Alacsony”, benne
  „Optimális”, fölötte „Magas”. Ha még nincs három ilyen hét, „Tanulom”.
- **Izmok terhelése** — nyolc csoport (Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs), mindegyik egy kis,
  a csoportra vágott testtérképpel, „NN % terhelés” felirattal és egy tízpöttyös sávval: narancs = edzőterem,
  kék = sport, a szürke maradék a kipihent rész. A szám azt mutatja, **mennyire fáradt most** az izom: az elmúlt hét
  minden edzése és sportja hozzáad, és idővel lecseng (edzőterem 48 óra, sport 36 óra alatt feleződik); 100 % nagyjából
  egy kemény alkalom friss terhelése (például egy edzés után közvetlenül), két nappal később kb. a fele. Ha a szerver
  épp nem érhető el, a kártya a hét összesített terhelését mutatja.
- **Sport kártya** — a hét sportjai (megvolt / tervezett / kimaradt), alul **Sport rögzítése**.

### Heti terv készítése

Egy oldal, ahol összerakod a hetet. Fent hétváltó (ez a hét, jövő hét, előző hetek). **Edzőterem** kártya: a futó
mezociklus (vagy „építés / indítás”), és **Mikor mész edzeni** — a hét napjai kapcsolóval és időponttal (ezt menti a
szerver heti edzésidőként). Alatta **a hét napjai**: mindegyiken az aznapi edzés (a mezociklusból, vagy a heti
edzésidőből) és a sportok. A „+” gomb egy napon: **Edzőterem ezen a napon** · **Sport minden héten ezen a napon** ·
**Sport csak ezen a héten**. Egy sorra koppintva szerkeszthető vagy törölhető.

### Egyedi edzés

A saját, mezociklustól független edzéseid listája: **Indítás** azonnal elindítja ugyanazzal az eligazítással és
lejátszóval, **Szerkesztés** a nevét és gyakorlatait módosítja, **Új saját edzés** → név + gyakorlatok a
gyakorlatlistából (mindegyik 3 × 8–12 munkasorozattal indul). Törölni a szerkesztőből lehet.

### Egyedi sport

A meglévő sport-rögzítő lap: egy alkalmi sportot rögzít (sport, mikor, mennyi ideig, mennyire volt nehéz).

## Miért így

A tulajdonos 2026-12-07-i döntései a szimulátoros mintán (hat kör): a hét fent maradjon, minden fülön legyen naptár
gomb; a mai kártya tagolt legyen és ne legyen benne gyakorlatlista; a terhelés Bevel-szerű számlapokon, a mi
narancsunkban; az izmoknál csak a releváns testrész látsszon, egy sávval, ahol a terem és a sport összeadódik; a
gombok csendesek, több a térköz, minden kártyának saját színárnyalata; a sötét alap szürkébb (#202125) minden fülön.

## Beállítások és adatok

- Heti edzésidők: a szerver heti edzőterem-időpontjai (napok + óra).
- Saját edzések: a szerver saját edzés listája (név + gyakorlatok).
- Sportok: a meglévő heti sportrend és az egyszeri sportesemények.
- A számlapok a heti terhelés-összesítőből, az izmok a „most mennyire fáradt” szerverolvasásból számolnak.

## Mi jön még

- Saját edzést egy adott napra tenni — ehhez szerveroldali változás kell (külön jegy).

## Ami kimarad

- Más hetek a felső sávban csak pihenőjelet mutatnak (a szerver heti áttekintése csak az aktuális hétre szól).
