---
cim: A Rutin oldal
szint: Funkció
terulet: Terv
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [B2, B6]
osszefoglalo: Az alsó sáv második helye — egy pillantással látod, hol tartasz a Rutinban, mi mire hat, és innen módosítod a tervet.
---

> **Rutin (2026-12-09).** Az itt leírt Rutin oldal helyét a **Rutin oldal** vette át (a Ma tetején lévő Rutin kártyáról nyílik); a módosítás és a lezárás is ott van. Részletek: [Rutin](../04-terv/11-rutin.md).

## Mit csinál
A **Rutin** oldal váltotta a régi Terv keretet (a régi oldal a mai súlyt, a mai edzést és egy pénz-kártyát mutatott; ezek
helyett most a Rutin látszik, a pénz pedig a saját Pénz oldalán van). Az oldal tetején négy fül: **Rutin · Menü · Lista ·
Hatás**, a jobb felső sarokban a **Szabályok**.

**A fej:** a gömb annyira telt, ahányadik hétnél tartasz (például „Őszi fogyás · 12 hétből a 7.”), alatta egy rövid ítélet:
„Jó úton vagy”, „Lassabban megy a tervezettnél”, „Gyorsabban megy”, súlytartásnál „Tartod a súlyod” vagy „Kicsit kijjebb
mentél a sávból”, kevés mérlegelésnél pedig az, hogy még nincs elég adat.

**A Rutin fül blokkjai:**
1. **Mi mire hat** — négy gömb (Edzés, Étel, Alvás, Súly) és a köztük futó kapcsolatok. Egy gömbre koppintva kiemelődik, és
   kiírja, mire hat (például „Edzés → Étel · edzésnapon +170 kcal”). Ahol még nincs számolt érték, azt mondja, nem talál ki számot.
2. **Súly** — a súlytrend görbéje a célvonallal, a mostani naptól szaggatottan a terv; súlytartásnál egy sáv (például ±1 kg).
3. **A Rutin terve** — négy sor: edzésblokk és sportnapok · edzésnapi és pihenőnapi kalória + fehérje (és ha van olyan nap,
   amikor edzőterem és sport is van, annak a nagyobb kerete: „edzés + sport napon 2790 kcal”, például) · alvásigény és
   lefekvés · cél és céldátum.
4. **Hogy megy** (2026-11-21 óta) — az elmúlt hét, tegnapig, egyszerű számokkal, pontszám nélkül: például „4 / 5 napon
   belefértél a keretbe”, „3 / 4 edzés megvolt”, „1 / 2 sport megvolt”, „4 / 7 éjjel aludtál eleget”. Az edzés és a sport
   külön számít: ha egy napon edzőterem és röplabda is van, az két alkalom (2026-11-21 óta). Amit nincs mivel mérni (például nem volt
   tervezett edzés), az a sor kimarad — sosem ír „0 / 0”-t. Alatta egy sor megmondja, hány kímélő nap maradt ki („1 kímélő nap nem
   számít bele.”, például). Ha még semmit nem lehet értékelni, a blokk nem jelenik meg.
5. **Amit Boop észrevett** (2026-11-21 óta) — legfeljebb három észrevétel, mindegyik csak elég adat után:
   - ha a valódi égetésed legalább 50 kalóriával eltér attól, amivel a terv számolt („Kevesebbet égetsz, mint gondoltuk”,
     például);
   - ha az elmúlt két hónapban a 7 óránál rövidebb éjszakák után érezhetően többet (vagy kevesebbet) ettél („Ha 7 óránál
     kevesebbet alszol, másnap átlagosan 280 kcal-lal többet eszel.”, például) — fogyásnál hozzáteszi, hogy a jobb alvás is
     segít fogyni;
   - „Erre figyelek”: amire a terv figyelmeztet (például az erő megtartása vagy egy izom heti munkája).
   Ugyanez a rövid éjszakás szám jelenik meg a „Mi mire hat” térképen az Alvás → Étel kapcsolatnál.
6. **Következik** — a könnyebb edzéshetek és a Rutin vége.
7. Gombok: **Módosítás** és **Új Rutin**.

**Menü:** a jövő heti menü hét napkártyán, jóváhagyással és cserével — lásd [Heti menü](09-heti-menu.md). **Lista:** a
jóváhagyott menü bevásárlólistája — lásd [Bevásárlólista](07-bevasarlolista.md). **Hatás:** a kísérletek — egy fut egyszerre, Boop is
javasolhat, az eredmény őszinte — lásd [Hatás — kísérletek](08-hataskovetes.md).

