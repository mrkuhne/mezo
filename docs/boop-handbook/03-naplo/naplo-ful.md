---
cim: A Napló fül — bejelentkezés, jelölők, napló, mai számok
szint: Funkció
terulet: Napló
allapot: Ellenőrzés
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [Világos S3]
osszefoglalo: A Napló fül a napod műhelye: bejelentkezés, gyors jelölők (víz, koffein, alkohol, kiegészítők), mai napló, mai edzések és öt mai szám egy helyen, alatta az előző napok.
---

## Mit csinál
A Napló fül (az alsó sáv második helye) fentről lefelé ezt mutatja:

- **Fejléc** — a mai dátum és egy sor arról, hogyan áll a nap („2 bejelentkezés · utolsó 14:10”, vagy „Még nincs mai bejegyzés”).
- **Bejelentkezés** — a mai bejelentkezéseid legfrissebb válasza öt kis sávon (energia, hangulat, stressz, test, fej), 1–10 között. Ha még nem volt bejelentkezés, egy gomb indítja. Délután 6 után megjelenik a **Napzárás** gomb is.
- **Gyors jelölők** — egy koppintás egy jelölés: **Víz** (+2 dl), **Koffein** (+1 csésze), **Alkohol** (+1 ital), **Kiegészítők** (megnyitja a meglévő kiegészítő-listát). A koffeinnél és az alkoholnál hosszan nyomva „Egy levonása”, ha tévedtél (VoiceOverrel is elérhető).
- **Mai bejegyzések** — egy beírómező („Mi történt ma?”) és **Mentés**; alatta a mai sorok, a legújabb felül, a még el nem küldöttek jelzéssel. A „Másik napra” a meglévő naplóablakot nyitja, hogy más napra is írhass.
- **Aktivitások** — a mai edzés és a mai sport; koppintásra az Edzés fül nyílik, a **Sport rögzítése** gomb a sportnaplót.
- **Mai számok** — öt érték (lásd lent).
- **Korábbi napok** — az előző 13 nap egy-egy sora (az üres napok is ott vannak), a bejelentkezések és a nap zárásának összegzésével, a kávék és italok számával. Koppintásra az adott nap részletei nyílnak.

## Hogyan működik
A jelölők azonnal látszanak és net nélkül is megmaradnak; a telefon magától elküldi őket a szerverre, ha van net.
A koffein és az alkohol egész szám naponta; ha két helyen is átírod, az utolsó beírás marad. Legfeljebb egy hétre
visszamenőleg és egy napra előre jelölhetsz. Ami még úton van a szerverre, azt a frissítés nem írja felül.
A víz továbbra is csak net mellett működik, mint eddig.

**Mai számok szabályai, egyszerűen:**
- **Kaja** — a mai pontozott étkezések átlaga, ugyanaz a szám, mint a Ma fül Kaja kártyáján.
- **Stressz** — a legutolsó mai bejelentkezés stresszválasza (1–10, a magasabb a rosszabb). A saját 14 napos átlagodhoz képest színezzük: legalább 2 ponttal magasabb = rosszabb, legalább 2 ponttal alacsonyabb = jobb. Ehhez legalább 3 nap adat kell.
- **Edzés** — a mai befejezett edzés percei.
- **Kardió** — a mai befejezett sportok perceinek összege.
- **Lépés** — a mai lépések a célhoz képest.
Ha nincs adat, kötőjel („–”) látszik, soha nem nulla.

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
