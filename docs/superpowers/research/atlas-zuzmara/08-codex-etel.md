# Zúzmara · Étel a Codex-minta alapján (mezo-r36n9.439)

Forrás: a Codex HTML-minta (`kezdo.png` 2., `mely.png` 2., `etel-lapok.png`, `extra.png` „Tényezők"). Csak olyan adat
látszik, ami az appban már megvan; a modell, a szerver és a klasszikus nézet nem változott.

## Ami átjött

| Hol | Mi | Megjegyzés |
|---|---|---|
| Fő kártya (pala) | Pálcás gyűrű az evett energiával a napi kerethez, benne három körív (fehérje, szénhidrát, zsír a céljukhoz), középen a kcal és kicsiben a keret; jobbra a három makró: név · gramm · pálcasor az ív árnyalatában | Keret fölött a gyűrű és a szám a „figyelő" színre vált. Az egész kártya továbbra is a pontszám-oldalt nyitja. Zárt / üres / jövőbeli napon egy rövid mondat alatta (mint eddig). |
| Minőség | A szó („Jó"), pálcasor, és jobb felül **az étel-pontszám kis érmén** (zöld gyűrű 65 fölött, kék 45–64, figyelő alatta) | A pontszám így a főoldalon marad; a csempe koppintásra a pontszám-oldalt nyitja. |
| Vércukorhatás | A szó + **a nap becsült görbéje** kicsiben (ugyanaz a számítás, mint a nagy Vércukorhatás-kártyán: 6:00-tól mostanáig) | Kiugrás volt → figyelő szín, sima nap → zöld. A pozitív tényezők száma és a kiugrások száma a felolvasóba került. |
| Kereső-ablak | A völgy nyírfái újrarajzolva: két liget a két szélen, kifelé dőlő törzsek, finom felfelé álló ágak, lecsüngő vesszők, nyírkéreg-foltok; melegebb, napos égbolt | A kereső mező a minta szövegével: „Étel, recept vagy vonalkód". A felső sötétítés lekerült (nincs már felirat a képen). |
| Étkezések | A nap étkezései csupasz, lapozható sorban (nem kártyában): rajzolt étel, idő, név, kcal; koppintásra az étkezés nyílik | Csak ha van étkezés. Az órarács marad lent, ott is rajzolt étel áll a kerek ikon helyén. |
| Kamra és beolvasott | Alacsony jegy-kártyák: kis nagybetűs sor (BEOLVASOTT / KAMRA), név, kcal / 100 g, jobbra a valódi vonalkód, ha nincs, a felismert étel rajza | A „Vonalkód" kerek gomb marad; a márka a felolvasóban. |
| Rajzolt ételek | Új készlet (`ZMEtelFood.swift`): zabkása bogyókkal, zabkalász, joghurtos pohár, rizs, csirkecomb, lazac, brokkoli, alma, áfonya, kenyér, tükörtojás, leves, saláta, tészta, turmix, dió, palacsinta, sajt, sima tál (alapeset), és a tényezők tárgyai (levél, répa, óra, csepp, só, cukor, hold, bor, sült krumpli, doboz, kapszula, kolbász, csúcs) | Lágy árnyalás, fény, árnyék a talajon. A név szerinti választás a klasszikus Étel-szoba szabályát követi (főnév előbb, aztán az étkezés fajtája, különben sima tál). |
| Pontszám-oldal | **Tényezők**: kis színezett csempék rajzolt tárggyal és +/− ponttal (zöld ha emelt, figyelő ha levont, halvány ha nincs adat), szűrő: Összes · Pozitív · Levonás · Nincs adat | Koppintásra a tényező oldala a pontszám-oldal fölé nyílik (vissza a pontszám-oldalra). Az étkezések listáján rajzolt étel, nyíl nélkül. A „Minden szelet egy tényező…" mondat a felolvasóba került. |

## Ami nem jött át, és miért

- **Órarács-link az Étkezések fejlécén**: az órarács ugyanazon az oldalon van lejjebb; felesleges szó.
- **„Tényezők" lapozása (1–6, 7–12…)**: görgetés elég, a szűrő rövidíti.
- **„Ételcélok" / „Órarács" gomb a tényezők alatt**: mindkettő már a főoldalon van.
- **Kamra rácsa (termékkártyák rajzokkal)**: a Kamra a kereső oldal egyik füle (receptek, szokásos, kamra, szűrők együtt);
  ennek a teljes oldalnak a Zúzmara-változata nagyobb munka, mint ami ebbe a körbe ugyanilyen minőségben belefér.
  Marad klasszikus.
- **Az óra gomb az aloldalak jobb felső sarkában**: a megállapodás szerint soha.

## Paritás

- A pontszám a főoldalon látszik (Minőség-érme), és két helyről nyílik a pontszám-oldal (fő kártya, Minőség).
- **A tényezők listája a főoldalról a pontszám-oldalra költözött** (egy koppintással elérhető, ott csempékként, szűrővel);
  minden tényező oldala onnan nyílik. A főoldal így rövidebb.
- A Makrók kártya (Ma / Hét, g / %) megmaradt; mivel a fő kártya a mai grammokat mutatja, a Hét fülön nyílik, ha van heti adat.
- A nagy Vércukorhatás-kártya az étkezés-pontokkal, a Nettó energia, a célok, a heti menü / bevásárlólista, a feladat-kártyák,
  az órarács a „+" gombokkal: változatlanul.
- Vizsgálati kapcsolók: `-zmEtelEmpty YES` (üres nap), `-zmFoodGallery YES` (az összes rajz).
