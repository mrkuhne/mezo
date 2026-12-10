---
cim: Mit tud rólam Boop
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [mezo-r36n9.319]
osszefoglalo: Egy színes oldal, ahol megnézheted, mit jegyzett meg rólad Boop, hol használja, és bármit kijavíthatsz, szüneteltethetsz vagy elfelejtethetsz vele.
---

## Mit csinál
A fiók lapról és a Boop beszélgetés beállításaiból nyílik a **Mit tud rólam Boop** oldal.
- **Így ismerlek:** felül Boop néhány mondatban leírja, kinek ismer (például: „Korán kelő vagy, aki hetente háromszor edz.”).
- **Igaz még?:** ha van olyan tény, amit csak egyszer hallott, egy kártyás gyors átnézés indul. Jobbra húzod, ha igaz,
  balra, ha már nem: akkor kijavíthatod vagy elfelejtetheted.
- **Polcok:** „Frissen tanultam” (az elmúlt két hét), „Legtöbbet használom”, témánként (Egészség, Edzés, Étkezés,
  Életmód) kis színes csoportok („Térd”, „Gyomor”…), „Még nem kellett” és „Akikről meséltél”.
- **Tény-kártya:** egy csoportot megnyitva tényenként egy teljes képernyős oldal lapozható. Rajta van, honnan tudja
  (beszélgetésből, te írtad, heti átnézésből…) és mikor tanulta. Látszik, mennyire biztos benne (egyszer hallottam ·
  megerősödött · erős), és van egy „Igaz, megerősítem” gomb. Az is látszik, hogy az elmúlt hónapban hányszor és hol
  használta (reggeli üzenet, beszélgetés, heti összefoglaló, a napod összefoglalása, új dolgok felismerése,
  háttérelemzés). Alatta a **„Legutóbb ehhez kellett”** rész sorolja: dátum, hely, és beszélgetésnél a te kérdésed.
  A „Honnan tudom” rész a forrást idézi, alul pedig három gomb van: **Javítom · Most ne használd · Felejtsd el**.
- Felejtés után 6 másodpercig van **Visszavonom**; csak utána törli ténylegesen.
- **Most ne tanulj:** az oldal alján egy kapcsoló. Bekapcsolva megkérdezi, meddig: **ma estig · holnap reggelig ·
  amíg vissza nem kapcsolom**, és kiírja az ígéretet: „Amíg szünetel a tanulás, magamtól semmit nem jegyzek meg — és
  abból, amit közben mondasz vagy írsz, később sem tanulok.” Amíg szünetel, az oldal tetején és a Boop beszélgetés
  fejlécében egy sáv mutatja („Szünetel a tanulás · eddig: holnap 7:00”), egy érintéssel **Újra tanulhatsz**.

## Hogyan működik
1. Az oldal először a telefonon tárolt utolsó állapotot mutatja (kapcsolat nélkül is), mögötte frissít.
2. A „Így ismerlek” szöveget és a csoportokat egy olcsó AI írja meg a tényeidből; csak akkor írja újra, ha a tények
   lényegesen változtak, vagy ha te javítottál, szüneteltettél vagy töröltél.
3. A használat a memória napló tárolt kiválasztásaiból jön (melyik tényt melyik szöveghez vette elő).
4. A megerősítés eggyel növeli a tény megerősítéseinek számát, és megjegyzi, hogy te erősítetted meg: ettől „erős” lesz.
5. Kapcsolat nélkül az oldal olvasható, de nem lehet rajta változtatni.
6. A szünetet a szerver tartja nyilván. Közben Boop válaszol, de a beszélgetésből, naplóból, hálából, döntésekből,
   napi kérdésekből és edzésjegyzetekből semmit nem jegyez meg; az éjszakai feldolgozások (összefoglalók, emberek,
   minták, heti tanulságok) is kihagyják a szünet alatt írt dolgokat — később is. A beszélgetés becsületesen
   megmondja, hogy most nem jegyez meg semmit. Az, hogy te kifejezetten megerősítesz egy tényt, szünet alatt is működik.
7. Ha lejár az idő, a tanulás magától újraindul, és Boop szól: „Újra figyelek”. Ha a „amíg vissza nem kapcsolom”
   szünet 3 napja tart, egyszer megkérdezi, maradjon-e így.

## Miért így
A végtelen lista unalmas és áttekinthetetlen lett volna (tulajdonosi döntés: polcok és színes csoportok, 2026-12-10).
A tények 80%-át Boop csak egyszer hallotta, ezért kell egy gyors, játékos megerősítés.

## Beállítások
A „Most ne tanulj” kapcsoló és az időtartama (lásd fent).

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| knowledge_fact | a tények; új mező: mikor erősítetted meg te |
| knowledge_portrait | az „Így ismerlek” szöveg és a csoportok, felhasználónként egy sor |
| learning_pause | a tanulás szünetei: mikor kezdődött, meddig tart, mikor és hogyan ért véget |
| memory_retrieval_run / memory_retrieval_result | melyik tényt mikor, melyik szöveghez vette elő (csak olvassuk) |

## Mi jön még
- A tény-jelöltek gyorsabb elbírálása az „A heted” oldalon.

## Mi marad ki
- A jelöltek jóváhagyása itt nincs: az „A heted” oldalra kerül.
