# Boop chat: mindennapi dolgok (3. kör, design + terv)

> mezo-r36n9.417 · a `.407` és a `.414` folytatása · tartalom: **A, mindennapi dolgok** (tulajdonosi döntés, 2026-12-12).
> Állapot: jóváhagyva („Igen, mehet”, 2026-12-12).

## Miért
Az 1. kör beír, a 2. kör tervez. Ami napi szinten még hiányzik: kipipálni, sportot rögzíteni, a polcot és az étrendi
beállításokat kezelni, és **kijavítani vagy törölni**, ami rosszul került be. Emellett a 2. kör heti menüje és listája az
appban most nem nyitható meg (`HiddenAreas.menu`): ezt itt javítjuk.

## Cél, nem cél
- **Cél:** pipálás, sport, kamra, kiegészítők, étrendi beállítások, bejegyzés javítása/törlése, a Hét fül visszahozása.
- **Nem cél:** Pénz; új ember; emlékeztető, ébresztő, megjelenés (csak a telefon tárolja); gyógyszeradag; edzéssorozatok;
  Apple Egészségből jött adat törlése (a következő szinkron visszahozná); tömeges törlés; a Rutin részei.
- **Kudarc lenne:** rossz bejegyzés törlése; érzékenység észrevétlen levétele; kártyahegy egy mondatra.

## Közös viselkedés
Minden az 1. kör szerint: csak a koppintás ír, 24 óra visszavonás, közben módosított tételt nem ír felül, offline nem
koppintható. Új szabályok:
- **Egy mondat, egy pipakártya:** minden kipipálandó egy kártyán, soronként kivehető.
- **Törlés és javítás:** a kártya a tételt mutatja (mi, mikor, mennyi); javításnál régi → új érték. Több találatnál
  nincs kártya, Boop felsorolja és rákérdez. Egy kártya egy bejegyzés; „töröld az egészet” nem kérhető.
- **Beállításnál** régi → új érték és a hatás látszik. Érzékenység levétele vagy enyhítése külön kártya, figyelmeztető
  sorral és második megerősítéssel.
- **Kiegészítő adagját Boop nem találja ki:** csak az kerül rá, amit a tulajdonos mond, különben üres.

## A kártyák

| Típus | Vázlat (írás nélkül) | Koppintás | Visszavonás |
|---|---|---|---|
| `tick` | szokás, kiegészítő, bevásárlási tétel név szerint; a már kész sor jelölve | `HabitService.check`, `IntakeService.logIntake` (`clientRef` = kártya+tétel), `ShoppingListService.check` | soronként vissza; azóta változott sor marad, és a kártya megmondja |
| `sport` | sportág, idő, hossz, erősség; kcal becslés | `SportService.logSportSession` (`clientRef` = kártya) | `deleteSportSession`; ha szerkesztették: `CHANGED` |
| `sport_event` | egyszeri sport a naptárba | `createEvent` | `deleteEvent` |
| `pantry` | katalógustétel, vagy AI-becslés mentés nélkül (a `quickAdd` kettébontva: becslés + mentés) | `addFromCatalog` / `createItem` | polcról le; ha recept vagy étkezés használja: marad, `CHANGED` |
| `supplement` | felvétel, adag- vagy időpontváltás, levétel; mindig rögzített napszakkal (nincs AI-hívás a koppintásban) | `createItem` + `ProtocolService.addItem` / `patchItem` / `deleteItem` | előző adag, napszak vagy tétel vissza |
| `food_settings` | étrendi stílus, fehérjeszint, étkezések száma, koffeinhatár, érzékenység; `previewSettings` számaival | a meglévő `setSettings` / `save` a teljes, összefésült beállítással | az előző beállítás (`undo.before`), ha azóta nem változott |
| `fix` | meglévő étkezés, súly, napló, sport új értékkel | a meglévő `update`; súlynál a napi mentés | a régi tartalom vissza |
| `remove` | meglévő étkezés, víz, súly, napló, sport, kiegészítő-pipa, szokáspipa | a meglévő törlés | új `restore` ág a puha törlésre, ugyanazokkal az eseményekkel (cél-újraszámolás, emlékezet) |

- **Keresés:** a modell nem ad azonosítót, csak napot, fajtát és pár szót; a handler a tulajdonos tételei közt keres.
- **Fotós étkezés:** a törlés a képet véglegesen törli, ezért a kártya kiírja: „A fotó nem hozható vissza.”
- **Futó Rutin** a makrókat is hordozhatja: ilyenkor a stílus és a fehérje a Rutin módosító útján megy, nem itt.
- **Súly törlése/javítása** után a hívó számolja újra a célt (a `biometrics↔goal` ciklus miatt).

