# Minden AI funkció mérése Claude-on — záró eredmény (2026-12-28, `mezo-r36n9.534`)

> **Ami ezután történt:** a 4,0 alatti funkciók javítása és újramérése külön oldalon van: [below4.md](below4.md) (`mezo-r36n9.573`).
> **A közös adatforrásra átállás után újramérve:** [common-source.md](common-source.md) (`mezo-r36n9.585`, 2027-01-02).
> **Minden funkció egy listában, élő havi költséggel:** [functions-cost.md](functions-cost.md).

**68 funkcióból 10 éri el a 4,9-es pontosságot.** 21 van 4,5 és 4,9 között, 16 van 4,0 és 4,5 között, 21 pedig 4,0 alatt. A funkciók
átlaga 4,24. A záró kör 1580 választ pontozott. Kitalált személyekkel mértünk, az élesben futó modellekkel és beállításokkal.
**A fotós funkciókat nem mértük**, lásd lent.

A hangolás előtti két mérés átlaga ugyanezeken a funkciókon 3,80 volt, de más feladatsoron, ezért a különbség tájékoztató.
Öt funkció a záró feladatsoron legalább 0,3-del gyengébb lett az első méréseknél: a szkeptikus szakértő (2,7→2,0), az összetett
döntés (3,8→3,2; három átnézett hibájából legalább kettő a szkeptikus átvett tévedése), az edzésciklus értékelése (3,9→3,4), a nem
folyamatos beszélgetés (4,7→4,2) és a recept párosítása (5,0→4,7). A hangolás közbeni páros összevetésben mind az öt nyert
vagy nem romlott (az összetett döntésnél a pontosítás előtti szöveg), ezért az utasításuk élesedik. Az emlékek összevonása
kerekítve 4,90, valójában 4,897, ezért nem számoltuk a tíz közé.

