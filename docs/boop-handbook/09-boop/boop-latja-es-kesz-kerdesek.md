---
cim: Boop látja és Ma kérdezheted
szint: Kis funkció
terulet: Boop
allapot: Részben kész
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [B3]
osszefoglalo: A Boop fül tetején tény-csíkok mutatják, mit lát most Boop, alatta legfeljebb három kész kérdés a mai naphoz.
---

## Mit csinál
> 2026-12-09: az új chatben a „Boop látja” tény-csíkok kikerültek; a kész kérdések az üres beszélgetésben maradtak (lásd *A Boop fül - beszélgetés Booppal*).

- **„Boop látja · most”**: vízszintesen görgethető csíkok, például: alvás a tegnapihoz képest, HRV a szokásoshoz képest,
  mai sport és időpontja, hány kitöltés volt és mi az utolsó energia, megevett kalória a célból, a nap célja, hátralévő
  naptár.
- **„Ma kérdezheted”**: legfeljebb három kérdés, egy koppintással elküldhető.

## Hogyan működik
- A csíkokat a háttérrendszer adja ugyanabból a napi blokkból, amit a chat modell is kap.
- **Elmúlt napok (2026-12-14):** a mai blokk mellé Boop minden válasznál megkapja az **előző 3 nap** edzéseit és
  sportját (például „tegnap: Pull nap 62 perc; tegnapelőtt: röpi 90 perc”), és amiből ma még nincs semmi beírva
  (alvás, étel, kitöltés), annak az **utolsó beírt értékét a dátumával**. A legutóbbi súlymérést mindig látja. Ami 14
  napnál régebbi, azt nem kapja meg. Egyedi edzés összerakása előtt ráadásul megnézi az elmúlt hét edzésnaplóját és a
  regenerációt, és az elmúlt két napban edzett izmokat nem terheli újra nehézre.
- **Háttér (2026-12-14):** minden válasznál a hosszabb távú állapotodat is látja: testadatok, legutóbbi mérés és
  súlytrend, a célod, a Rutin, a kapacitásod, az életcéljaid, a mezociklus állása, a **kímélő mód** (beteg, sérült,
  úton, és hányadik nap) vagy a visszatérés utána, a napi szokásaid és a gyógyszered ciklusa. Eddig ezeket csak
  akkor látta, ha külön rákeresett.
- A kész kérdéseket **egyszerű szabályok** választják, nem AI. Például: ha a HRV a szokásos alatt van vagy rövidebb volt
  az alvás → „Miért vagyok fáradtabb, mint tegnap?”; ha ma edzés van → „Mennyit egyek az edzés előtt?” és „Mire figyeljek
  ma az edzésen?”; ha holnap edzés vagy verseny → „Mikor és mit egyek, hogy holnap jól menjen?”; különben „Hogy alakul a
  napom?”.

## Miért így
Az átláthatóság: amit a sáv mutat, az az, amit Boop lát. A szabály alapú kérdések ingyenesek és kiszámíthatók (tervezői
döntés, a tulajdonos ellenőrzésére jelölve).

## Beállítások
Nincs.

## Adattáblák
Nincs — a csíkok minden megnyitáskor frissen készülnek.

## Mi jön még
Nincs külön tervezve.

## Mi marad ki
AI-val generált kérdésjavaslatok — B3-ban szándékosan nem.
