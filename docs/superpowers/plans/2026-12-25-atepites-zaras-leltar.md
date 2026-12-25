# Átépítés — Zárás: parity recheck and inventory (2026-12-25)

> bd `mezo-r36n9.421.76` · companion of the plan [`2026-12-25-atepites-zaras.md`](2026-12-25-atepites-zaras.md) ·
> per-area detail with file:line anchors: [`2026-12-25-atepites-zaras-reszletek.md`](2026-12-25-atepites-zaras-reszletek.md).
> Read-only work: nothing was built, run, changed or deleted. Code state: main at `853d0ffb42`.

**How it was made.** (1) A rough, name-based reachability script
([`assets/2026-12-25-zaras-shake.py`](assets/2026-12-25-zaras-shake.py)) reads every Swift file of the app, the kit and
the two extension targets as if the look switch were permanently on, and reports which declarations nothing reaches any
more. (2) Seven `investigator` sub-agents (sonnet) read the code area by area: every commit on a rebuilt area's old
paths since its merge date, every route out of the new screens, and a class for every old file. (3) The findings the
plan leans on were re-read in the code by the session (marked *verified*). Everything else is a static reading and is
re-checked by the step that acts on it. Line counts are `wc -l`; splits inside mixed files are estimates.

## 1. The one finding that shapes the plan

The old look cannot be removed by deleting folders. The new look runs **through** the old code:

- The new shell (`ios/Boop/Porcelan/PorcelanShell.swift`) opens old containers: `NapView` for the Edzés tab and for
  every room except food and weight, `KajaRoot` for the Étel tab, `TestTab`, `BoopTabView` for the conversation,
  `TestadatokRoot` for Heti tanulás. `ShellView` hosts both shells and their sheets.
- The choice of face sits inside old files: 58 files outside `Porcelan/` read the switch, in about 96 branches
  (`if PorcelanLook.on { porcelainFace } else { classicFace }` and its variants).
- New screens call static helpers that live inside old views (`NaploPage.entryMarks`, `NapiMozgasPage.weight`,
  `UjBlokkAlapok.muscles`, `TDLevelBars`, `RTWrap`, …), keep their state inside old structs (`MealDetailPage`,
  `RecipeDetailPage`), and one new view is built from an old one (`PChatActionCards` from `ChatActionCards`).
- New screens and kit files use about 38 symbols of the old kits (about 950 lines plus what those depend on).

So each removal step is an untangling: make the door unconditional, delete the classic face, move the shared pieces to
a neutral file, then delete what is left.

## 2. Parity recheck per row

**Result: no row lost a function to its old screen.** Since 2026-12-18, 100 commits touched old-look app files; every
one that changed something visible in an old face has its twin in the `P…` screen. The rule „both screens in the same
change" was kept.

| Rows | Old paths checked | Commits after the merge that changed the old face | Gap |
|---|---|---|---|
| A2, 8 Ma · A4, 11 Napló · A6 Test · 24, 24b Súly, Alvás · 25 Testadatok · 26 Heti tanulás | `Ma/`, `Napertekeles/`, `Naplo/`, `Test/`, `Suly/`, `Testadatok/` | waiting tiles, night pulse, pulse label (Oura run, `mezo-r36n9.526`) | none: each has its `P…` twin |
| 1 Keret · 2, 3a, 3b Beszélgetés · 4 Szakértők · 5 A heted · 6 Mit tud rólam Atlas · 7 Keretem | `Shell/` (account files), `Capture/`, `Csengo/`, `BoopChat/`, `Szakertok/`, `AHeted/`, `Tudas/`, `Kredit/` | memory review round, chat and Szakértők fixes | none |
| A3, 12–16 Étel | `Kaja/`, `Etel/` | only later rows' own work and the rename to Atlas | none |
| A5, 17, 17b, 18, 19 Edzés · 23 Sport | `EdzesFul/`, `Edzes/`, `Sport/` | training-load dials (`9c2cb8f640`) | none: in both looks |
| 20, 21 Edzésterv · 27, 28, 28b Rutin · 29, 29b Szokások | `EdzesTerv/`, `Rutin/`, `Szokasok/` | habit rest/wake, habit wizard save error, ratio step, Rutin wizard | none; wizard steps 9–11 are new now |
| 9, 10 Ritmus · 30 Belépés és indulás | `Ritmus/`, `Auth/`, `Onboarding/`, `Connect/`, `RootView.swift` | learning-card sentence (`9c2cb8f640`) | none |

