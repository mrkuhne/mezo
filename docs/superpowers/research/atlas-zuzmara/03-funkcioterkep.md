# Atlas · Zúzmara — információs térkép és funkcióáthelyezések

> Alap: `origin/main` `ebdd02570`. Oldalankénti tételes paritás: `paritas-ma.md` (lent, 6. pont),
> `paritas-etel.md`, `paritas-naplo.md`, `paritas-edzes.md`, `paritas-test.md`. A korábbi állapot leltára: `audit/`.

## 1. A teljes térkép

```
ATLAS
├─ Alsó sáv (minden fő oldal alján; belső oldalon elrejtve, ahogy eddig)
│   ├─ [Ma] [Étel] [Napló] [Edzés] [Test]      ← öt egyenrangú fül, ebben a sorrendben
│   ├─ (Atlas)                                 ← beszélgetés Atlasszal (eddig: „Kérdezd Boopot” sor)
│   └─ (+)                                     ← gyorsrögzítés (eddig: „Rögzítés” fül) — ugyanaz a panel
│   összecsukva görgetéskor: (aktív fül) [Kérdezd Atlastól · mikrofon] (+)
│
├─ Közös fejléc minden fő oldalon, egyetlen rövid sor: ATLAS · („Vissza ma” másik napon) · naptár · beállítások;
│   közvetlenül alatta a hétsáv (oldalanként saját jelekkel). Nincs oldalcím és dátumsor, görgetéskor sem
│   (tulajdonos, 2026-12-13); a kiválasztott napot a hétsáv mutatja, a hangfelolvasó az oldalt és a napot is kimondja.
│   közös kiválasztott nap: egy oldalon választott nap a többin is az lesz (Ma, Napló, Test a mai napnál nem megy tovább;
│   Étel és Edzés előre is lapozhat)
│
├─ Ma        fókusz: Terhelés · Regeneráció · Alvás  → pontszám-részletoldal (Zúzmara)
│            Atlas üzenete (ablak) → beszélgetés · „Atlas a tegnapodról” → napértékelés lap
│            A heted / Heti tanulás → heti oldalak · A mai napod: Étel · Edzés · Egészségfigyelő → fülek
│            Szokások → szoba / varázsló / rögzítés · Rutin → Rutin oldal / varázsló · Szakértők → oldal / mai lap
│            Idővonal · naptár lap · fiók
├─ Étel      (az eddigi Kaja szoba, most fő fül) nap pontszáma → pontszám-részletoldal (Zúzmara) · minőség ·
│            vércukor · keresés · menü / lista · célok · makrók · nettó energia · vércukorgörbe · tényezők ·
│            órarács „+” → minden eddigi aloldal
├─ Napló     négy bejelentkezés (Pótlom, Most kitöltöm, válaszok) · „Atlas a napról” (múlt nap) · átlagok ·
│            víz / koffein / alkohol / kiegészítők / sport · napló → napló-lap (Zúzmara) · automatikus sorok
├─ Edzés     a mai blokk (Indítás → edzés előtti áttekintés (Zúzmara) → lejátszó; Folytatom / eredmény /
│            másik nap / aznapi mozgás) · mezociklus vagy építés · egyedi edzés / sport · a heted (kardió,
│            izomterhelés, sport) · izmok terhelése · terembeállítás · naptár
└─ Test      Alvás (Részletek → Alvás szoba, Rögzítés) · Súly → Súly szoba (Zúzmara: Ma · Test · Napló) ·
             Testadatok (Megnyitom, Mérés) · Egészségfigyelő · beállítási javaslat ·
             testösszetétel / szív és légzés / erőnlét trendjei
```

## 2. Előtte → utána (ami helyet váltott)

| Funkció | Előtte | Utána | Miért |
|---|---|---|---|
| Étel / Kaja | szoba a Ma „A mai napod” kártyájáról, chat-kártyáról, „+”-ból | **ötödik fő fül** („Étel”), a Ma kártyája ide visz | a master prompt öt egyenrangú oldalt kér; a leggyakrabban használt szoba |
| Rögzítés „+” | a rendszer sávjának kiemelt jobb oldali „füle” | külön kör a sáv jobb végén; összecsukott sávban is marad | ugyanaz a panel, ugyanannyi koppintás |
| Kérdezd Boopot | sáv feletti kiegészítő sor | **Atlas-érme** a sávban; összecsukva „Kérdezd Atlastól” mező mikrofonnal | kevesebb hely nyugalomban, nagyobb cél görgetés közben |
| Dátum | oldalanként saját naptárgomb és hétsáv, saját kiválasztott nap | egy közös fejléc, egy hétsáv-komponens, **egy közös kiválasztott nap** | egységes napváltás; minden oldal tartja a saját szabályát |
| Fiók és beállítások | Ma fejlécének jobb sarka | **minden fő oldal fejlécén** a beállítás-érme (ugyanaz a fióklap) | a tulajdonos kérése: app neve, naptár, beállítások egy sorban |
| Ma tetején a három mutató | világító hero-panel | pala fókuszcsempe, fagytüske-tárcsák | a referencia kék/fehér ritmusa |
| Atlas üzenete | festett jelenet-kártya | téli ablakcsempe, serif dőlt hang | egy ablak oldalanként |
| „A mai napod” | 3 lapozható kártya | bento: Étel + Edzés pár, alatta Egészségfigyelő | egy pillantásra mind a három, lapozás nélkül |
| Szokások, Szakértők, Rutin, A heted | festett kártyák | tejcsempék ugyanazokkal a gombokkal; heti kártyák pala csempén | színfolt helyett hierarchia |

