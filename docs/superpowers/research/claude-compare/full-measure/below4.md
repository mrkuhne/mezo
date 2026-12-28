# A 4,0 alatti AI funkciók javítása (2026-12-28, `mezo-r36n9.573`)

A záró mérésben ([README](README.md)) 21 funkció pontossága maradt 4,0 alatt. A tulajdonos kérése: „közben minden ami 4 alatt
van kérlek kezdj el reszelni kód , prompt bármi”. A hibák nagy része a bemenetből jött: félreérthető címkék, hiányzó napnevek,
összekevert ablakok, a modellre hagyott számolás. Ezért először az adatot és a kódot javítottuk, az utasítást csak utána.

**Összesítve, a félretett eseteken: 3,62 → 3,97 pontosság (326 páros összevetés, +0,35 ± 0,10); téves állítást tartalmazó válasz
57 → 39.** Ez az élesbe kerülő 19 funkció; a két visszavont
funkcióval együtt 3,60 → 3,84 (376 pár, +0,24 ± 0,10; téves állítás 67 → 57). Külön-külön csak a „javult” sorok bizonyítottak. 10 funkció éri el a 4,0-t a 21-ből (előtte 6).

| Funkció | Előtte | **Utána** | Különbség ± szórás¹ | Ítélet | Szabályok | Hasznos | Magyarság | Pár |
|---|---|---|---|---|---|---|---|---|
| Nap értékelése | 3,10 | **4,50** | +1,40 ± 0,27 | javult | 2,9→3,2 | 3,0→3,1 | 3,5→3,5 | 30 |
| Beszélgetés: javasolt kérdések | 3,00 | **4,21** | +1,21 ± 0,33 | javult | 2,1→3,6 | 2,2→3,5 | 3,7→4,3 | 24 |
| Emlék: havi összefoglaló | 4,11 | **5,00** | +0,89 ± 0,48 | nem bizonyított | 3,7→4,0 | 3,3→3,3 | 3,8→3,9 | 9 |
| Napi kártya: tanács | 3,20 | **4,10** | +0,90 ± 0,55 | nem bizonyított | 3,8→3,9 | 3,8→3,9 | 3,9→4,0 | 10 |
| Napi kártya: este | 2,90 | **3,55** | +0,65 ± 0,45 | nem bizonyított | 3,0→3,0 | 3,1→3,5 | 3,6→3,8 | 20 |
| Napi kártya: dél | 3,55 | **4,15** | +0,60 ± 0,37 | nem bizonyított | 3,5→3,5 | 3,4→3,4 | 3,8→3,7 | 20 |
| Étkezési tipp (visszavonva) | 3,17 | **2,57** | −0,60 ± 0,39 | nem bizonyított | 3,9→3,5 | 3,4→3,4 | 3,6→3,4 | 30 |
| Csapatbeszélgetés: nyitás (kikapcsolva) | 3,70 | **4,10** | +0,40 ± 0,40 | nem bizonyított | 3,8→4,2 | 3,0→3,5 | 3,9→4,6 | 10 |
| Szakértők: összetett döntés | 3,67 | **4,08** | +0,42 ± 0,45 | nem bizonyított | 3,9→3,8 | 3,4→3,2 | 4,0→4,2 | 12 |
| Napi összefoglaló ítéletei | 3,53 | **3,77** | +0,23 ± 0,37 | nem bizonyított | 4,2→4,2 | 3,5→3,6 | 3,5→3,7 | 30 |
| Mintázat: ötlet | 3,22 | **3,39** | +0,17 ± 0,62 | nem bizonyított | 3,3→3,1 | 3,3→3,4 | 3,9→3,8 | 18 |
| Heti javaslatok ² | 3,75 | **3,96** | +0,21 ± 0,39 | nem bizonyított | 3,6→3,3 | 3,5→3,7 | 3,3→3,4 | 24 |
| Szakértők: szkeptikus | 3,67 | **3,56** | −0,11 ± 0,79 | nem bizonyított | 3,4→3,9 | 3,7→3,9 | 3,9→3,7 | 9 |
| Edzésciklus értékelése | 4,00 | **4,10** | +0,10 ± 0,72 | nem bizonyított | 4,1→4,3 | 4,0→4,0 | 3,6→4,0 | 10 |
| Napi kártya: súly | 3,50 | **3,50** | +0,00 ± 0,56 | nem bizonyított | 3,7→3,6 | 3,8→3,8 | 3,8→3,9 | 10 |
| Csapatbeszélgetés: lezárás (kikapcsolva) | 4,60 | **4,50** | −0,10 ± 0,46 | nem bizonyított | 4,4→4,5 | 3,5→3,8 | 3,9→4,1 | 10 |
| Szakértők: kísérlet | 4,17 | **4,07** | −0,10 ± 0,09 | nem bizonyított | 3,6→3,5 | 3,2→3,2 | 3,8→4,1 | 30 |
| Recept leírása | 4,05 | **3,80** | −0,25 ± 0,45 | nem bizonyított | 3,0→3,5 | 3,5→3,9 | 3,9→4,0 | 20 |
| Napi kártya: reggel | 3,90 | **3,60** | −0,30 ± 0,42 | nem bizonyított | 3,8→3,2 | 4,0→3,9 | 3,8→3,8 | 20 |
| Napi kártya: alvás | 4,40 | **3,60** | −0,80 ± 0,51 | nem bizonyított | 3,4→3,0 | 3,8→3,5 | 3,8→3,7 | 10 |
| Profil (visszavonva) | 3,95 | **3,70** | −0,25 ± 0,40 | nem bizonyított | 4,0→3,7 | 3,6→3,5 | 4,5→4,4 | 20 |

