---
cim: Testadatok és célok — vezetett beállítás, súlycél, Tanult alap, hétfői tanulás
szint: Funkció
terulet: Apple Health és adatok
allapot: Élesben
hol: [iPhone app, Háttérrendszer, Apple Health]
szulo: 00-attekintes
szakasz: [Test]
osszefoglalo: A Test fülön egy helyen adod meg és javítod a testadataidat, a súlycélodat három tempóval és az alvásod időpontját, egy rövid vezetett beállítással; látod, honnan jön a napi kalóriád, és hétfőnként egy kártya megmutatja, mit tanult az app a múlt héten.
---

> **Rutin (2026-12-09, rendbetéve 2026-12-10).** Ami a Rutinhoz tartozik, az itt csak látszik, nem szerkeszthető: a **Cél** kártya (célsúly, tempó, útvonal), az **Alvás** kártya (alvásigény, kelési vagy fekvési idő) és a **napi étkezések száma**. Ezek a kártyák nem gombok többé; alattuk egy kis „A Rutinban módosítod” gomb nyitja a Rutint. A Kaja részben a régi „Napi ritmus” sorból **Koffein-stop** lett — itt csak az utolsó koffein idejét írod át, az étkezések számát a Rutin adja. Az alján a „Megnyitom a Rutint” gomb. Szerkeszthető marad: a testadatok (nem, születési dátum, magasság, súlymérés, testzsír, életmód), a kaja-beállítások (makróarány, fehérjeszint) és a koffein-stop. A lefekvés-emlékeztető kapcsolója a helyén marad. Részletek: [Rutin](../04-terv/11-rutin.md).

## Mit csinál

- **Testadatok és célok kártya a Test fülön**, a Súly kártya alatt: a célod egy sorban (például „80 kg felé · Közepes tempó”),
  a mai kalóriaalapod és az alvásigényed. Ha valami hiányzik, kiírja („2 adat hiányzik”).
- **A Testadatok oldal**, amire a kártya visz:
  - felül a **napi alapod** (amennyit edzés nélkül égetsz), mennyire biztos, és egy sáv arról, hogyan áll össze a mai
    keret: alap + mozgás ± a cél;
  - **Cél**: fogyás, tartás vagy tömegnövelés, a célsúly, a tempó, heti hány kg, mikorra éred el, és egy kis útvonal
    a kezdéstől a célig;
  - **Tanult alap**: a képlet szerinti érték → a tanult érték, a ± kcal bizonytalanság, a múlt heti állapot
    (Tanul · Frissült · Stabil · Kitart) és az utolsó 12 hét görbéje;
  - **Testem**: nem, születési dátum, magasság, súly, testzsír, életmód (Ülő · Vegyes · Fizikai) — mindegyik
    egyenként javítható;
  - **Alvás**: az alvásigényed (az edzésből számolva) és a kelési vagy fekvési időd;
  - **Kaja beállítások**: egy koppintással a makróarány és a koffein-stop; a napi étkezések száma itt csak látszik (a Rutinból jön).
- **Vezetett beállítás** nyolc rövid lépésben: üdv → alapadatok → mai súly és testzsír → életmód → cél és célsúly →
  tempó (Kíméletes · Közepes · Gyors, mindegyiken a heti kg, a napi kalória és a céldátum) → alvás → összegzés.
  Bármikor újraindítható, mindig a mostani értékekkel kitöltve.
- **Hétfői kártya a Ma oldalon**: megmondja, mit tanult az app a múlt héten (például „Múlt héten 3 jó nap volt — az
  alap kitart”), és rákérdez a gyanús napra. A kártyáról nyílik a **Heti tanulás** oldal: a hét hét napja, melyik
  nap számított és melyik nem (és miért), „Teljes volt” / „Hiányos volt” jelölés, hogy mennyit változott az alap,
  és a korábbi hetek.

## Hogyan működik

1. A testadatokat a szerver tárolja. Az app minden mentéskor az összes testadatot együtt küldi el, így egy mező
   javítása sosem törli a többit.
