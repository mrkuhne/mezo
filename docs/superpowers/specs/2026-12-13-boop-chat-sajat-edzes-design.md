# Boop chat: saját edzés a beszélgetésből (design + terv)

> mezo-r36n9.449 · a `.447` (őszinte válasz, Egyedi edzés megnyitása) folytatása · tulajdonosi döntések 2026-12-13:
> „Mindkettő, sorban”, „Boop rákérdez”, „Meglévő szerkesztő”.
> Állapot: jóváhagyva („Igen, mehet”, 2026-12-13).

## Miért
2026-12-13-án a tulajdonos ezt kérte Booptól: „csinálj mára egy váll és mell fókuszú egyedi edzést”. Boop jó tervet
írt, de csak szövegként, mert nem tudott edzést létrehozni. Az app maga tud ilyet (Edzés › Egyedi edzés), Boop viszont
nem. Ez a funkció az egyik legnagyobb értéke a beszélgetésnek, mert Boop ismeri a terhelést, a közelgő sportokat, a
gyakorlatokat és az eddigi súlyokat. Ezekből jobb edzést rak össze, mint egy sablon.

## Cél, nem cél
- **Cél:** egy mondatból összerakott, mára szóló edzőtermi edzés kártyán. Egy koppintással elmentődik a saját edzések
  közé, és rögtön indítható. Ha aznapra van betervezett mezociklus-edzés, Boop megkérdezi, hogy helyette vagy mellé.
- **Nem cél:** futó- vagy kardióedzés; több napos program vagy blokk (az a Rutin és az edzésblokk dolga); meglévő saját
  edzés átírása a chatből; Watch; edzés közbeni sorozatrögzítés.
- **Kudarc lenne:** olyan gyakorlat a kártyán, ami nincs a gyakorlatai között; a betervezett edzés kérdés nélküli
  eltűnése; elkezdett edzés visszavonása; egy második szerkesztő, amely eltér a megszokottól.

## Viselkedés
Minden a korábbi körök szerint: csak a koppintás ír, offline nem koppintható, dupla koppintás nem ment duplán.
- **Betervezett edzés aznap:** Boop rákérdez, hogy helyette vagy mellé. „Helyette”: a kártyán egy sor jelzi, hogy a
  betervezett kimarad, és a koppintás ezt is elvégzi, a meglévő kihagyással. „Mellé”: a betervezett marad. Ha nincs
  betervezett edzés, nincs kérdés.
- **Csak a saját gyakorlataiból:** a közös és a saját gyakorlatkatalógusból. Amit nem talál, arra nem ad kártyát:
  felsorolja a hozzá legközelebb állókat, és rákérdez.
- **Súly:** gyakorlatonként az utolsó munkasúlya „kb.” jelöléssel. Ha még sosem csinálta, üres.
- **Indok:** egy mondatban, ha van lényeges (például holnapi röplabda, ezért kíméli a vállat). Feltevést kimond.
- **Kártya:** név (fókusz és dátum, például „Mell–váll · dec. 13.”), gyakorlatszám, becsült időtartam, a gyakorlatok
  soronként (sorozat × ismétlés, kb. súly), és ha kell, a „kimarad” sor. Gombok: **Elmentem** · **Módosítom** · Mégse.
- **Módosítom:** a már meglévő edzésszerkesztőt nyitja meg a kártya tartalmával. Ott cserélhet, törölhet, hozzáadhat,
  sorozatot és ismétlést írhat át. A szerkesztő *Mentés* gombja a kártyát erősíti meg az átírt tartalommal: egyetlen
  írási út marad, a kártyáé. A szerkesztőből mentés nélkül kilépve a kártya változatlanul várakozik.
- **Szóbeli javítás** („a ferdepadost cseréld tárogatásra”): új kártya jön, a régi lezárul (mint a recept- és
  menükártyánál).
