---
cim: Gyakorlatkereső
szint: Kis funkció
terulet: Edzés
allapot: Élesben
hol: [iPhone app]
szulo: 21-edzes-ful
szakasz: [Világos újrahúzás]
osszefoglalo: Egyetlen közös kereső oldal választ gyakorlatot a saját edzésben, a mezociklus-nap szerkesztésében és az edzés közbeni cserénél — szűrőkkel, ajánlásokkal, minden sorban a legutóbbi súllyal, koppintásra adatlappal és videóval.
---

## Mit csinál
Ha gyakorlatot adsz hozzá vagy cserélsz, mindig ugyanaz az oldal nyílik, három helyen:
- **Egyedi edzés és a mezociklus napjának „hozzáadás”-a:** több gyakorlatot is kijelölhetsz, alul egy „{n} hozzáadása” sáv várja a
  döntésed. A kijelölés sorrendje megmarad, és ha Boop javasolta a gyakorlatot, a javasolt előírással kerül be.
- **A mezociklus „csere a blokk végéig”:** egyet választasz, az a blokk hátralévő részére lép a régi helyére.
- **Csere edzés közben:** egyet választasz; marad a „Ehhez nincs eszközöm” és a „Nem esik jól” gomb, a visszavonás, és
  felül a terem beállításainak linkje.

Az oldal tetején a cím áll; csere esetén alatta az „Ezt cseréled” kártya a mai előírással és az utolsó súllyal. Fixen a
tetején marad a **kereső** (ékezet nélkül is talál) és az **izomcsoport-gombok** — egy csoportra koppintva az izomrészek is
előjönnek; a hét előírt sávja alatt maradó csoporton egy „kevés” jelzés áll. Alatta egy sor összegzi, mit látsz („N gyakorlat · …”),
és ott a „Szűrők törlése”. Két kapcsoló van: **„Ami a termemben van”** (alapból be) és **„Csináltam már”**. Majd: az **„Ajánlom”** sor
(Boop javaslatai), a **„Legutóbb csináltad”** (legfeljebb nyolc, a legfrissebb elöl), végül izomcsoportonként a teljes lista.
Ami a termed miatt rejtve van, azt egy sor jelzi („N gyakorlat elrejtve — nincs hozzá eszközöd · mutasd”). Ha semmi nem
felel meg, a „Nincs találat” oldal egy koppintásos javítást kínál.

Minden sorban: kép (vagy a rajzolt test), név, az izom és a mozgás fajtája („Hát · középső · rúd”), és a legutóbbi súlyod
(például „Legutóbb 80 kg × 8”), vagy „Még nem csináltad”. A sorra koppintva megnyílik a **gyakorlat oldala**: a technikai
videó (YouTube vagy Instagram, hang nélkül indul) vagy a kezdő és záró kép, **„A te történeted”** (utolsó és legjobb
sorozat, súlygörbe, legutóbbi sorozatok, hány edzésen szerepelt), a megdolgozott izmok a testrajzon, az eszköz, a típus és a
fáradtság, és egy nagy gomb a kiválasztáshoz.

## Hogyan működik
1. Az oldal a telefonon lévő gyakorlatkatalógusból építkezik, a legutóbbi súlyokat a szerver gyakorlat-rekordjaiból olvassa.
   A mezociklus-szerkesztésben ezt csak akkor kéri le, amikor a kereső megnyílik.
2. Az „Ajánlom” sor Boop szerveren számolt javaslatait mutatja, és csak üres keresésnél látszik. Ha nem érkeznek meg, ez
   áll helyette: „Most nem érem el az ajánlásokat — a teljes listából választhatsz.”
3. A kapcsolók és szűrők csak az adott keresésre hatnak. A „Ami a termemben van” **nem írja át** a terem beállítását.
4. A telefon **nem rangsorol semmit** magától: a sorrend a szerver javaslataiból és a katalógusból jön.

## Miért így
Korábban három külön lista volt három helyen, mindegyik kicsit másképp. Egy közös oldal azt adja, hogy bárhol ugyanúgy
keresel, és a legfontosabb — mennyit emeltél utoljára — mindig a szemed előtt van, így nem kell visszalapozni az előzményekhez.
A „Ami a termemben van” alapból be van kapcsolva, de egy koppintással kikapcsolható, mert a kiszűrt gyakorlat is mindig
választható marad.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| Ami a termemben van | Elrejti a terem miatt nem elérhető gyakorlatokat az adott keresésben | be |
| Csináltam már | Csak a korábban elvégzett gyakorlatokat mutatja | ki |

## Adattáblák
Új adattábla nincs, a háttérrendszer sem változott. A kereső a meglévő adatokat olvassa: a gyakorlatkatalógust, a gyakorlatonkénti
rekordokat és előzményeket (lásd [Gyakorlatok és előzmények](06-gyakorlatok-elozmenyek.md)), a terem beállításait
(lásd [Mi van a termemben](17-mi-van-a-termemben.md)) és Boop gyakorlatjavaslatait.

## Mi jön még
Boop ajánlása az egyedi edzésben is (külön jegy), és a gyakorlat oldalának további adatai.

## Mi marad ki
Új szerveroldali rangsorolás, eszköztípus szerinti szűrőgombok, és a két kapcsoló állapotának megjegyzése — mindig az alapállapotból indul.
Az edzés közbeni csere és a mezociklus-csere logikája nem változott, csak a választó oldal lett közös.
