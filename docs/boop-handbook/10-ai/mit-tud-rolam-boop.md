---
cim: Mit tud rólam Boop
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [iPhone, Háttérrendszer, AI]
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

## Hogyan működik
1. Az oldal először a telefonon tárolt utolsó állapotot mutatja (kapcsolat nélkül is), mögötte frissít.
2. A „Így ismerlek” szöveget és a csoportokat egy olcsó AI írja meg a tényeidből; csak akkor írja újra, ha a tények
   lényegesen változtak, vagy ha te javítottál, szüneteltettél vagy töröltél.
3. A használat a memória napló tárolt kiválasztásaiból jön (melyik tényt melyik szöveghez vette elő).
4. A megerősítés eggyel növeli a tény megerősítéseinek számát, és megjegyzi, hogy te erősítetted meg: ettől „erős” lesz.
5. Kapcsolat nélkül az oldal olvasható, de nem lehet rajta változtatni.

## Miért így
A végtelen lista unalmas és áttekinthetetlen lett volna (tulajdonosi döntés: polcok és színes csoportok, 2026-12-10).
A tények 80%-át Boop csak egyszer hallotta, ezért kell egy gyors, játékos megerősítés.

## Beállítások
Nincs külön beállítás. A „Most ne tanulj” kapcsoló a második kiadással jön.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| knowledge_fact | a tények; új mező: mikor erősítetted meg te |
| knowledge_portrait | az „Így ismerlek” szöveg és a csoportok, felhasználónként egy sor |
| memory_retrieval_run / memory_retrieval_result | melyik tényt mikor, melyik szöveghez vette elő (csak olvassuk) |

## Mi jön még
- „Most ne tanulj”: a tanulás szüneteltetése egy kapcsolóval (második kiadás).

## Mi marad ki
- A jelöltek jóváhagyása itt nincs: az „A heted” oldalra kerül.