Nem lett funkció törölve, és nem lett új funkció kitalálva. Oldalanként egy mélyebb oldal kapta meg a Zúzmara
kinézetet (Ma: pontszám-részletoldal · Étel: pontszám-részletoldal · Napló: napló-lap · Edzés: edzés előtti áttekintés ·
Test: Súly szoba). A többi mélyebb oldal (a többi szoba, lap, varázsló, a lejátszó) a régi kinézetben nyílik — ezek
átrajzolása a jóváhagyás utáni szakasz (master prompt §26). Két apró kiegészítés került be, mindkettő meglévő
betöltést hív: lehúzásos frissítés az Edzés és a Test oldalon.

## 3. Megőrzött útvonalak

- Minden `ShellPage` (szoba, pontszám, beszélgetés, Testadatok, A heted) ugyanúgy a fül saját veremére kerül;
  csúsztatva vissza működik; belső oldalon a sáv eltűnik.
- Értesítés / mélylink (`RitmusRouter.destination`) → `shellPlace(for:)` → ugyanoda; az edzésre kérés (`workoutAsked`)
  az Edzés fülre visz.
- Chat-kártyák képernyőnevei: `ma`, `naplo`, `edzes`, `test` → fül; **`etel` → Étel fül**; `lista`, `menu` → az Étel
  heti oldala aloldalként (mint eddig); `alvas`, `suly`, `testadatok`, `a_heted` → mint eddig.
- `RoomEntry(.fuel)` aloldal nélkül → az Étel fül (nem nyit második példányt).
- Gyorsrögzítés panel, fiók lap, összes lap/fedőlap a `ShellView` szintjén változatlan.
- Kikapcsolt kísérletnél (`-look` nélkül) a régi keret és oldalak futnak, érintetlenül.

## 4. Közös nap — szabályok oldalanként

| Oldal | Múlt | Jövő | Hétsáv jele |
|---|---|---|---|
| Ma | aznapi összefoglaló (szerverről), csak az aznapi blokkok | nem | karika: van napértékelés; ma: a Terhelés íve |
| Étel | igen | igen (menü) | a nap pontszáma íves gyűrűként |
| Napló | igen (8 napos szerkesztési ablak, mint eddig) | nem | pipa: kész nap; ma: a bejelentkezések íve |
| Edzés | igen | igen (tervezett edzés) | karika: tervezett · teli pötty: kész · íves gyűrű: fut · halvány jel: elmaradt |
| Test | igen | nem | pipa: mérés napja |

## 5. Fenntartott helyek az Atlas Intelligence programnak

A program szerveroldala külön ágon él (`feat/atlas-intelligence`), éles végpontja nincs; ebben a kísérletben **nincs
hozzá hívás, mock adat sem a valódi útvonalon**. A helyek, ahová illeszkedik:

| Képesség | Hely a Zúzmarában |
|---|---|
| Adaptive Dashboard | Ma blokksorrendje: `maSections` (egy függvény) — a szerver sorrendje ide kötődik |
| Living Interface | a fókuszcsempe (állapotszín, finom fény) |
| Cinematic Navigation | a meglévő nagyítás-átmenet csempe → oldal |
| Generative UI | a csempekészlet (a blokk-típusok `ZMTile` + műszerek) |
| Digital Twin / Discoveries / Intelligent Review | Ma „A heted” és Szakértők csempéi |
| Agent actions | a beszélgetés (Atlas-érme) — a meglévő chat-kártyák útvonalai már az öt fülre képeznek |
| Vision | a „+” panel fotós ajtaja |
| Personal Experiments | Szakértők csempe kísérlet-vonássora |

## 6. Ma — tételes paritás (a többi oldalé a saját fájljában)

| Eddigi elem (audit/01-ma.md) | Hol van most |
|---|---|
| Három mutató + részletoldal, múlt napon letiltva | fókuszcsempe; koppintás → Zúzmara részletoldal |
| Atlas üzenete → beszélgetés | ablakcsempe |
| Tegnapi értékelés → lap | „Atlas a tegnapodról” csempe az ablak alatt |
| Heti tanulás (Megnézem / Rendben) | pala csempe, mindkét gomb |
| A heted (Kezdjük / Folytatom, sorozat) | pala csempe |
| A mai napod: Kaja (kcal, makrók, pont), Sport (cím, idő, Indítás/Kész, lépés), Egészség (összegzés vagy ok) | bento: Étel csempe, Edzés csempe, Egészségfigyelő csempe — minden adat és hiány-ok |
| Szokások: két lánc, sorozat, „Most jön” + Megvan / Rögzítem, tökéletes nap, várakozás, üres → varázsló, láncok befejezése, nincs net | Szokások csempe, minden ág |
| Rutin kártya (5 állapot) és futó Rutin jelenete | Rutin csempe / Rutin jelenet csempe |
| Szakértők: vezető kártya, Igen/Nem, Döntök, Válaszolok, Megnézem a próbát, reggeli kérdés, +N további, oldal, mai lap | Szakértők csempe, minden gomb és lap |
| Idővonal | Idővonal csempe |
| Hiba / nincs net / üres (nincs összekötve, szinkron, tanulás) | hibacsempe „Újra”, üres csempe a meglévő teendővel |
| Naptár lap, múlt nap, „Vissza a mai napra”, fiók | fejléc: naptár- és beállítás-érme, „Vissza ma”, hétsáv |
| Frissítés visszatéréskor, húzásra frissítés | megvan (húzásra frissítés új) |