| Funkció | Pontosság 1. | 2. | **Záró** | Hasznos (1.→záró) | Magyarság (1.→záró) | Jó / rossz | 5-nél gyengébb (záró) | Hiba / üres | Dollár / hívás | Idő (mp) | Utasítás |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Szakértők: havi mélyolvasás<br>`character/monthly` | 2,67 | 3,33 | **5,00** | 3,3→4,4 | 3,7→4,2 | – | 0 / 9 | 0 / 0 | 0,0012 | 6,1 | r4 |
| Beszélgetés: melyik szakértő<br>`companion_chat/council_attribution` | 4,33 | 5,00 | **5,00** | 4,3→5,0 | –→– | – | 0 / 2 | 0 / 0 | 0,0000 | 1,6 | nincs |
| Napi kártya: folyadék<br>`proactive_feed/hydration` | 4,40 | 3,60 | **5,00** | 3,2→3,4 | 4,2→4,4 | – | 0 / 10 | 0 / 0 | 0,0129 | 6,0 | r2 |
| Tények kigyűjtése<br>`companion_fact_extract/extract` | 4,87 | 4,87 | **4,97** | 4,7→4,8 | 4,7→4,9 | 29 / 1 | 1 / 30 | 0 / 0 | 0,0003 | 2,9 | nincs |
| Emlékek címkézése<br>`memory_label/classify` | 4,71 | 4,58 | **4,97** | 4,7→4,9 | 5,0→5,0 | 29 / 1 | 1 / 30 | 0 / 0 | 0,0001 | 0,9 | nincs |
| Emberek felismerése<br>`people_extraction/enrich_and_candidates` | 5,00 | 5,00 | **4,97** | 4,9→4,9 | 5,0→5,0 | 29 / 1 | 1 / 30 | 0 / 0 | 0,0001 | 1,5 | r1 |
| Beszélgetés: mit keressen ki<br>`companion_chat/conversation_plan` | 4,88 | 4,90 | **4,90** | 4,6→4,7 | 4,6→4,6 | – | 3 / 62 | 0 / 0 | 0,0000 | 3,0 | nincs |
| Bejelentkezésre adott mondat<br>`boop_day_close/checkin_line` | 4,40 | 4,53 | **4,90** | 3,5→3,9 | 3,6→4,0 | – | 3 / 30 | 0 / 0 | 0,0003 | 2,6 | r2 |
| Főzés: mit főztél<br>`recipe_cooked/extract` | 4,20 | 4,20 | **4,90** | 4,6→4,7 | 5,0→5,0 | 2 / 8 | 1 / 10 | 0 / 0 | 0,0003 | 2,7 | r1 |
| Technikai tipp<br>`train_technique/refine` | 5,00 | 5,00 | **4,90** | 4,0→4,4 | –→– | – | 1 / 10 | 0 / 0 | 0,0029 | 2,5 | nincs |
| Emlékek összevonása<br>`companion_fact_merge/judge` | 4,73 | 4,73 | **4,90** | 4,7→4,9 | 5,0→5,0 | 29 / 0 | 3 / 29 | 1 / 0 | 0,0008 | 1,7 | r1 |
| Heti előrejelzés<br>`proactive_prediction/generate` | 4,42 | 3,92 | **4,88** | 3,4→3,9 | 4,2→4,5 | – | 3 / 24 | 0 / 8 | 0,0008 | 5,5 | r3 |
| Beszélgetés: melyik adatból jött<br>`companion_chat/answer_attribution` | 4,95 | 4,70 | **4,83** | 4,9→4,8 | 5,0→5,0 | – | 1 / 24 | 0 / 0 | 0,0000 | 1,9 | nincs |
| Naptáresemény terhelése<br>`capacity_event_score/score` | 4,87 | 4,87 | **4,80** | 4,3→4,4 | –→– | 30 / 0 | 6 / 30 | 0 / 0 | 0,0002 | 1,6 | nincs |
| Életesemények<br>`companion_graph/extract_life_events` | 4,80 | 4,83 | **4,80** | 4,4→4,7 | 3,9→4,2 | 29 / 1 | 3 / 30 | 0 / 0 | 0,0001 | 1,4 | r1 |
| Emberekről szóló tények<br>`companion_person_fact_extract/extract` | 4,83 | 4,86 | **4,80** | 4,6→4,6 | 4,8→4,8 | 28 / 2 | 3 / 30 | 0 / 0 | 0,0002 | 2,0 | nincs |
| Gyors vagy mély válasz<br>`chat_fast_path/classify` | 4,75 | 4,75 | **4,77** | 4,8→4,8 | 5,0→5,0 | 30 / 0 | 11 / 60 | 0 / 0 | 0,0000 | 0,6 | nincs |
| Emlékek viszonya<br>`companion_fact_relation/relation` | 4,93 | 4,93 | **4,77** | 4,9→4,8 | –→– | 27 / 3 | 3 / 30 | 0 / 0 | 0,0001 | 1,0 | nincs |
| Kapcsolatok az emlékek közt<br>`companion_graph/structure_edges` | 4,80 | 4,80 | **4,77** | 4,0→4,2 | –→– | 28 / 2 | 4 / 30 | 0 / 0 | 0,0002 | 1,7 | nincs |
| Jelzés: beszélgetés<br>`companion_reflection/signal_chat_day` | 4,50 | 4,63 | **4,77** | 4,4→4,4 | 4,9→5,0 | 25 / 5 | 6 / 30 | 0 / 0 | 0,0002 | 2,0 | r2 |
| Jelzés: hála<br>`companion_reflection/signal_gratitude` | 4,20 | 4,00 | **4,73** | 4,0→4,4 | 4,8→4,9 | 28 / 2 | 6 / 30 | 0 / 0 | 0,0002 | 2,2 | r2 |
| Szakértők: jóslat<br>`character/szakertok-prediction` | 3,90 | 4,40 | **4,70** | 2,9→3,9 | 3,8→4,7 | – | 8 / 30 | 0 / 10 | 0,0005 | 4,2 | r2 |
| Jelzés: napló<br>`companion_reflection/signal_journal_entry` | 4,63 | 4,57 | **4,67** | 4,4→4,4 | 4,8→5,0 | 25 / 5 | 8 / 30 | 0 / 0 | 0,0002 | 2,2 | r2 |
| Főzés: melyik recept<br>`recipe_cooked/match` | 5,00 | 5,00 | **4,67** | 3,7→4,3 | –→– | – | 2 / 6 | 0 / 0 | 0,0000 | 2,0 | r1 |
| Emlékkeresés kérdése<br>`companion_recall/query_rewrite` | 4,47 | 4,37 | **4,63** | 4,2→4,4 | 4,4→4,3 | 25 / 5 | 7 / 30 | 0 / 0 | 0,0001 | 0,9 | r1 |
| Kamra gyors felvétel<br>`pantry_quick_add/estimate` | 4,60 | 4,60 | **4,60** | 4,6→4,6 | 5,0→5,0 | 8 / 2 | 2 / 10 | 0 / 0 | 0,0002 | 2,1 | nincs |
| Napi kártya: emberek<br>`proactive_feed/people` | 3,20 | 3,40 | **4,60** | 2,6→2,9 | 4,0→4,7 | – | 4 / 10 | 0 / 0 | 0,0093 | 1,5 | r1 |
| Heti áttekintés<br>`proactive_weekly_review/generate` | 3,45 | 3,65 | **4,60** | 4,0→3,9 | 3,9→4,0 | – | 5 / 20 | 0 / 0 | 0,0694 | 28,1 | r2 |
| Terhelési javaslat szövege<br>`capacity_proposal_words/words` | 4,80 | 4,83 | **4,57** | 4,3→4,1 | 4,3→4,0 | – | 7 / 30 | 0 / 0 | 0,0004 | 3,9 | nincs |
| Mintázat: ellenőrzés<br>`companion_hypothesis/critique` | 4,23 | 4,77 | **4,54** | 4,3→4,0 | 4,2→4,1 | – | 6 / 26 | 0 / 0 | 0,0000 | 14,2 | nincs |
| Szakértők: jellemrajz<br>`character/portrait` | 3,23 | 3,18 | **4,53** | 2,9→3,4 | 3,6→4,0 | – | 7 / 30 | 0 / 0 | 0,0005 | 4,3 | r4 |
| Szakértők: döntés<br>`character/integrate` | 4,20 | 4,40 | **4,40** | 3,5→3,3 | 4,6→4,4 | – | 9 / 20 | 0 / 0 | 0,0325 | 2,5 | r3 |
| Szakértők: napi megfigyelés<br>`character/observe` | 4,70 | 4,30 | **4,37** | 3,2→4,1 | 3,7→4,0 | – | 9 / 30 | 0 / 16 | 0,0002 | 2,9 | r2 |
| Szakértők: javaslat<br>`character/propose` | 3,79 | 3,41 | **4,36** | 3,1→3,6 | 3,9→4,6 | – | 13 / 44 | 0 / 0 | 0,0000 | 3,1 | r4 |
| Csapat heti kiadása (kikapcsolva)<br>`character_edition/voice` | 3,00 | 3,00 | **4,30** | 3,0→3,0 | 3,8→3,8 | – | 8 / 20 | 0 / 0 | 0,0010 | 9,0 | r3 |
| Beszélgetés: válasz<br>`companion_chat/stream` | 4,14 | 4,28 | **4,30** | 4,4→4,1 | 4,4→4,3 | – | 14 / 30 | 0 / 0 | 0,0175 | 14,8 | nincs |
| Emlék: napi összefoglaló<br>`companion_daily_summary/narrative` | 3,73 | 4,17 | **4,30** | 3,6→3,9 | 3,8→4,1 | – | 9 / 30 | 0 / 0 | 0,0004 | 4,3 | r2 |
| Beszélgetés: nem folyamatos válasz<br>`companion_chat/send` | 4,40 | 5,00 | **4,20** | 4,2→4,6 | 3,4→4,0 | – | 6 / 10 | 0 / 0 | 0,0261 | 21,4 | r2 |
| Receptműhely<br>`recipe_workshop/turn` | 4,20 | 4,40 | **4,20** | 4,2→4,4 | 4,6→3,8 | – | 5 / 10 | 0 / 0 | 0,0010 | 7,5 | r2 |
| Napzáró mondat<br>`boop_day_close/day_line` | 3,53 | 3,23 | **4,17** | 3,7→3,4 | 3,6→3,4 | – | 10 / 30 | 0 / 0 | 0,0001 | 1,0 | r3 |
| Heti kihívás<br>`proactive_challenge/generate` | 2,90 | 3,03 | **4,13** | 3,0→2,9 | 3,6→3,5 | – | 19 / 30 | 0 / 0 | 0,0013 | 10,3 | r3 |
| Heti memoár<br>`proactive_memoir/generate` | 3,80 | 4,00 | **4,10** | 4,0→3,8 | 4,3→4,2 | – | 9 / 20 | 0 / 0 | 0,0467 | 19,9 | r2 |
| Emlék: heti összefoglaló<br>`companion_consolidation/weekly` | 2,93 | 3,11 | **4,07** | 2,9→3,0 | 3,6→3,8 | – | 12 / 27 | 0 / 0 | 0,0007 | 6,9 | r3 |
| Gyors észrevétel<br>`companion_reflection/quick_notice` | 2,97 | 2,97 | **4,03** | 3,0→3,0 | 3,5→3,9 | – | 20 / 30 | 0 / 0 | 0,0006 | 4,7 | r3 |
| Rólam kép<br>`companion_portrait/generate` | 2,43 | 2,57 | **4,00** | 2,8→3,5 | 3,1→4,1 | – | 12 / 30 | 0 / 0 | 0,0011 | 9,2 | r3 |
| Étel felismerése szövegből<br>`meal_draft/text` | 4,03 | 4,30 | **4,00** | 4,0→4,1 | 4,5→4,6 | 18 / 12 | 17 / 30 | 0 / 0 | 0,0006 | 5,2 | r2 |
| Edzésterv<br>`train_meso_plan/generate` | 3,80 | 3,60 | **4,00** | 4,6→4,5 | 3,8→4,2 | – | 4 / 10 | 0 / 0 | 0,0354 | 16,6 | r1 |
| Szakértők: kísérlet<br>`character/szakertok-experiment` | 4,00 | 4,00 | **3,97** | 3,9→3,3 | 3,6→4,1 | – | 30 / 30 | 0 / 0 | 0,0006 | 5,7 | r3 |
| Napi összefoglaló ítéletei<br>`boop_brief/verdicts` | 2,77 | 2,83 | **3,90** | 3,5→3,4 | 3,7→3,7 | – | 20 / 30 | 0 / 0 | 0,0018 | 14,8 | r3 |
| Profil<br>`companion_profile/assemble` | 3,95 | 3,55 | **3,90** | 3,5→3,8 | 4,2→4,4 | – | 12 / 20 | 0 / 0 | 0,0155 | 6,6 | r1 |
| Csapatbeszélgetés: lezárás (kikapcsolva)<br>`team_chat/resolve` | 1,60 | 2,00 | **3,90** | 2,4→3,4 | 3,8→3,9 | – | 7 / 10 | 0 / 0 | 0,0005 | 4,5 | r3 |
| Mintázat: ötlet<br>`companion_hypothesis/propose` | 2,30 | 3,44 | **3,85** | 2,9→3,6 | 3,9→3,9 | 8 / 5 | 11 / 20 | 0 / 0 | 0,1452 | 35,4 | r4 |
| Napi kártya: dél<br>`proactive_feed/midday` | 2,20 | 1,40 | **3,85** | 3,6→3,4 | 4,0→3,6 | – | 12 / 20 | 0 / 0 | 0,0192 | 11,0 | r2 |
| Napi kártya: tanács<br>`proactive_feed/advice` | 1,40 | 3,60 | **3,80** | 3,2→2,9 | 4,0→4,3 | – | 9 / 10 | 0 / 0 | 0,0135 | 5,1 | r1 |
| Heti javaslatok<br>`proactive_weekly/generate` | 3,58 | 2,79 | **3,75** | 3,7→3,4 | 3,8→3,5 | – | 20 / 24 | 0 / 0 | 0,0018 | 15,2 | r2 |
| Napi kártya: reggel<br>`proactive_feed/morning` | 1,60 | 2,00 | **3,60** | 3,4→3,8 | 4,0→3,8 | – | 15 / 20 | 0 / 0 | 0,0232 | 15,5 | r3 |
| Csapatbeszélgetés: nyitás (kikapcsolva)<br>`team_chat/open` | 3,00 | 3,80 | **3,60** | 3,4→3,3 | 3,4→3,5 | – | 10 / 10 | 0 / 0 | 0,0007 | 6,2 | r2 |
| Beszélgetés: javasolt kérdések<br>`companion_chat/follow_ups` | 3,65 | 3,30 | **3,58** | 3,0→2,8 | 3,6→3,8 | – | 21 / 24 | 0 / 0 | 0,0000 | 1,0 | r3 |
| Emlék: havi összefoglaló<br>`companion_consolidation/monthly` | 2,33 | 3,22 | **3,56** | 3,0→3,0 | 3,7→3,8 | – | 6 / 9 | 0 / 0 | 0,0004 | 4,6 | r3 |
| Napi kártya: alvás<br>`proactive_feed/sleep` | 4,00 | 3,40 | **3,50** | 4,0→3,8 | 3,6→3,6 | – | 9 / 10 | 0 / 0 | 0,0230 | 12,0 | r3 |
| Recept leírása<br>`recipe_breakdown/prose` | 3,60 | 2,80 | **3,50** | 3,8→3,5 | 3,4→3,7 | – | 14 / 20 | 0 / 0 | 0,0031 | 27,0 | r2 |
| Edzésciklus értékelése<br>`meso_review/generate` | 3,60 | 4,20 | **3,40** | 3,8→4,0 | 4,0→3,5 | – | 6 / 10 | 0 / 0 | 0,0405 | 31,7 | r2 |
| Nap értékelése<br>`day_review/narrate` | 1,97 | 2,70 | **3,20** | 3,2→2,9 | 3,2→3,1 | – | 26 / 30 | 0 / 0 | 0,0022 | 20,4 | r3 |
| Szakértők: összetett döntés<br>`character/integrate-complex` | 3,69 | 3,88 | **3,17** | 3,8→2,7 | 4,3→3,8 | – | 11 / 12 | 0 / 0 | 0,0520 | 37,7 | r4 |
| Napi kártya: súly<br>`proactive_feed/weight` | 2,60 | 4,00 | **3,00** | 3,2→3,6 | 4,3→3,7 | – | 8 / 10 | 0 / 0 | 0,0199 | 7,3 | r3 |
| Étkezési tipp<br>`meal_coach/verdict` | 1,33 | 1,00 | **2,93** | 2,6→3,3 | 3,3→3,8 | – | 29 / 30 | 0 / 1 | 0,0043 | 34,7 | r3 |
| Napi kártya: este<br>`proactive_feed/evening` | 3,60 | 2,40 | **2,75** | 3,0→3,0 | 3,8→3,5 | – | 19 / 20 | 0 / 1 | 0,0198 | 10,6 | r2 |
| Szakértők: szkeptikus<br>`character/skeptic` | 2,96 | 2,36 | **2,00** | 3,5→3,1 | 3,8→3,4 | – | 12 / 18 | 0 / 0 | 0,0000 | 14,7 | r2 |

