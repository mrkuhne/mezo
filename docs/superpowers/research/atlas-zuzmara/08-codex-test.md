# 08 · Codex-kör — a Test oldal

Forrás: a Codex-makett (`kezdo.png` 5., `mely.png` 5., `test-lapok.png`, `belso.png` 4–5. telefon). A tulajdonos kérése:
„A Test oldal kártyákon rettentően sok a szöveg össze-vissza, oda is a visually elmondása a jelentős adatnak a legfontosabb.”

## Ami átjött

**Főoldal**
- **Alvás = éjszakai ablak.** A Test táj mindig éjjel (holddal, csillagokkal, a nap belső időjárásával), közepén egy nagy
  24 órás gyűrű: 96 negyedórás rovátka, 0 · 6 · 12 · 18, vastag ív az elalvástól az ébredésig, világító pont az ébredésen,
  középen a hossz, alatta a lefekvés–ébredés. A pontszám kis gyűrűs jelvény a sarokban. A 14 éjszaka egy halk sávban
  maradt lent (a szokásos sávod mögöttük, a tegnap éjjeli oszlop színe mondja meg: zöld = rendben, rozsda = rövidebb).
  A „+” a jobb alsó sarokban rögzít, az ablak koppintásra az Alvás szobát nyitja. Adat nélküli napon: üres gyűrű, hold,
  „Nincs éjszaka”.
- **Testsúly és Napi alap** kompaktak: szám + nyíl (súlynál a színe: a cél felé zöld, el tőle rozsda), puha kitöltésű vonal
  végponttal, a súlynál a cél felé megtett út vékony sávként. A kerek „+” (Mérés) a sarokba költözött; a Napi alapnál
  hiányzó adatnál ugyanott a ceruza (vezetett beállítás).
- **Egészségfigyelő** a nagy ablak helyett kompakt csempe: rovátkás gyűrű „9/9”, az eltérő értékek rozsdaszínű
  rovátkákkal, és egy sor: minden rendben → a címsor; eltérés → az eltérő értékek neve rozsda ponttal. Kapcsolat nélkül
  a „Kapcsold össze” gomb itt marad. Koppintásra az új **Egészségfigyelő oldal** nyílik.
- **Mérőcsempék** egy rácson: ikon, szám, pont, puha vonal (a vonal sora akkor is megvan, ha nincs vonal → egy magasság).
- A Test táj (a kit `.test` jelenete) dúsabb lett: magasabb csúcsok, sötét fenyők a két parton, a hold jobbra tolva, hogy a
  gyűrű ne takarja (csak a saját jelenetünk esetei a ZMScenes / ZMWeather fájlban).

**Aloldalak**
- **Súly szoba:** az „Ami ma számít” szöveges csempe helyett pala grafikonkártya (a kiválasztott nap mérése nagyban, a hét
  mérései vonalon, napszámok), alatta napválasztó gombok, a kártyán kerek „+”. A mondat (ma vs. trend, heti mérésszám,
  irány) VoiceOverbe került; a trend, a cél és a heti tempó a következő sorban számként maradt.
- **Alvás szoba (Zúzmara-ág):** pala éjszaka-kártya (idők, hossz, pontszám-érme, Atlas címsora) és benne az
  **Alvásfázisok** — Ébren / Könnyű / Mély / REM sávok, lekerekített blokkok vékony összekötőkkel, órajelölés. Az appnak
  van valódi szakaszsorrendje (a hipnogram szegmensei), ezért készült el; szakaszok nélküli éjszakán egy halk mondat
  áll helyette. Alatta a szakaszok aránya pöttyös sávokként (mély alvásnál nyíl a heti átlaghoz), Lefekvés-emlékeztető
  kapcsoló-csempe, Pulzus-csempe, majd Éjszaka · Hét · Előzmények fülek és a „Mit tehetsz” lista.
- **Egészségfigyelő oldal (új):** a gyűrű + címsor + Atlas mondata (itt van kiírva az, ami a főoldalról eltűnt), pala
  grafikon a kiválasztott értékkel és a szokásos sávval, alatta minden mért érték választócsempeként (eltérő = rozsda pont).

## Ami nem jött át, és miért
- Makett „Alvás szerkesztése” szöveges gomb → kerek „+” (a rögzítő lap ugyanaz).
- Makett beviteli mező + Mentés/Törlés a Súly szobában: az app a mérést a gyors rögzítő lapon menti; új mentési út nem
  készült (nincs új hívás). A napválasztó csak megmutatja a nap mérését.
- „Havi nézet / Részletek” linkek, Aktivitás/Test fül az Egészségfigyelőn, „Becsült fázisok” felirat, „Célok módosítása”
  varázsló új kinézete: nincs mögöttük adat vagy a Testadatok oldal dolga.
- A jobb felső óra-gomb, küldetések, szakértők: a szabály szerint soha.

## Paritás
- Minden eddigi vezérlő elérhető: Alvás rögzítés, Alvás szoba, Súly mérés, Súly szoba, Testadatok, vezetett beállítás,
  Egészség összekapcsolás, a nudge, a hibacsempe, frissítés, nap- és naptárválasztás.
- Az Egészségfigyelő mondata a csempéről az új oldalra és VoiceOverbe került; az eltérő értékek neve a csempén maradt.
- Alvás szoba: pontszám-magyarázat (könyv érme), „Az éjszaka részletei” (az éjszaka-kártya koppintása), a három szám
  (hossz, mély + nyíl, nyugalmi pulzus), hipnogram, lefekvés-emlékeztető, Pulzus-ugrás, a hét mélyalvása + átlag/legjobb/ma,
  „Ami hatott rá”, napok listája, „Mit tehetsz” lépések az esti tippel és az emlékeztető gombbal, „Kérdezd Atlast” mindhárom fülön.
  Az „Előzmények” és „Mi hat rá” ikongombok helyett a fülek. A klasszikus kinézet nem változott (csak `ZMLook.isOn` ág).

Képek: `kepek/codex-test-*-{vilagos,sotet}.png`.