- **Koppintás után:** a kártya „Kész”, rajta az **Indítom** gomb, amely az Edzés fülön elindítja az edzést. Ha már fut
  egy edzés, a meglévő „Már fut egy edzés” üzenet jön.
- **Visszavonás:** 24 óráig, amíg el nem kezdte. Törli a mentett edzést, és visszaadja a betervezettet, ha a kártya
  kihagyta. Elkezdett vagy közben átírt edzésnél nem vonja vissza, hanem szól.
- **Lejárat:** a kártya a nap végéig koppintható („mára” szól), utána „Lejárt”.
- Az `open_screen` Egyedi edzés gombja megmarad arra az esetre, ha ő maga akarja összerakni.

## Az építő döntései (független átnézés után)
- **„Helyette vagy mellé” szóban:** Boop a válaszában kérdez, a tulajdonos szóban felel, és Boop ezután készíti el a
  kártyát a választással. A kártyán nincs választógomb. A választás a szerkesztőből visszajött payloadban is megmarad.
- **Ha a betervezett már elkezdődött vagy kész,** nincs kérdés és nincs kihagyás: az új edzés mellé jön. Egy napon
  egy betervezett edzőtermi edzés van (`PlannedWorkouts.gym`).
- **Kihagyás és visszavétele** a meglévő `PlannedSkipService.upsert` és `undo` úton megy, mint a
  `SkipWorkoutActionHandler`-nél. Nem kell új képesség.
- **Súly:** a gyakorlat legutóbbi befejezett munkasorozatának súlya (az ajánló meglévő előzményéből). Ha nincs ilyen,
  üres marad. A mentett edzés kiinduló súlyként (`anchorWeightKg`) a kártyán látott számot kapja.
- **Szerkesztő:** a beszélgetés fölött nyílik. A *Mentés* megerősíti a kártyát. Siker esetén a szerkesztő bezárul,
  és a kártya „Kész”. Elutasított mentésnél (rossz érték) a szerkesztő nyitva marad, és kiírja a hibát. Lejárt vagy
  közben lezárult kártyánál a szerkesztő bezárul, a kártya a saját állapotát mutatja.
- **Eszközök** (például „otthon csak súlyzóm van”): csak a modell figyel rá a gyakorlatok kiválasztásakor, kényszer
  nincs, mert a katalógusban nincs eszközmező.
- **Azonos név** megengedett. A dátum a névben megkülönbözteti, a lista amúgy is időrendben mutatja.

## Megjelenés
A meglévő tervkártya-keret (recept, menü) gyakorlatlistával. Az ikon a súlyzó. A „kimarad” sor a meglévő
kihagyás-sor stílusát kapja. A kész állapot a meglévő „Kész” keret, az *Indítom* gombbal. A szerkesztő a mai
`BlockBuilderPage` saját edzés módban, változtatás nélkül, csak a mentés célja más.

## Technikai rész
- **Új típus: `custom_workout`.** `CustomWorkoutActionHandler` a `chataction` szeletben, a `train` szolgáltatásaira
  építve (a `chataction → train` irány már ma is megvan).
  - `prepare`: gyakorlatnevek feloldása a katalógusra (új keresés a `train` oldalon, az `EntryWords` ékezet- és
    végződéstűrő mintájára), 1–12 gyakorlat, sorozat 1–10, ismétlés 1–100, RIR 0–5. Súly az utolsó munkasúlyból.
    Aznapi betervezett edzés a `PlannedWorkouts.gym(owner, today)` alapján. Ha van ilyen és nincs `replacesPlanned`:
    `[HIÁNYZIK]` „helyette vagy mellé”. Ha a payload már `exercises` sorokat hoz (a szerkesztőből), azokat validálja.
  - `execute`: `TrainService.createCustomWorkout`, és ha `replacesPlanned`, a betervezett kihagyása
    (`PlannedSkipService`, ok: „Egyedi edzés helyette”), egy tranzakcióban. Visszavonási állapot: az edzés azonosítója
    és ujjlenyomata, valamint a kihagyás azonosítója.
  - `undo`: elutasít (`changed`), ha az edzésnek van akár nyitott, akár befejezett példánya, vagy közben átírták.
    Különben puha törlés és a kihagyás törlése.
  - `validFor`: a tulajdonos napjának vége. `keepsPrevious`: igen.
