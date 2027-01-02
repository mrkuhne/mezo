# Az AI funkciók a közös forráson: minőség és költség előtte és utána (2027-01-02, `mezo-r36n9.585`)

A hét szelet minden AI funkció bemenetét egy közös forrásra tette ([`lifelog.md`](../../../../features/lifelog.md), ADR 0065). Itt az
áll, romlott-e ettől valamelyik szöveg. Viszonyítás: a [záró mérés](README.md) (2026-12-28). Ugyanazok a félretett esetek,
kitalált személyekkel, az élesben futó modellekkel és beállításokkal, ugyanazzal a bíróval.

**Szabály (a terv szerint):** ha a pontosság 0,2-nél többet esik, szigorítunk és újramérünk.

**A 28 mért funkció átlagosan nem romlott: 604 párban +0,11 ± 0,06 pont.** 14 funkció javult, egy ugyanannyi, 13 esett; 0,2-nél többet öt
(a lista lent, az okukkal). A legnagyobb javulás ott van, ahol eddig a napnak csak egy része jutott el a szöveghez: a nap értékelése
(3,20 → 4,63), a napi összefoglaló (4,30 → 4,93), az emlékirat (4,10 → 4,70), az edzésciklus értékelése (3,40 → 4,90). A mérések az
előfizetésen futottak; fizetős hívás 0,51 USD volt az 5 USD-s keretből. Változatlan maradt a modell, a beállítás és a bíró.

