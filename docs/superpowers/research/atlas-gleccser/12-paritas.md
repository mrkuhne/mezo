# 12 — Funkcióparitás: a régi öt oldal és az új (Gleccser) kinézet

Ez a lap azt veti össze, hogy a régi oldalak (Ma, Étel, Napló, Edzés, Test, a keret és a „+" panel) minden vezérlője, adata, művelete és állapota megvan-e az új kinézetben (`GLLook.on`). Alap: az `audit/00–05` leltárak, ellenőrzés: az új kód soronkénti átnézése 2026-12-13-án, a `spike/atlas-gleccser` ágon.
Állapotok: **Megvan** (ugyanott, ugyanúgy), **Áthelyezve** (máshol érhető el), **Változott** (megvan, de másképp), **Hiányzik** (az új kinézetben nem érhető el). A tulajdonos által jóváhagyott változások (nincs oldalcím és dátumsor a fejlécben, a fejléc = márkanév + naptár + beállítások + „Ma" gomb, a „+" a „Kérdezd Atlastól" sorba költözött, az Étel főfül, egy közös kiválasztott nap) „Áthelyezve" vagy „Változott" jelölést kapnak, nem veszteségnek számítanak.
Összkép: egyetlen valódi funkcióhiány sincs (nincs olyan művelet, ami elveszett volna); két kisebb hiány van (heti váltás képernyőolvasóval, „kimaradt" jelzés az Edzés hét-során), és néhány gyenge pont.

## Keret: fejléc, fülek, „+" panel, útvonalak

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Négy fül + külön „+" fül | Alsó sáv: Ma · Napló · Edzés · Test · „+" | Öt fül: Ma · Étel · Napló · Edzés · Test | Változott | `GleccserShell.swift:89-102`; Étel főfül (jóváhagyott) |
| „+" gomb (rögzítés) | Hatodik fül az alsó sávban | A „Kérdezd Atlastól" sor jobb szélén, összecsukott sávban is ott marad | Áthelyezve | `GleccserShell.swift:333-340` |
| „+" panel: Étkezés (6 ajtó) és Gyors rögzítés (8 ajtó) | `CaptureSheet` | `GLCaptureSheet`, ugyanazok a listák, rejtett területek (Kiadás, Emlékeztető) továbbra is szűrve | Megvan | `GLCaptureSheet.swift:15,18`; a panel magasabbra kerül (`CaptureSheet.swift:223`) |
| „Kérdezd Boopot" sor → beszélgetés | Alsó tartozék | „Kérdezd Atlastól" sor, ugyanaz a beszélgetés; a mikrofon ikon csak jelzés (régen is) | Változott | `GleccserShell.swift:309-341`; név Boop → Atlas |
| Fiók / beállítások gomb | Csak a Ma oldalon | Minden főoldal fejlécében | Megvan | `GLHeader.swift:120`; bővült |
| Naptár gomb | Oldalanként más helyen | Minden főoldal fejlécében | Áthelyezve | `GLHeader.swift:119` |
| Oldalcím és dátumsor | Oldalanként (Ma: dátum, Napló/Edzés/Test: cím + dátum) | Nincs; a heti mag mutatja a napot | Változott | Jóváhagyott, `GLHeader.swift:3-7` |
| „Vissza a mai napra" | Csak a Ma oldalon | „Ma" gomb a fejlécben minden oldalon, ha más nap van kiválasztva | Áthelyezve | `GLHeader.swift:105-118` |
| Egy közös kiválasztott nap | Oldalanként külön nap | `GLDay` az egész shellben | Változott | `GleccserShell.swift:34-57`; jóváhagyott |
| Útvonal: értesítés, router, „Edzés indítása" | `router.takeDestination`, `workoutAsked` | Ugyanaz | Megvan | `GleccserShell.swift:109-111` |
| A nap reggeli összegzésének betöltése | `MorningTriggers` | Ugyanaz | Megvan | `GleccserShell.swift:108` |
| Rejtett területek szűrése minden útvonalon | `shellPlace(for:)` | Ugyanaz | Megvan | `GleccserShell.swift:204` |
| Chat-kártyák „etel / lista / menu" | Kaja oldal ráhelyezve | Étel fül, a lista/menü mélylinkkel | Áthelyezve | `GleccserShell.swift:184-186,197-201` |
| Értesítés „kaja", Szokások reggeli sor → étel | Kaja szoba | Étel fül | Áthelyezve | `GleccserShell.swift:221` |
| Lebegő „+" a lenyomott szobákon | `VKFloatingPlus` | Ugyanaz | Megvan | `GleccserShell.swift:146` |
| Alsó tartozék elrejtése lenyomott oldalon | `shown: paths.isEmpty` | Ugyanaz | Megvan | `GleccserShell.swift:104` |
| Pontszám-oldal megnyitása (zoom) | Tárcsa → oldal | Lencse → oldal, zoom marad | Megvan | `GLMaPage.swift:365` |
| Zoom a Kaja-kártyából és az Alvás/Súly csempéből | Kártya kinyílik az oldallá | Nincs forrás: sima push | Változott | Kaja most fül; `GLTestPage.swift:106,134` nincs `vkZoomSource` |
| Alsó sáv „padló" (BarFloor) | Minden fülön | A rendszer saját lágy scroll-éle | Változott | `GLHeader.swift:42` |
| Fejlesztői jelzők (`-vtab`, `-previewRoom`, `-previewScore`, …) | `VilagosShell.applyPreview` | Ugyanazok + `-vtab etel`, `-glDay`, `-glScroll` | Megvan | `GleccserShell.swift:246-276`; a `-maScroll/-naploScroll/-testScroll/-edzesFulScroll` helyett `-glScroll` |

Keret: Megvan 9 · Áthelyezve 5 · Változott 6 · Hiányzik 0.

## Ma (`GLMaPage.swift`; régi: `MaPage.swift`)

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Három napi pontszám (Terhelés, Regeneráció, Alvás), koppintás a részletekre, múlt napon letiltva | Három tárcsa a felső panelen | Három lencse a nyitott égen | Megvan | `GLMaPage.swift:184-208` |
| Terhelés célsáv és túllépés a körön | `VKDialRing` sáv | `GLLens` sáv és `over` | Megvan | `GLMaPage.swift:363-364` |
| Napi dátum cím („Ma, dec. 7., hétfő") | Fejléc | Heti mag | Változott | Jóváhagyott |
| Naptár → múlt nap kiválasztása | Bal felső gomb | Fejléc, ugyanaz a naptár lap, jövő nem választható | Áthelyezve | `GLMaPage.swift:57,99-105` |
| Fiók gomb | Jobb felső gomb | Fejléc fogaskerék | Áthelyezve | `GLMaPage.swift:57` |
| „Vissza a mai napra" | Fejléc kapszula | Fejléc „Ma" gomb | Áthelyezve | `GLMaPage.swift:58` |
| Betöltési váz (nincs kitalált szám) | `MaPlaceholderCards` | `GLSkeletonPage` + csontok | Megvan | `GLMaPage.swift:62,173-175` |
| Hibakártya „Nem frissült" / „Nincs net" + Újra | Probléma kártya | `GLProblem`, ugyanazok a szövegek | Megvan | `GLMaPage.swift:237-239,324-330` |
| A nap üzenete + „Beszéljük meg" → beszélgetés | Boop üzenete sáv | „Atlas üzenete" panel | Megvan | `GLMaPage.swift:242,275-317` |
| „Boop a tegnapodról" sor → értékelő lap → „Kérdezem" | Alsó sor az üzenet alatt | „Atlas a tegnapodról" sor ugyanazzal a lappal | Megvan | `GLMaPage.swift:306-313,92-97` |
| A heted kártya (Kezdjük / Folytatom) | `AHetedMaScene` | Ugyanaz a kártya | Megvan | `GLMaPage.swift:253-255` |
| Heti tanulás kártya (Megnézem / Rendben) | `MaTanulasScene` | Ugyanaz a kártya | Megvan | `GLMaPage.swift:256-259` |
| Étel csúszka: kcal, három makró, pont → Kaja oldal | Lapozható karusszel első lapja | Széles csempe, koppintás = Étel fül | Áthelyezve | `GLMaPage.swift:410-447` |
| Mozgás csúszka: edzés/sport/pihenő, Kész / Indítás, lépés → Edzés fül | Karusszel második lapja | Csempe, koppintás = Edzés fül | Változott | `GLMaPage.swift:480-527`; az „Indítás" most is csak jelzés |
| Egészség csúszka (összegzés + hiányállapotok) → Test fül | Karusszel harmadik lapja | Csempe, ugyanazok az állapotok, 2 mp-es Súly-betöltés megmaradt | Változott | `GLMaPage.swift:540-625` |
| Lapozható karusszel | `VKSceneCarousel` | Egymás alatti csempék; múlt napon nincs Egészség | Változott | `GLMaPage.swift:392-407` |
| Szokások kártya, szoba, varázsló, értesítésből nyitás | `SzokasokMaCard` | Ugyanaz | Megvan | `GLMaPage.swift:72-82,245-251` |
| Rutin kártya/jelenet, Rutin oldal és varázsló | `RutinMaCard`, `MaRutinScene` | Ugyanaz | Megvan | `GLMaPage.swift:83-85,227-236,261-262` |
| Szakértők kártya (oldal, mai lap, Igen/Nem, check-in) | `SzakertokRow` | Ugyanaz | Megvan | `GLMaPage.swift:243-244` |
| Idővonal (alvás, check-in, étkezés, edzés, lefekvés) | `MaTimeline` | `GLMaTimeline`, az alvásnál pontszám-lencse | Megvan | `GLMaPage.swift:269-270,629-724` |
| Üres állapot: nincs összekötve / szinkron / offline, „Összekötöm", „Újra próbálom" | Üres kártya | `GLEmpty` ugyanazokkal a műveletekkel | Megvan | `GLMaPage.swift:64,332-342` |
| Múlt nap kapuk (nincs Szokás/Rutin/Szakértő/Heti, nincs Indítás, nincs tegnapi sor) | Több független kapcsoló | Mind megvan | Megvan | `GLMaPage.swift:207,218-223,265-266,320` |
| Jövő nap | A naptár nem engedi | A közös nap lehet jövő, a Ma ilyenkor a mait mutatja, a választást nem bántja | Változott | `GLMaPage.swift:139-148` |
| Betöltések: Health, étel, heti kártya, A heted, szakértők, szokások, Rutin, tegnapi értékelés | `.task`-ok | Mind megvan | Megvan | `GLMaPage.swift:66-71,83,98` |
| Visszatérés előtérbe: mindennek újraolvasása; étkezés-vázlat után étel újra | `scenePhase`, `mealDraftsTick` | Ugyanaz | Megvan | `GLMaPage.swift:88,90,122-126` |
| Szokás-napló cél nyitása | `onRoom($0.room)` | Ugyanaz | Megvan | `GLMaPage.swift:81,249` |
| Szekciósorrend és feltételek (`maSections`) | Tiszta építő | Ugyanaz | Megvan | `GLMaPage.swift:218-223` |
| Betöltési kapcsoló a felülvizsgálathoz (`holdLoading`) | `ReviewSwitch` | Ugyanaz | Megvan | `GLMaPage.swift:51-52` |
| A mesterséges értelem neve | „Boop" | „Atlas" | Változott | `GLMaPage.swift:178,283,309,329`; a beszélgetés lapja még „Boop" (lásd lent) |

Ma: Megvan 19 · Áthelyezve 4 · Változott 6 · Hiányzik 0.

### Pontszám-oldal (`GLScoreDetail.swift`; régi: `ScoreDetailPage.swift`)

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Nagy tárcsa, szó, „Nincs mai adat", alapérték, mindig a mai nap | Hős panel | Nagy lencse | Megvan | `GLScoreDetail.swift:47-65` |
| Két érték-kártya, hét-kártya (Terhelés) | `ScoreValueCard` | Csempék | Megvan | `GLScoreDetail.swift:69-100` |
| Regeneráció: figyelmeztetés, „Miből jött össze" | Kártyák | Ugyanazok | Megvan | `GLScoreDetail.swift:31-35` |
| Atlas olvasata → beszélgetés | Boop üzenet kártya | Panel | Megvan | `GLScoreDetail.swift:104-127` |
| „Miért nincs adat?" | Kártya | Panel | Megvan | `GLScoreDetail.swift:129-137` |
| A pontszám szakasza az idővonalból | `MaTimeline` | `GLMaTimeline` | Megvan | `GLScoreDetail.swift:38` |
| Trendek a saját sávoddal | Karusszel-szerű kártyák | Sorok egy oszlopban | Változott | `GLScoreDetail.swift:141-157` |
| ⓘ „Mit jelent ez a pontszám?" lap, vissza | Fejléc gombok | Ugyanaz | Megvan | `GLScoreDetail.swift:26-27,42` |

Pontszám-oldal: Megvan 7 · Áthelyezve 0 · Változott 1 · Hiányzik 0.

## Étel (`GLEtelPage.swift`, `GLEtelTab.swift`; tab gyökér: `KajaRoot(asTab: true)`; régi: Kaja oldal)

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Oldal elérése | Lenyomott szoba a Ma csúszkából | Főfül; nincs vissza gomb | Változott | Jóváhagyott; `KajaPage.swift:244` |
| Naptár (jövő nem választható) | Jobb felső kör | Fejléc | Áthelyezve | `GLEtelPage.swift:34`; `KajaPage.swift:181` |
| Heti sáv a napok pontszámával, koppintás = nap | `VKWeekStrip` a hős panelen | Heti mag, a nap pontszáma a sáv magassága; a jövő napok lezárva (régen koppinthatók voltak) | Változott | `GLEtelPage.swift:36,55-60` |
| Napi pontszám tárcsa, napi szó, mondat, koppintás → „miből áll" oldal | `KVHero` | Lencse + mondat | Megvan | `GLEtelPage.swift:72-85,64-70` |
| Zárva / nincs adat állapotok, „Rögzíts még N kcal-t" | Tárcsa és felirat | Ugyanazok a szövegek | Megvan | `GLEtelPage.swift:66-69,76-78` |
| „Nincs net — a legutóbb mentett állapot" | Hős sor | `GLStaleLine` | Megvan | `GLEtelPage.swift:38` |
| Háttérelemző kártyák (Megnézem, Elvetem, Újra, Fotó feltöltése) | Hős alatt | Kereső ajtó alatt | Megvan | `GLEtelPage.swift:41` |
| Minőség és Vércukorhatás kártya | `KVSmallCards` | Két csempe | Megvan | `GLEtelPage.swift:172-204` |
| Kereső ajtó (receptek, ételek, kamra) | `KVSearchButton` | Kapszula | Megvan | `GLEtelPage.swift:115-133` |
| Heti menü és Bevásárlólista sorok (csak futó Rutinnal) | `KVWeekCard` | „A heted" szakasz | Megvan | `GLEtelPage.swift:46,265-299` |
| Kaja-célok kártya → célok oldal és szerkesztő | `KVGoalsCard` | „Célok" kártya, ugyanaz az oldal | Megvan | `GLEtelPage.swift:227-261` |
| Makrók g / % kapcsoló | `KVMacroCard` (pontok) | Három lencse, g / % szegmens | Változott | `GLEtelPage.swift:137-168` |
| Nettó energia, égetett, evett, skála | `KVNetEnergyCard` | Panel + skála | Megvan | `GLEtelPage.swift:208-223,359-388` |
| Vércukor napgörbe, marker → étkezés oldal | `KVGlucoseCard` | Panel | Megvan | `GLEtelPage.swift:303-321` |
| Minőségi tényezők (23), koppintás → tényező oldal | Teljes lista | Első 6, „Mind a 23" bővítés | Változott | `GLEtelPage.swift:332-341` |
| Idővonal órarács, „+" óránként, étkezés kártya, üres szöveg | `KVDayGrid` | Ugyanaz a rács | Megvan | `GLEtelPage.swift:345-355` |
| Oldalszintű betöltés, hiba, offline + Újra | `KajaEmptyState` | `GLEtelEmpty` | Megvan | `GLEtelPage.swift:391-411` |
| Lehúzásos frissítés | `.refreshable` | `onRefresh` | Megvan | `GLEtelPage.swift:35`; `KajaPage.swift:240` |
| Alsó oldalak: kereső, cél, pontszám, tényező, étkezés, recept, kamra, menü, lista | `KajaRoot` push-ok | Ugyanazok | Megvan | `KajaPage.swift:61-120` |
| Étkezés rögzítő, eredmény-lap, visszavonás, „Kész a naplózás" fiók | `KajaRoot` | Ugyanaz | Megvan | `KajaPage.swift:150-180` |
| Heti menü/lista mélylink (chat-kártya, értesítés) | `start:` paraméter | `startLink` kötés | Áthelyezve | `KajaPage.swift:22,170-174` |
| Nap: közös nap, az Étel nem mutat jövőt | Saját `KajaStore.date` | Közös nap, a jövő a mai napra vág | Változott | `KajaPage.swift:200,203` |
| Frissítés „+"-ból mentett étkezés után | Hiányzott a régi oldalon | `shellMealTick`, `mealDraftsTick` | Megvan | `KajaPage.swift:176-177` (javult) |
| Oldalnév | „Kaja" | „Étel" a főoldalon, az alsó oldalakon még „Kaja" | Változott | `KajaPage.swift:115,117`; `KajaSubpages.swift:32,548` |

Étel: Megvan 16 · Áthelyezve 2 · Változott 6 · Hiányzik 0.

## Napló (`GLNaploPage.swift`; régi: `NaploPage.swift`)

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Naptár (jelölt napok, jövő nem) | Hős bal felső gomb | Fejléc, ugyanaz a lap jelölésekkel | Áthelyezve | `GLNaploPage.swift:37,75-85` |
| Heti sáv, „van bejegyzés" jelzés, koppintás, húzás | `NaploWeekStrip` | Heti mag: sávmagasság = hány bejelentkezés kész, pont = van bejegyzés | Változott | `GLNaploPage.swift:42,152-169` |
| Heti váltás képernyőolvasóval („Előző hét / Következő hét") | Sáv egyedi műveletei | Nincs; csak húzás | Hiányzik | `GLCore.swift:54-59` |
| Cím és dátumsor | Hős | Nincs | Változott | Jóváhagyott |
| „Boop a napról" értékelés múlt napon | `NapErtekelesCard` | Ugyanaz a kártya | Megvan | `GLNaploPage.swift:196-198` |
| A nap négy bejelentkezése: kész / most / kimaradt / hamarosan | `NaploFourScene` | Négy lencse; a „N / 4 kész" szám mondattá vált | Változott | `GLNaploPage.swift:393-523` |
| Kész bejelentkezés → válaszok | Koppintás, `VKCheckInDetail` | Ugyanaz | Megvan | `GLNaploPage.swift:186-190,432-436` |
| „Most kitöltöm" → check-in / Este | `openPick(.cover…)` | Ugyanaz | Megvan | `GLNaploPage.swift:191,438-440` |
| „Új bejelentkezés" (csak ma, ha nincs nyitott) | Gomb | Ugyanaz | Megvan | `GLNaploPage.swift:193,441-443` |
| „Pótlom" → pótló check-in / Este | `fullScreenCover` | Ugyanaz | Megvan | `GLNaploPage.swift:64-74,192,491-497` |
| A napod átlaga (Energia, Hangulat, Feszültség, Test) | `NaploAverageCarousel` | Ugyanaz | Megvan | `GLNaploPage.swift:199-202` |
| A heted sor → A heted oldal | `AHetedNaploRow` | Ugyanaz | Megvan | `GLNaploPage.swift:173-175,203` |
| Víz + 2 dl | `NaploRow` | `GLRow` + gomb | Megvan | `GLNaploPage.swift:234-249` |
| Koffein, Alkohol léptető (ma és 7 nap) | `NaploRow` | `GLStepper` | Megvan | `GLNaploPage.swift:277-292` |
| Kiegészítők (csak ma), Sport rögzítése | `openPick` | Ugyanaz | Megvan | `GLNaploPage.swift:254-266` |
| Napló kártya: mentés, „Másik napra", „Hozzáírás", sorok, függő jel | `NaploJournalCard` | Ugyanaz a kártya | Megvan | `GLNaploPage.swift:211-217` |
| Billentyűzet-sáv „Mentés / Kész" | `.toolbar(.keyboard)` | Ugyanaz | Megvan | `GLNaploPage.swift:89-99` |
| Automatikus: Lépés, Edzés → Edzés fül, Kardió, Stressz | Sorok | Sorok | Megvan | `GLNaploPage.swift:295-352` |
| Kaja-pontszám sor („még zárva", „nincs pontszám") | „Kaja-pontszám" | „Étel-pontszám" | Változott | `GLNaploPage.swift:322-328` |
| Betöltési váz, mielőtt a környezet megvan | `NaploPlaceholderCards` | `GLSkeletonPage` + A heted sor | Megvan | `GLNaploPage.swift:45-48` |
| Jövő nap | Nem választható | A közös nap jövő is lehet, a Napló a mait mutatja | Változott | `GLNaploPage.swift:111-115` |
| Frissítések (napló, jelölések, étel, múlt nap brief) és előtérbe jövetel | `refresh()` | Ugyanaz | Megvan | `GLNaploPage.swift:51-61,128-134` |
| Szakaszsorrend (négy bejelentkezés elöl, Kézi / Bejegyzések / Automatikus megmaradt) | Értékelés → négy → átlag → A heted → Kézi | Négy → értékelés → átlag → A heted → Kézi | Változott | `GLNaploPage.swift:177-224` |

Napló: Megvan 15 · Áthelyezve 1 · Változott 6 · Hiányzik 1.

## Edzés (`GLEdzesView.swift`; régi: `EdzesFulView.swift` + `EdzesFulScenes.swift`)

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Naptár (jelölt napok, a blokk végéig jövő is) | Hős bal gomb | Fejléc | Áthelyezve | `GLEdzesView.swift:20`; `EdzesRoom.swift:521` |
| „Mi van a termemben" (teremprofil lap) | Hős jobb gomb | Sor a „Szabadon" szakasz alatt; a fejléc fogaskereke most a Fiók | Áthelyezve | `GLEdzesView.swift:170-176` |
| Hét-sor: terem és sport jelek, nap kiválasztása | Heti sáv a hősben | Heti mag (sávmagasság = terem, pont = sport) | Változott | `GLEdzesView.swift:34-43` |
| „Kimaradt" jelzés a hét-soron (piros szaggatott gyűrű, piros sportpont) | `EdzesFulDayMark` | A kimaradt nap ugyanúgy üres, mint a pihenőnap | Hiányzik | `GLEdzesView.swift:38-41` |
| Cím „Ma / Tegnap / Holnap" és dátumsor | Hős | Nincs | Változott | Jóváhagyott |
| Mai edzés: címke, cím, fókusz, jelvény, tények, Fut + százalék | Poszter vagy kártya | Egy nézet minden esetre, kettlebell tárgy | Változott | `GLEdzesView.swift:47-96` |
| Indítás / Folytatom / Megnézem a mai eredményt | Elsődleges gomb | Ugyanaz | Megvan | `GLEdzesView.swift:100-105` |
| Másik nap, „Mégis a mai napot csinálom", Aznapi mozgás | Gombok és linkek | Gombok | Megvan | `GLEdzesView.swift:106-111` |
| Betöltés, „Most nem érem el", pihenőnap, sportnap, múlt/jövő nap | Állapotok a modellből | Ugyanazok | Megvan | `GLEdzesView.swift:49-55` |
| Mezociklus kártya → Mezo; hetek terhelése | `EdzesFulMezoCard` | Kártya; csak az aktuális fázis neve látszik, a pihenőhét szaggatottja és a múlt hetek halványítása elmarad | Változott | `GLEdzesView.swift:117-143` |
| „Építsd fel a Rutinod" / „Építés vagy indítás" kártya | `EdzesFulBuildCard` | Ugyanazok a szövegek | Megvan | `GLEdzesView.swift:144-156` |
| Szabad kártyák: Egyedi edzés, Egyedi sport | Lapozható két kártya | Két csempe | Megvan | `GLEdzesView.swift:161-204` |
| A heted: Kardió és Izom terhelés tárcsa, státusz, optimális sáv | Karusszel | Egy panel két lencsével | Megvan | `GLEdzesView.swift:208-242` |
| Sport a héten (sorok, Részletek, Rögzítés) | Karusszel harmadik lapja | Panel | Megvan | `GLEdzesView.swift:244-279` |
| Izmok terhelése: nyolc csoport, terem / sport arány, üres szöveg | Testtérkép-ikon + szegmenses sáv | Szöveg + kétszínű sáv, a testtérkép-ikon elmarad | Változott | `GLEdzesView.swift:283-335` |
| Indítás, előzetes, lejátszó, ceremónia, eredmény, Mezo, építő, éves terv, Rutin varázsló, lapok | `EdzesRoom` | Ugyanaz (csak az arc cserélődött) | Megvan | `EdzesRoom.swift:509-513` |
| „Az edzés fülre" értesítés (Lock Screen, pihenő vége) | Router | Ugyanaz | Megvan | `GleccserShell.swift:111` |
| Közös nap követése, „Ma" gomb | Saját `fulDay` | `glDay` + `fulPick` | Változott | `EdzesRoom.swift:511-517,550-552` |
| Szinkron / offline oldal reggeli összegzés nélkül | `NapView` állapotlapja | Ugyanaz a régi lap, új fejléc nélkül | Változott | `GleccserShell.swift:161`; nincs naptár és Fiók ott |

Edzés: Megvan 9 · Áthelyezve 2 · Változott 7 · Hiányzik 1.

## Test (`GLTestPage.swift`; régi: `TestPage.swift` + `TestScenes.swift`)

| Funkció | Régi helye | Új helye | Állapot | Megjegyzés / anchor |
|---|---|---|---|---|
| Naptár, múlt nap, heti sáv mérlegelés-jelzéssel, jövő lezárva | Hős | Fejléc + heti mag | Áthelyezve | `GLTestPage.swift:35-40`; `TestPage.swift:95` |
| Heti váltás képernyőolvasóval | `NaploWeekStrip` műveletei | Nincs | Hiányzik | `GLCore.swift:54-59` |
| Egészségfigyelő: mondat, N/M tárcsa, eltérő értékek, „Kapcsold össze" | Összegző kártya | Az oldal első mondata + lencse; a hős piros tónusa eltérésnél elmarad | Változott | `GLTestPage.swift:56-90` |
| Alvás tegnap éjjel: hossz, idő, státusz, pont, 14 éjszaka | Nagy csempe | Fél-szélességű csempe | Megvan | `GLTestPage.swift:103-129` |
| Alvás: Részletek, Rögzítés | `TestActionRow` | Szöveg + „+" kör | Megvan | `GLTestPage.swift:125,182-195` |
| Súly: trend, ütem, cél, utolsó mérés, „hátra a célig", megjegyzés | Nagy csempe | Fél csempe, plusz 30 napos vonal | Megvan | `GLTestPage.swift:131-174` |
| Súly: Részletek, Mérés | `TestActionRow` | Szöveg + „+" kör | Megvan | `GLTestPage.swift:170` |
| Testadatok és célok: napi alap, cél, forrás, spark, lábjegyzet, „Kitöltöm lépésről lépésre" / „Megnyitom" | Harmadik csempe | Panel | Megvan | `GLTestPage.swift:199-251` |
| Egyszeri javaslat kártya („Beállítom" / később) | `TDNudgeCard` | Ugyanaz | Megvan | `GLTestPage.swift:44-47` |
| Három mérőcsoport (Testösszetétel, Szív és légzés, Erőnlét), üres szövegek, régi mérés jelölés | Karusszel | Sorok egy oszlopban sávval | Változott | `GLTestPage.swift:48-50,256-317` |
| Három csempe karusszel (450 pt, kép) | `TestSceneCarousel` | Két fél csempe + panel | Változott | `GLTestPage.swift:41-43,98-101` |
| Egészség-kapcsolás, varázsló (Rutin vagy `TDWizard`), mérlegelés-frissítés | `TestTab` | Ugyanaz | Megvan | `TestPage.swift:63-100` |
| Betöltési váz, nincs Health, tanulás, üres | Hős váz | Váz + üzenetek | Megvan | `GLTestPage.swift:59-63` |
| Múlt nap (Súly levágva, vitálisok, alvás múlt briefből) | `TestTab` | Ugyanaz | Megvan | `TestPage.swift:117-135` |
| Zoom az Alvás / Súly szobába | `vkZoomSource` a csempén | Sima push | Változott | `GLTestPage.swift:106,134` |
| Cím „Test" és dátumsor | Hős | Nincs | Változott | Jóváhagyott |
| A mai napi pont ugyanaz, mint a „van mérés" pont | — | A mai nap mindig pontot kap, a mérés-jelzés vele összekeveredik | Változott | `GLCore.swift:84-85` |

Test: Megvan 9 · Áthelyezve 1 · Változott 6 · Hiányzik 1.

## Hiányzik vagy gyenge (súlyosság szerint)

1. **Heti váltás képernyőolvasóval hiányzik** (Napló, Test). A régi hét-sávnak „Előző hét / Következő hét" egyedi műveletei voltak; az új heti magon csak húzás van, így VoiceOverrel hetet váltani csak a naptárból lehet. `GLCore.swift:54-59` (egyedi accessibility action kell). — **Javítva:** minden napon „Előző hét / Következő hét” képernyőolvasó-művelet (`GLCore`).
2. **„Kimaradt" jelzés elveszett az Edzés hét-során.** A régi sáv piros szaggatott gyűrűvel mutatta a kihagyott edzést és piros ponttal a kihagyott sportot; az új maggal a kimaradt nap olyan, mint a pihenőnap (`level: nil`, `dot` csak kész/tervezett). `GLEdzesView.swift:38-41`. — **Javítva:** a kimaradt edzés vagy sport napján borostyán pont (az egyetlen meleg jel), a felolvasott szöveg a régi.
3. **Név-következetlenség.** A fejléc, a sor és az üzenetek „Atlas", de a beszélgetés lapja még „Kérdezd Boopot…" (`ChatComposer.swift:127`), az Étel alsó oldalai „Kaja" (`KajaSubpages.swift:32,548`, `KajaPage.swift:115,117`), a Ma tegnapi értékelő lapja „Kérdezem Boopot róla". Tulajdonosi döntés kell, hogy a név szándékos-e.
4. **Edzés: reggeli összegzés nélkül a régi állapotlap jelenik meg**, az új fejléc (naptár, Fiók) nélkül. `GleccserShell.swift:161`, `NapView` kapu.
5. **Testtérkép-ikonok** az Izmok terhelése kártyán kimaradtak (sima sáv maradt). `GLEdzesView.swift:314-335`.
6. **Zoom-átmenet** elmarad a Test csempékről az Alvás és Súly szobába (`GLTestPage.swift:106,134`) és a Ma Étel csempéjéről (fül váltás lett).
7. **Pont-jel kettős jelentés** a heti magon: a mai nap mindig pontot kap, ami a Napló/Test „van bejegyzés / mérlegelés" jelzésével keveredik. `GLCore.swift:84-85`. — **Javítva:** a pont csak az oldal második tényét jelenti; a mai napot az azúr szám jelzi.
8. **Minőségi tényezők alapból 6 a 23-ból** („Mind a 23" gombbal bővül). Minden elérhető, de egy koppintással több. `GLEtelPage.swift:332-341`.
9. **Mezo hetek-sáv**: a pihenőhét szaggatott körvonala és a múlt hetek halványítása elmarad, csak az aktuális fázis neve látszik. `GLEdzesView.swift:132-136`.
10. **Étel háttér-figyelő**: a fülön a „Kész a naplózás" figyelő (2 mp-es lekérdezés) akkor is fut, ha az Étel fül nem látszik (régi nyomvonal #6, nem javult). `KajaPage.swift` (`.task { await watchJobs() }`).
11. **Szakasz-név ütközés**: az Étel „A heted" (heti menü) és az Edzés „A heted" szakasza ugyanazt a nevet viseli, mint a Ma/Napló „A heted" (heti áttekintő) funkció. `GLEtelPage.swift:267`, `GLEdzesView.swift:210`.
12. **Régi, már a régi oldalon sem elérhető funkciók** (vízszámláló, kiegészítő-lista szerkesztés, érzékenységek, kímélő/kihagyás, recept-import, Hét-nézet, Kamra-polc) továbbra sem érhetők el; ez nem új veszteség (audit 02 §4 „dead").

## Összesítés oldalanként

| Oldal | Megvan | Áthelyezve | Változott | Hiányzik |
|---|---|---|---|---|
| Keret | 9 | 5 | 6 | 0 |
| Ma | 19 | 4 | 6 | 0 |
| Pontszám-oldal | 7 | 0 | 1 | 0 |
| Étel | 16 | 2 | 6 | 0 |
| Napló | 15 | 1 | 6 | 0 (1 javítva) |
| Edzés | 9 | 2 | 7 | 0 (1 javítva) |
| Test | 9 | 1 | 6 | 0 (1 javítva) |

A paritás-ellenőrzést egy független segéd végezte a régi oldalak funkció-auditja alapján (2026-12-13); a három
javított tétel után a láthatóan hiányzó funkciók száma **0**.