- **A modell lássa a katalógust:** új olvasó eszköz (`get_exercise_catalog`, izomcsoportra szűrve: név, izom, típus).
  A propose eszköz csak neveket kap, azonosítót nem.
- **Tervező:** `propose_custom_workout` a `PLAN_TOOLS` közé (legfeljebb három kérdés, aztán vázlat). A
  `propose_open_screen` leírása és a `WITH_CARDS` példája átáll: egyedi edzésre a kártya az elsődleges.
- **Bekapcsolás:** a `types` lista a telefonos telepítés után bővül (a régi app ismeretlen típust nem rajzol).
- **Nincs adatbázis-szerkezeti változás.** A `companion.yml`-ben csak a típusleírás bővül.
- **iOS:** `ChatAction.Kind.customWorkout`, szövegek (`ChatActionText`), kinézet (`ChatActionLook`), tervkártya-arc,
  `isPlan`. A *Módosítom* a `BlockBuilderPage`-et nyitja új `BlockBuilderModel` forrással (`.chatDraft`): a kártya
  soraiból tölt, és a mentés a kártya `confirm` hívását indítja az átírt payloaddal. Az *Indítom* a `RitmusRouter`-en
  át (új `startOwnWorkout(id)`, az `ownWorkoutAsked` mintájára) az Edzés fülön a meglévő `pick(id)` és indítás utat
  használja. Megerősítés után az Edzés saját edzéslistája frissül.

## Bővítés a próba után (tulajdonos, 2026-12-14)
A tulajdonos a próbára: „igen”, plusz két kötelező kérés. Indok: a 12-13-i egyedi edzésén nem volt ajánlott
ismétlés, sorozat, tartalék, se speciális sorozat, se kihívás.

1. **Kötelező kérdéskártya az edzés előtt.** Mielőtt Boop edzést rak össze, mindig jön egy kártya legalább három
   kérdéssel, előre megadott válaszokkal (koppintós gombok): *Mennyi időd van?* (30 / 45 / 60 / 75+ perc) ·
   *Hogy érzed magad?* (friss / átlagos / fáradt / fáj valami) · *Mennyire nyomnád?* (könnyedén / közepesen /
   keményen), és ha aznap betervezett edzés van, negyedikként *helyette vagy mellé?* (ez váltja ki a korábbi szóbeli
   kérdést). Gomb: **Kész, rakd össze**, csak ha minden kérdésre van válasz. A válaszok a beszélgetésbe kerülnek
   üzenetként (látszik, mit válaszolt), és Boop ezekből rakja össze az edzést (idő → gyakorlatszám, fáradt/fáj → kevesebb
   sorozat, kímélt izom; keményen → kihívás és technika belefér). A kártya nem ír semmit, ezért nincs visszavonása.
   Típus `questions` (általános: később más tervekhez is használható), saját handler, `propose_questions` eszköz.
   A kérdéseket és válaszokat a szerver adja (zárt lista), a modell nem talál ki újat. „Fáj valami” → Boop
   a következő üzenetben megkérdezi, mi (kímélő mód felé terel, ha kell).