| Funkció | Előtte | **Utána** | Különbség ± szórás¹ | Szabályok | Hasznos | Magyarság | Téves állítás² | Pár | Kör |
|---|---|---|---|---|---|---|---|---|---|
| Edzésciklus értékelése<br>`meso_review/generate` | 3,40 | **4,90** | +1,50 ± 0,60 | 3,80→4,60 | 4,00→4,80 | 3,50→4,10 | 3→0 | 10 | ad1 |
| Nap értékelése<br>`day_review/narrate` | 3,20 | **4,63** | +1,43 ± 0,27 | 2,87→3,37 | 2,93→3,57 | 3,10→3,97 | 8→2 | 30 | w3 |
| Csapatbeszélgetés: lezárás (kikapcsolva)<br>`team_chat/resolve` | 3,90 | **4,60** | +0,70 ± 0,21 | 4,00→4,70 | 3,40→3,80 | 3,90→4,50 | 1→1 | 10 | ad4 |
| Napi összefoglaló (emlék)<br>`companion_daily_summary/narrative` | 4,30 | **4,93** | +0,63 ± 0,26 | 4,27→4,63 | 3,90→4,43 | 4,13→4,23 | 4→0 | 30 | w1 |
| Emlékirat<br>`proactive_memoir/generate` | 4,10 | **4,70** | +0,60 ± 0,41 | 3,95→4,10 | 3,80→4,00 | 4,15→4,25 | 3→1 | 20 | w1 |
| Csapatbeszélgetés: nyitás (kikapcsolva)<br>`team_chat/open` | 3,60 | **4,00** | +0,40 ± 0,16 | 3,80→3,50 | 3,30→3,10 | 3,50→3,80 | 0→0 | 10 | ad4 |
| Recept műhely<br>`recipe_workshop/turn` | 4,20 | **4,50** | +0,30 ± 0,50 | 4,60→4,40 | 4,40→4,10 | 3,80→4,20 | 1→0 | 10 | ad1 |
| Napi mondat este<br>`boop_day_close/day_line` | 4,17 | **4,43** | +0,27 ± 0,34 | 3,47→4,33 | 3,43→3,60 | 3,40→3,77 | 5→2 | 30 | w1 |
| Esti üzenet<br>`proactive_feed/evening` | 2,75 | **2,95** | +0,20 ± 0,51 | 2,55→2,95 | 3,00→3,40 | 3,47→3,85 | 8→7 | 20 | so1 |
| Ma oldal mondatai<br>`boop_brief/verdicts` | 3,90 | **4,07** | +0,17 ± 0,34 | 4,17→4,40 | 3,40→3,47 | 3,70→3,83 | 4→3 | 30 | br1 |
| Jóslat a szakértőktől<br>`character/szakertok-prediction` | 4,70 | **4,83** | +0,13 ± 0,11 | 4,27→4,13 | 3,87→3,67 | 4,65→4,76 | 0→0 | 30 | ad1 |
| Edzéstechnika finomítása<br>`train_technique/refine` | 4,90 | **5,00** | +0,10 ± 0,10 | 4,90→5,00 | 4,40→4,00 | –→– | 0→0 | 10 | ad1 |
| Heti javaslatok<br>`proactive_weekly/generate` | 3,75 | **3,83** | +0,08 ± 0,38 | 3,33→3,38 | 3,38→3,58 | 3,46→3,58 | 3→4 | 24 | w1 |
| Kihívás<br>`proactive_challenge/generate` | 4,13 | **4,20** | +0,07 ± 0,26 | 2,93→3,23 | 2,87→2,90 | 3,47→3,47 | 2→2 | 30 | sh1 |
| Tanács<br>`proactive_feed/advice` | 3,80 | **3,80** | +0,00 ± 0,47 | 3,10→3,90 | 2,90→3,60 | 4,30→3,80 | 1→1 | 10 | cf3 |
| Előrejelzés<br>`proactive_prediction/generate` | 4,88 | **4,83** | −0,04 ± 0,07 | 4,33→4,12 | 3,92→3,83 | 4,50→4,76 | 0→0 | 24 | sh1 |
| Kísérlet a szakértőktől<br>`character/szakertok-experiment` | 3,97 | **3,90** | −0,07 ± 0,11 | 3,70→3,23 | 3,27→2,80 | 4,10→4,13 | 0→1 | 30 | ad1 |
| Szakértői megfigyelés<br>`character/observe` | 4,37 | **4,27** | −0,10 ± 0,26 | 4,30→4,40 | 4,07→3,93 | 4,00→4,00 | 3→4 | 30 | ad1 |
| Reggeli üzenet<br>`proactive_feed/morning` | 3,60 | **3,50** | −0,10 ± 0,50 | 3,60→2,75 | 3,80→3,60 | 3,80→3,65 | 4→4 | 20 | so1 |
| Összefüggéskereső: ötlet<br>`companion_hypothesis/propose` | 3,85 | **3,75** | −0,10 ± 0,46 | 3,60→3,05 | 3,60→3,35 | 3,85→3,82 | 4→4 | 20 | hh2 |
| Életesemények<br>`companion_graph/extract_life_events` | 4,80 | **4,67** | −0,13 ± 0,21 | 4,63→4,20 | 4,67→4,37 | 4,19→3,75 | 1→1 | 30 | ad2 |
| Emberek felismerése<br>`people_extraction/enrich_and_candidates` | 4,97 | **4,83** | −0,13 ± 0,14 | 4,90→4,73 | 4,90→4,67 | 5,00→5,00 | 0→1 | 30 | ad1 |
| Edzésciklus tervezése<br>`train_meso_plan/generate` | 4,00 | **3,80** | −0,20 ± 0,53 | 4,90→4,50 | 4,50→4,30 | 4,20→3,70 | 2→2 | 10 | ad1 |
| Összefüggéskereső: ellenőrzés<br>`companion_hypothesis/critique` | 4,54 | **4,36** | −0,24 ± 0,35 | 4,00→4,08 | 4,00→3,96 | 4,12→4,24 | 2→3 | 21 | ad3 |
| Heti értékelés<br>`proactive_weekly_review/generate` | 4,60 | **4,35** | −0,25 ± 0,27 | 3,80→3,75 | 3,85→4,15 | 4,00→4,05 | 1→1 | 20 | sh1 |
| Beszélgetés<br>`companion_chat/stream` | 4,30 | **4,33** | −0,33 ± 0,30 | 4,10→4,00 | 4,13→4,07 | 4,33→4,53 | 2→2 | 15 | sh1 |
| Déli üzenet<br>`proactive_feed/midday` | 3,85 | **3,45** | −0,40 ± 0,41 | 3,20→3,05 | 3,40→3,20 | 3,60→3,75 | 3→3 | 20 | so1 |
| Bejelentkezés utáni mondat<br>`boop_day_close/checkin_line` | 4,90 | **4,17** | −0,73 ± 0,24 | 4,30→3,57 | 3,93→3,27 | 4,00→3,60 | 0→5 | 30 | w3 |

¹ Ugyanazok az esetek párban; a szórás a páros különbség standard hibája. ² Válaszok, ahol a pontosság 1 vagy 2.

