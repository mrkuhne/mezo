# ATLAS · Horizont — funkcionális audit

Alap: `ebdd02570`. Az összes Horizont-arc ugyanazokat a tárolókat, építőfüggvényeket és műveleteket használja, mint
a main: **egyetlen üzleti szabály sincs lemásolva**, a régi oldalak privát részei csak láthatóvá váltak a saját
fájljukon belül (`MaPage`, `NaploPage`, `KajaPage`, `TestPage`), vagy a tiszta modellt kapják (`EdzesFulModel`).

## 1. Paritás oldalanként

Jelölés: ✓ megvan és működik a szimulátorban · ◐ megvan, de nem néztem végig minden állapotát · – nincs.

| Oldal | Elem / művelet | Állapot | Bizonyíték |
|---|---|---|---|
| Keret | 5 fül, váltás, aktív fül újrakoppintása a gyökérre visz | ✓ | `media/tour-frames-light.png`, videók |
| Keret | Összecsukódó sáv görgetésre, visszanyílás | ✓ | `dock-folded-*.jpg`, videók |
| Keret | Atlas csevegés, hangalapú indítás (mikrofon) | ◐ | csevegés megnyílik; a mikrofon indítását nem néztem képernyőn |
| Keret | „+” rögzítő menü | ✓ | videó vége |
| Keret | Fiók, naptár mind az öt oldalon | ◐ | gombok látszanak; a lapokat nem nyitottam meg mindenhol |
| Keret | Közös nap | ◐ | kód szerint mind az öt oldal írja és követi; végig nem kattintottam |
| Ma | Üzenet, három állapot, részletoldal a gyűrűből | ✓ | `ma-*.jpg`, videó (Alvás oldal) |
| Ma | Tegnap értékelése, Heti tanulás, Szokások, Rutin, Szakértők, menetrend, üres/hiba/töltés | ◐ | a minta-adatokkal látszanak; üres és hiba állapotot nem kényszerítettem |
| Étel | Pontszám → pontszám-oldal, makrók g/%, nettó energia, keresés, óránkénti „+”, vércukor, minőség, célok, tényezők, heti menü | ✓ | `etel-*.jpg` |
| Étel | Töltés és hiba állapot | ✓ | töltő képernyő képen; hibát nem kényszerítettem (`-etelDay error` kipróbálható) |
| Napló | Négy pillanat, most-gomb, pótlás, átlagok, A heted, víz/koffein/alkohol/kiegészítők/sport, bejegyzés, napi számok | ✓ | `naplo-*.jpg` |
| Edzés | Mai edzés, indítás, másik nap, mezociklus, egyedi edzés/sport, heti terhelés, sport, izmok, Termem | ✓ | `edzes-*.jpg` |
| Edzés | Pihenőnap, kész, sport-nap, elérhetetlen állapot | ◐ | kód lefedi (`EdzesFulToday.Kind`), képet nem készítettem |
| Test | Egészségfigyelő, eltérő értékek, összekapcsolás, alvás, súly, testértékek | ✓ | `test-*.jpg` |

## 2. Hiba, amit ez a munka hozott és javított

- **Az Étel fül nem töltött be, ha az app rögtön ezen a fülön nyílt** (a fül hamarabb jelent meg, mint az
  adatkapcsolat). A régi keretben ez nem fordulhatott elő, mert az Étel csak később nyílt. Javítva: a betöltés
  megvárja a kapcsolatot (`KajaRoot` `.task(id:)`).
- **A rövid választókapcsoló (gramm/%) lefagyasztotta a rajzolást** egy oldalra görgethető tárolóban. Javítva: a
  rövid kapcsolók nem görgethetők.

## 3. Ismert hiányok (nem javítottam, a következő szakaszba valók)

- A mélyebb oldalak csak a színeket veszik át (lásd `02-ia-terkep.md` §3).
- Az Étel oldal óránkénti idővonala, a tényezőlista és a Napló „négy pillanat” jelenete a régi rajzolást használja
  új színekkel — kicsit más hangú, mint a környezete.
- Festett képek nincsenek még (a képgenerálás engedélyre vár); a rajzolt tartalék égbolt minden oldalon működik.
- A „+” menüből mentett étkezés nem frissíti azonnal a nyitott Étel fület (ez a main-en is így van:
  a Kaja szoba csak egy régi jelzést figyel).
- Dynamic Type legnagyobb méreteit, VoiceOver-végigolvasást és a legkisebb iPhone-szélességet nem néztem végig.

## 4. Tesztek

Lásd a záró jelentést: a BoopKit és a Boop meglévő tesztcsomagja ezen az ágon futott (eredmény ott).