Not covered: the shared Porcelán kit's own history, and behaviour on a device (nothing was run).

## 3. Entries that still land on an old-look screen with the switch on

The bell, notification taps, the widget link, the „+" panel, the chat's screen names and the five tabs all lead to
new screens. These do not:

| # | Where | What shows | When | State |
|---|---|---|---|---|
| G1 | A habit that a finished workout fulfils: „Rögzítem" on Ma and on Szokások (`PMaLegacyCards.swift:425`) | The **whole old four-tab Edzés page**, with „Izmok ezen a héten" (`BlockLoadPage`) | Whenever he has such a habit. `PorcelanShell.openRoom` sends only food to its tab; a `.mozgas` room is pushed as `NapView(initialRoom: .mozgas)` without `edzesVilagos` (`PorcelanShell.swift:269–279`) | *verified in code*; whether he has such a habit: not checked |
| G2 | The pushed Alvás and Sport rooms | The old waiting page: loading, offline, failed brief, Health not connected, empty calendar | `NapView.swift:143` gives the Porcelán frame only to `.mozgas` | *verified in code* |
| G3 | App start and no network | `Splash` and `OfflineView` in `RootView.swift:491–520` draw with `VKScreen`, `VKBoopDot`, `VKButton` | Every launch (splash), every outage. Row 30's spec asked for both in the new look; the map counts them as done | *verified in code* |
| G4 | Health connection | `ConnectFlow`'s `PermissionsStep` and `BackfillStep`, fully old (about 215 lines of real interface), opened from `PMaPage.swift:122`, `:415` and `PTestPage.swift:141` | Only while Health is not connected: after a reinstall or a new sign-in | static reading |
| G5 | Old pieces on new screens | Toasts (`nkToast`, `vkToast`: the new kit has none), the old food ground behind the meal sheet (`EtelGround`), the old sheet style around the sport logger, `ConnectCard` and `VKNote` on the Edzés waiting page, the cover fallback's `NKGround` | Daily (toasts); the rest in edge states | static reading; whether each ground really shows: unverified |
| G6 | Account sheet | „Indulás megnézése" sits under `if newLook` in `PAccountSheet`; it must become unconditional at the lock | — | static reading |

**Only with the Rutin off** (on his phone the Rutin is on; only a test launch argument turns it off, there is no
control for it in the app): Új blokk, Éves terv, the mesocycle restart and close sheets, the Testadatok wizard and its
goal and sleep-time sheets, about 3,400 lines. With the Rutin on nothing opens them in the new look.

**Only from test launch arguments:** two more old sheets and many old pages (list: detail file, part 7). They are test
plumbing; each removal step handles its own.

## 4. What the removal would delete, and what must stay

### 4.1 Size of the app today

| Part | Files | Lines |
|---|---|---|
| Old-look app folders (`ios/Boop/` without `Porcelan/`) | 394 | 97,542 |
| New screens (`ios/Boop/Porcelan/`) | 196 | 48,438 |
| Old kits: Napkelte / Világos | 36 / 30 | 8,138 / 4,445 |
| New kit (`BoopDesign/Porcelan/`) | 19 | 4,020 |
| Widgets / live display | 3 / 2 | 453 / 114 |
| Tests (`BoopTests/`, `BoopKit/Tests/`) | 395 | 52,839 (4,138 test functions) |

With the switch assumed on, the script finds about **30,500 lines** of the old app folders that nothing reaches (a
lower bound: it cannot see into runtime conditions). The sub-agents' whole-file reading gives about **33,000 lines**
old-only or dead in both looks. About a third of the old app folders goes; the rest is logic the new look runs on.

### 4.2 Per area