**Szabályok:** kapcsolók — „Csak kevéssé feldolgozott ételek”, „Vasárnap este kérem a jövő heti menüt”, „Könnyebb edzéshéten
ne fogyjak”, „A valódi égetésemmel számoljon”, „Ajánljon kísérletet, ha valami újat kezdek” —, alattuk a kiválasztott receptek
száma, a blokk, az alvásigény („az edzésből számolva”) és a súlycél.

**Új Rutin:** öt lépés — a cél (Fogyás / Súlytartás / Izomépítés), az edzés, az étel, az alvás, összesítve —, előre kitöltve a
mostani célodból, edzésblokkodból, heti napjaidból és alvásodból. „Indulhat a Rutin” indítja, „Később” bezárja.

**Ha még nincs Rutinod:** „Indítsunk egy Rutinot” — Boop elmondja, mi a Rutin, és hogy már összeállított egy javaslatot; a
„Megnézem” gomb az Új Rutinra visz.

## Hogyan működik
1. Az oldal egyetlen összesítést kér a háttérrendszertől, ami minden számot kiszámol (fej, térkép, súly, terv, következő események).
2. Az utolsó összesítést a telefon megjegyzi. Internet nélkül azt mutatja, az adat korával (például „5 órás adat”); módosítani
   ilyenkor nem lehet, a gomb jelzi, hogy internet kell. Két hétnél régebbi mentett adatot nem mutat.
3. Ha nincs aktív Rutin, az üres állapot jelenik meg — ez nem hiba.
4. Az Új Rutin lépései alatt Boop folyamatosan kiszámolja, mivel járna a Rutin; semmi nem mentődik, amíg meg nem nyomod az
   „Indulhat a Rutin” gombot.
5. **A „Hogy megy” számai** a háttérrendszer egyetlen napi ítéletéből jönnek. Egy nap étele akkor számít, ha már elmúlt,
   nem kímélő nap, és rögzítettél aznap ételt; akkor „fért bele”, ha legfeljebb 10%-kal tér el az aznapi kerettől (felfelé
   vagy lefelé). Az edzésnél minden tervezett alkalmat külön néz: a heti edzőtermi napot, a sportnapot és a blokk futását. Egy
   nap lehet edzésnap, sportnap, **edzés + sport nap** (két alkalom) vagy pihenőnap. Egy alkalom akkor van meg, ha aznap
   ugyanabból a fajtából rögzítettél valamit (egy röplabda nem pótolja az edzőtermet). Az alvásnál a Rutin alvásigényét
   nézi (15 perc türelemmel); a mai éjszakát sosem értékeli. A kímélő nap minden számból kimarad; egy indokkal kihagyott
   alkalom csak maga marad ki — a nap másik alkalma, az étele és az éjszakája számít.
6. **A heti étel-összeg** (a Módosításnál „Heti összesen”) minden napot a saját keretével ad össze: az edzés + sport napot a
   két alkalom együttes energiájával, ahogy az étkezési napi cél is mindkét rögzített alkalmat beszámolja.

## Miért így
- A Rutin az alsó sáv egyik helye, nem egy a gyűrűből nyíló szoba, ezért nincs saját alsó sávja (két sáv egymás fölött zavaró
  lenne); a fülek felül vannak.
- Minden szám a szerverről jön, és ahol nincs mögötte számolás, ott nem írunk ki semmit (szabály: nincs kitalált szám).
- A színvilág az „esti lila ég” — a Rutin a test útjáról szól.
- A „Hogy megy” összesítés, nem pontszám: nem minősít, csak megmutatja, mi történt; a betegség nem rontja, és egy indokolt
  kihagyás sem számít elmaradt edzésnek.
- Egy észrevétel csak akkor jelenik meg, ha van mögötte valódi számolás — nincs kitöltő szöveg.

## Beállítások
Nincs külön beállítása; a szabályokat lásd [A Rutin](06-terv-csomag.md) oldalon.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `season` | Az aktív Rutin, amit az oldal mutat |
| `goal` | A súlycél és a motor számai |
| `weight_log` | A súlygörbe mérései |

## Mi jön még
- Korábbi Rutinok oldal, és a mostani súlyod az Új Rutin első lépésében.

## Mi marad ki
Egy ismert korlát: a „Hogy megy” a tervezett edzésnapokat a **mai** heti beosztásból olvassa, így ha átírod a heti napokat,
az elmúlt napok is az új beosztás szerint látszanak. A régi Terv oldal pénz-kártyája (a pénz a Pénz oldalon van) és a „mai edzés” kártya (az a Ma oldalon és az Edzés szobában látszik).