¹ Ugyanazok az esetek a javítás előtti és utáni kóddal, egymás mellett pontozva; a szórás a páros különbség standard hibája.
„Javult” = a különbség nagyobb a szórás kétszeresénél. Az „Előtte” azért tér el a README záró számától, mert a válaszok itt
újra elkészültek; ez a mérés saját szórását is mutatja. A tanács két sorában a bíró mindkét oldalon látja, mit kérdezett le a szakértő.

² **Nem független szám.** A heti javaslatnál az első ellenőrző kör hibáit megnéztük a félretett eseteken, és azok alapján
javítottunk (első köre: 3,58).

- **Étkezési tipp: visszavonva.** A hangoló eseteken javulni látszott (2,93 → 3,60), a félretetteken kétszer is gyengébb lett
  (3,17 → 2,87, majd egy javítás után 2,57). Az eredeti utasítás és bemenet maradt; csak a hibatűrő beolvasás és a bejelentkezés
  közös, pontosabb felirata új benne.
- **Profil: visszavonva.** A rövidített bemenet nem volt jobb, és kimaradt belőle használandó adat. Az eredeti maradt.
- **Alvás és reggeli kártya:** gyengébb szám, de egyedi tévesztések, közös ok nélkül, a szóráson belül. Az adatjavítás maradt.

## Második ellenőrzés: kész, kikapcsolva

Egy olcsó modell a kész szöveget még egyszer összeveti a bemenettel. Külön próbán javított (étkezési tipp 2,80 → 3,87), de az
élesben használt úton nem: étkezési tipp 3,60 → 3,50, nap értékelése 3,97 → 4,13. Ezért ki van kapcsolva.

## Erősebb modell a javított bemeneten (`mezo-r36n9.570`)

| Funkció | Modell | Félretett esetek | Hangoló esetek | Ma / hó | Erősebbel / hó |
|---|---|---|---|---|---|
| Nap értékelése | Haiku → Sonnet | 4,50 → **4,87** (+0,37 ± 0,17) | 4,13 → 4,90 | 0,09 $ | 1,76 $ |
| Napi kártya: este | Sonnet → Opus | 3,55 → **4,10** (+0,55 ± 0,42) | 4,05 → 4,50 | 0,29 $ | 0,58 $ |
| Étkezési tipp ³ | Haiku → Sonnet | nem mértük | 3,60 → 3,90 | 0,21 $ | 4,27 $ |

³ A később visszavont bemeneten.

Ajánlás: a nap értékelése és az esti kártya kapja meg, az étkezési tipp és a szkeptikus ne. **A tulajdonos döntése (2026-12-28):
„Mindenképp kapjon igen.”** A két funkció az erősebb modellen fut, a többi változatlan. Az erősebb modell az esti kártyánál nem bizonyított, csak valószínű.

## Adatok

Ítéletek: `judge-below4-held.jsonl`, `judge-below4-tuning.jsonl` (a `round` mező a kör). Válaszok: `raw/below4.tar.xz`. Az `s0` és `s1`
kör itt nem azonos a korábbi, azonos nevű próbával (`raw/s0.tar.xz`). Félretett körök: előtte `s0`, `t0`, `hc0`; utána `f1`,
`ft1`, `hc1`, és `f2` a heti javaslatnál és az étkezési tippnél; erősebb modell `fx1`. A hangoló körök ingyen, az előfizetésen futottak; a tanács fizetős
lekérdezéseivel és a modellpróbával együtt a program eddig 67,24 dollárba került a 70-ből.