2. **Az app saját ajánlása automatikusan.** Minden egyedi edzés, a beszélgetésből és a kézzel összerakott is,
   az app ajánlásával érkezik: az edzésmód szerinti ismétlés-tartomány, tartalék, pihenő (és teljes erőbedobásnál a
   sorozatszám), gyakorlatonként a meglévő „Boop ajánlása” technika, és egy kihívás az első megfelelő gyakorlaton.
   - Edzésmód: a futó mezociklusé (most kiegyensúlyozott); ha nincs, kiegyensúlyozott.
   - Technika: a meglévő ajánló (stabil gépes/kábeles gyakorlat), legfeljebb 2 egy edzésen; kihívás legfeljebb 1,
     a meglévő szabályok szerint (szabadsúlyos alapgyakorlaton nincs). Mezociklusban a technika a 3. héttől jön;
     egyedi edzésnél az elejétől, mert nincs hete. A kérdéskártya „könnyedén” válasza: nincs technika, nincs kihívás.
   - A kézzel átírt mező (ismétlés, sorozat, tartalék, pihenő) megmarad, az ajánlás nem írja felül (a meglévő
     „kézzel állította” jelölés).
   - A szerkesztő egyedi edzésnél is mutatja az ajánlást: „ajánlott” jelölés az ismétlésen, „Boop ajánlása” a
     technikánál (ma azért hiányzik, mert az egyedi edzés edzésmód nélkül megy az értékelőhöz).
   - A kártya soronként mutatja: tartalék, „Utolsó: Myo set” címke, „Kihívás” címke, alul egy sor: „ahogy az app ajánlja”.
   - A már elmentett 5 egyedi edzése nem változik magától; megnyitáskor a szerkesztő mutatja az ajánlást, elfogadni ő fogadja el.
   - Ez a korábbi „Boop nem ad technikát” sort felülírja.

## Lépések
0. Jegy, `_jegyek.json`, ez a leírás.
1. **Szimulátoros próba:** kártya (betervezett nélkül és „helyette” sorral), kész állapot *Indítom* gombbal,
   szerkesztő a kártya tartalmával, lejárt, hiba, kis kijelző, legnagyobb betű → **tulajdonosi OK** (egyszeri megállás).
2. Katalógus-keresés és az olvasó eszköz (`train`), tesztekkel. **Új:** az egyedi edzés mentése edzésmóddal
   bélyegez és ajánlott technikát/kihívást tesz (`replaceCustomExercises`: futó blokk stílusa vagy `balanced`;
   `TechniqueRecommender` legfeljebb 2 + 1 kihívás, a `TechniqueGuard` előtt), a mai edzés olvasása ugyanazzal a
   stílussal (`WorkoutService.getToday` custom ág); iOS szerkesztő egyedi módban stílussal kér értékelést.
2b. Kérdéskártya: `questions` handler + `propose_questions`, zárt kérdéslista; iOS kártya, a válasz üzenetként megy.
3. Handler: vázlat, mentés, kihagyás, visszavonás, tesztekkel.
4. iOS: kártya, *Indítom*, frissítés.
5. iOS: szerkesztő a kártyából (`.chatDraft`), mentés a kártyán át.
6. Beszélgetéspróba a valódi modellel: kb. 10 új eset (betervezettel és anélkül, „helyette”, „mellé”, otthoni
   súlyzós edzés mint kérés, ismeretlen gyakorlat, szóbeli csere, fáradt nap) és a régiek közül az edzéses esetek; költségmérés.
7. Friss átnézés, ellenőrzés, beolvasztás, telepítés, élesítés, bekapcsolás, dokumentáció, Notion.

## Kész, ha…
- [ ] Vázlat nem ír. A koppintás egyszer menti az edzést, és „helyette” esetén kihagyja a betervezettet.
      Visszavonás után mindkettő pontosan visszaáll. Elkezdett vagy átírt edzésnél `CHANGED`. Idegen tulajdonos
      kártyája nem érhető el.
- [ ] Betervezett edzés esetén nincs kártya „helyette vagy mellé” nélkül. Ismeretlen gyakorlatra nincs kártya, csak
      közeli javaslat.
