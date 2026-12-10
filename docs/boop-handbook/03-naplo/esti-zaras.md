---
cim: Esti zárás egy perc alatt
szint: Funkció
terulet: Napló
allapot: Ellenőrzés
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B3]
osszefoglalo: Előbb az esti kérdések a check-in képernyőin, aztán a nap célja, „A nap mérlege” 1–10 egy tárcsán, és ha van kedved, mesélj.
---

## Mit csinál
2026-12-10 óta az esti zárás **az esti bejelentkezéssel indul**, ugyanazokon a teljes képernyős kérdéseken, mint a
nap többi check-inje (saját rajz, nagy tárcsa, vissza nyíl, „Most csak ennyi”; lásd a Check-in oldalt). Este:
energia, hangulat, feszültség, testi fáradtság, fejtisztaság, motiváció, éhség, sóvárgás, emésztés és kapcsolódás.

Utána **„Esti zárás · egy perc / Zárjuk le a napot”** — egy oldal, számozott kártyák a sötét alapon, lila fejléccel;
mindegyik lépés kipipálódik:

1. **Esti bejelentkezés** — kész (például „Energia 6 · a kérdések megvannak”), a **Módosítom** visszavisz a kérdésekre.
2. **A nap célja** — Sikerült · Részben · Nem; alatta **„Boop céljai · maguktól”** az adatokból kipipálva.
3. **A nap mérlege** — „Milyen volt a napod összességében?” 1–10 egy nagy tárcsán, fölötte egy billegő mérleg rajza
   (*Nagyon rossz … Nagyon jó*). Ez kötelező, nincs kihagyás.
4. **Mesélj** (ha van kedved) — hangnapló vagy begépelt szöveg.

A **„Lezárom a napot”** a mérleg megadása után aktív („A napot a nap mérlege zárja le, a többi elhagyható.”). Utána:
Boop egy mondata a napról, **„A MAI NAPOD”** összegzés („A nap mérlege 7 / 10” például, a cél, esti energia, Boop
céljai például 2/3, a napló idézete) és a lefekvési emlékeztető sora. Ha a nap már le van zárva, a Boop lezártként
mutatja, a „Módosítom” újranyitja.

## Hogyan működik
1. A zárás a telefonra mentődik, és a kimenő sorból megy fel (net nélkül is). Legfeljebb 7 nappal korábbi nap zárható.
2. A szerver egy **egységes zárási rekordot** ír, és — hogy minden régi rész tovább működjön — beírja a régi helyekre
   is: a nap értékelését a szándékhoz, a lezárás tényét a régi esti rituáléhoz, és az esti (20:00) kitöltésbe **az esti
   kérdések összes válaszát** és a nap mérlegét (1–10, ahogy megadtad). A zárási rekord a régi 1–5-ös értékelést is
   megkapja (a mérleg fele, felfelé kerekítve), hogy a régi olvasók működjenek. A régi telefonok 1–5-ös értékelése
   továbbra is elfogadott.
3. A mesélés szövege **egyetlen helyen** él: a naplóban; a zárás csak hivatkozik rá. Előbb a zárás megy fel szöveg nélkül,
   a szöveg később.
4. Boop mondatát egy olcsó AI-modell írja, csak ha van net; ugyanarra a bemenetre nem hívja kétszer.

## Miért így
- A tulajdonos döntése (B3 spec, D3): az esti kitöltés **maga** a zárás — egy pillanat kettő helyett.
- 2026-12-10: az esti kérdések teljes listája is a záráson belül, a nap többi check-injével azonos módon; a „Milyen volt
  a nap?” öt köre helyett „A nap mérlege” 1–10, hogy a többi válasszal egy skálán legyen.
- A régi helyekre írás (a régi olvasók átírása helyett) gyorsabb és biztonságosabb; a régiek kivezetése egy későbbi takarítás.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.dayclose.max-past-days` | Legfeljebb hány napja lévő nap zárható le utólag | 7 |
| `mezo.dayclose.max-range-days` | A Napló listája legfeljebb ennyi napot kér egyszerre | 92 |
| `mezo.dayclose.line-max-chars` | Boop mondata legfeljebb ennyi karakter | 300 |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `day_close` | Naponta egy zárás: esti energia, értékelés 1–5 (a mérlegből), a cél és eredménye, Boop céljai a záráskor, a napló hivatkozása, Boop mondata |
| `day_close_line_cache` | Boop egysoros mondatai, amelyeknek nincs zárási soruk (például egy kitöltés utáni mondat) |
| `daily_intention` | A nap értékelése a régi helyen (sikerült / részben / nem) |
| `ritual_day` | A régi esti rituálé „lezárva” jelzése |
| `check_in` | A 20:00-s esti kitöltés: az esti kérdések válaszai és a nap mérlege 1–10 |

## Mi jön még
- A régi esti helyek kivezetése — későbbi takarítás.
- A zárásokból Boop következtetéseket von le — B8.

## Pótlás (2026-11-24)
Egy korábbi, le nem zárt nap a Napló napjának lapjáról zárható („Lezárom a napot”): ugyanaz a négy lépés, annak a
napnak a céljával és Boop aznapi céljaival; a zárás aznap este kilencre kerül, a mesélt sor is arra a napra. Egy
hétre visszamenőleg.

## Mi marad ki
A webes app hatlépéses napzárása — nem jön át; a webes app maga továbbra is működik.
