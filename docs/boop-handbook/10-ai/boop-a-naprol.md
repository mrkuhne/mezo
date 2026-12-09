---
cim: Boop a napról
szint: Kis funkció
terulet: AI és memória
allapot: Élesben
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [Az egy AI]
osszefoglalo: Reggel a Ma oldal Boop-kártyájának alján egy sor viszi Boop rövid értékeléséhez a tegnapi napodról; a Naplóban minden elmúlt nap ezzel a kártyával kezdődik.
---

## Mit csinál
Minden lezárt napodról a szerver éjszaka megír egy rövid értékelést: mi ment jól és miért, és mi az egy dolog,
amin másnap érdemes változtatni. Ezt két helyen látod:

- **Reggel, a Ma oldalon:** Boop kártyájának alján egy csendes sor, „Boop a tegnapodról”, mellette az első mondat
  (például „Jó nap volt.”). Koppintásra felcsúszik egy lap: felül a nap 2–4 kiemelése színes címkéként
  (zöld: ami jól ment, narancs: amire figyelj), alatta „Ami jól ment” és „Ma erre figyelj”, legalul a
  „Kérdezem Boopot róla” gomb, ami bezárja a lapot és megnyitja a beszélgetést.
- **A Naplóban:** minden elmúlt nap egy „Boop a napról” kártyával kezdődik — ugyanaz a szöveg, a második rész
  „Másnapra” címmel.

Pontszámot sehol nem látsz: a szöveg sem beszél pontokról.

## Hogyan működik
- A szöveg az éjszakai értékelésből jön (minden reggel fél háromkor elkészül az előző napokra). Ha egy napról
  nincs elég adat, nincs szöveg sem — akkor a sor és a kártya egyszerűen nem jelenik meg, semmit nem ígérünk.
- A sor csak a mai Ma oldalon van, és mindig a tegnapi napról szól.
- A telefon megjegyzi a szövegeket: ha nincs net, a már egyszer látott szöveg megmarad, a friss pedig betöltődik,
  amint újra van kapcsolat.
- A szöveg legfeljebb két rövid bekezdés, mindegyik 1–3 mondat. A nap tényeinek számai (gramm, óra, lépés)
  szerepelhetnek, pontok nem.

## Miért így
Az esti zárást a gyakorlatban alig használod, az éjszakai értékelés viszont szinte minden napról elkészül — ezért
a tegnapi nap tanulsága reggel jön, amikor még tenni tudsz vele valamit (döntés #217). A sor a meglévő
Boop-kártyán belül van, nem új kártya, hogy a Ma oldal ne legyen zsúfoltabb (döntés #218). Az esti zárás egy
mondata marad, ahogy volt.

## Beállítások
Nincs.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `day_review` | Napi egy értékelés felhasználónként: a szöveg és a kiemelések, a bemenetek ujjlenyomatával (ha a szabály változik, újraíródik) |

## Mi jön még
A következő lépések ugyanebből a tervből: „Mit tud rólam Boop” és „A heted”.

## Mi maradt ki
A pontszám és a részpontszámok — szándékosan, az app nem mutat pontot.