- [ ] A szerkesztőben átírt tartalom kerül mentésre. Mentés nélküli kilépésnél a kártya változatlan.
- [ ] Az *Indítom* elindítja az edzést, és a súlyok, rekordok a meglévő módon íródnak. Futó edzésnél a meglévő üzenet.
- [ ] Beszélgetéspróba: az új esetek elfogadhatók, a régi edzéses esetek nem romlanak, mért költség.
- [ ] Érintett backend-tesztek és `ArchitectureTest` (Testcontainers), BoopKit + Boop `xcodebuild test`.
- [ ] Legnagyobb betű, VoiceOver, csökkentett mozgás, kis kijelző, offline, hiba.
- [ ] `companion.md`, `train.md`, `boop-ios.md`, kézikönyv (*Mit tud a beszélgetés*), `_funkciok.json`; `gen-codemap`,
      `lint-docs` 0 hiba.
- [ ] main, deploy zöld, telefonon fent, bekapcsolva.

## Approaches
A) kártya a meglévő mentéssel, javítás a meglévő szerkesztőben — **választott** („Meglévő szerkesztő”).
B) minden javítás a kártyán belül (léptetők, gyakorlatcsere) — elvetve: kb. egy nappal több munka, egy második
szerkesztő. C) csak a szerkesztő megnyitása kitöltve, kártya nélkül — elvetve: kilép a beszélgetésből, és a gyakori
esethez (elmentem, ahogy van) is több lépés kell.

## Prior art
Kevés elsődleges forrás. A Fitbod és a Whoop oldalai csak keresési kivonatként voltak elérhetők.
- [Apple HIG, Generative AI](https://developer.apple.com/design/human-interface-guidelines/generative-ai.md) (2026-06):
  jelentős lépés előtt megerősítés, a generált tartalom mellett javítás és újrakérés, nem AI-s tartalék, szűk kimenet.
  Átvéve: kártya, *Módosítom*, szóbeli újrakérés, az Egyedi edzés oldal mint tartalék, csak katalógusbeli gyakorlat.
- [Fitbod, Editing workouts](https://help.fitbod.me/hc/en-us/articles/360006335593-Editing-Workouts-in-Fitbod):
  gyakorlatonkénti csere hasonló gyakorlatra. A szerkesztőben ma is megvan, nem építünk újat.
- [Whoop 2026](https://www.whoop.com/us/en/thelocker/2026-whats-new/): a chat összerakja az edzést, az app saját
  edzéslejátszója futtatja. Megerősíti az irányt. A „helyette vagy mellé” kérdésre nem találtunk mintát: saját döntés.

## Codebase terrain
Minták: `RecipeActionHandler` (többsoros tervkártya, szerkesztett payload újraellenőrzése, ujjlenyomatos visszavonás),
`ProposeTools` tervezőeszközök, `ChatPlanCards.swift`, `EdzesFulCustomLayer` és `BlockBuilderModel` (`.custom`),
`EdzesRoom` indítási útja (`store.pick` → eligazítás), `RitmusRouter.ownWorkoutAsked`.
Csapdák:
- A `deleteCustomWorkout` nem véd nyitott példány ellen (`mezo-z461`), ezért a visszavonás minden példánynál elutasít.
- A szerződés üres gyakorlatlistát is enged, ezért a `prepare` maga utasítja el.
- A technikát a `techniqueGuard` ellenőrzi. (2026-12-14: az ajánlott technika és kihívás automatikusan jön, lásd Bővítés.)
- A `startWorkout` a szerver dátumát használja, a kártya a tulajdonosét: éjfél körül eltérhet.
- Egy befejezett saját edzés nem pipálja ki a heti tervet, ezért kell a „helyette” kihagyás.
- Az iOS-en a `Kind` minden `switch`-ben kötelező (`ChatActionLook`, `ChatActionText`, a `RitmusEnvironment` frissítése).
- A követett típuslista (`types`) nélkül az eszköz csendben kimarad.
- Az `ios/Rpg*` régi másolatokhoz nem nyúlunk.
