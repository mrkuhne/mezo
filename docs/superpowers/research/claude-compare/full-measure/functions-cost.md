# Minden AI funkció egy listában: pontosság, élő költség, idő (2026-12-28, `mezo-r36n9.570`)

A tulajdonos kérése (2026-12-28): „kérek egy listát közben arról, hogy melyik featurerre mit mértünk és mekkora költsége van kb havonta”.

**Hogyan olvasd.** A pontosság (a leírt tények igazak-e), a hasznosság és a magyarság 1–5-ös pont kitalált eseteken; az „Eset” a pontozott
válaszok száma. A hívásszám az elmúlt 30 nap élő naplójából van, minden felhasználóval együtt. **A havi költség becslés:** hívásszám × a
Claude tényleges hívásonkénti ára; ahol élőben legfeljebb egy Claude-hívás volt, ott a méréskori ár. Az idő ugyanígy: élő középérték, vagy a mérésé.

- `*` a javítás utáni, félretett eseteken mért szám ([below4.md](below4.md)). Az étkezési tippnél és a profilnál a javítást visszavontuk, ott az élő, eredeti változat száma áll. A többi a [záró mérésé](README.md); a két feladatsor
  nem azonos, ezért két funkció pontszáma csak nagyjából vethető össze.
- `**` ugyanez, már az erősebb modellel; a hasznosság és a magyarság a korábbi modellé.
- Nap értékelése: az ára és az ideje egyetlen élő hívásból van. Esti kártya: a próbából, az erősebb modellel.
- A napi kártyák december 9. óta nem készülnek (`mezo-r36n9.574`).
- A mintázatkeresés 2026-12-28 óta hetente kétszer fut, nem minden éjjel (`mezo-r36n9.576`): a két „Mintázat” sor együtt várhatóan 8,6 $ helyett kb. 2,5 $ havonta. A táblázat még az éjszakánkénti futást mutatja.
- Nem mértük: étel fotóról (38 hívás), a szakértők vitája (274 hívás, azóta kikapcsolva), kép a beszélgetésben (1 hívás).