## Hogyan olvasd

- **Pontosság** 1-től 5-ig: a bíró minden állítást összevet azzal, amit a funkció megkapott. Egyetlen téves vagy kitalált
  állítás 1 pontra viszi az esetet, ezért a 4,0 körüli átlag nem „kicsit pontatlan”, hanem néhány hibás és sok hibátlan
  szöveg keveréke.
- **1.** és **2.**: ugyanaz a feladatsor kétszer, változtatás nélkül. **Záró**: a félretett feladatok, amelyeket a hangolás
  közben senki nem nézett meg, egyszer lefuttatva az új utasításokkal. Ez a végleges szám, jobb eredményért nem ismételtük.
- A záró feladatsor más esetekből áll, mint az első kettő, ezért a nyereséget a körönkénti páros összevetés bizonyítja
  (ugyanazok az esetek, egy bíró, egymás mellett), nem a két oszlop különbsége. A 48, változtatás nélkül élesített utasítás ott nyert. Az
  ötöt (`r4`: szakértői javaslat, összetett döntés, havi mélyolvasás, jellemrajz, mintázatötlet) a független átnézés után
  pontosítottuk; ezeket már csak a záró futás mérte.
- **Utasítás**: melyik körben készült az élesített változat; „nincs” = a funkció változatlan maradt. Öt `r1` jelű
  valójában az `r1b` pótkörből való (a szövegük a `rules/r1b.json` fájlban van).
