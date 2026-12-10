---
cim: A Napló fül — bejelentkezés, jelölők, napló, mai számok
szint: Funkció
terulet: Napló
allapot: Ellenőrzés
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [Világos S3]
osszefoglalo: A Napló fül a napod műhelye: fent a hét napjai, alatta bejelentkezés, kézi sorok (víz, koffein, alkohol, kiegészítők, sport), napló és az automatikus számok, soronként.
---

## Mit csinál
A Napló fül (az alsó sáv második helye) fentről lefelé ezt mutatja:

- **Fejléc** — bal felső sarokban a **naptár gomb**: bármelyik korábbi nap kiválasztható, a pötty azokat a napokat jelöli, amikor volt bejegyzés. Mellette nagy betűvel „Napló”, alatta a kiválasztott nap („december 10., csütörtök”, például) — ugyanúgy, mint az Edzés fejlécében, és a heti sáv is ugyanakkora (2026-12-10). Alatta a **hét napjai** (hétfőtől vasárnapig). Egy napra koppintva az egész fül arra a napra vált; a pipás kör azt jelzi, hogy aznap volt bejegyzés. A sávot oldalra húzva az előző hétre lapozol (a jövő napjai nem választhatók).
- **A nap négy bejelentkezése** (2026-12-10) — teljes szélességű jelenet a fejléc alatt: nagy „2 / 4 kész” (például), alatta egy mondat arról, melyik bejelentkezés van most nyitva, és a négy pillanat rajzzal (Reggel, Délben, Délután, Este). A kész mellett pipa, az idő és az energia — rákoppintva megmutatja a válaszokat; a nyitott arany gyűrűt kap, a későbbi azt, mikortól nyílik, a kimaradt szaggatott kört és **Pótlom** gombot (7 napig). Alul nagy fehér **Most kitöltöm** gomb indítja a nyitottat; ha az már kész, **Új bejelentkezés**. Korábbi napon csak megmutatja.
- **A napod átlaga** (2026-12-10) — lapozósor a jelenet alatt, oldalanként egy válasz (Energia, Hangulat, Feszültség, Test): felül rajz és a nap nagy átlaga („6,0 / 10”, például), zölden vagy pirosan összevetve az előző 7 nap átlagával (a feszültségnél a kevesebb a jobb); alul a négy bejelentkezés kis számlapja, mindegyik a saját színében (reggel narancs, délben sárga, délután korall, este lila). Ha aznap még nincs bejelentkezés, nem jelenik meg.
  A kész pillanat az időpontját és az energiát mutatja egy kis gyűrűben (koppintásra a válaszaid); a kimaradt
  „kimaradt”, egy hétig **Pótlom** gombbal; az épp nyitott **Most kitöltöm**; a többi azt, mikortól tölthető
  („14:30 után”, az este „18:00-tól”). Ha a mostani pillanat már kész, egy **Új bejelentkezés** gomb felülírja.
  Nagy betűméretnél két sorban, kettesével.
- **Kézi rögzítés** — soronként: **Víz** (+2 dl, a napi célhoz képest), **Koffein** és **Alkohol** (mínusz és plusz gomb), **Kiegészítők** (csak ma, a meglévő lista), **Sport rögzítése** (a sportnapló).
- **Mai bejegyzések** — ma egy beírómező („Mi történt ma?”) és **Mentés**; korábbi napon a nap sorai és egy **Hozzáírás** gomb (a meglévő naplóablak).
- **Automatikus** — soronként, magától: **Lépés** (a célhoz képest, körrel), **Edzés** (perc; koppintásra az Edzés fül), **Kardió** (perc), **Stressz** (a szokásodhoz mérve), **Kaja-pontszám**.

A korábbi napok listája kikerült: a régebbi napokat a heti sáv és a naptár gomb hozza.

## Hogyan működik
A jelölők azonnal látszanak és net nélkül is megmaradnak; a telefon magától elküldi őket a szerverre, ha van net.
A koffein és az alkohol egész szám naponta; ha két helyen is átírod, az utolsó beírás marad. Legfeljebb egy hétre
visszamenőleg jelölhetsz; régebbi napon a szám csak látszik. Ami még úton van a szerverre, azt a frissítés nem írja felül.
A víz továbbra is csak net mellett működik, mint eddig.

**Mai számok szabályai, egyszerűen:**
- **Kaja** — a mai pontozott étkezések átlaga, ugyanaz a szám, mint a Ma fül Kaja kártyáján.
- **Stressz** — a legutolsó mai bejelentkezés stresszválasza (1–10, a magasabb a rosszabb). A saját 14 napos átlagodhoz képest színezzük: legalább 2 ponttal magasabb = rosszabb, legalább 2 ponttal alacsonyabb = jobb. Ehhez legalább 3 nap adat kell.
- **Edzés** — a mai befejezett edzés percei.
- **Kardió** — a mai befejezett sportok perceinek összege.
- **Lépés** — a mai lépések a célhoz képest.
Ha nincs adat, kötőjel („–”) vagy „nincs adat” látszik, a stressznél soha nem nulla. Korábbi napon minden szám arra a napra szól.

## Miért így
A napi dolgok eddig szétszórva voltak. A Napló fül egy helyre hozza, amit napközben rögzítesz, és azt, amit a nap
mutat, így nem kell több helyre bekopogni. A koffein és az alkohol azért kapott saját tárolót, mert eddig sehol
nem volt hova menteni őket.

## Beállítások
Nincs külön beállítás.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `day_marker` | Naponta és fajtánként (koffein, alkohol) egy egész szám |

## Mi jön még
- A bejelentkezés, a napzárás és egy nap részletei még a régi képernyők — később kapják az új kinézetet.

## Mi marad ki
- A víz levonása (a víz továbbra is csak hozzáadható).
- Hangjegyzet felvétele közvetlenül erről a fülről (a Másik napra ablak a meglévő naplót nyitja).
