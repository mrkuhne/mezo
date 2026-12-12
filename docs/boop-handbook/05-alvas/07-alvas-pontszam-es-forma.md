---
cim: Alvás pontszám és Forma
szint: Kis funkció
terulet: Alvás
allapot: Élesben
hol: [Háttérrendszer, iPhone app]
szulo: 00-attekintes
szakasz: [S3]
osszefoglalo: Az éjszakádból 0–100-as Alvás pontszám lesz; az éjszaka hossza a Regenerációban is a legnagyobb súlyú jel.
---

## Mit csinál
Reggel az Alvás gyűrűn egy szám áll (például 82): milyen volt az éjszakád a célodhoz képest. Az éjszaka a
legnagyobb súllyal számít bele a **Regenerációba** is (régi nevén Forma); annak saját lapja van: „Regeneráció — mennyire
pihented ki magad”.

## Hogyan működik
1. **Alvás pontszám:** mennyit aludtál a célodhoz képest (70%) + az általad adott minőség (30%). Ha nincs minőség — és az Apple Egészségből jövő éjszakáknál nincs —, csak az időtartam számít. Például 6 óra alvás 8 órás célnál ≈ 75.
2. **Regeneráció:** az éjszakának csak a hosszát használja, az előző napok alvásával együtt.
3. A számot a háttérrendszer számolja; a mesterséges intelligencia csak szavakba önti, nem pontoz.

## Miért így
- Az alvás a pihenés legerősebb jele, ezért kapja a legnagyobb súlyt a Regenerációban.
- Fontos korlát: mivel az Apple Egészség éjszakáinál nincs minőség, egy rövid jó és egy hosszú rossz éjszaka ugyanannyit érhet.

## Beállítások
Nincs külön beállítása.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `boop_brief` | A kiszámolt pontszámok a napi összefoglalóban |
| `sleep_log` | Az éjszakák (időtartam, minőség) |
| `sleep_goal` | A célidő, amihez az alvást mérjük |

## Mi jön még
- Semmi tervezett.

## Mi marad ki
- Az alvás rendszeressége nem számít bele a pontszámba; a súlyok kézzel választottak.
