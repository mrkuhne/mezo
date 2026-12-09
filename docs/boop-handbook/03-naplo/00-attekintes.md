---
cim: Napló — a napi ritmus
szint: Fő szekció
terulet: Napló
allapot: Ellenőrzés
hol: [iPhone app, Háttérrendszer, Apple Health, AI]
szulo:
szakasz: [B2, B3]
osszefoglalo: Napi négy rövid pillanat — reggel, délben, délután kitöltés, este egyperces zárás — net nélkül is, és a napjaid története egy helyen.
---

## Mit csinál
A napi ritmus (B3, „Napi ritmus”) négy pillanatból áll:

| Pillanat | Mit csinálsz | Mennyi idő |
|---|---|---|
| Reggel | Kitöltés + **a nap célja** („Mi ma a legfontosabb?”) + a terv elfogadása | 2 koppintás a célra |
| Délben | Kitöltés | kb. fél perc |
| Délután | Kitöltés | kb. fél perc |
| Este | **Esti zárás** (ez egyben az esti kitöltés) + hangnapló, ha van kedved | kb. egy perc |

Minden kitöltés energiája egy **pötty** lesz a nap energiagörbéjén Boop jóslata mellett, azzal együtt, amit az
órád abban a pillanatban mért. A **Napló** hely a napjaid listáját mutatja (az elmúlt 14 nap).

- **Boop a napról** (2026-12-09): minden elmúlt nap Boop rövid értékelésével kezdődik — lásd [Boop a napról](../10-ai/boop-a-naprol.md).

## Hogyan működik
Minden a telefonra mentődik először, és magától megy fel a szerverre, amikor van net. A háttérrendszer a meglévő
check-in, cél- és naplórendszert használja, így a webes app is látja, amit a Boopban rögzítesz.

## Miért így
A naplózás október közepe óta állt. A tulajdonos válasza: utazás közben nem volt net. Ezért a B3 első szabálya a
**net nélküli működés**. A jutalom, amit a naplózásért kap: lássa, hogyan változik az energiája a nap során.

## Beállítások
Lásd az egyes funkciók oldalain.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `check_in` | A kitöltések |
| `check_in_snapshot` | Az óra mérései a kitöltés pillanatában |
| `intention_focus` | A nap célja |
| `day_close` | Az esti zárás |
| `journal_entry` | A naplóbejegyzések |

## Mi jön még
- Widget és válasz az értesítésből — a fizetős Apple-fiókkal.
- Napló · Minták: Boop következtetései — B8.
- Kitöltés az Apple Watch-ról — B5.

## Mi marad ki
Sorozatok, „elmulasztottad” jelzések, bűntudatkeltő szövegek — ami kimaradt, az egyszerűen nincs ott.