## Megjelenés
A meglévő kártyakeret. Új belső rész: pipalista (a szokások pipájával), „régi → új” sor, törlés (piros gomb, tételkép
vagy ikon), érzékenység-figyelmeztetés. Kész menükártyán új gomb: **Megnyitom a listát**. A Hét fül a mai, meglévő
tartalmával tér vissza; a próbán látszik, kell-e rajta igazítani.

## Technikai rész
- 8 új handler és `propose_*` eszköz; `types` bővül, **a telepítés után** kapcsol be. Nincs új végpont.
- **Nincs adatbázis-szerkezeti változás**: a `restore` a meglévő puha törlést fordítja vissza.
- A szerszámlista 17-ről 25-re nő: ez a tervező promptját drágítja. A próbán mérjük; ha kérdésenként 5 centnél több,
  a ritka eszközöket csak a témájuknál kínáljuk fel.
- iOS: `ChatAction(Text)`, `ChatDailyCards.swift`; `cardWritten` jelzés szokásra, kiegészítőre, sportra, kamrára,
  beállításokra; `HiddenAreas.hidden`-ből kikerül a `.menu`.

## Lépések
0. Jegy, `_jegyek.json`, ez a leírás.
1. **Szimulátoros próba:** mind a nyolc kártya, érzékenység-figyelmeztetés, Hét fül, kis kijelző, legnagyobb betű →
   **tulajdonosi OK** (egyszeri megállás).
2. Hét fül vissza + „Megnyitom a listát”.
3. Pipálás. 4. Sport és sportesemény. 5. Törlés és javítás (`restore` ágak). 6. Kamra és kiegészítők. 7. Étrendi beállítások.
8. Beszélgetéspróba a valódi modellel: a meglévő 44 + kb. 20 új eset; hangolás; költségmérés.
9. Friss átnézés, teljes ellenőrzés, beolvasztás, élesítés, telepítés, bekapcsolás, dokumentáció, Notion.

## Kész, ha…
- [ ] Handlerenként: vázlat nem ír, koppintás egyszer ír, visszavonás pontosan visszaállít, `CHANGED` ha közben módosult,
      idegen tétel nem található.
- [ ] Két hasonló bejegyzésnél nincs kártya, hanem kérdés; Apple Egészségből jött tételre nincs törlés.
- [ ] Érzékenység enyhítése második megerősítés nélkül nem íródik; a többi érzékenység érintetlen marad.
- [ ] Törölt étkezés/napló/súly/sport visszavonás után mindenhol újra látszik (nap, pontszám, cél, emlékezet).
- [ ] A heti menü és a bevásárlólista megnyitható a kártyáról és az Étel oldalról; a végigkattintás hiba nélkül megy.
- [ ] Beszélgetéspróba: egy mondat több pipája egy kártya; a régi 44 eset nem romlik; mért költség.
- [ ] Teljes backend-tesztsor helyben, `ArchitectureTest`; BoopKit + Boop `xcodebuild test`.
- [ ] Legnagyobb betű, VoiceOver, csökkentett mozgás, kis kijelző, üres, töltő, hiba, offline.
- [ ] `companion.md`, `boop-ios.md`, érintett területek leírása, kézikönyv; `gen-codemap`, `lint-docs` 0 hiba.
- [ ] main, deploy zöld, telefonon fent, bekapcsolva.

## Approaches
A) nyolc típus, egy közös törlő és egy közös javító kártyával — **választott**. B) minden területhez külön törlő/javító
kártya — elvetve: 15+ eszköz, drágább és többet téved. C) pipálás koppintás nélkül, rögtön, visszavonással — elvetve:
a tulajdonos döntése (2026-12-12), hogy csak a koppintás ír.

## Prior art
Csak keresési kivonatokból, nem teljes oldalakból.
- [Apple HIG, Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo): a friss
  műveletek legyenek visszavonhatók; átvéve. [Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts):
  megerősítő ablak csak ritka, kockázatos lépéshez; ezért csak az érzékenység enyhítése kap másodikat.
- Több művelet egy mondatból: nem volt erős forrás; az egy kártya, soronkénti kapcsoló saját döntés.
- Chatből nem módosítható beállításokra sem volt forrás; a kizárt lista saját döntés.

## Codebase terrain
Minták: `chataction/service/*Handler`, `MenuActionHandler` (`undo.before`), `RecipeCardFoods` (polcra tétel mentés
nélkül), `ChatPlanCards.swift`. Csapdák: `MealService.delete` a fotó bájtjait is törli; `PlacementEngine` AI-t hívhat;
`HabitService.check` csak kézi szokásra és a visszapótlási ablakban megy; közös katalógussort csak a szerzője írhat;
`PUT` beállítások a teljes objektumot cserélik. Szomszédos munkák: `.380` (szokások kódja), `.415` (a Ma új arculata) —
fájljaikhoz csak a hívási pontokon nyúlunk.