- **Hiba / üres**: a záró futásban hány eset végződött hibával, és hányszor hallgatott a funkció. Az üres válasz akkor kap
  5-öst, ha a bíró szerint tényleg nem volt mondanivaló.
- **Jó / rossz**: ahol van megadott helyes válasz. A „Főzés: mit főztél” sorában ez a kamrával való párosítás **előtti** neveket
  nézi, ezért ott nem hibaszám; a párosítást a következő sor méri.

## Amit nem mértünk

| Mi | Miért |
|---|---|
| Fotós funkciók: étel fotóról (46 hívás 60 nap alatt), kamra fotóról, recept fotóról, kép a beszélgetésben | A tulajdonos saját képei kellenének hozzá. Állapotuk ismeretlen, nem jó és nem rossz. |
| Szakértők egymás közti vitája | Élesben ki van kapcsolva, Claude-on még egyszer sem futott. |
| Küldetések szövege (`quest_flavor/rewrite`) | A funkció már nincs a szerverben. |
| Amit 60 napja senki nem használt: diagnózis és kísérletjavaslat, negyedéves visszatekintés, tények újraellenőrzése, szokás- és életcél-javaslat, pénzügyi és levél-funkciók, alváskép, étkezési sáv és kiegészítő-elhelyezés | Nincs mérhető forgalom; a terv szerint kimaradt. |

