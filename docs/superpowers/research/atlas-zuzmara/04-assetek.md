# Atlas · Zúzmara — képek, eszközök, költség

## 1. Döntés

A referencia téli tájképei „ablakként” jelennek meg a csempékben. A kísérlet ezeket **kódból rajzolt jelenetként**
készítette el (`ios/BoopKit/Sources/BoopDesign/Zuzmara/ZMScenes.swift`), nem generált fotóként:

- a képgeneráló szolgáltatás kulcsához ebben a munkamenetben nem volt hozzáférési engedély (a kulcs egy másik projekt
  beállításfájljában van; a gép biztonsági szabálya ezt megállította) — a tulajdonos külön engedélyével pótolható;
- a rajzolt jelenet élesen skálázódik minden méreten, **saját éjszakai változata** van a sötét módhoz (egy generált
  fotóhoz két képet kellene készíteni), nincs letöltendő fájl, és egy családként garantáltan egységes;
- a kép betöltő (`ZMWindowArt`) már most előnyben részesíti a `zm-<oldal>` nevű képet, ha bekerül a csomag
  erőforrásai közé — vagyis generált képek később kódmódosítás nélkül cserélhetők be.

Emberi alakot vagy testtérképet a kísérlet nem rajzolt (a meglévő komponensek maradtak), ezért férfi/női változatra
nem volt szükség.

## 2. Eszközlista (manifest)

| Azonosító | Hol | Leírás | Technika | Arány | Szín mód | Méret | Verzió | Költség | Tartalék |
|---|---|---|---|---|---|---|---|---|---|
| `zm-ma` | Ma — Atlas üzenete, pontszám-részletoldal | hajnal a gerincek felett, lapos nap, lucfenyő-sor, zúzmara csillogás | `Canvas`, rajzolt | bármely (csempéhez igazodik) | világos: hajnal / sötét: hold | vektor | 1 | 0 USD | — (ez maga a tartalék) |
| `zm-etel` | Étel ablak | védett völgy nyírfákkal, szelíd dombok | ua. | ua. | ua. | vektor | 1 | 0 USD | — |
| `zm-naplo` | Napló ablak | alkonyat befagyott tó felett, hold, első csillagok, tükröződő fenyők | ua. | ua. | ua. | vektor | 1 | 0 USD | — |
| `zm-edzes` | Edzés ablak | éles csúcsok, felvezető ösvény | ua. | ua. | ua. | vektor | 1 | 0 USD | — |
| `zm-test` | Test ablak | csendes köd a tó felett, halvány tükröződés | ua. | ua. | ua. | vektor | 1 | 0 USD | — |
| `ZMGlyph` (34 jel) | fülek, gombok, sorok | saját vonalikon-család, 24-es rács | `Shape` | 1:1 | a tinta színét veszi fel | vektor | 1 | 0 USD | — |

## 3. Költségnapló

| Dátum | Tétel | Modell | Darab | Költség |
|---|---|---|---|---|
| 2026-12-13 | — (generálás nem történt) | — | 0 | **0,00 USD** |
| | **Összesen** (keret: 1,00 USD) | | | **0,00 USD** |

## 4. Ha a tulajdonos engedi a generálást

Terv a keretből: 2 próbakép a stílushoz (egy család), ellenőrzés, majd a maradék 3 + éjszakai párok — kb. 10 kép,
becsült költség 0,20–0,35 USD. A fájlok a `BoopDesign/Resources/Zuzmara/` mappába, `zm-<oldal>` és
`zm-<oldal>-ejjel` néven kerülnének; ez a lista és a költségnapló bővülne.

## 5. 2. kör (2026-12-13)

Az időjárás-rétegek (nap, hold, felhő, hó, szél, köd, hajnal, ösvény, kivilágított házikó, alpesi izzás, fagycsillogás), a hét időjárás-jel, a vonalkód, az óralap, a hegygerinc, a kerek ablak és a felszerelés-jelek mind kódból rajzoltak. Új kép vagy fájl nem került be. **Költés: 0 USD.**
