# Paritás — a bevezető négy lépése (Zúzmara)

> Jegy `mezo-r36n9.439`, 5. szelet. Kód: `ios/Boop/Zuzmara/Onboarding/`. Kapcsoló: `ZMLook.isOn` (`-look zuzmara`);
> kapcsoló nélkül a régi lépések nyílnak. A vezetett beállítás és a Rutin-varázsló régi kinézetben marad.
> Képek: `kepek/bevezeto-*.png`.

## 1. Rólad (`ProfileStep` → `ZMProfileStep`)

| Régi elem / állapot | Most |
|---|---|
| „Szia, <név>” felirat, cím „Pár adat rólad”, „Ebből számolom a keretedet.” | keret fejléce: kis felirat „Első lépések · Szia, <név>”, cím, mondat (ugyanaz a szöveg) |
| Nem: Férfi / Nő kapszulák (`M`/`F`), jelölés nélkül indul | szegmens-vezérlő (`ZMOnbSegmented`), kijelölés nélkül indul, kijelölt állapot felolvasva |
| „Válaszd ki az egyiket.” (nincs nem kiválasztva) | ugyanaz a szöveg, `watch` színnel; a mentés nem fut le |
| Magasság: nagy szám + „centi”, tárcsa 50–260, lépés 1 | nagy szám + „centi”, címkés fagy-csúszka (`ZMOnbSlider`), ugyanaz a tartomány és lépés, végei 50 / 260; kiegészítés: −/+ gomb a finom beállításhoz |
| Magasság felolvasása, léptetés | csúszka: állítható (±1), „… centi”; −/+ gombok felirattal |
| Születési dátum: kerék, ≤ ma, magyar nyelv, alap 1990-01-01 | ugyanaz a kerék, ugyanazok a határok, fagy-kútban |
| Hibakártya (`problemCard`, `onboardingText`) | `ZMOnbProblem`, ugyanaz a szöveg |
| „Tovább” / „Pillanat…” (foglalt) | elsődleges gomb alul rögzítve, ugyanazok a feliratok és a dupla-koppintás védelem |
| Mentés: `saveProfile(sex:heightCm:birthDate:)` | változatlan, ugyanaz a modell |
| Vissza gomb: nincs | nincs |
| Rezgés a nem és az érték változására | megvan (kiválasztás-rezgés) |

## 2. Első súly (`WeightStep` + `RulerDial` → `ZMWeightStep` + `ZMOnbRuler`)

| Régi | Most |
|---|---|
| Cím „Mennyi ma?”, „Ébredés után, mosdó után a legpontosabb.” | ugyanaz |
| Nagy szám (hu1, tizedes vesszővel) + „kiló” | nagy, vékony szám + „kiló” |
| Vonalzó 30–250, lépés 0,1, nagy vonás 10-enként címkével, húzás, léptetés, rezgés | `ZMOnbRuler`: ugyanaz a logika (kerekítés, korlát, kiválasztás-rezgés, állítható), fagy-színekkel; a tartományon kívül nincs vonás |
| „Húzd oldalra · tizedenként rezeg” | ugyanaz |
| „Rögzítem” / „Pillanat…” | ugyanaz, alul rögzítve |
| Hibakártya | `ZMOnbProblem` |
| Mentés: `saveWeight(_:)` | változatlan |
| Vissza: nincs | nincs |

## 3. Health (`ConnectFlow`: `PermissionsStep`, `BackfillStep` → `ZMConnectFlow`, `ZMPermissionsStep`, `ZMBackfillStep`)

| Régi elem / állapot | Most |
|---|---|
| Engedélyek lépés: „Kössük össze”, „Ebből tudom, milyen napod lesz.” | ugyanaz |
| Sor: Apple Egészség — „alvás, mozgás, pulzus” | sor három címkével (csak kijelzés, nem kapcsoló) |
| Sor: Naptár — „ma és holnap”, + „nincs engedély” ha megtagadva | ugyanaz (`calendarTags`), figyelmeztető ponttal |
| Naptár megtagadva: beállítás-útmutató | ugyanaz a jelentés; az app nevét nem tartalmazza (lásd lent) |
| „Egy kérés” jegyzet (teljes adat kérése) | ugyanaz a szöveg, tinted csempében |
| „Engedélyezem” → rendszerablak (`requestPermissions`) → behúzás (`syncNow`) | ugyanaz |
| „Most kihagyom” | ugyanaz (`onSkip`) |
| Vissza (csak a Nap-kártyáról nyitva, `showsBack`) | vissza-érme a felső ablakon, ugyanazzal a művelettel |
| Behúzás futás közben: gyűrű + %, „N éjszaka · N nap · N edzés” | vékony gyűrű + vékony %-szám, ugyanaz a számsor; a ház ablakai a haladással gyúlnak |
| Kész: „Megvan: N éjszaka, N nap mozgás és N edzés.” + „Tovább” | ugyanaz, Atlas-jellel |
| Kész, de nincs adat: „Nem látok adatot az Egészségből.” + útmutató + „Újra próbálom” | ugyanaz |
| Naptár nem ment el / nincs naptár-engedély megjegyzés | megvan mindkettő |
| Hiba: „Megakadtam.” + `syncErrorText` + „Újra próbálom” + „Most kihagyom” | ugyanaz |
| `unauthorized` → kijelentkezés | ugyanaz |
| Hozzáférhetőség: „Behúzás: N százalék” | megvan |

## 4. Köszönés (`HelloStep` → `ZMHelloStep`)

| Régi | Most |
|---|---|
| „Minden megvan” / „Szia, Boop vagyok” / „Innentől én viszem a reggeleidet.” | „Szia, Atlas vagyok” (a társ neve Atlas); a többi ugyanaz |
| Hosszú bekezdés („Ez a kis fény vagyok én”) | ugyanaz, „kis jégkristály” szóval; Atlas hangján (serif dőlt) |
| Forgó jelző, nincs gomb; a folyamat 2,4 s után lezárja | ugyanaz, a folyamat nem változott |
| Boop-pont | napkelte + csúcsfény a felső ablakban, Atlas-jel |

## Új és eltérő

- Felső ablak: lépésenként rajzolódik (1 ég + távoli gerinc · 2 közeli gerinc, fenyők, ház · 3 ház ablakai, csillagok ·
  4 napkelte + csúcsfény); a lépés-pöttyök az ablak alján.
- Tudatos eltérés: az új szövegekben nem szerepel az app neve a Beállítások útmutatóban („a telefon Beállítások között,
  ennél az appnál”), mert a látható szövegben nem lehet „Boop”.
- Régi kinézetben marad: vezetett beállítás (`TDWizard`) és a Rutin-varázsló (`RTWizard`), valamint a hiba-képernyő
  („Most nem érem el az adataidat”) és a betöltő.
- A kitben két kis kiegészítés: `ZMDrawnScene(stage:)` (alapérték nil = teljes jelenet) és az ehhez tartozó `reveal`
  mező a `ZMWeatherVector`-ban.
