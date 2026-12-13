# Csillagkép — funkciótérkép (régi → új), megtartott útvonalak

Forrás: a négy felmérés (`audit/01…04`). Elv: **az új felület a régi állapotra és műveletekre ül** — egyetlen
adatforrás, egyetlen üzleti logika; a felület cserélődik, a működés nem. Ahol egy elem nem kapott új rajzot, a régi
(megtartott) komponens jelenik meg a Csillagkép-oldalon belül; ezt a „megtartott” oszlop jelöli.

Jelölés: **ugyanaz** = ugyanaz a funkció, új rajz · **áthelyezve** = más helyre került · **mélyebbre** = egy koppintással
mélyebben (fokozatos feltárás) · **megtartott** = a régi rajz, változatlan működéssel.

## Keret (minden oldal)

| Funkció | Régi hely | Új hely | Állapot |
|---|---|---|---|
| Alkalmazásnév | nincs (oldalcímek) | felső sor: ATLAS-jel, mindig látszik | új |
| Oldal neve | nagy cím a fejlécben | **nincs a képernyőn** (tulaj, 2026-12-13); az alsó sáv aktív csillaga mutatja; VoiceOver felolvassa címként | áthelyezve |
| Kiválasztott nap | dátumsor a cím alatt | a napsáv kiemelt napja; a naptárgomb VoiceOver-értéke | áthelyezve |
| Naptár | naptárgomb oldalanként | felső sor naptárikonja, mind az öt oldalon ugyanaz | ugyanaz |
| Vissza a mára | „Vissza a mai napra” kapszula | felső sor „Ma” gombja (csak ha más nap látszik) | ugyanaz |
| Heti napválasztó | Napló, Edzés, Test, Étel saját sávja; Ma: nincs | egy közös napsáv mind az öt oldalon, oldalanként saját jelöléssel | egységesítve |
| Kiválasztott nap oldalak között | oldalanként külön | közös nap (`CKDay`); jövőbeli nap csak az Edzésen | új |
| Fiók / beállítások | Ma: fiók ikon | felső sor fogaskereke (ugyanaz a fióklap), mind az öt oldalon | áthelyezve |
| Kérdezd Boopot / Atlast | alsó sáv kiegészítője | alsó sáv felső sora: „Kérdezd Atlastól” + mikrofon | ugyanaz (a mikrofon a régiben is a beszélgetést nyitja) |
| „+” rögzítés | lebegő gomb | alsó sáv „+” gombja → a régi rögzítőpanel | megtartott panel |
| Öt fül | Ma · Napló · Edzés · Test (4) | Ma · Étel · Napló · Edzés · Test (5) | Étel új főoldal |
| Görgetéskor | a rendszer sávja összecsukódik | a fülsor az aktív fül csillagába hajlik, a kérdezőmező kinyúlik, mikrofon és „+” marad | új |
| Megnyitott aloldal | sáv eltűnik | sáv eltűnik (minden aloldalnál, egy közös jelzéssel) | ugyanaz |

## Ma

| Funkció | Régi | Új | Állapot |
|---|---|---|---|
| Terhelés · Regeneráció · Alvás | három számlap | három pontszámsor + „armilláris gömb” (három pálya) | ugyanaz |
| Pontszám részletei | `ScoreDetailPage` | **új részoldal** (`CKScorePage`): pálya, értékek, „Miből jött össze” lépcső, Atlas olvasata, idővonal, trendek, ⓘ | ugyanaz, új rajz |
| Hibasáv (nincs net, nem frissült) | kártya | értesítősor | ugyanaz |
| Boop/Atlas üzenete + „Kérdezz rá” | jelenet | nyitott égen, „Tovább olvasom” | ugyanaz |
| Tegnapi értékelés | sor | sor az üzenet alatt | ugyanaz |
| A mai napod (étel, sport, egészség) | lapozó | három „lencse”: Étel → Étel fül, Mozgás → Edzés fül, Egészség → Test fül | ugyanaz (ugyanaz a kiszámítás, kiemelve közös segédbe) |
| Tanulás / A heted, Szokások, Rutin, Szakértők | kártyák | ugyanazok a kártyák | megtartott |
| Idővonal | kártya | csomópontos idővonal | ugyanaz |
| Üres, töltés, nincs kapcsolat | kártyák | csontvázak + értesítő | ugyanaz |
| Múltbeli nap | saját állapot | közös nap; a pontszámok tiltva, mint eddig | ugyanaz |

## Étel (új főoldal; régen Ma → Kaja lap)

