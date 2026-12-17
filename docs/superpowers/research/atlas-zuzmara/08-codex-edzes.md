# 08 · Codex-átvétel — Edzés (mezo-r36n9.439)

A Codex-makett (`kezdo.png` 4., `mely.png` 4., `edzes-lapok.png`, `extra.png` 5.) legjobb részei az Edzés oldalon, a
saját adatainkkal. Képek: `kepek/codex-edzes-*-{vilagos,sotet}.png`.

## Ami átjött

- **Rajzolt tárgyak.** A makett árnyalt acélkék súlyzója és futócipője az ő SVG-rajzuk alapján (gradiensek, csillanás,
  talajárnyék), és minden sportnak saját rajzolt tárgya: röplabda, foci, kosárlabda, teniszlabda + ütő, kerékpár,
  úszószemüveg hullámmal, csúcs zászlóval (túra), TRX-hevederek, kettlebell (cross), stopperóra (egyéb). Eddig a foci,
  a kosár és a tenisz is a röplabdát kapta. Ugyanaz a súlyzó / cipő ül az Egyedi edzés / Egyedi sport csempén.
- **A mai edzés és sport kártya** kicsi maradt (a tulaj kérése): név, rajz, indítás + naptár; a sportnál pipa. A naptár
  gomb a lejátszás gomb „családja" lett (ugyanaz a tinta, áttetsző korong) — sötétben sem szürke.
- **Gyakorlatok útvonalként.** Edzésnapon az ablak a hegyre vezető ösvény: a mai gyakorlatok számozott állomások, a
  kész fehér pipa, a következő glóriás, az ösvény a kész részig világít; jobb felül a kész / összes sorozat. Egy
  állomás azt nyitja, amit az „Indítás" (eligazítás, futó edzés, vagy kész napon az eredmény) — az eligazítás azt a
  gyakorlatot mutatja. Pihenőnapon, másik napon, terv nélkül az ablak a mezociklust mutatja, mint eddig.
- **Edzésterv csempe** útvonalas napon: név, „3. / 8" hét és szegmenssáv (kész hetek, a mostani erősebben, a
  pihenőhét szaggatva); egy koppintás a mezociklus.
- **Az Edzés-tájkép** a Ma kezelését kapta: magas, éles csúcsok jobbra (a legmagasabbra fut az ösvény), völgyi pára,
  erdős domb, tisztás, kunyhó. A régi alacsony második gerinc és az apró fák mentek.
- **Izomterhelés** (`extra.png` 5.): elöl-hátul test a heti terhelés szerint színezve, mellette csoportonként
  pöttyös sáv (terem rész, sport rész, pihent rész). Egy sorra koppintva a test kiemeli a csoportot.
- **Eligazítás fej** (`edzes-lapok.png` 1.): nagy cím, alatta idő / gyakorlat / sorozat / küldetés kis számokkal, az
  útvonal-ablak (állomásra koppintva választ), a kiválasztott gyakorlat neve + izom, sorozat · ismétlés · pihenő három
  számként, és a számozott választó a sorozat-szegmensekkel.

## Ami nem jött át, és miért

- „Áttekintés" gomb, felirat, időcsip a kártyán — a tulaj kifejezetten kivette.
- Százalékok az izomsorokon — a terhelés a hét saját csúcsához mért, nincs mögötte cél; a szám VoiceOverben marad.
- „Ezen a héten" váltó és a heti terhelés görbe — nincs napi bontású izomadatunk ezen az oldalon.
- Küldetések / érmek csempe, órás gomb az aloldalakon — a tulaj szabálya szerint soha.
- A lejátszó „Edzés közben" képernyője (`edzes-lapok.png` 2.) — nem készült el, lásd lent.

## Paritás

- Minden korábbi gomb megvan: Indítás / Folytatom / eredmény, Másik nap, Mégis a mai, Aznapi mozgás, sport rögzítése,
  Egyedi edzés / sport, Rutin / mezociklus építése, mezociklus megnyitása, Kardió / Izom tárcsák, Sport a héten,
  Mi van a termemben.
- A mezociklus heti oszlopai az útvonalas napon a szegmenssávban élnek; más napokon az ablakban, mint eddig.
- Az eligazítás minden eddigi része maradt (figyelmeztetés, Atlas mondata, küldetések, a nap sora, indítás); a
  „Miért ez?" lap változatlan. A kétszer kirajzolt hópehely-jel az Atlas-mondat előtt egy lett.
- Az ablak saját „ösvény-lámpái" (a motiváció időjárás-jele) Edzésen az útvonal világítására cserélődtek.

## A lejátszó (nem készült el)

A futó sorozat képernyője (nagy pipa-gyűrű a sorozatszámmal, súly és ismétlés léptetők, egy pipa) a `WorkoutPlayer`
(~2000+ sor, pihenő, technika, csere, rekord, óra-szinkron) egy `ZMLook.isOn` ágán készülhetne el, csak kinézetben. Ez
egy külön, biztonságkritikus szelet: saját tesztkör a pihenő- és naplózás-útvonalakra, és élő edzésen kipróbálva.
