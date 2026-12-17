# Atlas · Zúzmara — 3. kör: fényalak és meleg színek

> **Jóváhagyás:** a tulajdonos 2026-12-17-én: „a 3. lenne a legjobb”, minden kék marad, a fehér melegebb, 5 visszatérő
> pasztell; fényalak, témánként egy szín, Ma és Test előbb.
> **Terv:** [`2026-12-17-atlas-zuzmara-fenyalak.md`](../../plans/2026-12-17-atlas-zuzmara-fenyalak.md). Jegy: `mezo-r36n9.439`.
> **Összehasonlítás:** `-zmClassic YES` visszahozza a 2. kör színeit és nagy képeit.
> Képek: `kepek/fenyalak-osszehasonlitas.png` (felül a 2. kör, alatta az új világos és sötét), `kepek/fenyalak-allapotok.png`.

## Színek

- **Alap és kártya:** hófehér helyett meleg törtfehér (világos mód). A kékek és a sötét mód éjkékje változatlan.
- **`ZMTopic`:** témánként egy pasztell, `wash` (felület), `ink` (jel, ikon), `glow` (fény az alakon).

| Téma | Pasztell | Hol |
|---|---|---|
| `sleep` | levendula | Ma: fej-fény · Test: alvás-kártya · Alvás: „Ami hatott rá” |
| `food` | barack | Ma: Étel · Étel: Minőség, tényezők ikonjai, étkezések jelei |
| `move` | menta | Ma: váll-fény, edzés-ikon · Edzés: Edzésterv, Egyedi edzés, Egyedi sport |
| `mood` | rózsa | Ma: Napló · Napló: könyv, események jelei |
| `energy` | vajsárga | Ma: a nap íve · Napló: energiagörbe |

- A `ZMTile(.topic(…))` beállítja a `zmTopic` környezeti értéket, így a csempén belül a készlet műszerei maguktól a téma
  tintáját kapják. **Gomb mindig kék**, pasztell csempén is.
- `watch` pirosabb, hogy ne keveredjen a barackkal. A `tinted` csempe tiszta jégkék (`ZM.ice`).
- Víz, súly és egészségérték kék marad.

## Fényalak (`ZMFigure.swift`)

- Arc és haj nélküli kék sziluett belső szintvonalakkal. A rajz saját: `python3 scripts/gen-zm-figure.py` süti a négy
  réteget (`body`, `rim`, `calm`, `wave`) a `Figure.xcassets` mappába. **Eltérés a tervtől:** a meglévő izomrajzból készült
  alak lyukacsos és göcsörtös lett, ezért új körvonal készült.
- `ZMFigureAnchor`: a fej, szív, mellkas, váll, has, csukló helye fejmagasság-egységben; teszt őrzi, hogy a testre essen.
- `ZMFigureLight`: fény egy vagy több helyen, 0–1 erővel. Csak ezek lélegeznek; csökkentett mozgásnál minden áll.
- **A belső időjárás az alakban:** energia = a fény ereje, hangulat = meleg vagy hűvös derengés, feszültség = nyugodt vagy
  hullámzó vonalak, fejtisztaság = pára a fej körül, kipihentség = az ég.

## Ma

`ZMMaHeroFrame` + `ZMMaHeroLights`: fej = alvás, szív = regeneráció, vállak = terhelés, a fény ereje a meglévő pontszám
(`dailyScores`). Pontszám nélkül az a hely sötét. Atlas mondata és a három számlap változatlanul koppintható.

## Test

- `ZMTestFigureHero` + `ZMBodyPoints`: legfeljebb négy **mért** érték (pulzus, HRV, légzés vagy véroxigén, csukló). Ami eltér a
  szokásostól, pirosan világít és elsőbbséget kap a helyén; az alakra nem tehető eltérés (például testzsír) szövegként áll alul.
- Egy érték koppintása a saját grafikonját nyitja az Egészségfigyelőn, a kép többi része az egész oldalt. A „9/9” jelzés a
  sarokban van, a külön kártya megszűnt. Összekapcsolás, töltés és „nincs adat” állapot itt él tovább.
- A legnagyobb betűméreteknél az értékek sorokként a kép alá kerülnek.
- Az alvás levendula kártya: óra, időtartam, pontszám, 14 éjszaka, „+”.

## Ellenőrizve

- App: 1129 teszt rendben. Készlet: 2090-ből két ismert, időzítésre érzékeny teszt bukott a teljes futásban
  (`storeStopsReadingPausedWhenTheTimedPauseEnds`, `theCachedWeekShowsBeforeTheFreshRead`), külön futtatva mindkettő rendben.
- Kontraszt: minden pasztell szövege legalább 4,5:1 világosban és sötétben (teszt).
- Képek: öt oldal világosban és sötétben a 2. körrel együtt; Ma és Test kis telefonon és a legnagyobb betűvel; Test eltérő,
  kapcsolat nélküli, töltő és múltbeli napon; Ma töltés közben és borult, szeles napon; mindkettő internet nélkül.
- Nyugalmi processzorterhelés a szimulátoron azonos a 2. körével. Csökkentett mozgásnál két képkocka bitre azonos.

## Nincs ellenőrizve

- Valódi telefonon a görgetés simasága és az alak fénye.
- Ma múltbeli napja: a próbaadatban nincs korábbi nap, a 2. kör nézete is csak a töltő állapotot mutatja.

## Következő kör, ha tetszik

Étel (a nap energiája tölti az alakot), Napló (a négy bejelentkezés íve az alak körül), Edzés (a gyakorlatok az izmokon),
bejelentkezés és bevezető. Ezeken most a hegyek maradtak.
