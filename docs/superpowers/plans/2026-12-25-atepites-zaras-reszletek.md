# Átépítés — Zárás: per-area detail (2026-12-25)

> bd `mezo-r36n9.421.76` · detail behind [`2026-12-25-atepites-zaras-leltar.md`](2026-12-25-atepites-zaras-leltar.md).
> Seven read-only static readings by `investigator` sub-agents (sonnet), kept as they reported them: commit by commit
> audit trails, routes with file:line, one class per old file. They are **not verified**: nothing was compiled or run,
> and line numbers are those of main at `853d0ffb42`. The step that acts on a line re-reads it first.
> Classes: A old-only · B door or container that stays · C shared logic · D old-look screen still shown ·
> E dead in both looks. Paths are under `ios/Boop/` unless they say otherwise.


---

## Part 1 — find-1-fooldalak

### Zárás check 1: Ma · Napló · Test main pages and subpages (rows A2, 8, A4, 11, A6, 24, 24b, 25, 26)
Read-only; paths relative to ios/Boop/. Nothing built or run; runtime claims come from reading code.

#### Job 1: old-face changes since each row's merge
Method: `git log <row merge>..HEAD` on the old paths (merges 254626751d, 6795146047, 2b0196011f, 0b15a58ca9, 8d73e7cda9, f3d3a56e81); merge commits checked for conflict edits (none).
**No gaps found.** Every user-visible change has its P twin:
| commit | old side | P side |
|---|---|---|
| a1ba7ce855 / dc044387ef (waiting Terhelés week + sentence) | Ma/ScoreDetailContent.swift:153 | Porcelan/Ma/PScoreDetailPage.swift:113-137 |
| 9c2cb8f640 (waiting tiles on Test) | Test/TestData.swift:134, :211; TestState.swift:18, :59 | Porcelan/Test/PTestPage.swift:113-136; PTestParts.swift:166-169 |
| 9c47dfb495 (night pulse on the night sheet) | Nap/SleepSheet.swift:62 | Porcelan/Test/PAlvasNightSheet.swift:22 |
| cadf036400 (pulse label) | Nap/AlvasRoom.swift:110 | Porcelan/Test/PAlvasPage.swift:161 |