| Area (old folders) | Files · lines | Old-only | Doors, containers | Shared logic (stays or moves) | Other |
|---|---|---|---|---|---|
| Ma, Napló, Test, Súly, Testadatok | 37 · 8,455 | ~4,800 | ~460 | ~1,960 | ~1,230 Rutin-off only |
| Beszélgetés, Szakértők, A heted, Tudás, Keretem, „+", csengő, account | 55 · 11,709 | ~8,200 | ~950 | ~2,430 | ~125 dead |
| Étel (`Kaja/`, `Etel/`) | 56 · 17,725 | ~7,250 | ~1,030 | ~5,280 | ~4,160 dead in both looks (the old `EtelRoom`) |
| Edzés, Sport (`EdzesFul/`, `Edzes/`, `Sport/`) | 71 · 17,744 | 2,033 whole files | 9,111 (both faces inside; the classic share not measured) | 6,287 (3,888 of it mixed) | 110 Rutin-off, 203 unreachable |
| Edzésterv, Rutin, Szokások | 45 · 14,347 | 1,591 | 3,607 | 7,075 (4,199 of it mostly old with shared bits) | 2,074 Rutin-off only |
| Ritmus, Belépés, root files | 37 · 7,875 | 738 | 1,309 | 5,613 (1,818 of it DEBUG sample data in `Connect/`) | 215 still shown (G4) |
| Shells (`Shell/`) | 8 · 1,146 | 436 | 416 | 136 | 158 mixed |
| `Nap/` (old home, rooms) | 24 · 5,615 | 2,890 | 1,207 | 919 | 518 hidden areas' page, 81 dead |
| `Kezdolap/` (old ring home) | 3 · 739 | — | — | — | all dead in both looks |

Traps the sub-agents found, each handled in its step:

- `EtelRoom.swift` is unreachable as a screen but holds `EtelStore`: move the store first.
- `KajaRoot` is the live container of the new Étel tab; `TestadatokRoot` of Heti tanulás.
- `VilagosShell.swift` declares `ShellPage`, `AccountSheet.swift` declares `openAccount`: move before deleting.
- `EsteView`'s recording logic (`mic`, `typed`, `tick`) is shared by the new evening flow.
- `Nap/AreaRoom.swift` is the hidden Energia and Forma page, and exports helpers that `EdzesRoom` uses.
- `WorkoutAsPlannedSheet` has no route in either look; it belongs to the open issue `mezo-r36n9.509` and stays.
- `EdzesTerv/PlanPreview` and other DEBUG previews reference old views that go.
- Map notes that are out of date: row 13 (the pantry no longer uses the old barcode sheet) and row 14b (the Rutin
  wizard's recipe fill already opens the new review).

### 4.3 The old Új blokk page (row 22, skipped by decision #319)

- `ios/Boop/EdzesTerv/UjBlokk/`: 4 files, 793 lines, no view tests.
- Opens today: with the Rutin on, only in the old look, from the mesocycle library's suggest row
  (`ios/Boop/Edzes/Mezociklus/MezoLibrarySheet.swift:35`). With the Rutin off, from the library and the empty home in
  both looks.
- After the old look is gone, nothing on his phone can open it.
- It cannot be deleted alone: Éves terv is built from its parts, and both Rutin wizards use three of its helpers
  (`UjBlokkAlapok.muscles`, `UjBlokkBlocked`, `UjBlokkDayBars.minutes`), which move out first.

### 4.4 Hidden areas (`ios/Boop/Shell/HiddenAreas.swift`)

| Area | Where | Lines | If deleted, what else changes |
|---|---|---|---|
| Pénz | `Penz/` | 4,387 | triggers in `RootView`, a sheet in `ShellView`, a room in `NapView` |
| Levél | `Level/` | 1,531 | the same three places |
| Kapacitás | `Kapacitas/` | 698 | `KapacitasStore` must stay: the new check-in's closing page reads it |
| Emlékeztetők | `Emlekeztetok/` | 1,949 | **cannot go**: scheduling, the headless context, the widget snapshot and the reminder actions live there; only a few views could. **No longer staying hidden** (coordinator's note, 2026-12-25): the owner asked for it back, a separate run rebuilds it behind the switch and un-hides it; the plan treats it as a rebuilt area after that run's merge (step Z21b) |
| The old Évad page | `Evad/` | 2,468 of 3,476 | the other 1,008 are used elsewhere (text helpers, preview fixtures, the review reminder) |
| Energia, the Forma room | `Nap/AreaRoom.swift` | 518 | also exports helpers that `EdzesRoom`, Pénz and Levél use |

All of them draw with the old kits. They were hidden with the owner's words „Rejtsük el őket, a kódot ne töröljük".

### 4.5 The old kits

Symbols of `Napkelte/`, `Vilagos/` and the three root files, by who still uses them when the switch is on (script):

| Who uses the symbol | Napkelte | Világos |
|---|---|---|
| The widgets | `Hue` (its colours, also `.orb`), `nkSerif`, `nkMono`, `nkNumber`, and `Lagy.registerFonts` from the root | — |
| New screens or the new kit | 19 symbols, ~400 lines: `NKFlowRow` (21 new files), `NKRemoteThumb`, `NKRemoteBanner`, `NKBodyMap`, `NKBodyHeat`, `CeremonyClock`, `NKSetStrip`, `NKWhenRow`, `nkToast`, the check-in types in `Ritmus.swift`, … | 19 symbols, ~560 lines: `vkPage`, `vkScheme`, `vkSentence`, `vkToast`, `vkSheetStyle`, the zoom transition, `VKMuscleMark`, `VKScale`, `VKCreditGlyph`, `VKCreditCounter`, `VKTab`, `VKAppearance`, … |
| Only old-folder code that is still reachable | 107 symbols, ~3,500 lines | 67 symbols, ~1,950 lines |
| Only old-look code | 61 symbols, ~2,000 lines | 36 symbols, ~1,060 lines |

- The widgets link the whole `BoopDesign` library. As written they need `Lagy.swift` and `Napkelte/Tokens.swift`, and
  through `Tokens.swift` also `Vilagos/VKAppearance.swift` and `VKTokens.swift`; with `Hue` and the fonts in a file of
  their own, only that file and `Lagy.swift`. **Open until the widget run ends**: a separate session is rebuilding
  `ios/BoopWidgets/` and `ios/BoopLive/` in the new look (the owner reversed #320, decision #321), so what they need from the old kit
  is decided there. The old kit goes only after that run is merged.
- What goes at the Zárás without any decision: the ~3,060 lines only old-look code uses, plus whatever the area steps
  free from the 174 symbols in the third row.
- What stays in any case: the 38 symbols the new look uses, with what they depend on. They move to a neutral folder;
  they are not rewritten.
- The hidden areas and the Rutin-off pages hold on to most of the rest. The kits can be deleted whole only if those
  screens go too.

### 4.6 Tests

- 18 test files (1,570 lines, 164 test functions) reference types that only the old look uses, 11 of them reference
  almost nothing else (kit render tests: `NapkelteRenderTests`, `NapkelteChartTests`, `NapkelteOrbTests`,
  `NapkelteTokensTests`, `DesignKitTests`, …).
- Named by the area checks, to delete or rewrite with their step: `MaFoodRowsTests`, `NaploPageTests` (partly),
  `TestWeekTests`, `TestadatokPathTests`, `SzakertokMaCardTests`, `SzakertokTextTests`, `BoopChatTests` (partly),
  `EdzesArtTests`, `EdzesFulScenesTests`, parts of `EdzesMezociklusTabTests`, `KovetkezikTests` and `EdzesStoreTests`,
  `AuthCopyTests`, about a dozen food test files (several partly), `PorcelanSwitchTests` (rewritten at the lock);
  for the hidden Évad page and Éves terv: `EvadRoomTests`, `WeeklyReviewTests`, `EvesTervKitTests`.
- Most of the 4,138 test functions test builders, stores and models, which stay.

## 5. What was not checked

- Nothing ran: no build, no test, no simulator, no phone. Nobody has walked the 41 rebuilt rows by hand on the phone.
- „Reachable" is textual. A route that the code allows but his data never triggers (G1, G4) is reported as reachable.
- The split of the 9,111 door lines of Edzés into classic and shared was not measured.
- Whether `EtelRoom` can still be reached through a drill inside `NapView` (`NapView.swift:65`) was read as „no shell
  gets there"; the food step re-checks it before deleting.
