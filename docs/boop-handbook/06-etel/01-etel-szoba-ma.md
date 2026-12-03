---
cim: Az Étel szoba Ma füle
szint: Funkció
terulet: Étel
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [B4]
osszefoglalo: Egy pillantásra megmutatja, mennyi fér még a napodba, ablakonként külön kártyán látod az étkezéseket, és minden étkezésnek saját oldala van javítással és törléssel.
---

## Mit csinál
Az Étel szoba (a kezdőlap Étel gömbjéről nyílik) saját alsó sávval jön: Ma · Receptek · Kamra · Hét · Boop. A szoba
égboltja világosabb, mint a többi szobáé (2026-11-27). A **Ma** fül három szintben épül fel, fentről lefelé:

**1. A nap egy pillantásra** (egy üvegkártya, balra-jobbra lapozható)
- **Első oldal:** egy gyűrű, közepén „még 1 980 kcal” (például); a keret túllépése „−120 kcal”, normál színnel, soha
  nem piros; kímélő napon „ma nincs keret”. Mellette a **Fehérje · Szénhidrát · Zsír** sávok, mindháromnál „megevett/cél g” (például „120/176 g”).
- **Második oldal: A nap menete:** egy görbe — folytonos vonal, amit megettél; szaggatott, ahová a mai terv visz;
  fölötte a kereted. Nagy betűmérettel vagy VoiceOverrel a két oldal egymás alá kerül, és a görbét szavakkal is felolvassa.

**2. Egy kártya minden étkezési ablaknak**
- A kártya fejlécén az ablak neve és egy **+**: ide rögzítesz étkezést.
- A már megevett étkezések sorai: egy kép (a saját fotód; ha nincs, az étkezés egyetlen receptjének a fotója; ha az sincs,
  rajzolt étel), a név, az időpont, a fehérje · szénhidrát · zsír egyenlő oszlopokban, és jobbra nagyban az étkezés pontszáma.
  A sorra koppintva az étkezés **saját oldala** nyílik (lásd [Étkezés értékelése](03-etkezes-ertekelese.md)).
- A később következő, nyitott ablak javaslatot mutat és **Kihagyom** gombot; a kihagyott ablaknál visszavonás van.
  A jóváhagyásra váró és a net nélkül várakozó étkezések kártyái itt maradtak.
- **Törlés:** a sort elhúzva, hosszan nyomva, VoiceOver-műveletből vagy az étkezés oldaláról. Az étkezés azonnal
  eltűnik, és 6 másodpercig ott a **Visszavonás**. Ha letelt, tényleg törlődik; ha a törlés nem sikerült, az étkezés
  visszakerül egy nyugodt mondattal. Net nélkül a törlés és a javítás halványul, és megmondja az okát.

**Hogyan néz ki (2026-12-02 óta).** Minden étkezési kártya a saját színében áll (reggeli méz, tízórai őszibarack, ebéd
zöld, uzsonna korall, vacsora rózsa); a most következő a legerősebb, a kihagyott és a még hátralévő halkabb. A kártya
fejében egy sorban áll az étkezés neve és a kalória a kerettel (ha nem fér el, alatta; a legnagyobb betűknél a szám és a
keret szét is válhat). A kalória csak itt áll, a sorokban nem, hogy ne szerepeljen kétszer; ha egy kártyán több étkezés
van, mindegyiknek a kalóriája kicsiben az ideje mellett is látszik. A sorok alatt egy vonal választja el a fejlécet.
A pontszám jele egy **szikrás gömb**: a gömb a pontszámig tele van, mellette áll a szám. A nyitott és a kihagyott ablakban
rajzolt étel látszik. A „Fotó”, „Leírom” és „Szokásos” csempék színesek. Az első kártyán a gyűrű zöld, a fehérje száma korall.

**3. Alul**
- **Víz** (+250 / +500), **Kiegészítők** (Bevettem csoportonként), **Italok**, végül „Kérdezd meg Boopot az
  étkezésedről”.

## Hogyan működik
A telefon a háttérrendszertől kéri a napot (célok, elfogyasztott, étkezések) és a napi tervet (étkezési ablakok,
keretek, javaslat). Törléskor az étkezés azonnal eltűnik a telefonon, a szerver felé a kérés csak a 6 másodperc
lejárta után megy el (addig a Visszavonás semmit sem kér a szervertől). A görbét a telefon rajzolja: a megevett étkezések időpontja szerint összeadva, „most”-tól
a terv nyitott ablakainak kereteivel. Ha egy étkezést mentesz — akár itt, akár a lebegő
„+” gombbal, miközben ez az oldal nyitva van —, az oldal magától újraolvassa a napot, frissíteni nem kell (2026-11-30).
Minden blokk magában töltődik és magában jelez hibát, egy lassú rész nem
üríti ki az oldalt. A keret túllépése negatív szám normál színnel, soha nem piros, és semmi nem számol sorozatot.

## Miért így
A tulajdonos 2026-11-27-én kérte az oldal újratervezését: legyen tagolt, a kalória és a makrók jól látszanak felül, minden étkezésnek legyen saját oldala, és utólag ki lehessen javítani vagy törölni. (Az alábbi
2026-11-19-i kérés az alap maradt.)

A tulajdonos 2026-11-29-én a színes változatot kérte („nagyon sötét és élettelen és színtelen”), és két próbakört fogadott el: a „Nyugodt” erősséget, a rendezett étkezéskártyát („mehet a rendezett”) és a szikrás gömb jelet. Később kérte, hogy a kalória csak a fejben álljon, alatta nagyban csak a pontszám („elég felső sorban a kalória, alatta legyen nagyban csak az AI pontszám”).

A tulajdonos 2026-11-19-én kérte, hogy az Étel szoba az Élet-vázlat meleg elrendezését kapja: kevés kártya, sok
egymondatos tény, egy görbe a napról. A paradicsomos fotót ugyanaznap kérte kivenni a fejlécből.

## Beállítások
Nincs saját; a keretek és az ablakok az [étrend-beállításokból](04-napi-keret.md) jönnek.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `meal`, `meal_item` | Az étkezések, ebből adódik össze a nap és a görbe |
| `water_log` | A víz bejegyzései |
| `supplement_intake` | A kiegészítők bevétele |

## Mi jön még
A Hét fül 2026-11-27 óta ugyanezt a rendet követi (lásd [Napi keret, víz és heti kép](04-napi-keret.md)); 2026-11-28 óta a Receptek és a Kamra fül is (lásd [Receptek](05-receptek.md), [Kamra](06-kamra.md)). A szoba alsó sávja a legnagyobb betűméreteknél még levágja a feliratokat.

## Mi marad ki
Nincs.