| Funkció | Régi | Új | Állapot |
|---|---|---|---|
| Napi pontszám | számlap | pálya a hős elemben → **új részoldal** (`CKEtelScorePage`) | ugyanaz, új rajz |
| Evett · Égetett · Nettó | külön kártya | a hős elembe olvasztva + nettó skála | ugyanaz |
| Elemzés alatt álló ételek | kártyák | ugyanazok | megtartott |
| Makrók (g / %) | gyűrűk | három pálya, váltóval | ugyanaz |
| Minőség, Vércukorhatás, görbe | kártyák | jelek + a régi görbe új keretben | ugyanaz (görbe megtartott) |
| Célok | lista | sorok; „Célok” lap | ugyanaz |
| Tényezők | lista | első hat + „Mind a N tényező” → tényezőlap | mélyebbre |
| Étkezések óránként (17 sor) | órás rács | étkezések útvonala + „Rögzítés egy adott órára” órachipek | mélyebbre (ugyanaz a funkció) |
| Keresés | fejléc | hős elem „Keresés” gombja | áthelyezve |
| Heti menü, Bevásárlólista | ajtók | „Konyha” ajtók | ugyanaz |
| Receptek, Kamra, A hét, Étrend és érzékenységek | **elérhetetlen** volt (a régi Étel-szoba fülei) | „Konyha” ajtók → a régi szobafülek | visszahozva |

## Napló

| Funkció | Régi | Új | Állapot |
|---|---|---|---|
| Négy bejelentkezés | kártyák | négyállomásos útvonal; kész állomás → részletek helyben (`CKCheckInDetail`) | ugyanaz |
| Most kitöltöm / Új / Pótlom | gombok | gombok az útvonal alatt | ugyanaz |
| Atlas a napról (értékelés) | kártya | szakasz | ugyanaz |
| Napi átlagok | kártya | válaszonkénti mini görbe | ugyanaz |
| A heted | kártya | sor (nagyítós átmenet megtartva) | ugyanaz |
| Víz, Koffein, Alkohol, Kiegészítők, Sport | sorok | sorok léptetővel / nyíllal | ugyanaz |
| Bejegyzés (szöveg, Mentés, Másik napra, Hozzáírás) | kártya | helyben szerkeszthető napló — **az adatbeviteli folyamat** | ugyanaz |
| Automatikus számok (lépés, edzés, kardió, stressz, étel-pontszám) | sorok | sorok | ugyanaz |

## Edzés

| Funkció | Régi | Új | Állapot |
|---|---|---|---|
| Mai edzés (Indítás, Folytatom, Eredmény, Másik nap, Aznapi mozgás) | kártya | hős elem pályával; edzésnapon csillagkép-alak (nő/férfi a profil szerint) | ugyanaz |
| Mezociklus / Rutin építése | kártya | hetek útvonala / értesítő | ugyanaz |
| Egyedi edzés, Egyedi sport | ajtók | „Szabadon” ajtók | ugyanaz |
| Mi van a termemben | fejléc gombja | a „Szabadon” blokk alatt | áthelyezve |
| Heti terhelés, sport részletek + rögzítés | kártyák | pályák sávval, sport blokk | ugyanaz |
| Izmok terhelése | rácskártya | lista + „A tested térképe” → **új részoldal** (`CKMusclePage`): elöl-hátul testtérkép, csoport kiemelése | ugyanaz + mélyebbre |
| Jövőbeli nap | saját | megmarad az Edzés saját napjának | ugyanaz |

## Test

| Funkció | Régi | Új | Állapot |
|---|---|---|---|
| Egészségfigyelő (ítélet, x/y normál, eltérők, Kapcsold össze) | kártya | nyitott égen, pálya | ugyanaz |
| Alvás (tegnap éjjel, időpontok, státusz, pont, 14 éj) → Részletek / Rögzítés | jelenet | műszer oszlopokkal → Alvás szoba / rögzítés | ugyanaz |
| Súly (trend, ütem, cél, utolsó mérés, célig) → Részletek / Mérés | jelenet | műszer görbével → Súly szoba / mérés | ugyanaz |
| Testadatok és célok (napi alap, cél, hiányzó adat, varázsló) | jelenet | műszer → Testadatok / varázsló | ugyanaz |
| Pontosabb keret felhívás | kártya | kiemelt értesítő, „Később” | ugyanaz |
| Testösszetétel, szív, erőnlét csoportok | lapozók | csoportlisták sávos görbékkel → **új részoldal** (`CKMetricPage`): nagy görbe, legalacsonyabb/átlag/legmagasabb, mérési napok | ugyanaz + mélyebbre |

## Megtartott útvonalak (nem rajzoltuk újra, működnek)

Bejelentkezés- és esti lapok, edzéslejátszó és záróoldal, Alvás- és Súly-szoba, Testadatok és varázsló, rögzítőpanel,
étel-, recept- és kamralapok, tényezőlap, célok lapja, A heted, Szokások, Rutin, fióklap, beszélgetés, régi Étel-szoba
fülei. Ezek a régi rajzzal nyílnak meg a Csillagkép-oldalakról; a működésük változatlan.