Judged irrelevant: f61345f59b (DEBUG preview only); 2b3f5623b3, 2da5a82937, 1872dfe7e2 (door wiring RutinDoor / SzokasokDoor / KeretemSheet in MaPage, NaploPage); 5ff9983ab8, 98793bfd3e (row 8's own). Testadatok/ and Heti tanulás: no commits after their merges.
Not checked: later changes to shared kit components or to cards owned by other rows (Szakértők, Szokások, Rutin, A heted).

#### Job 2: old-look screens still shown with the switch ON
| # | what | opened from | reachable? |
|---|---|---|---|
| 1 | **Health connect flow** (`ConnectFlow` → `PermissionsStep`/`BackfillStep`, `VKFlowFrame`, no P door; Connect/ConnectFlow.swift:6, PermissionsStep.swift:13, BackfillStep.swift) | Porcelan/Ma/PMaPage.swift:122; Test/TestPage.swift `connectCover` with PTestPage `onConnect` (TestPage.swift:125) | Yes, whenever Health is not connected. Rare on the owner's phone, normal for a re-install. The new onboarding (PIndulasFlow) has its own; this later-connect cover does not. |
| 2 | **Alvás wait / empty / offline screen** (old `VKHeroPanel` page) | PorcelanShell.swift:226 (Test sleep card) → roomPage → NapView; NapView.swift:143 takes the P frame only for `.mozgas`, else the old layout (:154-200) | Yes, when there is no morning brief (not connected, first load, offline without cache, server problem). |
| 3 | **Old Napkelte Edzés area page** (`NKAreaPage`, EdzesRoom.swift:154-172) | Ma habit card "Rögzítem" on a training habit (PMaLegacyCards.swift:426 → PMaPage.swift:277) or Szokások page (PMaPage.swift:92) → `onRoom(.mozgas)` → PorcelanShell.openRoom:279 pushes `.room(mozgas)`; `edzesVilagos` is set only on the tab (PorcelanShell.swift:234) | Reachable by code if a habit measured from training is not done. Whether the owner has one is unverified. VilagosShell has the same quirk. Simple fix: route `.mozgas` to the Edzés tab, as `shellPlace` does. |
| 4 | Old `nkToast` on the new Alvás page (bedtime reminder toggle) | PAlvasPage.swift:199 → `ctx.toggleReminder` → Nap/MaiView.swift:191 | Yes (toast only). |
| 5 | Old `vkToast` / `vkSheetStyle` helpers on P screens | PNaploPage.swift:97; PTestadatokPage.swift:157, :192, :201; PMaPage.swift:129 | Toast yes; 192/201 only with Rutin off. Old kit that must be ported or kept. |
| 6 | Testadatok wizard / goal / sleep-time sheet (`TDWizard`, `TDGoalSheet`, `TDEditSheet(.anchor)`) | PTestadatokPage.swift:58, :187-203 | **No with Rutin on: owner's claim verified.** :55 opens RutinWizardCover, :272 sends the goal/sleep button to the wizard. Remaining setters of `.goal` are DEBUG (:168). |
| 7 | `TestadatokRoot` store-less state (`TDPageHead`, TestadatokPage.swift:41-47) | PorcelanShell.swift:253 for `.het` (Ma Monday card, A heted) | Only without a store (not signed in). `.wizard` start is DEBUG only; it would draw the old page under the wizard. |

Checked and fine: score page + explainer, yesterday review, Atlas message sheet, calendars, Szokások/Rutin/Szakértők/A heted/Keretem doors, check-in and evening close doors, Napló loggers (water/supplements/weight/sleep/journal/sport all have P faces), Súly page + sheets, Alvás info/deep/history/night sheet, Heti tanulás (+ day sheet, history, info), five body-value sheets, diet and rhythm sheets. Pulse door on Alvás is closed (`.pulzus` hidden). Napok list / day sheet (NapokTab, NaploDayDetail) are not reachable in the new shell (rooms render directly, MaiView.swift:~160; ShellView.swift:226 is DEBUG preview).

Hosting note: the Alvás room still lives inside NapView → MaiView → `AlvasRoom` door, and its night sheet inside `DetailSheetView` (VK ground). These containers (other folders) need a P replacement before the old Nap/ pages go.

#### Job 3: classification (lines; splits inside mixed files are approximate)
| class | Ma | Napert. | Napló | Test | Súly | Testadatok | total |
|---|---|---|---|---|---|---|---|
| A old-only | 1316 | 100 | 1336 | 418 | 295 | 1342 | **~4 807** |
| B container/door | 51 | 0 | 0 | 203 | 110 | 97 | **~461** |
| C shared logic | 513 | 52 | 377 | 470 | 165 | 380 | **~1 957** |
| D old screen still wired (Rutin off only) | 0 | 0 | 0 | 0 | 0 | 1230 | **~1 230** |
| E dead | - | - | - | - | - | - | not established |
| sum | 1880 | 152 | 1713 | 1091 | 570 | 3049 | 8455 |
Files: 37. Whole-file A: 8, whole-file C: 11, whole-file D: 1 (TDWizard), door only: 1 (SulyRoom); the other 16 are mixed.

### Per file
| file (lines) | class | notes / what must move |
|---|---|---|
| Ma/MaCards (163) | A + C | A: MaMacroBar, MaTimeline, MaPlaceholderCards, `TimelineEntry.Kind` ext (P has its own at PMaParts.swift:304). C: `maThousands`, `VitalKind` ext (ScoreDetailContent) |
| Ma/MaNapCarousel (297) | A | |
| Ma/MaPage (428) | A + C | C: maHeadDate, maDayString, maClock, `ScoreRing` ext if still used after ScoreDetailPage goes (dial* are old only) |
| Ma/MaPaintedCard (69) | A | delete together with Szakertok/SzakertokMaCard and Szokasok/SzokasokMaCard, which use MaChip/MaPaintedCard |
| Ma/MaScenes (314) | A | |
| Ma/MaSections (23) | C | maSections/MaSection used by PMaPage |
| Ma/PreviewVitalsReader (55) | C | DEBUG preview, RootView |
| Ma/RegeneracioCards (94) | C + A | RegeneracioSumCard statics used by PScoreDetailPage; WarningCard A |
| Ma/ScoreDetailContent (231) | C | |
| Ma/ScoreDetailPage (206) | A + B | A: ScoreDetailPage, ScoreValueCard, maShortDate. B: ScoreInfoSheet (delete `old`; move `text(kind)`, used by PScoreInfoSheet) |
| Napertekeles/NapErtekelesViews (124) | A + C | C: NapErtekelesFlow (PNapErtekeles) |
| Napertekeles/NapErtekelesPreview (28) | C | preview transport |
| Naplo/NaploCards (110) | A | |
| Naplo/NaploCatchUp (228) | C + A | C: NaploCatchUpModel; views A |
| Naplo/NaploDayAverages (70) | C | |
| Naplo/NaploFourScene (230) | A | |
| Naplo/NaploMarks (60) | C | RitmusEnvironment day marks |
| Naplo/NaploPage (401) | A + C | move NaploPage.ymd / entryMarks / markWritable, naploTime, NaploFourCover |
| Naplo/NaploRows (281) | A + C | move naploWater, naploGrouped, NaploWeek/NaploWeekDay (used by entryMarks) |
| Naplo/NapokTab (333) | A + C | C: NaploDate (Este, PMaPage). A part needs edits in Nap/MaiView, Nap/NapRoom, ShellView.swift:226 |
| Test/TestData (275) | C | also used by PMaParts, PRutinDetail, RutinHub |
| Test/TestState (161) | C | |
| Test/TestScenesModel (34) | C | |
| Test/TestScenes (203) | A | |
| Test/TestPage (418) | B + A | B: TestTab (delete the `TestPage` branch in face(), VK calendar branch, TDWizard fallback). A: TestPage, TestActionRow (also used by old EdzesFulScenes), TestNightBars, TestWeek |
| Suly/SulyFaces (68) | C + A | move SulyInfo, sulyCalendar, sulyTodayString, sulyCurveTrailing |
| Suly/SulyPreview (120) | C | preview, RootView and RutinMotion |
| Suly/SulyRoom (110) | B | door only; NapView.swift:81 can call PTestWeightPage directly, then the file goes |
| Suly/SulyTabs (272) | A | |
| Testadatok/HetiTanulasPage (356) | B + A | delete HetiTanulasClassicPage (331) |
| Testadatok/HetiTanulasParts (311) | A | includes MaTanulasCard |
| Testadatok/TDEditDraft (44) | C | |
| Testadatok/TDShared (578) | C + D | C: tdText/date/kcal helpers, TDActivity, TDTrajectory, TDNudge, TDLevelBars (drawn inside PDietSheet and PTestadatok*, uses VK.track), TDDayKind ext; used widely incl. Porcelan/Indulas. The other views serve only the old page, wizard and sheets |
| Testadatok/TDWizard (514) | D | Rutin off, plus classic onboarding (OnboardingFlow.swift:83) |
| Testadatok/TestadatokCards (92) | C + A | C: TDGoalSummary, tdMissingWords; A: TDNudgeCard |
| Testadatok/TestadatokPage (732) | B + A | B: TestadatokRoot + TDLayerStart (the new shell still uses it for `.het`); A: TestadatokPage and its cards |
| Testadatok/TestadatokSheets (422) | D + C | TDEditSheet (also classic RutinSteps.swift:429), TDGoalSheet, pickers; C: TDEditor (P sheets, PRVRolad) |

D needs an owner/plan decision at the Zárás: either the Rutin can never be off (then delete and drop the fallbacks at PTestadatokPage:58/187/199, TestPage.swift:65) or build P twins.

### Tests (ios/BoopTests/) touching class A types
- MaFoodRowsTests.swift: naploPhotoMeals, naploPhotoNote (NapokTab; no new-look caller found)
- NaploPageTests.swift: NaploCheckinSummary (also tests C statics: keep those)
- TestWeekTests.swift: TestWeek
- TestadatokPathTests.swift: TDWizardPath (class D)
- Stay (class C): RegeneracioCardsTests, TestTabTests, TestScenesModelTests, TDEditDraftTests, NaploDayAveragesTests, NaploCatchUpModelTests, WaitPlacesTests, TerhelesWeekCardTests, MaSectionsTests
(Search was by type/function name; member-level references could be missed.)

#### Also noted
- Shared logic in C still returns old colours (`VK.…` in ScoreDetailContent, TestData, TestState): moving it keeps a dependency on the old kit's colour tokens.

---

## Part 2 — find-2-atlas

### Zárás checks — area 2: Atlas conversation, Atlas pages, the frame (read-only)

Paths are under `ios/Boop/` unless noted. Method: git history from each row's merge commit, route tracing by reading, name-based reference script (`scratchpad/refs-atlas.txt`). Nothing was built or run.

#### Job 1 — old screens gaining after their rebuild

**No real gap found.** Range checked: `git log <row merge>..HEAD` (Keret 6c7f259208, Chat 3355c5a6a2, Szakértők d77c0e1794, A heted 00a0146876, Tudás d679d3e4eb, Kredit 7636449de1) plus `--since` per row date.

| Commit | Verdict |
|---|---|
| Keret, A heted, Kredit | no commit on the old paths after the merge |
| c001f1983d, 20aa6dbef8, 08116a354d (BoopChat) | rows 3a/3b's own rebuild commits (the recipe servings step is shared with the old page) |
| 1872dfe7e2 (BoopTabView) | row 7's Keretem door wiring, in both looks |
| 987e56a4ae (SzakertokRow) habit-wizard error line | present in P: Porcelan/Szakertok/PSzakertokToday.swift (`habitLine ?? store.errorLine`) |
| b4624ab875 (Tudás „Korábban” + ended shelf) | present: PTudasFactPage.swift:107-111, :206; PTudasPage.swift:204-207 |
| 943f03bd11 (VoiceOver on ended card) | present: PTudasPage.swift:266 (`spokenEnded`). The old card also got a 2-line foot at large text sizes (from e55b0e62d6); the P card's line limit not compared (unverified, visual only) |
| 1ba09bb5a9, e55b0e62d6 (forget one earlier wording, multi-undo) | present: PTudasFactPage.swift:74-76, :219-236; PTudasPage.swift:34-35 |
| Pre-merge same-day check: f29bb6541c (server's relation line) | present: PChatAnswer.swift:270 (`item.note`) |

#### Job 2 — old-look screens still shown with the switch ON

The static lists' "reachable" Tudás and BoopChat files are **not real**: the branch sits inside the same type (`TudasPage.swift:87` `PCLook.on ? PTudasScreen : classic`; `BoopTabView.swift:115` `porcelain = PChatDoor.open`, door `opened = true`). ChatDrawer, ChatSettingsSheet, ChatActionCard faces, TudasFactPage/Review etc. are drawn only by the classic branch.

**No screen of my old folders is shown.** One old-look screen is reachable through my area's routes (belongs to the Alvás/Nap area):

| What | From | Reachability |
|---|---|---|
| Alvás room's waiting / not-connected / loading / offline / problem screen, drawn with VK (VKRing, VKRoundButton; account button) | Porcelan/PorcelanShell.swift:225 (Test page „Alvás részletei”), :297 (chat card „alvas”) → `NapView(initialRoom: .alvas)` → Nap/NapView.swift:101-105 → `page(...)` :142; the P branch at :143 covers **only `.mozgas`** | Edge states only (Health not connected, or no cached brief). With a brief it lands on PAlvasPage via AlvasRoom's door |

Old-kit **pieces** (not screens) still drawn inside new screens — the old kits cannot be deleted whole:
- Toasts: `.nkToast` in the chat (BoopTabView.swift:302, Napkelte style), `.vkToast` in PTudasPage.swift:34 and the shell (ShellView).
- P files of my areas use `VKCreditGlyph`, `VKAppearance` (+ `AppearanceMiniPage`), `NKFlowRow`, `vkPage`, `vkScheme`, `vkZoomPage`.
- ShellView.swift:214 puts the old `EtelGround` behind the meal composer opened from „+” (also in the new look); ShellView.swift:132 wraps the sport log in `vkSheetStyle` in the new look. Whether either is visible: unverified. Both lines need editing at the Zárás.
- ShellView.swift:385 `coverFallback` uses `NKGround` (only when signing in/out).
- Outside my area, seen in passing: Testadatok/TestadatokPage.swift:42 old head when the store is missing; RootView `Splash`/`OfflineView` draw with VK.

Routes checked and landing on P: „+” panel and its quick loggers (ShellView.swift:170, :224), check-in / evening covers, meal sheet, meal-moment sheet, account sheet and Tudás, bell (menu, a_heted, naplo, suly, lista), chat (drawer, settings, attach, detail sheet, plan page, unlock sheet, Rutin wizard, workout editor), Keretem, tier/pack sheets, Szakértők (page, sub-pages, habit wizard), A heted (sheets, reward, Heti tanulás). The chat's full-screen photo viewer (ChatPhotos.swift:148) and file preview are plain neutral views shared by both looks. Hidden areas (reminders, weekly review, Pénz) are guarded.

#### Job 3 — classification (55 files, 11,709 lines)

Per-class line counts for mixed files are block-level estimates (±10 %).

| Class | Files | Lines (approx.) |
|---|---|---|
| A old-only | 17 whole files (2,159 lines) + parts of 26 mixed | ~8,200 |
| B container/door | 4 | ~950 |
| C shared, must survive | 8 whole files + parts of the mixed | ~2,430 |
| D old-look still shown | 0 | 0 |
| E dead in both | parts of 3 files | ~125 |

### A — whole files deletable
AHeted/AHetedReward (82); BoopChat/ChatRichText (51), ChatSearchResults (64), MemoryGistView (35), MemoryGroupsView (95); Szakertok/SzakertokMaCard (208), SzakertokPage (395), SzakertokRow (113); Tudas/TudasFactPage (388), TudasPause (101), TudasReview (188); Kredit/CreditPackSheet (45), CreditUnlockSheet (61), KeretemNap (150); Csengo/CsengoSheet (127); Shell/EnAccountSection (31), UjKinezetCard (25).
(Their users are old files too: old pages MaPage/NaploPage and VilagosShell must go in the same step.)

### B — stays, delete the classic branch
- BoopChat/BoopTabView.swift (803): `empty()`, `mine()`, `lookingUp()`, `streaming()`, `topBar`, `round()`, `subtitle`, „Boop” title fallback, and every `else` of `porcelain` (ChatComposer, ChatModeMenu, ChatDrawer, ChatAttachSheet, ChatSettingsSheet, ChatAnswerView, TudasPauseStrip); `cards()` must stop building the view `ChatActionCards`.
- Kredit/KreditDoors.swift (38): classic arms of `KeretemSheet`, `CreditUnlockDoor`.
- Tudas/TudasPage.swift: `TudasScreen.classic` + its own forget/undo state (door ~60 of 461; the rest is A, `TudasDeckTarget` is C).
- Tudas/TudasPreview.swift (`TudasPreviewRoot`, DEBUG): line ~206 builds `TudasReview` in the classic arm; `TudasDeckPreview` goes through the door (fine).
- Also a small door inside a C block: `ChatBubblePhotos.porcelain` (ChatPhotos.swift:119-132) → drop `ChatPhotoGrid`.

### C — shared logic to move out before the old view goes
| Old file | Members the P screens use | Rest |
|---|---|---|
| AHeted/AHetedEntry | `ahHetiCard`, `ahHasHeti`, `ahWaitingLine` | `AHetedMaScene`, `AHetedNaploRow` = A |
| AHeted/AHetedPage | `AHetedMemoirSplit` (:636) | A |
| AHeted/AHetedParts | `aHetedDayMarks` (:330; PAHetedTests too) | A (P has its own `pcHue`/`pcSymbol`) |
| BoopChat/BoopTabView | `ChatStore2Title`, `greeting(_:)`, offline/limit strings, `PhotoViewing`, `WorkoutEdit` | (B) |
| BoopChat/ChatActionCard | `ChatActionCards` **struct is the data carrier**: `PChatActionCards.init(ChatActionCards)` (PChatCards.swift:29) — replace with a plain struct | `ChatActionLook`, `ChatCardFrame`, all card faces = A |
| BoopChat/ChatAnswerView | `ChatAnswerView.day/label/memoryLabel/symbol` | A |
| BoopChat/ChatDetailSheet | `ChatDetail` enum, `ChatDetailSheet.topicIcon`, `ChatDetailPageView.isSteps`, `ChatFlow` layout | A |
| BoopChat/ChatDrawer | `filtered`, `groups`, `when` (PChatVazTests) | A |
| BoopChat/ChatPlanCards | `ChatAction.isPlan`, `ChatPlanPage.scaled` (PChatLapokTests) | A |
| BoopChat/ChatDailyCards | `ChatAction.standsAlone` | A |
| BoopChat/ChatComposer | `ChatMode.title/line/symbol` | `ChatComposer`, `ChatModeMenu` = A |
| BoopChat/ChatSettingsSheet | `ChatPreferences.Personality.title/line` (PChatSettingsSheet.swift:68) | A |
| BoopChat/ChatFiles | `ChatFileShown`, `ChatFileTypes`, `FileViewing`, `ChatFilePreview`, samples | `ChatFileCard` = A |
| BoopChat/ChatPhotos | `ChatPickedPhoto`, `ChatBubblePhotos`, `ChatPhotoViewer`, `ZoomablePhoto`, samples | `ChatAttachSheet`, `ChatPhotoStrip`, `ChatPhotoGrid` = A |
| BoopChat/ChatPreview, ChatCardPreview | preview data (DEBUG) | keep whole |
| Szakertok/SzakertokExperts | `SzExpertKey` extension (council, name, yours, art, hue…) | `SzExpertOrb` = A |
| Szakertok/SzakertokText | `szBol`, `szRecordLabel`, `szSentence` | `szRecordLine` = A |
| Szakertok/SzakertokCards | `szDaysLabel` (:102), `szHours` (:163) | A |
| Szakertok/SzakertokWeekly | `szSpokenThreshold` (:117) | A |
| Szakertok/SzakertokPreview, AHeted/AHetedPreview, Kredit/CreditPreview | preview data (used by PreviewTransport / RootView) | keep |
| Tudas/TudasFactSheets | `TudasEvidenceCard.lines` (PTudasSheets.swift:76) | `TudasEditSheet`, card = A |
| Kredit/KeretemPage | `KeretemPage.today()`, `.why(_:)`, `DenialBox` | A |
| Kredit/KeretemRules, CreditTriggers | whole | keep |
| Kredit/SzintValaszto | `StoreLinks` (:112, legal links) | A |
| Capture/CaptureSheet | `CapturePick`, `QuickLog`, env keys `openMeal/openCapture/openPick`, `CaptureSheet.doors/allDoors/foodChips/allFoodChips/icon` (PCapturePanel; 3 test files) | views = A |
| Capture/QuickSheets | `WhenChoice.previewDefault`, `waterLabel`, `kgText`, `sleepHoursText`, `WaterSheet.amounts`, `WeightSheet.lastKg`, `SleepLogSheet.clock/payload` | views = A |
| Capture/WhenRow | — | `VWhenRow` = A, but the classic arm of Sport/SportSheets.swift:86 also uses it (delete together) |
| Csengo/CsengoModel, CsengoNotifier | model, cards, copy, notifier, env `openBell` | `CsengoBell` (:217) = A (used by old MaPage, TestPage, NaploPage, EdzesFulView) |
| Shell/AccountSheet | env key `openAccount` (used by several P pages) | `AccountSheet` = A |
| Shell/AppearanceCard | `AppearanceMiniPage`, `HalfMask` (PAccountSheet.swift:48) | `AppearanceCard`, `PickedMark` = A |

### E — dead in both looks
`ChipFace` (BoopTabView.swift:8-61, only BoopChatTests uses it), `QuickFoot` (QuickSheets.swift:37), `WhenRow` (WhenRow.swift:8).

#### Tests in ios/BoopTests referencing class A / E
- SzakertokMaCardTests.swift — `SzMaDigest` (old Ma card logic; P has no counterpart type). Also uses `SzCardData`/threshold helpers that stay → rewrite, not delete.
- SzakertokTextTests.swift — `szRecordLine` (A) among shared helpers → trim.
- BoopChatTests.swift — `ChipFace` (E) → trim.
- Need only relocation-safe (C statics): CaptureSheetTests, KeretPorcelanTests, MaFoodRowsTests, QuickSheetsWhenTests, PChatVazTests, PChatLapokTests, KeretemRulesTests, PAHetedTests. (Their `TudasReview`/`KeretemPage`/`ChatDetailSheet` mentions are comments or C statics.)

#### Also for the Zárás plan
- PAccountSheet.swift: the „Új kinézet” switch row goes; „Indulás megnézése” sits under `if newLook` and must become unconditional; the switch-row footnote „a régi alakjában nyílik” goes with it.
- ShellView.swift `porcelain` branches (:170, :224, :238) and `quickSheet`'s old sheets; `pQuickSheet(.sport)` falls back to `quickSheet`, so the `.sport` arm must stay.

---

## Part 3 — find-3-etel

### Find 3 — Étel (rows A3, 12, 13, 14, 14b, 15, 16). Read-only check, 2026-12-25

All paths under `ios/Boop/`. Method: git log since each merge, route tracing, a name-based reachability sweep
(`etel/sweep.py`) corrected by hand. Line split per class is approximate (nothing was compiled).

#### Job 1 — old faces changed after their rebuild
**No gaps found.** Every commit since 2026-12-19 touching `Etel/` or `Kaja/` is a later row's own rebuild (or the rename).

| Commit | Old-file change | Why no gap |
|---|---|---|
| e37ab36628, 45860623d5, 050169d21f, 5171af6870 | rows 14, 13, 14b, 15 first cuts | the rows' own door wiring and refactoring |
| 90f630ee16, 6e3a7d149a | KajaPage preview hooks `meal` / `recipe` | DEBUG only |
| ee46be4557 | access levels, recipe page task state | state for the P face |
| 50c817f915 | Composer preview stages | DEBUG only |
| fefac4fdf1 | `isNow` / `keepsCardMoment` in the model; ring word now `result.word` | shared model; `MealResult.word` is "in both looks" (MealMomentSheet.swift:221) |
| 363c22d8ca, 48c38de059 | KajaRoot hides its toast over recipes / pantry | P-only sub pages |
| c94fd4c427, 1fbc387866 | menu -> recipes routing, `onRecipes` door | P branch only |
| 153c80d6d6 | CookedCapture swipe lock | P only (`PorcelanLook.on &&`) |
| 6605f70595 | BarcodeScanner.swift:210 text "Boop" -> "Atlas" | P barcode pages are new views; no "Boop" literal in the P food folders |

Also none of the rows 12 / A3 files changed afterwards (KajaSubpages untouched).

#### Job 2 — old-look screens shown with the switch on
**No old-look screen or sheet is reachable (class D = 0).** Traced:
- Étel tab and fuel rooms -> `KajaRoot` (Porcelan/PorcelanShell.swift:215, :264); every branch inside has a P side.
- Meal / recipe / pantry pages, menu, list, pantry add, composer, cooked capture, import, workshop, meal moment: all doors.
- Pantry add: **no longer uses the old barcode sheet.** `PKMBarcodePage` uses only the shared `BarcodeScanModel` + camera
  `BarcodeScanner` (Porcelan/KamraMenu/PKMAdd.swift:155-209). `BarcodeScanView` is used only by `MealComposerHost`
  (Composer.swift:977) and `PantryAddHost` (PantryAdd.swift:236), both old. terkep.md row 13's note is stale.
- Rutin wizard fill sheet: PRV version (`PRecipeReview`, PRVReceptek.swift:190-245; bd .67 closed). `RTFillReview` is old wizard only.
- Diet / rhythm sheets: PDietSheet / PRhythmSheet (PTestadatokPage.swift:204-207). Old `DietSettingsSheet` / `RhythmSheet` hang
  only on old `TestadatokPage`; with the switch on that page is reachable only via `.testadatok(.wizard)`, pushed only by the
  DEBUG preview hook (PorcelanShell.swift:400). (Testadatok is another area's row.)

### Old-kit pieces still visible or wired on new screens (not screens, but Zárás work)
- Toasts are old-kit: `.nkToast` PMealPage.swift:51, PRecipePage.swift:54; `.vkToast` on KajaRoot (and its sub-page chrome) and the
  shell (ShellView.swift). No Porcelán toast exists in the kit (`grep pcToast` empty). Needs a home before the old kits go.
  Whether this was accepted at a look OK: unverified.
- `EtelGround()` passed as `presentationBackground` from P routes: PMealPage.swift:44, ShellView composer sheet, KajaRoot pantry
  sheet, RecipeReviewBody.swift:108 (`reviewFoodForm`, used by PRecipeImport.swift:59 and PRVReceptek.swift:243). The inner P
  pages paint their own ground; whether the old ground ever shows through: unverified.
- P code depends on old-kit symbols: `NKFlowRow` (~25 uses), `VKScale.snap` (PEtelTobbiParts.swift:123-124), `NKRoomLook` /
  `EtelLook` (PMealPage.swift:38), `vkPage()` (hides the nav bar, keeps swipe-back; KajaRoot), `VKMotion.reveal`, `.vkScheme()`.
- Shared models still write "Boop"; P screens rewrite at display (`pRecipeText`, PRecipeParts.swift:11; PKMParts.swift:122).
  Moving the strings to "Atlas" at source would retire the rewrite. `PRecipeStopped` filters its text too (PRecipeParts.swift:225), so the kit's
  `CookedCaptureModel.swift:10` "Boop" line shows as "Atlas".

#### Bigger than the map says: the old Étel room is dead in BOTH looks
`EtelRoom()` is built only at Nap/NapView.swift:65, inside `drill(.fuel)`. Both shells send fuel to `KajaRoot`
(VilagosShell.swift:172, PorcelanShell.swift:264); `NapView` is opened only with `.mozgas` or a non-fuel hue, where the page IS
that room (MaiView.swift:157-161, no navigation stack, so no drill to fuel). The only other caller, `KezdolapView`, is unreferenced
(ShellView comment). So `EtelMa`, `EtelHet`, `EtelKamra`/`EtelReceptek` views, `PendingMealCards`, `DimensionSheet`, `MealCard`,
and the three sheets named in row 16 (`SensitivitySheet`, `SupplementEditSheet`, `SkipSheet`) are all unreachable. Verified the
three sheets: their only openers are EtelRoom.swift:1269-1279. (Kimelő mode, set only inside `SkipSheet`, therefore has no
screen path in either look; whether chat covers it: unverified.)

#### Job 3 — file classification
A = old-only (delete), B = door / container that stays (lines = what stays of the shell, incl. small classic branches to cut),
C = shared logic (keep, move out of old view files), D = none, E = dead in both looks.

Classic branches to cut inside B: `classic` (MealDetailPage, RecipeDetail), `old` (PantryAdd, PantryItemDetail, EtelList,
EtelMenu), `napkelte` (CookedCapture, RecipeImport, RecipeWorkshop), `else` sides in Composer.swift:654-669, MealMoment.swift:192,
KajaPage.swift (:104-108, KajaPage/KajaEmptyState/ReadyDrawer/FactorPage/VKCalendarSheet branches, :594 VKFloatingPlus),
NapView.swift:65 (`EtelRoom()`) and `SportRoom` side (other area).

| File | lines | class | A | B | C | E | note / what to move |
|---|---|---|---|---|---|---|---|
| Etel/BarcodeScanner | 344 | A+C | 195 | 0 | 149 | 0 | A = BarcodeScanView; keep BarcodeCode, BarcodeScanModel, BarcodeScanner camera |
| Etel/Composer | 1489 | A+B+C | 800 | 30 | 659 | 0 | A = MealComposerHost (l.673-1329), MealTimeRow, MealScanView body; B = MealComposerSheet (l.642-672); C = MealStart, MealComposerModel, MealScanView.steps |
| Etel/CookedCapture | 260 | A+B+C | 150 | 75 | 35 | 0 | B = CookedCaptureSheet; delete napkelte, input, micRow, photoStrip, backLink, notice (l.82-106,138-260) |
| Etel/DietSettings | 280 | A+C | 195 | 0 | 85 | 0 | A = DietSettingsSheet (old Testadatok page only); C = DietSettingsModel, dietPresets/Tiers, huPct |
| Etel/DimensionSheet | 71 | E | 0 | 0 | 0 | 71 | EtelRoom only |
| Etel/DraftSwapSheet | 65 | A | 65 | 0 | 0 | 0 | MealComposerHost only |
| Etel/EtelArt | 92 | A+C | 60 | 0 | 32 | 0 | keep etelFoodArt/etelFoodWords |
| Etel/EtelFaces | 348 | A+C | 268 | 0 | 80 | 0 | keep etelPoints, EtelPill.Tone, etelAllergenFacts |
| Etel/EtelHet | 763 | E | 0 | 0 | 0 | 763 | whole file (EtelRoom only; EtelHetTests) |
| Etel/EtelKamra | 452 | C+E | 0 | 0 | 237 | 215 | E = EtelKamra view + shelfStats; C = shelf filters/words/PantryAddRoute, usualMealLine |
| Etel/EtelList | 355 | A+B+E | 270 | 34 | 2 | 49 | B = EtelListPage door; A = EtelListBody, EvadTick, past/staples; E = EtelListCard |
| Etel/EtelLogic | 642 | C+E | 0 | 0 | 307 | 335 | E = verdict/tabs/windows/curve/ring/menu-tag helpers; C rest |
| Etel/EtelLook | 172 | A+C | 130 | 0 | 42 | 0 | keep EtelGroup (PMealParts); EtelLook/EtelTone/EtelGround still passed by P call sites |
| Etel/EtelMa | 753 | E | 0 | 0 | 10 | 743 | keep PendingCardAction (l.676) and Meal: Hashable (l.750) |
| Etel/EtelMarks | 158 | A | 158 | 0 | 0 | 0 | old Hét/Ma/pantry faces only |
| Etel/EtelMenu | 388 | A+B+E | 295 | 35 | 0 | 58 | B = EtelMenuPage door; A = EtelMenuBody, EvadSwapSheet, ToggleRow; E = EtelMenuCard |
| Etel/EtelPalette | 42 | A | 30 | 0 | 12 | 0 | keep DayMacro |
| Etel/EtelReceptek | 544 | C+E | 0 | 0 | 104 | 440 | E = EtelReceptek view & helpers; C = filterRecipes, recipeSlots/Badges/FitLabel/Entrances/TimeText |
| Etel/EtelRoom | 1442 | C+E | 0 | 0 | 892 | 550 | C = EtelStore, SupplementTickHub, RecipeImportHost, client keys (MOVE OUT); E = EtelRoom view (l.1037-1435) + unused store methods |
| Etel/EtelSettingsKit | 122 | A+E | 85 | 0 | 0 | 37 | E = EtelSettingsList |
| Etel/GlucoseViews | 248 | A+C | 140 | 0 | 108 | 0 | keep GlucoseCurve.axis/spoken, GlucoseDrawerText, glucoseResultLine |
| Etel/MealCard | 50 | E | 0 | 0 | 0 | 50 | EtelRoom only |
| Etel/MealDetailPage | 223 | A+B | 165 | 58 | 0 | 0 | B = page state + body door; delete classic l.46-216 helpers |
| Etel/MealJobWatcher | 98 | C | 0 | 0 | 98 | 0 | shared |
| Etel/MealMoment | 220 | B+C | 0 | 35 | 185 | 0 | B = presenter door; C = model/gate |
| Etel/MealMomentDetail | 141 | B+C | 0 | 30 | 111 | 0 | B = wrapper door; C = MealUndo |
| Etel/MealMomentSheet | 226 | A | 215 | 0 | 11 | 0 | keep MealResult.word (l.221-226) |
| Etel/MealScoreLogic | 54 | C | 0 | 0 | 54 | 0 | shared |
| Etel/PantryAdd | 423 | A+B+C | 255 | 25 | 143 | 0 | B = PantryAddSheet door; A = old, PantryAddHost, PantryConfirm; C = PantryAddModel |
| Etel/PantryItemDetail | 269 | A | 260 | 0 | 9 | 0 | door only: PantryItemDetailSheet (P = PKMItemPage); keep foodVerdict |
| Etel/PendingMeals | 113 | E | 0 | 0 | 0 | 113 | EtelMa only |
| Etel/PhotoCapture | 88 | C | 0 | 0 | 88 | 0 | shared camera/library |
| Etel/RecipeDetail | 446 | A+B+C | 300 | 110 | 36 | 0 | B = state+logic+door; delete classic..history (l.81-378) and FlowRow |
| Etel/RecipeImport | 760 | A+B+C+E | 105 | 20 | 595 | 40 | B = RecipeImportSheet door (delete l.657-760); E = reviewSummaryPills, reviewAllergenWarnings; C = models |
| Etel/RecipeReviewBody | 499 | A+C | 460 | 0 | 39 | 0 | A = ReviewBody + buttons/stepper; C = reviewFoodForm modifier (l.85-118) |
| Etel/RecipeScoreCard | 273 | A | 273 | 0 | 0 | 0 | old recipe page only |
| Etel/RecipeScoreLogic | 130 | C | 0 | 0 | 130 | 0 | shared |
| Etel/RecipeWorkshop | 199 | A+B+C | 85 | 35 | 79 | 0 | B = RecipeWorkshopSheet; delete l.113-199; C = WorkshopModel |
| Etel/ReviewOtherPicker | 102 | A | 102 | 0 | 0 | 0 | ReviewBody only |
| Etel/RhythmSettings | 125 | A+C | 70 | 0 | 55 | 0 | A = RhythmSheet; C = RhythmModel, cutoff words |
| Etel/ScoreBlocks | 211 | A+C | 185 | 0 | 26 | 0 | keep ScoreDimensionLook, scoreTileLabel |
| Etel/ScoreDimensionDetail | 284 | A+C | 220 | 0 | 64 | 0 | keep ScoreSubject, scoreDimensionWhy, macroShare, contributorAmount |
| Etel/SensitivitySettings | 298 | E | 0 | 0 | 0 | 298 | EtelRoom only (EtelSettingsTests) |
| Etel/ServingConfirm | 174 | A+C | 70 | 0 | 104 | 0 | A = ServingConfirm view; C = ServingConfirmation, scanSensitivityLine |
| Etel/SkipSheet | 183 | E | 0 | 0 | 0 | 183 | EtelRoom only (EtelSettingsTests) |
| Etel/SupplementGroups | 219 | E | 0 | 0 | 0 | 219 | EtelRoom only |
| Kaja/KVFactorWeek | 58 | C | 0 | 0 | 58 | 0 | KVFactorWeek (PEtelFactorPage): pure logic, move |
| Kaja/KajaCalendarMarks | 42 | C | 0 | 0 | 42 | 0 | used by KajaRoot Porcelán calendar |
| Kaja/KajaCutlery | 43 | A | 43 | 0 | 0 | 0 | KVFork/KVKnife: old moment sheet + KajaPage |
| Kaja/KajaFocus | 72 | C | 0 | 0 | 72 | 0 | KajaFocus (PEtelPage) |
| Kaja/KajaJobCards | 166 | A+C | 131 | 0 | 35 | 0 | keep kajaJobTitle / kajaJobLine / kajaReadySummary (l.93-124) |
| Kaja/KajaMacro | 29 | C | 0 | 0 | 29 | 0 | KVGoal/DayMacro extension |
| Kaja/KajaPage | 1345 | A+B+C | 755 | 540 | 50 | 0 | B = KajaRoot (l.10-600) door+plumbing; A = l.601-1332 (KajaPage, KV cards, KajaEmptyState, KVDayGrid); move KVFactorRow.signed, KajaRecipeRef, KajaPantryRef, KajaPreviewOnce |
| Kaja/KajaSearch | 101 | C | 0 | 0 | 101 | 0 | PEtelSearchPage |
| Kaja/KajaSubpages | 769 | A+C | 720 | 0 | 49 | 0 | keep KVFactorCopy (l.281-317) and KVGoalEditor.fmt (~l.578) |
| Kaja/KajaViewModel | 262 | C | 0 | 0 | 262 | 0 | KVModel/KVFactor/KVGoal/KVMeal |
| **Total** | 17725 | | 7255 | 1027 | 5279 | 4164 | |
A whole files 8 1178 ['Etel/DraftSwapSheet', 'Etel/EtelMarks', 'Etel/EtelPalette', 'Etel/MealMomentSheet', 'Etel/PantryItemDetail', 'Etel/RecipeScoreCard', 'Etel/ReviewOtherPicker', 'Kaja/KajaCutlery']
E whole files 8 2450 ['Etel/DimensionSheet', 'Etel/EtelHet', 'Etel/EtelMa', 'Etel/MealCard', 'Etel/PendingMeals', 'Etel/SensitivitySettings', 'Etel/SkipSheet', 'Etel/SupplementGroups']

Whole files deletable outright: old-only 8 files / 1,178 lines (DraftSwapSheet, EtelMarks, EtelPalette*, MealMomentSheet*,
PantryItemDetail*, RecipeScoreCard, ReviewOtherPicker, KajaCutlery); dead 8 files / 2,450 lines (DimensionSheet, EtelHet, EtelMa*,
MealCard, PendingMeals, SensitivitySettings, SkipSheet, SupplementGroups). `*` = a few shared lines must move first
(`DayMacro`, `MealResult.word`, `foodVerdict`, `PendingCardAction`, `Meal: Hashable`).

### Must be moved out first (the traps)
- `EtelRoom.swift`: `EtelStore` (~880 lines), `SupplementTickHub`, `RecipeImportHost`, `etelWeekMonday`, the food client keys.
- `KajaPage.swift`: `KajaRoot` is the live container of the new Étel tab; `KajaRecipeRef`, `KajaPantryRef`, `KVFactorRow.signed`
  (PEtelFactorPage.swift:74). `KajaSubpages.swift`: `KVFactorCopy`, `KVGoalEditor.fmt`.
- `Composer.swift`: `MealComposerModel`, `MealStart`, `MealScanView.steps` (PMealComposer.swift:340).
- `MealDetailPage` / `RecipeDetail`: all state and actions of the P pages live in these old structs (`extension` adds `porcelain`).
- `RecipeReviewBody.swift`: `reviewFoodForm` modifier. `MealMomentDetail.swift`: `MealUndo`.
- `EtelFaces/EtelArt/EtelLook/GlucoseViews/ScoreBlocks/ScoreDimensionDetail/ServingConfirm/BarcodeScanner/EtelKamra/EtelReceptek`:
  keep the small helpers named in the table.
- The static list's "~11,500 Etel lines still reachable" mostly reflects EtelRoom counted as a root, shared plumbing, and name
  matches; only about 6,300 lines of the 17,725 (B + C) must survive.

#### Tests in ios/BoopTests/ to delete or rewrite
| File | Why |
|---|---|
| EtelRoomReloadTests | constructs `EtelRoom` (E) |
| EtelHetTests | `HetDay/HetWeek/hetWeek/hetBarStyle...` (E); keep `etelWeekMonday`, store-load tests |
| EtelMaTests | `maRowShowsKcal`, window / ring / verdict helpers (E) |
| EtelSettingsTests | `SensitivityEditor`, `skipWindow`, kimelo words (E) |
| EtelLookTests | `etelMacroShares`, `etelNovaTone` (A) |
| ScoreBlocksTests | `ScoreDimensionDetail` (A), `dimensionExplanation` (E) |
| EtelDrinkRowsTests | `etelDrinks/etelDrinkKcal/etelWindowItems/etelStats` (E) |
| EtelMenuTests | `etelMenuTag` (E) |
| EtelReceptekTests | `etelSlotTone` (E) |
| RecipeImportReviewTests, RecipeReviewTests, CookedCaptureViewTests | partly: `recipeRowFacts`, `recipeTopPicks`, `recipeSlotMix`, `recipeAllergenLine`, `reviewSummaryPills`, `reviewAllergenWarnings`, `toReviewCount` (dead or old-only; `recipeEntrances` stays) |
| KezdolapRingTests | `etelDayPoints` (E; Kezdolap is another area) |
DEBUG review hooks inside EtelRoom (`het-day` etc.) die with it.

---

## Part 4 — find-4-edzes

### Zárás check 4: Edzés + Sport (read-only, HEAD 853d0ffb42)

All paths relative to ios/Boop/ unless said otherwise. Static reading only; nothing was built or run.

#### Job 1: what the old screens gained after their rebuild
**No real gap found.**

Checked with `git log --since=<merge date>` on EdzesFul/, Edzes/, Sport/ (commit list + `--stat` for every hit):

| Commit | Verdict |
|---|---|
| 9c2cb8f640 (12-24, waiting tiles) | Only real post-rebuild data change (training-load dials, "N of 3 weeks"): EdzesFulBuilder/Model gained `learnedWeeks`; the same commit changed Porcelan/Edzes/PEdzesParts.swift. Parity OK |
| aa15b84418 (12-23) | row 17b itself; NapiMozgasPage + EdzesFulCustomLayer door split, no old-face behaviour change |
| a0f04eee44, 8d32d88a1f, 67cbb86126, 919e599cf7, 1a4f39e58e, c336b3766c | row 17 itself (doors, Porcelán faces and their fixes) |
| 8d7d3fee8f | row 18 itself |
| 22f39ffdaa, f17c9fd1bb, d67bc9f307 | row 19 itself |
| a2c78180fd, 7555ea7e82 | row 20 itself |
| b4be5fcd25 | row 20 layout-loop fix in the door (`navigationDestination(item:)`), applies to both faces |
| 63ee6eaca5 | same-day A5 follow-up (calendar); EdzesRoom picks PCCalendarSheet / VKCalendarSheet per look |
| 978cea22af | row 23 itself (made `sportTodayYMD` non-private) |
| 1d3133f50c, 90414e725d, d548ed31e0, d3c48703c3, bba05f3ca7 | A5 / Porcelán merge / row 23 first cut |
| 8427038fc5 (yoga, 12-18) | before Sport's rebuild; Porcelán picker iterates `SportKind.chips` (PSportSheets.swift:265) |

No change to Edzes/WorkoutPlayer.swift after row 18 other than row 17's sheet routing.

#### Job 2: old-look things still shown with the switch ON

### 2.1 REAL LEAK: the whole old Edzés page (Napkelte, four tabs) opens from a Ma habit
- Porcelan/Ma/PMaPage.swift:277 (Szokások card) and :92 (Szokások page) pass `onOpenLog: { onRoom($0.room) }`.
- Porcelan/Ma/PMaLegacyCards.swift:426: the "Rögzítem" plus button of a derived "next" habit. Target `.workout` = metric `training_done_today` (Szokasok/SzokasokKit.swift:11, :22 -> `RoomEntry(.mozgas)`).
- Porcelan/PorcelanShell.swift:276-278 `openRoom` calls `open(.room(e, over: nil))` directly, skipping `shellPlace`, which would have turned `.mozgas` into the Edzés tab (Shell/HiddenAreas.swift:78).
- PorcelanShell.swift:269 pushes `NapView(initialRoom: .mozgas)` WITHOUT `\.edzesVilagos`, so EdzesRoom.swift:154-175 takes the `else` branch: `NKAreaPage`.
- Runtime: reachable when the owner has a habit measured by a done training and it is the "next" one. Whether such a habit exists: unverified (data). Not run in the simulator: unverified live, the code path is unambiguous.
- Through it the old-only pages come back: BlockLoadPage + MuscleWeeksPage ("Izmok ezen a héten", EdzesRoom.swift:1437 -> :214), old Ma/Mezociklus/Gyakorlatok/Előzmények tabs, ExerciseCard etc.
- The 4 tabs hide Előzmények/Gyakorlatok content that exists only there (not compared, out of scope; dropped/kept per A5 plan: unverified).
- Fix direction: route `openRoom` through `shellPlace` (or set `edzesVilagos` in `roomPage`). This is a bug today, independent of the Zárás.

`BlockLoadPage` claim in terkep.md row 20 is otherwise confirmed: only door is the old page's `musclesCard` (plus DEBUG EdzesTerv/PlanPreview.swift:114).

### 2.2 Restart / close mezociklus sheets have no Porcelán face (hidden today)
- Edzes/Mezociklus/MezoRestartSheet.swift, MezoCloseSheet.swift draw VKSheetFrame, no switch.
- Referenced from the new look: Porcelan/Mezociklusok/PMcHome.swift:217,219 and PMcDetail (`pRestartClose`), both behind `!RutinFeature.enabled`. Also MezoKit.swift:195-205 and MezoHomePage.swift:~118-130 present them with `.vkSheetStyle`.
- NOT reachable while Rutin is on (row 20 plan line 15 says so on purpose). But the code compiles them, so the Zárás must either delete that branch (and `!RutinFeature.enabled` paths) or rebuild two sheets.
- Same Rutin-off-only group: UjBlokk wizard / EvesTervPage from the library and `KovetkezikCard` (EdzesTerv = other agent's area).

### 2.3 Old waiting screen when the Sport page (or other pushed room) has no brief
- Nap/NapView.swift:143: only `initialRoom == .mozgas` gets PEdzesWaiting; `.sport` (opened from the Edzés sport card, EdzesRoom.swift:732, Ma wall, Kezdőlap) falls to the old Világos page (not connected / syncing / learning / offline / loading / failed). Row 23's PSportPage appears only in `.mai`. Edge state (normally the brief is cached).

### 2.4 Old-kit pieces inside new screens (not whole screens)
- Edzés wait screen: `ConnectCard` (VKTagRow, no switch) and `VKNote` (Nap/NapView.swift:147-150).
- Toasts are old components: `.nkToast` on the Porcelán Edzés tab and its pushed pages (EdzesRoom.swift:175, :528); `.vkToast` on WorkoutPlayer, MezoHomePage, PSportPage.swift:68, PEgyediPage.swift:18.
- SportLogSheet opened from the Edzés page (EdzesRoom.swift:554) and the old-shell path wears `.vkSheetStyle`; in Porcelán the sheet paints its own ground (PCSheetPage), so only the presentation chrome is the old one (minor, not seen on device: unverified).

### 2.5 Checked and OK (door picks the P face)
Briefing, "Miért ez?", player and all its sheets (note, edit, menu, pick, swap, records, technique, gym), gym -> "Pihenő vége", finder + exercise page, ceremony + note + day result, "Másik nap", Aznapi mozgás + block page + calendar, Egyedi edzés (+ builder = row 21 door), mezociklus home/detail/report/stat/library, weekly review, Sport page + 4 tabs + log/skip/slot/event/why sheets, calendar.
`WorkoutAsPlannedSheet` (old look, no switch): no live route in either look (only DEBUG `-previewOpen megvolt`, Shell/ShellView.swift:232/347, and the dead NapokTab path); door to be designed in mezo-r36n9.509.

#### Job 3: classification (71 files, 17,744 lines)

| Class | Files | Lines (whole files) |
|---|---|---|
| A old-only | 11 | 2,033 |
| B container / door | 27 | 9,111 |
| C mixed: old views + shared pieces to move out | 17 | 3,888 |
| C pure shared logic (stays) | 13 | 2,399 |
| D old look, no P face (Rutin-off only) | 2 | 110 |
| E dead in both looks | 1 | 203 |

Per folder: Edzes 55 / 13,850; EdzesFul 7 / 1,545; Sport 9 / 2,349.
The static "~10,900 reachable" figure is mostly doors (B, whole-file counted) and shared logic; the only old screens actually shown are those in job 2.
Line counts are per whole file; the deletable share inside B and C-mixed was not measured.

### Per file
| File | Lines | Class | Delete / move out |
|---|---|---|---|
| Edzes/ClosingNoteSheet | 60 | B | classicFace |
| Edzes/EdzesArt | 57 | A | (users are classic code only; EdzesCardHead, edzesIcon, vkSpecial) verify by compile |
| Edzes/EdzesBlokk | 340 | C mixed | move `String.capitalizedFirst` (used by many areas) and `MuscleBand: Hashable`; rest (BlockLoadPage, MuscleWeeks*) deletes; PlanPreview.swift:114 references BlockLoadPage |
| Edzes/EdzesMuscleBars | 67 | C mixed | keep `muscleRows` (PZarasPage); view deletes |
| Edzes/EdzesRoom | 1682 | B | NKAreaPage branch, tabs/content/ma/blokk/gyakorlatok/elozmenyek, maHero/boopFront/maFront, menu, musclesCard, weekCarousel, kovetkezik, ExerciseCard, DayCard, VK calendar branch, EdzesPage.blockLoad. KEEP (used by the new face via fulTodayCard): maKind, MaHeroKind, MaHeroPrimary, maTimeLine, maNextSessionLine, doneTitle, sportDayLine, canPickOtherDay, muscleName, nkKg, YearPlanCover, NewBlockCover |
| Edzes/EdzesStore | 748 | C pure | stays; edzesBodyHeat/Summary/Timeline become dead |
| Edzes/EdzesWeeksArc | 70 | A | |
| Edzes/GymSettings | 190 | B | classicFace, switches, failureRow, loadFailedRow, retryRow; GymEditor stays |
| Edzes/KovetkezikCard | 190 | C mixed | ujBlokkYearSentence / ujBlokkStartText used by UjBlokk, kovetkezikToday by EvesTervPreview (EdzesTerv); card is Rutin-off only |
| Edzes/OtherDaySheet | 59 | B | classicFace, row |
| Edzes/PlayerTechnique | 318 | C mixed | keep techniqueMark, TechniqueLines, PartialsWheel (+ PartialsWheelTests) |
| Edzes/RecordsSheet | 392 | B | VKSheetFrame branch, content, hero…rowLayout; keep RecordsSheetModel, RecordsDemo |
| Edzes/RestEndSheet | 90 | B | classicFace, card |
| Edzes/RestEndSignal | 110 | C pure | |
| Edzes/SwapSheet | 353 | B | classic top block (chips, noteLine…); ExercisePickCard + exerciseRoleLine are used by the OLD BlockBuilderPage only (goes with EdzesTerv) |
| Edzes/VKWorkoutParts | 584 | C mixed | keep `VKSetMark` (PKozbenParts); rest deletes |
| Edzes/WorkoutActivityController | 218 | C pure | live display (kept, #320) |
| Edzes/WorkoutAsPlanned | 203 | E | unreachable today; KEEP for mezo-r36n9.509 (model + server path), sheet needs a P face |
| Edzes/WorkoutBriefing | 303 | B | classicFace, header…startButton, VK why sheet |
| Edzes/WorkoutCards | 88 | C mixed | keep `FrameProbe`/`.frameProbe` (used all over P screens and tests); card shape deletes |
| Edzes/WorkoutCeremony | 397 | B | VK branches, stepOne, starsElement, verdict; keep WorkoutRecord, WorkoutTotal, WorkoutCeremonyFacts, CeremonyPreview |
| Edzes/WorkoutCeremonyCards | 116 | C mixed | keep `ceremonyNumber`; record/number cards delete |
| Edzes/WorkoutCeremonyDetails | 210 | B | classicFace, backButton, recap, muscleCard, noteRow |
| Edzes/WorkoutCeremonyStage | 199 | C mixed | keep CeremonyPass (also MealMomentSheet), CeremonyArrival; CeremonyStage/View delete |
| Edzes/WorkoutClosing | 81 | C pure | |
| Edzes/WorkoutPlayer | 1268 | B | classicFace, allDone, header, lifting … debrief, sheet/noteSheet/editSheet/exerciseMenuSheet/pickSheet, menuRow; KEEP swapSheet, recordsSheet, techniqueSheet, pickSwap and the session logic |
| Kereso/ExerciseFinder | 508 | B | classicBody … noticeBar, `porcelain` flag; carousel/top parts |
| Kereso/FinderDetail | 289 | C mixed | keep `finderDay` |
| Kereso/FinderPreview | 135 | B (DEBUG) | classic branches :76, :120-123; FinderFixtures used by tests |
| Kereso/FinderRow | 164 | C mixed | keep `finderRole`; all views delete |
| Mezociklus/MezoCloseSheet | 49 | D | |
| Mezociklus/MezoRestartSheet | 61 | D | |
| Mezociklus/MezoCurrentCard | 235 | A | MezoHeroState (tests), MezoHero, MezoTiles; EdzesTerv/PlanPreview references them |
| Mezociklus/MezoDeleteConfirm | 55 | C pure | used by PMcHome/PMcDetail |
| Mezociklus/MezoDetailPage | 364 | B | classicFace, hero…menuSheet, `.vkPageBar` |
| Mezociklus/MezoHomePage | 634 | B | classicFace, hero…classicStartChoices; vkSheetStyle restart/close |
| Mezociklus/MezoHomeParts | 262 | C mixed | keep mezoLongDate, mezoShortDate, mezoDaysUntil, mezoReportLine and the date helpers; views delete |
| Mezociklus/MezoKit | 251 | B | MezoFlowModifier is live in the new look (openMezo); delete restart/close `.vkSheetStyle`; keep mezoHeat, mezoLine, mezoEditor, MezoFlowState/Cover/Sheet; MezoMiniCurve/Ring/Tag delete |
| Mezociklus/MezoLibrarySheet | 126 | B | two classicFace |
| Mezociklus/MezoPageHero | 49 | A | |
| Mezociklus/MezoReportPage | 254 | B | classicFace, hero…gain; keep MezoReportWeek, mezoReportWeeks, mezoVerdictLine |
| Mezociklus/MezoStatSheet | 117 | B | classicFace, records…block |
| Mezociklus/VKMezoParts | 92 | A | |
| NapiMozgas/NapiMozgasBlocks | 330 | C mixed | keep clockFormat, movementSpan |
| NapiMozgas/NapiMozgasFixtures | 75 | C pure (DEBUG) | PreviewTransport, previews, tests |
| NapiMozgas/NapiMozgasHeart | 158 | C mixed | keep statics zoneFloors, zoneNames, zoneOrdinal, chartLabel (PZarasHeart.swift:33-75) |
| NapiMozgas/NapiMozgasPage | 308 | B | classicFace…effect; MOVE statics showsLoadBar, weight and NapiMozgasSummaryCard.lines (PTobbiText, PZarasPage, PNapiMozgasPage) |
| NapiMozgas/NapiMozgasStore | 47 | C pure | |
| TechniqueVideo/TechniquePreview | 107 | B (DEBUG) | |
| TechniqueVideo/TechniqueRestLine | 61 | C mixed | keep TechniqueRestClock |
| TechniqueVideo/TechniqueSheet | 373 | B | classic parts (backButton … pill, stillsPart, notePart) |
| TechniqueVideo/TechniqueSheetState | 131 | C pure | |
| TechniqueVideo/TechniqueVideoCard | 40 | A | |
| TechniqueVideo/TechniqueWebPlayer | 145 | C pure | |
| TechniqueVideo/TechniqueWebPolicy | 37 | C pure | (static list wrongly says unreachable) |
| EdzesFul/EdzesFulBuilder | 310 | C pure | used by many P screens, TestPage, SportRoom |
| EdzesFul/EdzesFulFixtures | 128 | B (DEBUG) | EdzesFulView branches :108, :114 |
| EdzesFul/EdzesFulLayers | 120 | B | classicFace, EdzesFulToast; keep edzesVilagos key (or remove with VilagosShell), EdzesFulLayer |
| EdzesFul/EdzesFulModel | 147 | C pure | |
| EdzesFul/EdzesFulScenes | 195 | A | incl. `showsPoster` extension (only its test) |
| EdzesFul/EdzesFulView | 572 | A | EdzesFulHue only old users; `edzesTint` ext: verify |
| EdzesFul/EdzesFulWeekPlan | 73 | C mixed | keep EdzesFulCustomWorkout |
| Sport/Het/SportHet | 249 | C mixed | keep enum SportHetSheet |
| Sport/Het/SportHetSheets | 206 | B | classic (x2), timeRows etc. |
| Sport/Naplo/SportNaplo | 155 | A | |
| Sport/SportMa | 212 | A | |
| Sport/SportPreview | 295 | C pure (DEBUG) | |
| Sport/SportRoom | 400 | C mixed | keep SportRoomSheet, SportNaploSheet, sportTodayYMD |
| Sport/SportSheets | 261 | B | classic (x2), watchFigures, effortRow |
| Sport/Test/SportTest | 215 | B | SportTest view deletes; SportWhySheet door stays (classic SportWhyPage goes) |
| Sport/VKSportParts | 356 | A | after the classic sheet branches go |

### Old-kit pieces the P screens of this area still need (the kit deletion must keep or port them)
VKMuscleMark, VKScale statics (PKozbenParts.swift:152-283), vkTicksOn, vkSentence, vkToast, vkScheme (also inside pcSheetStyle), vkPage, vkSheetStyle (via `edzesSheetStyle`, PAloldalParts.swift:17), VKMotion (EdzesRoom actions), NKBodyMap/NKBodyHeat, NKFlowRow, NKRemoteThumb, NKRemoteBanner, NKSetStrip.Group, `Hue` (door signatures: `hue:`), nkToast.

### Tests in ios/BoopTests/
- Only class A / deletable pieces: EdzesArtTests (20 lines), EdzesFulScenesTests (showsPoster).
- Partly (rewrite): EdzesMezociklusTabTests (MezoHeroState, MuscleWeeksChart deletable; muscleRows, mezoVerdictLine, EdzesWeeksArc mixed), KovetkezikTests (card content, Rutin-off only), EdzesStoreTests (edzesBodyHeat/Summary/Timeline become dead).
- Survive (shared): EdzesMaTabTests, GymEditorTests, RecordsSheetTests, WorkoutCeremony*Tests, ClosingRecordRowsTests, EdzesAloldalakTests.
- Unverified: whether tests hosting B views (WorkoutCeremonyPageTests, WorkoutCeremonyDetailsTests, records/finder render tests) render the classic face.

---

## Part 5 — find-5-terv-rutin

### Zárás preparation: training plans, Rutin, habits (rows 20, 21, 22, 27, 28, 28b, 29, 29b)

Read-only, static (nothing built or run). Paths relative to `ios/Boop/` unless noted. State assumed: switch ON, `RutinFeature.enabled` ON.

#### Headline
1. Job 1: no real parity gap found.
2. Job 2: with Rutin ON the new look shows no old-look screen from these areas. With Rutin OFF it shows four (UjBlokk, Éves terv, restart sheet, close sheet).
3. UjBlokk (row 22) cannot be deleted on its own: the Éves terv is built from its parts, and the Rutin wizard (new and old) uses three of its symbols.
4. The hidden Évad page (most of `Evad/`) is not needed by Rutin, but it and the Éves terv draw with the old kits, so removing the kits forces a decision on them.

#### Job 1: old-screen changes after each rebuild

No gaps. `git log` since 2026-12-19 over the four folders, plus `Edzes/Mezociklus` and `EdzesRoom.swift` after merge d7eaea62cc (empty).

| commit | verdict |
|---|---|
| 0ce7a2b1fd rest/wake a habit | changed both looks (PLancSzerkesztoPage, PSzokasokPage) |
| 17762fce5b links/order | changed both looks |
| 022138dc62 wizard one-save/draft rules | both looks; shared `SzWizardRules`/`SzWizardSave` |
| 987e56a4ae mid-save close etc. | both looks; PSzokasVarazslo:284-288 calls `vow.run` + `vow.finish` |
| 901508b371 failed save above the button (old only) | P already shows it: PSzokasVarazslo.swift:73-74 (`problem: store.errorLine`) |
| 1df39dea76 ratio step | changed PRVEtel/PRVWizard in the same commit |
| 85a906e67f Dynamic Type cap inside old ratio ring | old layout fix only; P has its own ring and caps |
| aea4041952 wizard review fixes | P files + shared `RutinWizardFlow` |
| 816e51dc7c, 3868ef565e | door wiring / first cut |
| 5ff506607a, fe737855b3, cc7fda3277, a2c78180fd, 2da5a82937, ec73981aa9, a039b0b037, de56d0a0a4 | rebuild commits / wizard build |
| 8a32322953, d89c161a54, c2f41e1e48 | only preview fixtures on the old side |

Not verified: visual/behaviour equality at runtime.

Row 28 question: wizard steps 9-11 are new now. PRVHangsuly/PRVProgram are P; the builder step (PRVWizard.swift:97-111) opens `BlockBuilderPage`, which picks `PBlokkPage` (BlockBuilderPage.swift:70-72).

#### Row 22 Új blokk (`EdzesTerv/UjBlokk/`)

### Every opener
The only production construction of `UjBlokkFlow` is `Edzes/EdzesRoom.swift:226-244` (`page = .newBlock`), set only by `openNewBlock()` (EdzesRoom.swift:432-440). Its callers:

| caller | old look, Rutin ON | old, Rutin OFF | new look, Rutin ON | new, Rutin OFF |
|---|---|---|---|---|
| Mezociklusok library „Boop/Atlas javasol" (MezoLibrarySheet.swift:35 / PMcLibrary.swift:15, via MezoHomePage.swift:104 -> MezoKit.swift:220) | **OPENS** (gate is only `canCreate`) | opens | hidden (`PMcWords.newBlockDoors`, PMcWords.swift:78) | **OPENS** |
| Empty Mezociklusok home (MezoHomePage.swift:517 / PMcHome.swift:239) | Rutin door instead (MezoHomePage.swift:503-509) | opens | Rutin door instead (PMcHome.swift:235) | **OPENS** |
| Edzés „Következik" card (EdzesRoom.swift:478) | unreachable | unreachable | unreachable | unreachable |
| Classic Blokk tab hero `onNew` (EdzesRoom.swift:1397) | unreachable | unreachable | unreachable | unreachable |
| Block builder „no block" state (EdzesRoom.swift:219; BlockBuilderPage.swift:86-89, PBlokkPage.swift:45-47) | unreachable* | unreachable* | unreachable* | unreachable* |

Unreachable reasons: both shells set `edzesVilagos = true` (VilagosShell.swift:167, PorcelanShell.swift:234), so the classic area page tabs (blokk, menu) are not shown. *`page = .builder` is set only at EdzesRoom.swift:237 (after UjBlokk itself) and :1393 (classic tab); the other builder instances (MezoHomePage, MezoDetailPage, EdzesFulLayers, BoopChat, Rutin wizard) pass no `onNewBlock`. The deep link `evesterv` (EdzesRoom.swift:352) is only sent by the hidden Évad page (EvadTerv.swift:69).

Debug only: `-previewBlokk` / `-previewUjBlokk` (RootView.swift:93, EdzesTerv/PlanPreview.swift:212).

### What else uses code from the folder
- **Rutin wizard**: `UjBlokkAlapok.muscles`, `UjBlokkBlocked`, `UjBlokkDayBars.minutes` (PRVProgram.swift:19,47,53,59,308); old wizard also `UjBlokkTierRow`, `UjBlokkCandidateCard` (RutinSteps.swift:1783-1870).
- **Éves terv** (`EdzesTerv/EvesTerv/`): `UjBlokkLabel`, `UjBlokkBottomBar`, `UjBlokkChoice`, `UjBlokkWhyLine`, `UjBlokkNotice` (+ `UjBlokkPage`, `UjBlokkTintCard`, `UjBlokkPillButton` in VKUjBlokkParts.swift).
- **Block builder**: `PlanTierSwitch` (UjBlokkAlapok.swift:153) is used by the classic builder only. PBlokk uses nothing from the folder.
- `NewBlockModel` (BoopCore, 405 lines) STAYS: RutinWizardFlow.swift:54, PRVProgram, PBlokkMezo.swift:67.

### Size and tests
UjBlokkAlapok 201, UjBlokkFlow 284, UjBlokkJeloltek 193, UjBlokkNemFer 115 = **4 files, 793 lines** (+ VKUjBlokkParts 52). No app test references a UjBlokk view. `BoopTests/KovetkezikTests.swift:92-96` tests `ujBlokkYearSentence/ujBlokkStartText`, which live in `Edzes/KovetkezikCard.swift:110,119`. Kit tests NewBlockModelTests (366) and NewBlockPrefillTests (144) test the kept model.

**Verdict:** deletable together with the Éves terv, after (a) moving the three symbols PRVProgram needs, (b) removing `case .newBlock`, `openNewBlock`, `NewBlockCover`, the „javasol" rows (also in the two P files), and trimming PlanPreview. Behaviour lost: only with Rutin OFF, or in the old look via the library (which goes anyway).

#### Job 2: old-look screens with the switch ON

Rutin ON: **none** found. Routes followed: PMcHome/Detail/Library/Report/Review, PBlokkPage and its sheets (PBlokkExerciseSheet, DayEditAddSheet/SwapSheet -> ExerciseFinder has its own `porcelain` flag, TechniqueSheet is a door), PRutinPage -> PRutinPartPage / SzokasokDoor / RutinWizardCover -> PRVWizard (all pages P; PRVFillReview uses PRecipeReview), PSzokasokPage -> PSzokasHabitPage / PLancSzerkesztoPage / PAtlasJavasolSheet / SzokasVarazslo door.

Rutin OFF only:

| opened from | screen |
|---|---|
| PMcLibrary.swift:15, PMcHome.swift:239 | `UjBlokkFlow` |
| PMcLibrary.swift:46, PMcHome.swift:249 | `EvesTervPage` (EdzesRoom.swift:257-260) and its BlokkSheet / Letrehozas |
| PMcHome.swift:222 (`pRestartClose`) -> MezoHomePage.swift:~115-130 | `MezoRestartSheet`, `MezoCloseSheet` (Edzes/Mezociklus, no P face) |

Not an old screen but old-kit pieces inside P screens of this area (must survive kit removal): `NKFlowRow` (PBlokkNapok.swift:183, PBlokkMezo.swift:65), `NKRemoteThumb` (PBlokkIzmok.swift:254), `VKMuscleMark` (PBlokkParts.swift:111), `planHue` = old `Hue` (PBlokkExerciseSheet.swift:26).

Outside my area but noted: `BlockLoadPage` is reachable only from the old Edzés page (terkep row 20). Hidden (unreachable): EvadRoom, WeeklyReviewFlow (ShellView.swift:277).

#### Job 3: classification (wc -l)

Totals: EdzesTerv 7,837 · Rutin 4,078 · Szokasok 2,432 · Evad 3,476 = 17,823.

### EdzesTerv, Rutin, Szokasok (14,347)

**A, old-only, whole file (10 files, 1,591)**
EdzesTerv: DayPager 125, ExerciseSettingsSheet 235, MuscleCard 63, MuscleWhySheet 92, WeeksEditor 149, VKPlanParts 98 (only after PlanKit/DayEdit/EvesTerv old views are gone). Szokasok: BoopJavasolSheet 103, LancSzerkeszto 220, SzokasokMaCard 203, SzokasokRoom 303.

**B, container/door with a classic branch (4 files, 3,607)**
| file | keep | delete |
|---|---|---|
| EdzesTerv/BlockBuilderPage 1915 | struct init, WizardChrome/CustomChrome/Mode, door; `builderErrorText` :546, `coverageAllative` :905, `coverageSublative` :919 | `classicFace` :78 and its members, BuilderMusclesView..BuilderBlockView :563-1915 (except the two funcs), CoverageHintBox |
| EdzesTerv/WeekReviewDeck 616 | model state, `reviewWeekRange` :107, `PlanZoom` :535 (used by EdzesRoom, MezoCurrentCard) | both `classicFace`s, Review*Card :124-534, PlanHighlight :592 |
| Rutin/RutinHub 433 | RutinFeature, RutinLaunch, RutinHub, RutinWizardCover | RTWizard branch, RutinMaCard, RTMaPreview, RutinPage :197- (first move `RutinPage.pace` :368, used by PRutinParts.swift:47) |
| Szokasok/SzokasVarazslo 643 | the door + HabitDraft ext :633 | `classic` and helpers |

**C-keep, shared logic (11 files, 2,876)**
DayEditSheets 339 (keep DayEditUI, DayEditSheet, AddSheet, SwapSheet, exclusion helpers; delete MenuBackdrop, ValueSheet, Stepper), PlanKit 360 (keep PlanMark (used by the workout player), planErrorText, planReasonLine, planRaiseText, planWeekday*, PlanTone, planHue; delete PlanSky/Pill/Arc/StateView etc.), PlanEnvironment 36, PlanPreview 1008 (debug fixtures used by 3 test files; strip old-view roots), RutinModel 303, RutinFoodModel 300, RutinWizardFlow 131, SzWizardRules 188, SzokasReminders 109, SzokasokFeature 49, SzokasokPreview 53.

**C-extract, mostly old view files holding shared bits (10 files, 4,199)**: move, then delete.
| file | must move first |
|---|---|
| Rutin/RutinSteps 1884 | rtDays, rtDayNames, rtTime, rtDec, rtFlow, RutinStep.step (:9-15); RTModel extensions (:227, :857: blocked, netStatus, mealPlan, mealVerdict); RTMeal; RTFlow; **RTWrap (also used by PChatCards, PChatPlanCards)**; `RTJovahagy` type as namespace for lancaidLine |
| Rutin/RutinLancaid 122 | `RTJovahagy.lancaidLine` :114 (PRVJovahagy.swift:49) |
| Rutin/RutinMotion 731 | `rtNum` :88 (7 PRV files); RutinPreviewRoot (debug) |
| Rutin/RutinArany 174 | rtStyles, rtStyleName, RTModel ext (PRVEtel, PEtelTobbiText, DietSettings) |
| EdzesTerv/TechniquePicker 188 | `TechniquePick` :10 |
| EdzesTerv/BudgetLine 132 | `PlanBudget` |
| EdzesTerv/EvesTerv/EvesTervKit 407 | evesDate, evesBolBol, evesTolTol, evesNumArticle (PMcReport, PMcWords, PRecordsSheet, MezoKit, RecordsSheet, ...); more is used by Edzes/KovetkezikCard |
| Szokasok/SzokasHabitPage 201 | static `stages` :16 etc. (PSzokasHabitPage.swift:83-114) |
| Szokasok/SzokasWizardParts 198 | SzOption, SzChoices |
| Szokasok/SzokasokKit 162 | SzLogTarget, SzHabitView ext |

**D, old-look screens still openable in the new look (Rutin OFF only) (10 files, 2,074)**
UjBlokk 4 files 793, VKUjBlokkParts 52, EvesTervTerkep 298, EvesTervBlokkSheet 195, EvesTervLetrehozas 268, YearStrip 105, EvesTervPreview 363 (its debug fixtures).

**E, dead in both looks:** no whole file. Dead code in place: classic `blokk`/menu in EdzesRoom (not my folder), `RTModel.sportDay` candidate (static analysis, unverified).

### Evad/ (23 files, 3,476)
Rutin runs on `EvadStore`/`EvadClient`/`EvadSeason` in **BoopCore** (`ios/BoopKit/Sources/BoopCore/Evad/`), not on these views. No Rutin screen uses a view from `Boop/Evad/`.

- **C, used outside the hidden page (6 files, 1,008):** EvadShared 69 (`EvadLine` in EtelMenu/EtelList old code; `evadHue` in Nap/MaWall), EvadParts 237 (`EvadText` in EtelMenu/EtelList), EvadPreview 368 + EvadExperimentPreview 137 + EvadMenuPreview 146 (debug fixtures: RootView, RutinPreviewRoot, SulyPreview, PRVApproveTests and other tests), Review/WeeklyReviewReminder 51 (RootView.swift:180,487, ReminderHub, BedtimeReminder: cancels the reminder while hidden).
- **Hidden page only (17 files, 2,468):** all the rest, incl. Review/Flow, Illustration, Pages (presented from ShellView.swift:277, blocked by HiddenAreas). Not old-only-look in the Zárás sense: the owner's rule was to keep hidden code, so this needs a decision. Stays linked from KezdolapView/NapView (unreferenced/unreachable).

#### Tests touching deletable code
- A: none found.
- B: none reference a classic view (grep of Builder*, RutinPage, RutinMaCard, SzokasokRoom etc. is empty).
- D: `EvesTervKitTests.swift` (181; also tests kept Kit functions, only :123-126 uses `evesRows` from Letrehozas).
- Hidden Évad: `EvadRoomTests.swift` (75), `WeeklyReviewTests.swift` (112, partly reminder), `WaitPlacesTests` uses EvadPreviewModel.
- Stay but depend on moved symbols: PRVApproveTests, PRVWizardTests, RutinModelTests, SzWizardRulesTests, SzWizardLaunchSuggestionTests, BlokkepitoPorcelanTests.

#### Stale notes seen
- terkep.md row 14b: „kitöltő lapja a .67-ig a régi átnézőt" but PRVReceptek.swift:223-236 uses PRecipeReview.
- PRVWizard.swift:96 and PSzokasokParts.swift:5-6 comments still say rows 21 / 29b are pending.

---

## Part 6 — find-6-ritmus-belepes

### Zárás check 6 — daily rhythm (rows 9, 10) and getting in (row 30)
Read-only, static reading; nothing built or run. Paths are under ios/Boop/ unless said.

#### Job 1 — old screens' gains after the rebuild: NO GAP FOUND

Relevant commit (checked): 9c2cb8f640 (12-24) changed the learning card sentence in Ritmus/Checkin/CheckinInfoPager.swift:104; the new face has it too (Porcelan/Ritmus/PCheckinInfo.swift:72,77, on the shared waiting tile).

Judged irrelevant:
- 6c9598b78d, 7ebe5af444, 613787e59a, eb8f7dc288: rows 9/10 own rebuild and review.
- 6605f70595: "Boop" -> "Atlas" texts in Connect/BackfillStep, PermissionsStep. These views are shown as they are in the new look (job 2), so no twin to update.
- 7c60eebc5b, 901186fca2: row 30's own; additive HealthLink methods for the new first run.
- 8488c4a8a6, aa15b84418: RootView DEBUG preview routes only.
- c2f41e1e48, 9c47dfb495, cca0396576, d5c4f1435c, de73ffc1ba, d67bc9f307: Connect/PreviewTransport (DEBUG sample data) only.
- BoopApp.swift, ReviewSwitch.swift, App/: no commits since 12-19.

#### Job 2 — old-look screens and old-kit parts with the switch ON

| # | What | Opened from | Old-kit symbols | Reachable |
|---|---|---|---|---|
| 1 | **Offline screen** `OfflineView` (RootView.swift:501-520); no P version | RootView.swift:122 (`.offline`) | VKScreen, VKBoopDot, VKButton, VK.ink, VK.ink2; FlowFigure with a VKBoopDot fallback | Yes, any launch without server answer |
| 2 | **Splash** `Splash` (RootView.swift:491-499); no P version | RootView.swift:120 (`.loading`) | VK.ground, VKBoopDot, .vkScheme | Yes, every launch (the system launch screen is the generated blank one) |
| 3 | **Health + calendar connect, step 1** `PermissionsStep` | `.connectCover` -> ConnectFlow: Porcelan/Ma/PMaPage.swift:122 (set at :415, "not connected" tile); Test/TestPage.swift:71 (P button Porcelan/Test/PTestPage.swift:141 via TestPage.swift:124) | VKFlowFrame, VKTagRow, VKTag, VKNote, VKButton, VK.worse/alvas2/ink2 | Yes, whenever `link.connected` is false (e.g. skipped Health at first run) |
| 4 | **Health connect, step 2** `BackfillStep` | ConnectFlow.swift:22 | VKFlowFrame, VKCard, VKBoopDot, VKRing, VKRingSpec, VKButton, VK | Yes, after 3 |

"New look but old-kit parts":
- Edzés wait screen `PEdzesWaiting` (Porcelan/Edzes/PEdzesParts.swift:361): its extra slot gets `ConnectCard` (VKTagRow, VKTag) and a `VKNote` (Nap/NapView.swift:145-152); text goes through `vkSentence` (BoopKit Vilagos/VKRitmus.swift:35).
- Check-in / close cover fallback `coverFallback` (Shell/ShellView.swift:~383): NKGround, Hue, VK.fg. Edge only (no daily loop, during sign in/out).
- `.vkScheme()` (BoopKit Vilagos/VKAppearance.swift:41) is used by PAuthFlow, PIndulasFlow, PIndulasDoor and most P screens; `.vkAppearanceRoot()` by BoopApp. Appearance infrastructure in the old kit folder: move it, do not delete it.
- Kit types declared in BoopDesign/Napkelte/Ritmus.swift and used by the P check-in/close: `CheckInDetailAnswer` (:235), `CheckInSnapshotFigures` (:244), `VoiceRowPhase` (:381).
- ConnectCard also sits on NapView's classic wait page (NapView.swift:189) and card list (:127); whether those are reached from the new shell's sleep room belongs to the Nap area (unverified).

The spec asked for items 1-2: docs/superpowers/specs/2026-12-19-atlas-indulas-design.md:335 "Loading, failed, offline, splash | Same, in the neutral skin". Loading and failed were built (PIndulasDoor); **offline and splash were not**, although terkep.md row 30 lists "nincs net, nyitóképernyő" as done. I found no owner drop of them in the row's plan.

Checked, clean: PAuthFlow (welcome/register/sign-in) has no outward route; PIndulasFlow's only cover is RutinWizardCover, which picks PRVWizard with the switch on (Rutin/RutinHub.swift:90); PCheckin*/PEste* have no sheets or covers and no VK/NK symbols; PElsoLepesek has no sheets. The old `TDWizard` is not reached while RutinFeature is on (TestPage.swift:61-66, PTestadatokPage.swift:54-60). NapokTab/NaploDayDetail (hosts of ClosedDayCard) are not reached: the new shell always gives NapView an `initialRoom` (MaiView.swift:157) and `NapRoom(` is never constructed; ShellView.swift:228 is DEBUG preview only.

#### Job 3 — classification (37 files, 7,875 lines)

### A) OLD-ONLY: 7 files, 738 lines
| File | Lines | Note |
|---|---|---|
| Ritmus/Checkin/BoopMoodView.swift | 304 | first move `Sparkle` (:278), used by CheckinFigure. `heroTone`/`tint` are old-only |
| Ritmus/Checkin/CheckinQuestionScreen.swift | 195 | |
| Ritmus/ClosedDayCard.swift | 48 | also NapokTab.swift:171 (old Napló) must go |
| Ritmus/RefusedRow.swift | 25 | also used by Nap/MaRitmus.swift:123-125; goes only with that (Nap area; MaEnergyCard reachability unverified) |
| Onboarding/ProfileStep.swift | 82 | |
| Onboarding/WeightStep.swift | 36 | |
| Onboarding/RulerDial.swift | 48 | also used by `TDRuler` (Testadatok/TDShared.swift:441 -> TDWizard, TestadatokSheets); goes with those |

### B) CONTAINER / DOOR: 5 files, 1,309 lines
- Ritmus/CheckinView.swift (100): delete `question`, `motion`, `porcelain`/`newLook`, the CheckinDone branch. Keep init, flow, `.task`. `ChipFlow` (:61) is used by PCheckinQuestion.swift:188 and Nap/MaRitmus: move it.
- Ritmus/EsteView.swift (335): delete `questions`, `page`, `head`, `steps`, `goalStep`, `boopGoal`, `balanceStep`, `step`, `summary`, `hue`. **Keep** `mic()`, `typed()`, `tick()`, voice state, `.onDisappear` (recorder cleanup), `.task`s: PEsteFace relies on them.
- Auth/AuthFlow.swift (183): keep `AuthFlow` -> PAuthFlow; delete AuthCopy, AuthHead, SignInView, RegisterView, LoginExpiredNote, ServerErrorCard, `registering` (and the `-register` default).
- Onboarding/OnboardingFlow.swift (145): keep door -> PIndulasDoor; delete `steps`, `flow`, HelloGate, HelloStep, its state. `FlowFigure` (:113) is also used by OfflineView: replace OfflineView first.
- RootView.swift (546): stays; `Splash` and `OfflineView` are class D (need P versions); `newLook` read at :10/:110 and :506 branch go.

### C) SHARED LOGIC / stays
Mixed, old view file whose parts must move before the view goes (4 files, 679):
- Ritmus/CheckinDone.swift (232): statics `monday, dots, itemLabels, coreLabels, coreOrder, answers, optionLabels, figures, slotName` (:136-232). Users: PCheckinDone, PNaploPage.swift:213-215, CheckinSummaryModel.swift:73, Nap/MaRitmus, Nap/AreaRoom.swift:357, NaploPage/NapokTab.
- Ritmus/Checkin/CheckinChartPager.swift (167): `CheckinChartDot` (:6) used by PCheckinCharts.swift:11.
- Ritmus/Checkin/CheckinInfoPager.swift (148): `lightenWhy` + `reasonWords` (:108-148) used by PCheckinInfo.swift:88.
- Ritmus/Checkin/CheckinPalette.swift (132): `CheckinDial.anchorsHint/spokenValue/tapValue` (:118-132; PCheckinAnswer.swift:74-75) and `CheckinPalette.look().figure` (PCheckinQuestion.swift:62). `CheckinLook.hue` returns VKHue: drop it. `CheckinMeshGround`, the dial view: old-only.

Plain shared, no move needed (17 files, 4,934):
- Ritmus: CheckinFigure 493 (drawn figure fallback used by P), CheckinNoteModel 80, CheckinSummaryModel 140, CheckinFlow 333, EsteFlow 392, RitmusEnvironment 861 (incl. MicCopy), RitmusPreview 119, RitmusReminders 180, RitmusRouter 97
- Auth/AuthForm 35
- Connect/HealthLink 106 (also `summaryLine`, `countsChip`, `syncErrorText`), Connect/PreviewTransport 1818 (whole file `#if DEBUG` sample data, not a screen)
- BoopApp 82, ReviewSwitch 13 (P pages use it), App/ 185 (3 files)
(Count: 4 mixed + 17 plain = 21 files, 5,613 lines.)

### D) OLD-LOOK SCREEN STILL SHOWN: 4 files, 215 lines (+ Splash, OfflineView inside RootView)
Connect/BackfillStep 84, PermissionsStep 47 (+ `calendarTags` returns [VKTag]), ConnectFlow 27, ConnectCard 57 (the `connectCover` extension :50-57 is used by P pages and must survive).
So the static "Connect stays reachable" is two things: 1,924 lines of plumbing/sample data and 215 lines of real old-look UI.

### E) Dead in both looks: none found.

#### Tests (ios/BoopTests/)
- Class A / deleted symbols: AuthFormTests.swift:41-48 (`AuthCopyTests` only; the AuthForm tests stay).
- Reference shared parts that must move (rewrite imports/names only if renamed): CheckinDialTests (CheckinDial statics), CheckinDoneModelTests:87 (CheckinInfoPager.lightenWhy), CheckinFlowTests:341-354 (CheckinDone statics), PCheckinTests (CheckinDone), ConnectCopyTests (HealthLink, stays).
- No test references BoopMoodView, CheckinQuestionScreen, ClosedDayCard, RefusedRow, ProfileStep, WeightStep, RulerDial, SignInView, RegisterView (grep of BoopTests and BoopUITests).

---

## Part 7 — find-7-bejaratok

### find-7: entries, shells, hidden areas, widgets (read-only static sweep, nothing built or run)

Paths are relative to <worktree>/ios/ = ios/
P = new look, OLD = Világos/Napkelte. "Switch" = PorcelanLook.on / PCLook.on (same stored value). Doors use BOTH names: grep both.

#### HEADLINE: old looks still reachable with the switch ON (RutinFeature ON, HiddenAreas as coded)
1. HIGH. Ma tab habit "Rögzítem" for a workout opens the OLD Napkelte Edzés page.
   SzokasokKit.swift:19-26 (.workout -> RoomEntry(.mozgas)); PMaPage.swift:92,277; PMaLegacyCards.swift:426 -> PorcelanShell.openRoom :276-278 -> roomPage :262-273 -> NapView -> EdzesRoom.swift:150-171 `if vilagos {new} else {NKAreaPage}`. `edzesVilagos` (declared EdzesFul/EdzesFulLayers.swift:9-16) is set only by the Edzés TAB (PorcelanShell.swift:231-235). The tab route (notification, chat "edzes") is fine.
2. HIGH. Pushed Alvás and Sport rooms show the OLD Világos wait page while the brief loads / offline / error, and also with Health not connected even when a brief exists.
   NapView.swift:143 gives PEdzesWaiting only for initialRoom == .mozgas; :140-215 otherwise VKRing/VKHeroPanel; :289-299 (`.empty(.notConnected)`).
3. Minor, old-kit chrome around P content: NapView/MaiView `.nkToast`; ShellView sport-log sheet style `.vkSheetStyle` (:129,:224; content itself is P, door SportSheets.swift:59, the comment at :131-132 is stale); meal composer `presentationBackground` EtelGround/nkRoomLook (ShellView.swift:213, visual effect unverified); coverFallback NKGround (ShellView.swift:391-401, only without a ritmus store).

#### X1. Entry table
| Entry | Destination | With switch ON | Reachable |
|---|---|---|---|
| Tab Ma (PorcelanShell.swift:207-229) | PMaPage (onRoom: openRoom) | P | yes |
| Tab Étel | KajaRoot | P inside | yes |
| Tab Napló | PNaploPage | P | yes |
| Tab Edzés (:231-235) | NapView(.mozgas)+edzesVilagos -> PEdzesView | P (wait: PEdzesWaiting) | yes |
| Tab Test | TestTab -> PTestPage | P | yes |
| push .room (:262-273) fuel | KajaRoot | P | yes |
| push .room suly | PTestWeightPage | P | yes |
| push .room alvas | NapView -> AlvasRoom -> PAlvasPage (door AlvasRoom.swift:25) | P; wait states OLD (#2) | yes |
| push .room sport | NapView -> PSportPage (NapView.swift:84) | P; wait states OLD (#2) | yes |
| push .room mozgas | NapView -> EdzesRoom | OLD (#1) | yes |
| push .room forma/pulzus | NapView -> AreaRoom (NapView.swift:92) | OLD | hidden (openRoom :276 does not check HiddenAreas; callers do) |
| push .room penz/level/evad | PenzRoom/LevelRoom/EvadRoom (NapView.swift:72-81) | OLD | hidden |
| push .aHeted / .score | PAHetedPage / PScoreDetailPage | P | yes |
| push .testadatok(.page) | PTestadatokRoot | P | yes |
| push .testadatok(.het) (PMaPage:285, PAHetedPage, onHeti) | TestadatokRoot -> HetiTanulasPage (door :18) | P content in an old container (VK.ground, old store-less error page) | yes |
| push .testadatok(.wizard) | old TestadatokPage under RutinWizardCover (TestadatokPage.swift:25-75) | OLD under | DEBUG only (-previewTestadatok wizard) |
| push .chat | BoopTabView with P chat door | P; openers: PChatAttachSheet, PChatSettingsSheet -> TudasScreen (door :87), CreditUnlockDoor (KreditDoors.swift:30), RutinWizardCover, BlockBuilderPage (door) | yes |
| openScreen (:281-305) names: edzes_indit:<id>, edzes, sajat_edzes | Edzés tab (+start/own workout) | P | yes |
| ... ma, naplo, test | tabs | P | yes |
| ... etel | Étel tab | P | yes |
| ... lista, menu | push .room fuel sub (doors EtelList.swift:283, EtelMenu.swift:258) | P | yes |
| ... alvas | push .room alvas | P (wait OLD) | yes |
| ... suly | PTestWeightPage | P | yes |
| ... testadatok, a_heted | PTestadatokRoot, PAHetedPage | P | yes |
| ... any other | ignored | - | - |
Server's name list matches: backend .../chataction/service/OpenScreenActionHandler.java:18-20, tools/ProposeTools.java:454-455 (lista/menu come from the bell, not the chat).

### NapView by hue (NapView.swift:60-92)
fuel EtelRoom (classic; not reached from the new shell, fuel goes to KajaRoot) | mozgas EdzesRoom (#1) | penz/level/evad old, hidden | suly SulyRoom (PCLook door SulyRoom.swift:36; new shell uses PTestWeightPage instead) | sport P door | alvas P door | forma, pulzus AreaRoom OLD, hidden.
NapSheets (NapView.swift:233-264): DetailSheetView sleep -> SleepSheet (door -> PAlvasNightSheet); pulse -> PulseSheet (OLD), day -> DaySheet (OLD). PAlvasPage sends only .sleep (:90-103), so pulse/day are not reachable in P. PAlvasPage.swift:150-160 pulse row is inert while energia is hidden (no chevron, so not a dead button). ProposalWhySheet / AtrendezesPage: only from old pages.

### RitmusRouter routes (Ritmus/RitmusRouter.swift; taps: BedtimeReminder.swift:196-212; widget link BoopApp.swift:53)
| Route | Destination | Look |
|---|---|---|
| csengo:menu / csengo:suly (BoopCore/Csengo/CsengoRings.swift:19-23) | fuel menu / PTestWeightPage | P |
| meal reminder job | Étel tab | P |
| boop://checkin, boop://este covers | CheckinView/EsteView (doors -> P) | P |
| boop://workout (Live Activity widgetURL, notification) | Edzés tab | P |
| szokasok chain | Ma tab -> SzokasokDoor.room (P, PSzokasokParts.swift:13) | P |
| weekly review | evad | hidden (no-op/signed out) |
| reminder routes | emlékeztetők | hidden |
Day widgets carry no link (tap just opens the app).

### Bell
P shell: PCsengoSheet (PorcelanShell.swift:148-156). Old CsengoSheet only in VilagosShell (A). Card screens (CsengoModel): menu->"menu", heted->"a_heted", este->"naplo", meres->"suly", lista->"lista", all via openScreen: all P. CsengoBell (VKBellButton) sits on old heads only. Keretem -> KeretemSheet (door -> PKeretemPage, KreditDoors.swift:13).

### "+" panel (ShellView.swift:165-180: P ? PCapturePanel : CapturePanel)
meal photo/text/barcode/recipe/pantry/drink -> MealComposerSheet (door Composer.swift:654) P; water/supplements/weight/sleep/journal -> pQuickSheet (ShellView.swift:131-141) P; sport -> SportLogSheet (door) P with old sheet style; movement area -> Edzés tab P; check-in cover P. penzExpense and reminder are hidden. CaptureSheet.swift static foodChips/doors/icon/allDoors are shared with PCapturePanel.

### ShellView sheets/covers
| Sheet | Look | Note |
|---|---|---|
| panel, meal, quick | P (see above) | |
| mealMoment | P (door MealMoment.swift:191) | |
| account | PAccountSheet (P) -> TudasScreen (P), PIndulasReplay (P) | |
| checkin / este covers | P | |
| review cover WeeklyReviewFlow | OLD | evad hidden |
| PenzCaptureSheet | OLD | penz hidden |
| EmlekeztetokPage, ReminderEditSheet (:267-272) | OLD | hidden |
| NaploDayDetail (:228), WorkoutAsPlannedSheet (:234) | OLD (no door found) | DEBUG previewNaploDay / previewMegvolt only |

### Under PEdzesView (mozgas tab): pages without a door
BlockLoadPage (EdzesBlokk.swift:27; opened only from the old face, EdzesRoom.swift:1437), UjBlokkFlow (EdzesTerv/UjBlokk/UjBlokkFlow.swift), EvesTervPage (EdzesTerv/EvesTerv/EvesTervTerkep.swift:11). With RutinFeature ON their openers go to the Rutin wizard or are gated (EdzesRoom.swift:476-492; PMcHome.swift:225-253; PMcLibrary.swift:9; PMcWords.swift:78). UjBlokk also from the builder empty state (BlockBuilderPage.swift:86, PBlokkPage.swift:47): a builder reached via MezoKit is unverified. EvesTerv via roomEntry "evesterv" only from Évad (hidden).

### DEBUG hooks that open old pages (test plumbing to remove with them)
- RootView.swift:54-100: previewKit (KitGallery, pure old kit), previewEvesTerv (EvesTervPreviewRoot, old), previewKapacitas (old), previewBlokk/UjBlokk (PlanPreviewRoot), previewMezo (MezoPreviewRoot), previewKereso, previewTudas, previewRutin, previewWait, previewTobbi, previewNapiMozgas (last five have P versions); plus preview stubs PenzPreview, LevelPreview, KapacitasPreview, EvadPreviewFixtures.
- ShellView.swift:334-362: previewOpen (incl. penzCapture, megvolt, naploDay, review, reminderNew), previewMealMoment/Detent/Scroll/Catchup, ReminderPreviewSeed (-reminders).
- VilagosShell.swift:247-270 (-vtab, -previewScore, -previewLayer, -previewOwnWorkout, -previewTestadatok). PorcelanShell.swift:375-413 (-ptab, -vtab, -previewRoom, -previewTestadatok, -previewKeretem, -pcDemo ...).
- NapView (-preview shell, -previewEmpty/-previewSheet/-previewWhy); MaiView (-previewOrb/-previewDrill); KezdolapView (-previewHome); -edzesFul fixture (EdzesFulFixtureTab picks PEdzesView or old EdzesFulView); EvesTervPreview/PlanPreview/WorkoutCeremony/SportPreview arguments documented as needing "-previewHome ..." (KezdolapView is unreferenced, so those notes are suspect: unverified).
- BoopApp: -appearance, -previewColdTap/-previewWarmTap/-previewNotify/-previewTechnique. ReviewSwitch.swift holds only holdLoading.

#### X2. Shells, Nap, Kezdolap
Legend: A old-only; B container/door; C shared; D old screen still shown; E dead in both; H hidden-area page. Line counts by wc.

### Shell (8 files, 1146 lines)
| File | Lines | Class | Note |
|---|---|---|---|
| ShellView.swift | 416 | B | hosts both shells; cut branches :170-176, :224, :238-243, classic quickSheet. Keep sheets/covers, greeting(), mealDone, accountDetents, hungarianNow/Kg, setRoomOpen |
| VilagosShell.swift | 346 | A | MOVE FIRST: enum ShellPage (:278-284), used by PorcelanShell, PMaPage, PTestPage, MaPage, MaNapCarousel, TestScenes |
| BoopDestination.swift | 53 | C | RoomEntry, BoopDestination, openDestination, roomEntry |
| HiddenAreas.swift | 83 | C | also shellPlace/ShellPlace |
| AppearanceCard.swift | 158 | A+C | AppearanceMiniPage (+HalfMask) used by PAccountSheet.swift:48; card itself A |
| AccountSheet.swift | 34 | A | MOVE: openAccount environment key (:6-12), used by P screens |
| EnAccountSection.swift | 31 | A | |
| UjKinezetCard.swift | 25 | A | also cut the "Új kinézet" row in PAccountSheet.swift:51-58 and `if newLook` :36 |
Totals: B 416 | C 136 | mixed 158 | A 436.
PorcelanShell also depends on old-kit declarations: VKTab (BoopDesign/Vilagos/VKChrome.swift:4; PorcelanShell.swift:46-55; ShellPlace), vkZoomPage/vkPage/vkZoomScope/vkZoomSource. These must move out of Vilagos.

### Nap (24 files, 5615 lines)
| File | Lines | Class | Keep / move |
|---|---|---|---|
| NapView.swift | 358 | B | MorningTriggers, napEmptyState, napCopy/NapCopy, sheet host; cut wait page (#2) |
| MaiView.swift | 244 | B | maiCopy/MaiCopy, hue(for:), metricKey, clockLabel, morningProblemCopy, drill host; non-initialRoom branch is dead |
| AlvasRoom.swift | 273 | B | door; whole classic part deletable after NapView calls PAlvasPage |
| DetailSheet.swift | 173 | B+C | DetailSheet enum/View (.sleep), dayLine, weekSeries, weekLabels, deepDelta; SheetCard etc old |
| SleepSheet.swift | 159 | B+C | sleepLegend, axisTimes, shortDuration |
| BedtimeReminder.swift | 402 | C | ReminderCenter/Permission/Presenter, BedtimeTime/Text |
| MaiMode.swift | 135 | C | BoopClock (very widely used), reminderTarget, withReminder; ModeClock/KimeloBanner/maiSky old |
| WallNotifier.swift | 250 | C | WallRingTime (CsengoModel), signedOut (RootView:194). The reconcile/ring path is called only by MaWall (dead) |
| RoomSwipeBack.swift | 66 | C | many rooms incl. PSportPage |
| AreaData.swift | 66 | C | DrillText, drillDays, roomShowsHypnogram |
| MaiPath.swift | 312 | A, move MaiContext | rest old |
| MaiTiles.swift | 168 | A, move hoursMinutes | |
| MaRitmus.swift | 294 | A, move heroAction (MezoHomePage.swift, if it survives: unverified) | filledLabel used by NapokTab (itself old) |
| LensActionRow.swift | 66 | A, move soonToast (EdzesRoom, WorkoutPlayer) | |
| DayCapacity.swift | 211 | A, move kapacitasHue if Kapacitas kept | also drop RootView.swift:154 kapacitasClient env |
| DaySheet.swift | 347 | A | |
| MaPhases.swift | 552 | A | |
| MaWall.swift | 387 | A | |
| ObservationStack.swift | 192 | A | |
| ProposalDesk.swift | 147 | A | after NapView drops the desk |
| PulseSheet.swift | 84 | A (pulse hidden) | |
| SessionMove.swift | 130 | A | |
| NapRoom.swift | 81 | E, move NapTab | only via Kezdolap; MaiView still names NapRoomPage (compile) |
| AreaRoom.swift | 518 | H | forma/pulzus page; exports areaEyebrow/areaGlyph/areaName/areaPhoto used by EdzesRoom, PenzRoom, LevelRoom |
Totals: B/B+C 1207 (5) | C 919 (5) | A with a bit to move 1051 (5) | pure A 1839 (7) | E 81 (1) | H 518 (1) = 5615.

### Kezdolap (3 files, 739 lines): all E
KezdolapView 377 (unreferenced; ShellView comment :162), Area 133 (dayFullness/kezdolapLine used only by NapRoom), KitGallery 229 (DEBUG, RootView.swift:65-66). Delete together with NapRoom and MaiView's ring branch.

### Tests to delete or edit
BoopDestinationTests (KezdolapRoute, NapTab), KezdolapRingTests, NapRoomTests, NapScreenTests, NapCopyTests, MaiCopyTests, MaiModeTests, MaDrillTests, MaPhasesTests, MaRitmusTests, MaFoodRowsTests, OrbPathCardsTests, ProposalDeskTests, SheetsTests, BedtimeReminderTests, RitmusRemindersTests, WallNotifierTests, HiddenAreasTests, GreetingTests, EtelRoomReloadTests, EvadRoomTests. Also KeretPorcelanTests and IndulasReplayTests name AccountSheet/AppearanceCard or shell types. This list is name-based; which assertions touch only A types is unverified per file.

#### X3. Hidden areas
| Area | Files / lines | Old kit used | Delete folder -> must also change | Keep -> old kit to keep |
|---|---|---|---|---|
| penz | Penz/ 11 / 4387 | heavy NK (nkFont, NKHueText, NKMono, NKAreaRow, NKSheetFrame, NKPill, nkGlass, NKAreaPage) + VK colours | ShellView.swift:59 PenzStore env, :219 PenzCaptureSheet and state; penzSheetStyle (also used :234 by WorkoutAsPlannedSheet: rehome); NapView.swift:72; RootView.swift:225,233 PenzPreview/PenzStore/PenzTriggers; RitmusPreview.swift:23; RitmusEnvironment.swift:490 PenzOutboxSender (BoopCore); CaptureSheet penzExpense, CapturePick.penzExpense; AreaRoom .penz; Hue.penz; PenzRoomTests | Napkelte area-page kit + Vilagos colours/sheet |
| level | Level/ 8 / 1531 | NKAreaPage, NKBare, nkFont | NapView.swift:75; RootView.swift:234-235 (preview, LevelStore); MaWall.swift:39 LevelStore env; LevelRoomTests | Napkelte |
| kapacitas | Kapacitas/ 6 / 698 | NK (NKBare, NKAreaRow, NKAreaSubPage) | AtrendezesPage (NapView.swift:253, DaySheet.swift:190, EvadRoom.swift:132); WeeklyReviewFlow.swift:14,90,100; WeeklyReviewPages.swift:106-113; EvadHet.swift:137; RootView.swift:81,262 preview + KapacitasTriggers; RitmusPreview.swift:23; ProposalCardTests. KapacitasStore/Client (BoopCore) MUST STAY: PCheckinDone.swift:55 reads it | Napkelte + Nap/DayCapacity kapacitasHue |
| emlekeztetok | Emlekeztetok/ 14 / 1949 | VK + NK (nkFont, NKBare, NKNote, NKAreaSubPage, NKSheetFrame, NKPill) | FOLDER CANNOT BE DELETED: ReminderHub (RootView.swift:125,160,167,196,390,421; WorkoutActivityController), ReminderScheduler, AlarmScheduling (RestEndSheet/Signal), HeadlessContext (BackgroundSyncHost), InstallExpiry (RootView:347-350), ReminderActions (BoopLive/WidgetIntents.swift:23), WidgetSnapshotWriter (RootView:375-376), Debouncer/ReminderArmLine/StrengthMark/reminderArmState (Etel/SupplementGroups.swift:159-211; whether SupplementGroups survives: unverified), ReminderRoute (RitmusRouter.swift:37), shouldAskPermission (RootView:354). Deletable UI only: EmlekeztetokPage (ShellView:267), ReminderEditSheet (:272), MaReminders (MaPhases.swift:224), ReminderPreviewSeed (ShellView:339-341) | per-declaration check needed for ReminderRows.swift |
| evad (old page only) | Evad/ 19 + Review/ 4 | (other agent) | page = EvadRoom (NapView.swift:81); ShellView review cover -> WeeklyReviewFlow. KEEP EvadStore (bell, PSuly, PTestadatok) and WeeklyReviewReminder.signedOut (ReminderHub.swift:99, RootView). Hidden buttons are correctly gated: PSulySheets.swift:123, SulyTabs.swift:144, UjBlokkFlow.swift:36-37 | - |
| energia (pulzus), formaRoom | no folder: Nap/AreaRoom.swift (518), AreaData, ProposalDesk, PulseSheet | NKAreaPage, NKSheetFrame, NK blocks | NapView.swift:92 else-branch and :233-264 pulse sheet; HiddenAreas.area(of:) :22-31; area* helpers used by EdzesRoom/Penz/Level; PAlvasPage.swift:150-160 pulse row | Napkelte area-page kit |
Note: KajaPage.swift:167 asks isHidden(.menu); menu is not hidden. HiddenAreas itself stays (ReminderHub.swift:49, HeadlessContext.swift:102, WidgetSnapshotWriter.swift:13-18, CaptureSheet, RootView).

#### X4. Widgets and live display
- BoopLive/{WorkoutActivity,WidgetIntents}.swift: no BoopDesign import.
- BoopWidgets/{BoopWidgetsBundle,DayWidgets,WorkoutLiveActivity}.swift use from BoopDesign: Lagy.registerFonts(); Hue (rawValue init, .forma, .mozgas, .top, .sky, .orb as a colour array - the Orb view is NOT used, .glow); Font.nkMono, .nkNumber, .nkSerif. (Data from BoopShared: WidgetSnapshot, WidgetDay, WidgetSnapshotStore, WidgetThing.)
- Declarations: BoopKit/Sources/BoopDesign/Napkelte/Tokens.swift (Hue :71-160, Font ext :161-168); BoopDesign/Lagy.swift (Lagy, Color(hex:)); Resources/Outfit.ttf, Manrope.ttf.
- Dependencies: Tokens.swift also holds NK, NKSky, NKScaledFont/nkFont; Hue.glowText and NK.deepGround use Color.vk (Vilagos/VKAppearance.swift:103), NK.ground uses VK.ground (Vilagos/VKTokens.swift:8). So AS WRITTEN the set is Lagy.swift + Napkelte/Tokens.swift + Vilagos/VKAppearance.swift + Vilagos/VKTokens.swift + fonts (further dependencies of the two VK files not checked). Moving Hue + the three nk fonts into their own file leaves Lagy.swift + that file + fonts. nkFont is also used by VKMacro.
- Membership: Boop.xcodeproj/project.pbxproj:13, :76 (widget frameworks: BoopDesign + BoopShared), :153 (synchronized groups BoopWidgets, BoopLive), :156/:400 product dependency. Package.swift: one BoopDesign target with .process("Resources"), so the widget links the whole library; "minimal set" means what must keep compiling there. The Porcelan kit is irrelevant to widgets.

#### Limits
Static reading only (grep/sed + a name-reference script, scratchpad/ext7.py, ext7b.py); nothing compiled, so "unused" means no textual reference. Generic names (hue, signed, dayTitle, moveSession) were checked by hand or marked. Not checked: TDWizard fallback when the Rutin hub is nil (Test tab / Testadatok wizard would be old then).
