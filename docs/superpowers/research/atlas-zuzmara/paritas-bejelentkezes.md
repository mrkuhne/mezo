# Paritás: bejelentkezés, eredménylap, esti zárás (Zúzmara)

Szeletek 2–3 (mezo-r36n9.439). Kód: `ios/Boop/Zuzmara/Checkin/`. Kapcsoló: `ZMLook.isOn` a `CheckinView` és az `EsteView` testében; kapcsoló nélkül a klasszikus képernyők változatlanok.

## Kérdés-képernyő (`CheckinQuestionScreen` → `ZMCheckinQuestionScreen`)

| Klasszikus elem | Zúzmara |
|---|---|
| mozgó színes háttér | felül nagy téli ablak, az eddigi válaszok + az élő tárcsaérték időjárásával; alatta `ZMGround` |
| vissza nyíl / bezárás | ablak bal felső érme (vissza; az első kérdésen bezárás) |
| bal szélről húzás = vissza | megmaradt, ugyanaz |
| haladás-pöttyök | pöttyök az ablak tetején (aktuális: hosszú) |
| „Most csak ennyi" / időpont-felirat | ablak jobb felső üveg-kapszula / sima felirat |
| címke, pótlás-alcím, kérdés, felülírás-figyelmeztetés | micro címke, alcím, kérdés, kapszula a fejben |
| figura (nagy) | a tárcsa közepén, kb. 50 %, fehér-jégkék, tompított színekkel |
| tárcsa (húzás, koppintás, haptika, VoiceOver ±1) | fagytüske-gyűrű; a mozgatás-matek azonos (`CheckinDial.tapValue` újrahasznosítva, a gesztus sora azonos másolat) |
| két végpont felirata | a gyűrű alatt, VoiceOver-nek rejtve, a tippben benne |
| érték | vékony számjegy a gyűrű nyílásában |
| fájdalom Nem/Igen, tájak, erősség | ugyanaz a menet; a tájak `ZMChip`-ek |
| sóvárgás fajtái | `ZMChip` sor |
| Kihagyom / Tovább / Kész | alsó sáv, mindig elérhető (a tartalom görgethető; AX-méreten az ablak és a tárcsa kisebb) |
| mentési hiba | az alsó sáv fölött, `ZM.watch` színnel |
| (új) | élő időjárás-szó az ablak alján |

## Eredménylap (`CheckinDone` → `ZMCheckinDone`)

| Klasszikus | Zúzmara |
|---|---|
| Boop arca + hangulat-cím (15 állapot) | nincs arc, az ablak az arc; a cím változatlanul a 15 állapot |
| „miért" mondat | „<időjárás-szó> · <miért mondat>" az ablakon |
| négy pillanat pirula + idő | négy fül az ablak alján (kész: koppintásra az ő időjárása és címe; nem kész: halvány) |
| bezárás nyíl | érme az ablak sarkában |
| offline jelzés | üveg-kapszula az ablakon |
| Boop szöveg-kártyája | „Atlas" kártya (a szerver mondatában a „Boop" → „Atlas") |
| diagram-lapozó (nyit: Energia, pötty = részlet) | `ZMCheckinChartPager`, két szín (jégkék / acél), ugyanazok az adatok, névsáv |
| pötty-részlet + óra-adatok + Újra sor | `ZMCheckinDetail` + `ZMCheckinRefusedRow` |
| infó-lapozó (kiszámoltuk / tanul / javaslat) | `ZMCheckinInfoPager`, a kiszámolt számok dobozban; Marad/Kérem, Hagyjuk/Jóváhagyom megmaradt |
| (új) a négy időjárást adó válasz | az ablak oldalán, pipával és tüskesávval |
| „Mondj hozzá egy mondatot" (hang/írás, outbox) | `ZMCheckinVoiceRow`, a klasszikus logika másolata |
| Kész | gomb alul |

## Esti zárás (`EsteView` → `ZMEsteView`, ugyanaz az `EsteFlow`)

| Klasszikus | Zúzmara |
|---|---|
| esti kérdések | `ZMCheckinQuestionScreen`, éjszakai ablak (`.naplo`) |
| fej: „ESTI ZÁRÁS · EGY PERC", „Zárjuk le a napot", pótlás-felirat, óra, bezárás | éjszakai ablakfej, ugyanazokkal a szövegekkel; a nap mérlege = izzás, a kapcsolódás = kigyúló ablak |
| 1. esti bejelentkezés + Módosítom | tejcsempe, energia tíz fokozatú fagysávon |
| 2. a nap célja, Sikerült/Részben/Nem, Boop céljai | szegmens-gomb; „Atlas céljai · maguktól" |
| 3. a nap mérlege (tárcsa, kötelező) | fagytüske-tárcsa + figura, „Húzd vagy koppints" |
| 4. Mesélj | hang/írás sor |
| Lezárom a napot (a mérleg engedi), súgó, mentési hiba | ugyanaz |
| lezárt: LEZÁRVA · idő, Jó éjszakát, offline jelzés | csillagos éj a nap időjárásával, ugyanazok |
| Boop mondata | „Atlas" kártya |
| A MAI NAPOD sorai, idézet, Újra sorok | dobozos számok, ugyanazok a sorok és állapotok („Boop céljai" → „Atlas céljai") |
| lefekvés sora | csempe |
| Kész, Módosítom | ugyanaz |

## Eltérések / nyitott
- A tárcsa gesztus-sora másolat, nem paraméterezett `CheckinDial` (hogy a klasszikus fájl ne módosuljon).
- A szerver szövegeiben a „Boop" szó cseréje Atlasra szövegcserével történik.
- Az eredménylap más fülén a cím/jelentés heti átlag nélkül számolódik.
- Szimulátoros ellenőrzés: `-zmCheckinAt / -zmCheckinAnswers / -zmCheckinValue` (csak DEBUG).
