---
cim: Kaja oldal — a napi Kaja-pontszám, a célok és a tényezők
szint: Funkció
terulet: Étel
allapot: Ellenőrzés
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [Újratervezés]
osszefoglalo: Az Étel helyén egy oldal, ami egy számmal megmondja, milyen volt a napod evésben, és hogy mi vitte fel vagy húzta le; alatta a célok, a makrók, a nettó energia, a becsült vércukor-idővonal és minden étkezésed.
---

## Mit csinál
A Ma oldal Kaja kártyája (és a „+” Étel ajtaja) a **Kaja oldalra** visz. Felül a nap dátuma, a hét napjai
(egy-egy kis gyűrű a napi pontszámmal) és egy naptár gomb, alatta a **számlap**: 0–100-as **Kaja-pontszám**
egy szóval (gyenge · közepes · jó · kiváló nap), kés és villa között, és egy mondat arról, mi adott legtöbbet
és mi vont le legtöbbet. Lejjebb:

- **Minőség** és **Vércukorhatás** kis kártya (például „Jó, 9 pozitív tényező”, „Egy kiugrás”).
- **Keresés** — egy oldal a receptekhez, a szokásos ételekhez és a kamrához; szűrők (Kedvencek, Magas fehérje,
  15 perc alatt, Van itthon), és a „+” egy érintéssel rögzít: a recept vagy a szokásos étel tételei már a
  tányéron vannak, a kamrás termék az adag megerősítésével nyílik.
- **Kaja-célok** — kalória, fehérje, szénhidrát, zsír; rost, víz, **napi 20 g kreatin**; és a határok: cukor, só,
  telített zsír. Mindegyik automatikusan számolva (a korod, a súlyod és az európai ajánlás alapján), és
  mindegyik **átírható** („Átírom”), illetve visszaállítható az automatikusra. A saját célt „saját cél” jelzi.
- **Makrók** pöttyökben, **Nettó energia** (evett mínusz égetett, ha az órád adja az égetettet).
- **Vércukorhatás ma** — becsült görbe a nap idővonalán; minden étkezés egy pötty a várható hatás színével
  (szépen simít · szelídebb domb · megdobja); a pöttyre koppintva megnyílik az étkezés.
- **Minőségi tényezők** — mind a lapon, mindegyik a saját színével és pontjával; koppintásra saját oldal: mennyit
  adott vagy vont le, melyik étkezés adta, mit mér és miért, és ötletek, hogyan javíts rajta.
- **Idővonal** — a nap órái, minden órán egy „+”, az étkezések kis kártyákként a saját pontszámukkal; koppintásra
  az étkezés oldala nyílik (javítás, törlés, visszavonás ugyanúgy, mint eddig).

A számlapra koppintva a **Kaja-pontszám oldal** nyílik: „Így jön ki” (ami felvitte, ami lehúzta, színes
szeletekben), étkezésenkénti pontok, a hét napjai és hogy hogyan számolunk.

## Hogyan működik
- A pontszám **csak akkor nyílik meg**, ha a napi kalóriacélod legalább 40 %-át rögzítetted; addig a számlap
  zárva, és kiírja, mennyi hiányzik még.
- A pontot **18 tényező** adja: ami felfelé visz (rost, fehérje, növényi változatosság, hüvelyesek és magvak,
  feldolgozatlan étel, víz, rendszeresség, makró-egyensúly, edzés utáni evés…) együtt legfeljebb 100 pont; a határok
  túllépése (cukor, só, telített zsír, ultra-feldolgozott étel, vércukor-kiugrás, késői evés, alkohol) levon.
  Amihez nincs adat, az kimarad, és nem von le.
- A háttérrendszer számol mindent egy napra: az étkezéseid tételeiből, a vízből, a kiegészítő-pipákból
  (a kreatin a kamrás adaggal), az órád égetett energiájából, a szokásos lefekvési idődből és az edzéseidből.
- A telefon az utolsó választ megjegyzi: az oldal azonnal megjelenik, a friss adat mögötte töltődik; net nélkül
  a megjegyzett napot mutatja, és jelzi, hogy nem friss.
- A Ma kártya és a Napló „Mai számok” sora is ezt a Kaja-pontszámot mutatja.

## Beállítások
- Bármelyik cél átírható a Kaja-célok oldalon; „Vissza az automatikusra” törli a saját célt.

## Adattáblák
- `kaja_goal_override` — a saját célok (cél kulcsa, érték, mikor).
- Az étkezések, tételek, víz, kiegészítő-pipák és az óra adatai a meglévő táblákból jönnek.

## Mi jön még
- Vitaminok és ásványi anyagok étkezésenként, és hozzájuk célok (következő lépés, az elmúlt 14 nap visszamenőleges
  kiszámolásával).

## Mi marad ki
- A heti menü és a bevásárlólista egyelőre rejtve marad; a receptek és a kamra visszakerültek.