| Funkció | Pontosság | Hasznos | Magyarság | Eset | Hívás / 30 nap | Cent / hívás | Becsült $ / hó | Mp |
|---|---|---|---|---|---|---|---|---|
| Mintázat: ötlet | 3,39* | 3,4 | 3,8 | 18 | 80 | 5,8 | 4,68 $ | 16,4 |
| Mintázat: ellenőrzés | 4,54 | 4,0 | 4,1 | 26 | 72 | 5,5 | 3,94 $ | 8,5 |
| Szakértők: döntés | 4,40 | 3,3 | 4,4 | 20 | 34 | 5,6 | 1,90 $ | 11,1 |
| Szakértők: összetett döntés | 4,08* | 3,2 | 4,2 | 12 | 18 | 10,1 | 1,82 $ | 20,8 |
| Nap értékelése | 4,87** | 3,1 | 3,5 | 30 | 45 | 3,3 | 1,49 $ | 25,3 |
| Beszélgetés: válasz | 4,30 | 4,1 | 4,3 | 30 | 46 | 2,7 | 1,24 $ | 4,6 |
| Heti memoár | 4,10 | 3,8 | 4,2 | 20 | 7 | 8,5 | 0,59 $ | 20,9 |
| Heti áttekintés | 4,60 | 3,9 | 4,0 | 20 | 5 | 8,9 | 0,45 $ | 34,4 |
| Napi összefoglaló ítéletei | 3,77* | 3,6 | 3,7 | 30 | 224 | < 0,1 | 0,21 $ | 8,4 |
| Étkezési tipp | 3,17* | 3,4 | 3,6 | 30 | 45 | 0,4 | 0,19 $ | 34,7 |
| Napi kártya: reggel | 3,60* | 3,9 | 3,8 | 20 | 7 | 2,3 | 0,16 $ | 15,5 |
| Beszélgetés: mit keressen ki | 4,90 | 4,7 | 4,6 | 62 | 64 | 0,2 | 0,15 $ | 0,9 |
| Szakértők: javaslat | 4,36 | 3,6 | 4,6 | 44 | 225 | < 0,1 | 0,15 $ | 4,3 |
| Szakértők: szkeptikus | 3,56* | 3,9 | 3,7 | 9 | 54 | 0,2 | 0,14 $ | 13,3 |
| Profil | 3,95* | 3,6 | 4,5 | 20 | 5 | 2,3 | 0,11 $ | 7,3 |
| Napi kártya: dél | 4,15* | 3,4 | 3,7 | 20 | 4 | 1,9 | 0,08 $ | 11,0 |
| Emlékek összevonása | 4,90 | 4,9 | 5,0 | 29 | 18 | 0,4 | 0,07 $ | 1,4 |
| Napi kártya: este | 4,10** | 3,5 | 3,8 | 20 | 1 | 5,8 | 0,06 $ | 18,0 |
| Beszélgetés: melyik adatból jött | 4,83 | 4,8 | 5,0 | 24 | 27 | 0,2 | 0,05 $ | 2,6 |
| Naptáresemény terhelése | 4,80 | 4,4 | – | 30 | 45 | < 0,1 | 0,04 $ | 6,2 |
| Edzésciklus értékelése | 4,10* | 4,0 | 4,0 | 10 | 1 | 4,0 | 0,04 $ | 31,7 |
| Recept leírása | 3,80* | 3,9 | 4,0 | 20 | 10 | 0,3 | 0,03 $ | 27,0 |
| Emlékek címkézése | 4,97 | 4,9 | 5,0 | 30 | 26 | 0,1 | 0,03 $ | 7,5 |
| Beszélgetés: nem folyamatos válasz | 4,20 | 4,6 | 4,0 | 10 | 1 | 2,6 | 0,03 $ | 21,4 |
| Szakértők: havi mélyolvasás | 5,00 | 4,4 | 4,2 | 9 | 21 | 0,1 | 0,03 $ | 6,1 |
| Szakértők: napi megfigyelés | 4,37 | 4,1 | 4,0 | 30 | 91 | < 0,1 | 0,02 $ | 2,7 |
| Tények kigyűjtése | 4,97 | 4,8 | 4,9 | 30 | 46 | < 0,1 | 0,02 $ | 1,4 |
| Emlék: napi összefoglaló | 4,30 | 3,9 | 4,1 | 30 | 23 | < 0,1 | 0,01 $ | 4,6 |
| Terhelési javaslat szövege | 4,57 | 4,1 | 4,0 | 30 | 21 | < 0,1 | 0,01 $ | 4,0 |
| Emberek felismerése | 4,97 | 4,9 | 5,0 | 30 | 22 | < 0,1 | 0,01 $ | 1,2 |
| Étel felismerése szövegből | 4,00 | 4,1 | 4,6 | 30 | 13 | < 0,1 | 0,01 $ | 5,2 |
| Heti előrejelzés | 4,88 | 3,9 | 4,5 | 24 | 5 | 0,2 | 0,01 $ | 6,1 |
| Emberekről szóló tények | 4,80 | 4,6 | 4,8 | 30 | 46 | < 0,1 | 0,01 $ | 1,2 |
| Életesemények | 4,80 | 4,7 | 4,2 | 30 | 22 | < 0,1 | 0,01 $ | 1,4 |
| Technikai tipp | 4,90 | 4,4 | – | 10 | 2 | 0,3 | 0,01 $ | 2,5 |
| Szakértők: jóslat | 4,70 | 3,9 | 4,7 | 30 | 8 | < 0,1 | < 0,01 $ | 4,5 |
| Szakértők: kísérlet | 4,07* | 3,2 | 4,1 | 30 | 6 | < 0,1 | < 0,01 $ | 6,0 |
| Beszélgetés: melyik szakértő | 5,00 | 5,0 | – | 2 | 35 | < 0,1 | < 0,01 $ | 0,5 |
| Emlék: heti összefoglaló | 4,07 | 3,0 | 3,8 | 27 | 7 | < 0,1 | < 0,01 $ | 4,9 |
| Beszélgetés: javasolt kérdések | 4,21* | 3,5 | 4,3 | 24 | 37 | < 0,1 | < 0,01 $ | 1,1 |
| Jelzés: beszélgetés | 4,77 | 4,4 | 5,0 | 30 | 9 | < 0,1 | < 0,01 $ | 3,2 |
| Szakértők: jellemrajz | 4,53 | 3,4 | 4,0 | 30 | 3 | < 0,1 | < 0,01 $ | 5,7 |
| Bejelentkezésre adott mondat | 4,90 | 3,9 | 4,0 | 30 | 4 | < 0,1 | < 0,01 $ | 2,6 |
| Emlék: havi összefoglaló | 5,00* | 3,3 | 3,9 | 9 | 2 | < 0,1 | < 0,01 $ | 4,6 |
| Emlékkeresés kérdése | 4,63 | 4,4 | 4,3 | 30 | 7 | < 0,1 | < 0,01 $ | 0,9 |
| Kamra gyors felvétel | 4,60 | 4,6 | 5,0 | 10 | 3 | < 0,1 | < 0,01 $ | 2,1 |
| Főzés: mit főztél | 4,90 | 4,7 | 5,0 | 10 | 2 | < 0,1 | < 0,01 $ | 2,7 |
| Gyors vagy mély válasz | 4,77 | 4,8 | 5,0 | 60 | 11 | < 0,1 | < 0,01 $ | 0,6 |
| Napzáró mondat | 4,17 | 3,4 | 3,4 | 30 | 2 | < 0,1 | < 0,01 $ | 1,0 |
| Kapcsolatok az emlékek közt | 4,77 | 4,2 | – | 30 | 1 | < 0,1 | < 0,01 $ | 1,7 |
| Főzés: melyik recept | 4,67 | 4,3 | – | 6 | 2 | < 0,1 | < 0,01 $ | 2,0 |
| Csapat heti kiadása (kikapcsolva) | 4,30 | 3,0 | 3,8 | 20 | 0 | 0,1 | nem futott | 9,0 |
| Csapatbeszélgetés: lezárás (kikapcsolva) | 4,50* | 3,8 | 4,1 | 10 | 0 | < 0,1 | nem futott | 4,5 |
| Csapatbeszélgetés: nyitás (kikapcsolva) | 4,10* | 3,5 | 4,6 | 10 | 0 | < 0,1 | nem futott | 6,2 |
| Edzésterv | 4,00 | 4,5 | 4,2 | 10 | 0 | 3,5 | nem futott | 16,6 |
| Emlékek viszonya | 4,77 | 4,8 | – | 30 | 0 | < 0,1 | nem futott | 1,0 |
| Gyors észrevétel | 4,03 | 3,0 | 3,9 | 30 | 0 | < 0,1 | nem futott | 4,7 |
| Heti javaslatok | 3,96* | 3,7 | 3,4 | 24 | 0 | 0,2 | nem futott | 15,2 |
| Heti kihívás | 4,13 | 2,9 | 3,5 | 30 | 0 | 0,1 | nem futott | 10,3 |
| Jelzés: hála | 4,73 | 4,4 | 4,9 | 30 | 0 | < 0,1 | nem futott | 2,2 |
| Jelzés: napló | 4,67 | 4,4 | 5,0 | 30 | 0 | < 0,1 | nem futott | 2,2 |
| Napi kártya: alvás | 3,60* | 3,5 | 3,7 | 10 | 0 | 2,3 | nem futott | 12,0 |
| Napi kártya: emberek | 4,60 | 2,9 | 4,7 | 10 | 0 | 0,9 | nem futott | 1,5 |
| Napi kártya: folyadék | 5,00 | 3,4 | 4,4 | 10 | 0 | 1,3 | nem futott | 6,0 |
| Napi kártya: súly | 3,50* | 3,8 | 3,9 | 10 | 0 | 2,0 | nem futott | 7,3 |
| Napi kártya: tanács | 4,10* | 3,9 | 4,0 | 10 | 0 | 1,4 | nem futott | 5,1 |
| Receptműhely | 4,20 | 4,4 | 3,8 | 10 | 0 | 0,1 | nem futott | 7,5 |
| Rólam kép | 4,00 | 3,5 | 4,1 | 30 | 0 | 0,1 | nem futott | 9,2 |