## Mennyire bízhatsz a bíróban

- Egy második, másik cégtől való bíró 5 funkciónál 10-10 esetet újrapontozott ([részletek](cross-check.md)). Szigorúbb: minden
  következtetésre 1-est ad, azokra is, amelyeket egy olvasó elfogad. A mérce az első bíróé maradt.
- 7730 korábbi ítéletből 2-ben a bíró a mai naptárat nézte a próba dátuma helyett. Az eredményt nem mozdítja, így hagytuk.
- Olyan szövegre, amely nem állít adatot (javasolt kérdések, szakértői kísérlet), a bíró legfeljebb 4-et ad. Ott a 4,9 ezzel a
  mércével nem érhető el.
- A szkeptikus szakértő saját adatlekérdezéseit a bíró nem látja, ezért azt is hibának veheti, ami igaz. (Azóta javítva, `mezo-r36n9.573`.)


## Amit a számok mögött látni kell

- **Olvashatatlan válasz.** A Claude néha hibás formában válaszol, és az alkalmazás eldobja. Utasítás nélkül 2728 válaszból 8,
  a záró futásban a mintázat ellenőrzésénél 26-ból 1, az étkezési tippnél 30-ból 1, a tanácskártyánál 10-ből 2, az esti kártyánál
  24-ből 1. A mintázat ellenőrzésének utasítását emiatt vettük ki: 4 / 7 választ tett használhatatlanná. A közös javítás:
  `mezo-r36n9.561`.
