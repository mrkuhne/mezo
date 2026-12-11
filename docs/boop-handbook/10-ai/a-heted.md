---
cim: A heted
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B8]
osszefoglalo: Hétfőnként egy helyen a múlt heted — története, számai, tanulságai —, és pár gyors kérdés, amivel Boop pontosabban ismer meg.
---

## Mit csinál
Hétfőn a Ma oldalon, a Heti tanulás helyén megjelenik „A heted” jelenet: a hét címe (például „A hét, ami szerdán
fordult”), hány gyors kérdés vár, és hány hete zárod le sorban a heteidet. A „Kezdjük” gombbal nyílik az oldal:

- **A heted röviden** — lapozható számcsempék: edzések, átlagos alvás, a legjobb és a legnehezebb napod,
  bejelentkezések.
- **A hónapod** — csak a hónap első hétfőjén: az előző hónap összefoglalója.
- **A hét története** — Boop vasárnap esti írása a hetedről, „Tovább olvasom” gombbal.
- **Tanulságok** — „Ami jól ment” és „Erre figyelj”.
- **Új minták** (hetente 3) — Igaz · Figyeljük · Nem rólam szól, a „Mire alapozom” alatt hogy hányszor volt igaz
  és a szöveges bizonyíték (a belső azonosítók nem látszanak). Ha több minta vár, a pakli alatt „Még N minta vár”
  gomb hoz még hármat — csak ha kéred; a többi nem vész el, jövő héten újra sorra kerül.
  - **Igaz** — a minta tartós tudás lesz rólad: Boop mindenhol épít rá (beszélgetés, a hét története, fáradtság,
    szakértők, jóslatok, kihívások).
  - **Figyeljük** — „lehet benne valami”: Boop minden éjjel tovább teszteli, és ha elég sokszor igaznak bizonyul,
    magától megtartja. Nem kérdez rá újra.
  - **Nem rólam szól** — lezárja; Boop nem épít rá, és a statisztika sem hozza vissza.
- A kártyák olyan magasak, amennyit a leghosszabb szöveg kér, így semmi nem vágódik le.
- **Ezt tanultam rólad** (legfeljebb 5) — tények és életesemények (például költözés, új munkahely): Igen · Nem ·
  Pontosítom.
- **Megtartott minták** — amiket már igaznak jelöltél (vagy Boop a figyelés után megtartott).
- **Figyelem** — amikre „Figyeljük”-öt mondtál: hányszor igazolódtak eddig. Csak olvasható; ha egy elég sokszor
  igazolódik, átkerül a Megtartott minták közé.
- **Heti tanulás** — akkor is itt van, ha a Ma oldalon már elrejtetted a kártyát: mennyit változott a napi alapod, a hét napjai teljes / hiányos / még jelöletlen színnel; a gomb a
  Heti tanulás oldalra visz, ahol megjelölöd a napokat.

Alul végig egy lebegő sáv mutatja, hol tartasz: egy élő gyűrű telik minden válasszal, a színei folyamatosan
körbevándorolnak, és minél közelebb vagy a végéhez, annál erősebben világít. A hetet a „Kész a hetem” gomb zárja; amíg a Heti tanulást nem nézted át, a gomb
helyén lakat van, és odagörget. Zárás után jutalomképernyő jön: konfetti, a sorozatod, három tárcsa (Minták · Rólad ·
Heti tanulás) és a „Mostantól erre építek” lista.

A Naplóban, a napi bejelentkezések alatt egész héten ott van „A heted” sor; onnan a korábbi hetek is lapozhatók (csak olvasásra).

## Hogyan működik
1. **Vasárnap este** a háttérrendszer megírja a hét történetét; **hétfő reggel** elkészül a heti áttekintés a két
   tanulsággal, és az éjszakai munka új mintákat, tényjelölteket és életesemény-jelölteket gyűjt.
2. A telefon a múlt hétfő–vasárnap hetet nézi a saját naptára szerint. Először a gyorstárból mutat, aztán frissít;
   ami később érkezik (például a hétfő reggeli áttekintés), az az alkalmazásba visszatérve jelenik meg.
3. Egy válasz azonnal pecsétet tesz a kártyára, és 4 másodpercig visszavonható; utána elmegy a szerverre. Net nélkül
   a gombok kikapcsolnak („Döntéshez net kell”). Ha egy kérdést máshol már eldöntöttél, csendben eltűnik.
4. A lezárt hetek és a sorozat a telefonon, a fiókod saját mappájában vannak; kijelentkezéskor a fiókkal együtt
   eltűnnek.
5. A havi összefoglalót egy új, csak olvasó szerverhívás adja (hét vagy hónap első napja szerint).

## Miért így
- „Kész a hetem” gomb zárja a hetet (döntés #228); a Naplóban a sor a bejelentkezések alatt áll, a gyűrűn nincs láng (#233).
- Játékos végigvezetés: paklik, pecsétek, lépéscsík, sorozat, jutalomképernyő; a Heti tanulás átnézése kötelező a
  zárás előtt (#229). Pontszám, XP vagy jelvény nincs.
- A „Figyeljük” eddig nem jutott el Boophoz, ezért 30-szor igazolódott minták is beragadtak és hetente visszajöttek;
  most pozitív jelzés, és a figyelt minták a polcra kerülnek (2026-12-11).
- Magától értetődő mintára (például ugyanazon az éjszakán: később fekszel → később kelsz, kalória ↔ fehérje)
  Boop nem kérdez rá: ilyet nem javasol, a már nyitottakat pedig éjjel csendben félreteszi (2026-12-11).
- Hetente 3 kérdés, hogy ne legyen fárasztó, de semmi nem vész el: a „Még N minta vár” gomb hozza a többit.
- Az életesemény-jelöltek eddig sehol nem kérdeződtek, és 30 nap után elvesztek; most a tényekkel együtt kérdezzük
  őket (#230).

## Beállítások
Nincs külön beállítás. A minták és jelöltek a meglévő háttérfolyamatokból jönnek.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `memoir` | A hét története hetente |
| `weekly_review` | A heti áttekintés, benne a két tanulsággal |
| `period_summary` | Heti és havi összefoglalók (a hónap innen jön) |
| `pattern` | A minták és a döntésed róluk |
| `learned_fact` | Tényjelöltek a döntésig |
| `knowledge_node` | Életesemény-jelöltek és elfogadott események |

## Mi jön még
- Hetente 1–2 „Igaz még?” kérdés a régi, csak egyszer hallott tényekről (a „Mit tud rólam Boop” munka adja hozzá a
  szerverhívást).

## Mi marad ki
- Értesítés hétfőn: nincs, a Ma oldali jelenet elég.
- Korábbi hetek kérdései: csak a múlt hét kérdezhető, a régebbi hetek csak olvashatók.