A két oldal nem csak a bemenetben különbözik: 2026-12-28 óta más munkák is változtattak ezeken a szövegeken (például a kártyák
kijelentő mondata, a napi üzenetek hiányzó naplózásra vonatkozó szabálya), és az új körök más csatornán futottak. Ahol a szám esett, ott
ezt külön megnéztük:

- **Bejelentkezés utáni mondat (4,90 → 4,17).** Az átállás előtti kód ugyanezen a csatornán ugyanennyit ért el (4,17, `b4` kör), tehát nem
  az új forrás okozta.
- **Ma oldal mondatai.** Az átállás után először 3,47 lett (előtte ugyanezen a csatornán 3,77). Az egyes téves válaszok átolvasása valódi
  hibát mutatott: a „hátralévő étkezések” közé olyan tervezett étkezés is bekerült, amelynek az ideje már elmúlt, ezért a szöveg holnap
  reggelre tette. Javítás után 4,07 (`br1`).
- **Heti értékelés (4,60 → 4,35).** Az átállás előtti kód ugyanezen a csatornán 4,40 (`b4`).
- **Reggeli, déli, esti üzenet.** Húsz-húsz eset, nagy szórással. A más funkciók következtetéseivel együtt gyengébbek lettek (`sh1`,
  `sh2`: 3,07 a 3,35 helyett), ezért ezek az üzenetek csak azt kapják meg, mit olvasott már a felhasználó, a következtetéseket nem.
- **Déli üzenet (3,85 → 3,45).** Húsz eset. A három legrosszabb válaszból kettő napszakot írt egy óra nélküli bejegyzéshez, pedig a
  forrás kimondja, hogy ott nem tudni, mikor történt. Ez a modell hibája, nem az adaté.
- **Összefüggéskereső, ötlet (3,85 → 3,75).** Az új kártyaszabály (állító mondat kérdés helyett) után 3,00 volt, mert a modell maga számolta
  a kivételeket, és elszámolta. Most számot csak a kiszámolt sorból vehet át: a hangoló eseteken 3,24 → 3,48 (`ht1`, `ht2`), a félretett
  eseteken 3,75 (`hh2`).
- **Összefüggéskereső, ellenőrzés (4,54 → 4,36).** Az új kártyaszabályokkal mért ötleteket bírálja, tehát mást kap, mint a viszonyításkor.
- **Beszélgetés.** A teljes átlag nem esett (4,30 → 4,33); a tizenöt közös eseten −0,33 ± 0,30.

## A bemenet és a költség élesben

| | Előtte | Utána |
|---|---|---|
| Ma oldal mondatai, egy hívás bemenete | 1 625 szövegegység | 2 888 |
| Nap értékelése | 1 905 | 2 769 |
| Napi összefoglaló | 406 | 629 |
| Reggeli üzenet | 7 949 | 10 449 |
| Déli üzenet | 8 018 | 10 799 |
| Esti üzenet | 7 951 | 10 843 |
| Napi költség, minden AI együtt | 0,49 USD (12-14…27 átlaga) | 0,44 · 0,63 · 1,02 USD (12-30, 12-31, 01-01) |

A terv javaslata legfeljebb 25 % bővülés volt; a napi üzenetek 31–36 %-kal, a rövid szövegek ennél többel nőttek, mert korábban alig
kaptak adatot. A Ma oldal mondatai este, tele naplóval, 6 500
szövegegységig nőnek (reggel 3 300). A napi költségben benne vannak más munkák új funkciói is (például az éjszaka értékelése). A január
1-jei 1,02 USD-ből 0,62 USD két ritka munka: a negyedéves újraellenőrzés és a kártyák egyszeri átfogalmazása. A beszélgetés éles számai még
hiányoznak: a mérés napjáig nem volt új beszélgetés.

## Hol vannak az adatok

- Ítéletek: `judge-<kör>.jsonl`; nyers válaszok: `raw/common-source.tar.xz`; költségnapló: `ledger.jsonl`.
- `base3`, `b4`: az átállás előtti kód ugyanezen a csatornán. `cf*`, `ch7`, `w*`, `sh*`, `so1`, `ad*`: az egyes szeletek. `ht*`: a
  mintakereső két szövege a hangoló eseteken.