- **Több hallgatás.** A szakértők napi megfigyelése (30-ból 16), a jóslatuk (30-ból 10) és a heti előrejelzés (24-ből 8) többször
  nem ír semmit. A pontszámuk egy része ebből jön. Ahol megszólalnak, ott is javultak a hangoláskor.
- **Hasznosság.** Egy élesített utasításnál a hasznosság a megengedett 0,2-nél többet esett: a heti emlék-összefoglalónál 0,25-öt,
  miközben a pontossága 0,57-et nőtt. Megtartottuk.
- **A hibák egy része nem a modellé.** Néhány funkció félreérthető vagy hiányos adatot kap (például „utolsó mozgás” = a bejegyzés
  utolsó módosítása). Ezt utasítással nem lehet kijavítani, és minden szolgáltatót érint: `mezo-r36n9.562`.
- **A nap értékelése lassabb.** Alaposabb gondolkodással 18 mp a jellemző ideje (leghosszabb 32 mp), a telefon 20 mp-ig vár;
  ilyenkor a korábbi szöveg látszik, az új a következő megnyitáskor. Javítás: `mezo-r36n9.564`.

## Mennyibe kerülne egy erősebb modell a 4,9 alattiaknál

Havi ár az elmúlt 60 nap hívásszámából és a listaárból, a mostani használat mellett. **Azt nem mértük, hogy az erősebb modell
elérné-e a 4,9-et**: ez csak az ár, a hasznához külön mérés kell. Modell a tulajdonos döntése nélkül nem változik.

