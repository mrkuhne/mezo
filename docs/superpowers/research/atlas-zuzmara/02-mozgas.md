# Atlas · Zúzmara — mozgásrendszer

Kód: `ZMMotion` (`ZMSurface.swift`), `ZMNavBar.swift`, `ZMChrome.swift`, `ZMShell.swift`. Elv: **a mozgás mindig
magyaráz** (honnan jött, hová ment, mi változott) — díszítő animáció nincs, és semmi nem akadályozza a koppintást.

## 1. Tokenek

| Token | Érték | Sáv (master prompt) | Használat |
|---|---|---|---|
| `tap` | snappy 0,14 s | mikro 100–180 ms | nyomás, kapcsoló |
| `component` | spring 0,28 / 0,86 | komponens 180–300 ms | csempe állapot, kibontás |
| `navigation` | spring 0,38 / 0,82 | navigáció 250–400 ms | sáv-összecsukás, fülváltás, fejléc |
| `reveal` | easeOut 0,32 s + 40 ms lépcső (max. 6) | komponens | a tábla első megjelenése |
| `numeric` | smooth 0,45 s + `numericText` | komponens | változó számok |
| `chart` | easeInOut 0,6 s | navigáció felső széle | tárcsa- és vonalrajzolás |
| `still` | easeInOut 0,2 s | — | Reduce Motion helyettesítő |

Minden rugó megszakítható (SwiftUI spring): görgetés vagy koppintás közben irányt vált, nem várja meg a végét.

## 2. A 20 mozgásélmény állapota

| # | Élmény | Állapot | Hol |
|---|---|---|---|
| 1 | Alsó sáv összecsukása görgetésre (fülek → aktív fül érméje, Atlas → „Kérdezd Atlastól”) | **kész**, megszakítható, hiszterézissel | `ZMNavBar` + `ZMShell.scrolled` |
| 2 | Visszanyitás felfelé görgetésre / az érmére koppintva | **kész** | ua. |
| 3 | Aktív fül jelölő csúszása | **kész** (`matchedGeometryEffect`) | `ZMNavBar` |
| 4 | Fülváltás: oldalirányú 28 pt eltolás + áttűnés a sorrend szerint | **kész** | `ZMShell` |
| 5 | Kiválasztott nap érméje csúszik a hétsávon | **kész** | `ZMWeekStrip` |
| 6 | Hétváltás söpréssel | **kész** (+ VoiceOver-műveletek) | `ZMWeekStrip` |
| 7 | Fejléc összehúzódása görgetéskor (vékony sáv csak az ATLAS felirattal, koppintásra fel) | **kész** | `ZMPage` |
| 8 | Csempe-nyomás (0,97 + rezgés) | **kész** | `ZMPressStyle` |
| 9 | Tábla lépcsőzetes beúszása | **kész** | `.zmReveal` |
| 10 | Tárcsa vonásainak feltöltődése | **kész** | `ZMDial` / `ZMTickRing` |
| 11 | Érme gyűrűjének kirajzolása | **kész** | `ZMCoin` |
| 12 | Számok gördülése (`numericText`) | **kész** | `ZMNumeral` |
| 13 | Vonalgrafikon kirajzolása | **kész** | `ZMSpark` |
| 14 | Csempe → részletoldal nagyítás (közös elem) | **kész** a Ma mutatóin, a Rutin és a heti kártyákon (meglévő zoom-átmenet) | `vkZoomSource`/`vkZoomPage` |
| 15 | Csontváz → tartalom áttűnés | **kész** | `ZMPage` tartalom, `ZMMotion.reveal` |
| 16 | Fagyos csillogás töltés közben | **kész** (Reduce Motion alatt áll) | `.zmShimmer` |
| 17 | Sáv eltűnése/visszatérése belső oldalon | **kész** (alulról csúszik) | `ZMShell` |
| 18 | Mentés/pipálás visszajelzés (siker-rezgés) | **kész** a szokásoknál; a többi oldalon az oldalak saját mentései | `sensoryFeedback(.success)` |
| 19 | Atlas „gondolkodik” állapot a beszélgetésben | **nem készült** — a beszélgetés a meglévő képernyő | — |
| 20 | Élő felület (Living Interface) finom légzése a fókuszcsempén | **kész (2. kör)** — a Napló lámpás-gombja kb. 4 mp-es ütemben lélegzik, amíg a bejelentkezés nyitva van; „kevesebb mozgás” beállításnál áll | Napló fókuszcsempe |
| 21 | Időjárás-átmenet (2. kör) | **kész** — rugós átmenet az ablakok időjárásában, a bejelentkezés tárcsájára élőben; részecskék felső korláttal; „kevesebb mozgás” beállításnál állókép | minden ablak, bejelentkezés |
| 22 | Kirajzolódó táj (2. kör) | **kész** — a bevezető négy lépésén át rajzolódik ki a táj | bevezető |

## 3. Reduce Motion és teljesítmény

- `ZMMotion.resolve(_, reduce:)` minden animációnál: rugó helyett 0,2 s áttűnés; nincs eltolás, lépcső, trim.
- A görgetési jel nem okoz újrarajzolást képkockánként: az utolsó eltolás egy nem figyelt tárolóban él
  (`ZMScrollTracker`), az állapot csak a küszöbön vált.
- Az ablakjelenetek `Canvas`-szal rajzolódnak (egy rajzolás, nincs nézetfa), a tárcsa egyetlen `Shape`.