2. Az alapadatokat (nem, születési dátum, magasság) és a legutóbbi testzsírt az Apple Healthből előtölti, ha ott
   megvan; mindig átírhatod.
3. A súlycél a háttérben az évadhoz tartozik. Az app az évad előnézetével számolja ki a három tempó napi kalóriáját
   és céldátumát, és a „Mentés” csak a célt és az alvás időpontját változtatja; az edzésterv nem változik. Ha
   közben valami megváltozott, újraszámol és megmutatja az új számokat.
4. A vezetett beállításban a testadatok lépésenként mentődnek; a cél, a tempó és az alvás együtt, a végén.
5. **A tanult alap**: az app a felírt evésedből és a súlytrendedből hétről hétre megtanulja, mennyit égetsz edzés
   nélkül. Egy nap kimarad a tanulásból, ha semmit nem írtál fel, vagy ha szokatlanul keveset (a szokásos napjaid
   60 %-a alatt — valószínűleg félig felírt). Ha egy héten 4-nél kevesebb jó nap vagy 2-nél kevesebb mérés volt, az
   alap kitart. Az első tanulásig 10 jó nap kell négy hét alatt; addig az oldal azt írja: „még gyűjtöm a napokat”.
6. Egy napot „Teljes volt”-nak jelölve akkor is számít, ha gyanúsnak tűnt; „Hiányos volt”-nak jelölve kimarad. A
   jelölés után az alap azonnal újraszámolódik, és az oldal megmutatja, mennyit változott.
7. A hétfői kártya addig látszik, amíg el nem rakod, vagy meg nem jön a következő heti.

## Miért így

- A tulajdonos kérte, hogy a testadatok és a célok egy helyen, a Test fülön legyenek, egy vezetett beállítással
  (Döntések: `d-2026-12-08-testadatok`).
- A tempót három kártyából választod, mert egy pillantásra látszik, mit jelent a tányéron és a naptárban.
- A hétfői kártya azért kell, mert a tanult alap korábban hetekig csendben állt, és erről nem lehetett tudni
  (`d-2026-12-08-heti-tanulas`).
- A kiszűrési szabály nem változott: ugyanannyi jó napot kér (heti 4-et), mint a legismertebb ilyen app.

## Beállítások

| Beállítás | Mit állít | Alapérték |
|---|---|---|
| tanulás kapcsoló (étel-beállítások, `learningEnabled`) | Be/ki kapcsolja a tanult alapot | be |
| `mezo.goal.expenditure.suspicious-ratio` | A szokásos napok hányad része alatt gyanús egy nap | 0,60 |
| `mezo.goal.expenditure.min-usable-days-per-week` | Ennyi jó nap kell egy héten a tanuláshoz | 4 |
| `mezo.goal.expenditure.min-weigh-in-days-per-week` | Ennyi mérés kell egy héten | 2 |
| `mezo.goal.expenditure.min-usable-days` | Ennyi jó nap kell négy hét alatt az első tanuláshoz | 10 |

## Adattáblák

| Tábla | Mit tárol |
|---|---|
| `biometric_profile` | Nem, magasság, születési dátum, testzsír, életmód |
| `weight_log` | A mérések |
| `season`, `goal` | Az évad és a súlycél (célsúly, tempó, céldátum) |
| `sleep_goal` | Alvásigény és a kelési / fekvési idő |
| `expenditure_estimate` | Hetente egy sor: a tanult alap, a bizonytalanság, a jó napok és a kihagyott napok |
| `intake_day_mark` | A „Teljes volt” / „Hiányos volt” jelölések |

## Mi jön még

Nincs tervezve további bővítés.

## Mi marad ki

- Mértékegység-váltás (font, hüvelyk): csak kg és cm.
- A hiányzó napok becslése: a felírás nélküli nap egyszerűen kimarad.
- Régebbi hetek részletes „miért” magyarázata: csak a legutóbbi hétről van; a régebbieknél az alap változása, a jó
  napok és a napok látszanak.