| Funkció | Pontosság | Hívás / hó | Mai ára / hó | Erősebb modellel / hó |
|---|---|---|---|---|
| Szakértők: szkeptikus | 2,00 | 74 | 0,19 $ | 3,77 $ (Sonnet) |
| Napi kártya: este | 2,75 | 15 | 0,29 $ | 0,58 $ (Opus) |
| Étkezési tipp | 2,93 | 50 | 0,21 $ | 4,27 $ (Sonnet) |
| Napi kártya: súly | 3,00 | 2 | 0,04 $ | 0,08 $ (Opus) |
| Szakértők: összetett döntés | 3,17 | 12 | 1,21 $ | már a legerősebb (Opus) |
| Nap értékelése | 3,20 | 40 | 0,09 $ | 1,76 $ (Sonnet) |
| Edzésciklus értékelése | 3,40 | 1 | 0,04 $ | 0,08 $ (Opus) |
| Napi kártya: alvás | 3,50 | 3 | 0,06 $ | 0,11 $ (Opus) |
| Recept leírása | 3,50 | 17 | 0,05 $ | 1,02 $ (Sonnet) |
| Emlék: havi összefoglaló | 3,56 | 2 | 0,00 $ | 0,01 $ (Sonnet) |
| Beszélgetés: javasolt kérdések | 3,58 | 19 | 0,00 $ | 0,03 $ (Sonnet) |
| Napi kártya: reggel | 3,60 | 23 | 0,52 $ | 1,04 $ (Opus) |
| Csapatbeszélgetés: nyitás (kikapcsolva) | 3,60 | 5 | 0,00 $ | 0,06 $ (Sonnet) |
| Heti javaslatok | 3,75 | 2 | 0,00 $ | 0,05 $ (Sonnet) |
| Napi kártya: tanács | 3,80 | 2 | 0,02 $ | 0,04 $ (Opus) |
| Mintázat: ötlet | 3,85 | 64 | 3,70 $ | 7,39 $ (Opus) |
| Napi kártya: dél | 3,85 | 24 | 0,45 $ | 0,90 $ (Opus) |
| Napi összefoglaló ítéletei | 3,90 | 174 | 0,31 $ | 6,15 $ (Sonnet) |
| Profil | 3,90 | 4 | 0,09 $ | már a legerősebb (Opus) |
| Csapatbeszélgetés: lezárás (kikapcsolva) | 3,90 | 2 | 0,00 $ | 0,02 $ (Sonnet) |
| Szakértők: kísérlet | 3,97 | 3 | 0,00 $ | 0,03 $ (Sonnet) |
| Étel felismerése szövegből | 4,00 | 14 | 0,05 $ | 1,08 $ (Sonnet) |
| Edzésterv | 4,00 | 1 | 0,02 $ | 0,04 $ (Opus) |
| Emlék: heti összefoglaló | 4,07 | 6 | 0,00 $ | 0,07 $ (Sonnet) |
| Heti memoár | 4,10 | 5 | 0,45 $ | már a legerősebb (Opus) |
| Heti kihívás | 4,13 | 9 | 0,01 $ | 0,21 $ (Sonnet) |
| Napzáró mondat | 4,17 | 2 | 0,00 $ | 0,01 $ (Sonnet) |
| Beszélgetés: nem folyamatos válasz | 4,20 | 2 | 0,05 $ | 0,10 $ (Opus) |
| Receptműhely | 4,20 | 2 | 0,00 $ | 0,03 $ (Sonnet) |
| Csapat heti kiadása (kikapcsolva) | 4,30 | 12 | 0,01 $ | 0,25 $ (Sonnet) |
| Beszélgetés: válasz | 4,30 | 25 | 0,66 $ | 1,32 $ (Opus) |
| Emlék: napi összefoglaló | 4,30 | 25 | 0,01 $ | 0,18 $ (Sonnet) |
| Szakértők: javaslat | 4,36 | 183 | 0,12 $ | 2,31 $ (Sonnet) |
| Szakértők: napi megfigyelés | 4,37 | 94 | 0,02 $ | 0,47 $ (Sonnet) |
| Szakértők: döntés | 4,40 | 24 | 1,35 $ | már a legerősebb (Opus) |
| Szakértők: jellemrajz | 4,53 | 1 | 0,00 $ | 0,02 $ (Sonnet) |
| Mintázat: ellenőrzés | 4,54 | 51 | 2,79 $ | 5,58 $ (Opus) |
| Terhelési javaslat szövege | 4,57 | 12 | 0,01 $ | 0,11 $ (Sonnet) |
| Kamra gyors felvétel | 4,60 | 3 | 0,00 $ | 0,01 $ (Sonnet) |
| Napi kártya: emberek | 4,60 | 2 | 0,01 $ | 0,03 $ (Opus) |
| Heti áttekintés | 4,60 | 5 | 0,36 $ | már a legerősebb (Opus) |
| Emlékkeresés kérdése | 4,63 | 4 | 0,00 $ | 0,01 $ (Sonnet) |
| Főzés: melyik recept | 4,67 | 2 | 0,00 $ | 0,00 $ (Sonnet) |
| Szakértők: jóslat | 4,70 | 4 | 0,00 $ | 0,04 $ (Sonnet) |
| Gyors vagy mély válasz | 4,77 | 6 | 0,00 $ | 0,00 $ (Sonnet) |
| Kapcsolatok az emlékek közt | 4,77 | 4 | 0,00 $ | 0,01 $ (Sonnet) |
| Jelzés: beszélgetés | 4,77 | 7 | 0,00 $ | 0,04 $ (Sonnet) |
| Naptáresemény terhelése | 4,80 | 29 | 0,03 $ | 0,56 $ (Sonnet) |
| Életesemények | 4,80 | 20 | 0,01 $ | 0,11 $ (Sonnet) |
| Emberekről szóló tények | 4,80 | 26 | 0,00 $ | 0,08 $ (Sonnet) |
| Beszélgetés: melyik adatból jött | 4,83 | 14 | 0,02 $ | 0,50 $ (Sonnet) |
| Heti előrejelzés | 4,88 | 4 | 0,01 $ | 0,14 $ (Sonnet) |
| Emlékek összevonása | 4,90 | 16 | 0,06 $ | 0,12 $ (Opus) |

Élő darabszám nélkül (külön nem naplózott hívás): Rólam kép (4,00), Gyors észrevétel (4,03), Jelzés: napló (4,67), Jelzés: hála (4,73), Emlékek viszonya (4,77).

A „már a legerősebb” sorokon modellváltás nem segít; ott szűkebb feladat vagy egy második, ellenőrző lépés jöhet szóba.
