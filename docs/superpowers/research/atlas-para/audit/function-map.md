# Function map: old faces vs the Pára faces (branch `spike/atlas-para`)

Read-only audit by reading code (no build). Baseline `ebdd02570`. Paths are relative to `ios/`. Status: **KEPT** same action/data, **MOVED** same function, new place/shape, **CHANGED** behaviour/visibility differs (or wording only, marked "wording"), **MISSING** not reachable. Rows marked NEW exist only in the new face and are not counted.

Owner decisions applied as given: no page title / date line in the header, settings gear in every page header, Ma has no avatar button of its own.

## Summary (counts per page)

| Page | KEPT | MOVED | CHANGED | MISSING | NEW (not counted) |
|---|---|---|---|---|---|
| 1 Ma | 18 | 4 | 5 | 0 | 1 |
| 2 Étel | 13 | 3 | 5 | 0 | 2 |
| 3 Napló | 9 | 3 | 1 | 0 | 2 |
| 4 Edzés | 8 | 4 | 4 | 0 | 0 |
| 5 Test | 6 | 3 | 5 | 0 | 1 |
| 6 Score page | 8 | 0 | 2 | 0 | 0 |
| 7 "+" panel | 4 | 0 | 1 | 0 | 1 |
| 8 Shell | 7 | 5 | 4 | 0 | 2 |
| **Total** | **73** | **22** | **27** | **0** | **9** |

No MISSING item found: every old button, value and state is reachable in the new face (several only through a smaller target or a collapsed row, see CHANGED and the bug list).

Cross-cutting facts used in the tables:
- `PRTile` with `onOpen` is only tappable at its corner arrow (50 pt), not on the whole tile (`BoopKit/.../Para/PRSurface.swift:98-112`). The old cards (Mezociklus, Célok, Alvás/Súly/Testadatok scenes, Sport slide, door tiles) were whole-card buttons. Marked CHANGED where it applies.
- `PRRoundButton(size: 38)` is the header's calendar/gear/controls/back/info button: 38 x 38 pt hit area, below 44 pt (`PRSurface.swift:250-258`, used at `PRChrome.swift:244,245,305`, `ParaEdzesPage.swift:32`, `ParaScorePage.swift:31`).
- Unreachable-by-design: `KajaPage` (old Étel face) is only used by `KajaRoot(tabRoot: false)`; `ParaShell` always mounts it with `tabRoot: true` except the DEBUG `previewRoom` path (`ParaShell.swift:151`, `:249-251`). `VilagosShell`, `MaPage.classicFace`, `NaploPage.classicFace`, `EdzesFulView`, `TestPage`, `ScoreDetailPage`, `CapturePanel` are all unmounted now (`ShellView.swift:138`).

---

## 1. Ma  (old `Ma/MaPage.swift` classic face, `MaNapCarousel`, `MaCards.MaTimeline`  ->  `MaPage.paraFace/paraSection` + `Para/ParaMaBlocks.swift`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Calendar button (`VKCalendarButton`) opens `VKCalendarSheet` (hue terheles, latest today) -> `pick` | header `PRRoundButton("calendar")` `PRChrome.swift:244`, `onCalendar` `MaPage.swift:157`; sheet unchanged `MaPage.swift:98-104` | MOVED | 38 pt target, see cross-cutting |
| 2 | Date line `maHeadDate(...)` (header trait, a11y "Ma, dec. 7., hétfő") | none in header; spoken via week container `PRChrome.swift:218` and `ATLAS, Ma` `:226` | CHANGED | owner decision (no date line) |
| 3 | "Vissza a mai napra" capsule (only past day) -> `pick(nil)` | "Ma" capsule `PRChrome.swift:229-243`, `onToday: pick(nil)` `MaPage.swift:157`; a11y "Vissza a mára" | MOVED | wording differs |
| 4 | Avatar "Fiók" -> `openAccount()` | gear "Beállítások" `PRChrome.swift:245` via `prOpenSettings` `ParaShell.swift:89` | MOVED | owner decision; label wording "Fiók" -> "Beállítások" |
| 5 | Week strip | `PRPage` week + swipe `MaPage.swift:148-156` | NEW | picks past day via `pick`, future disabled |
| 6 | Three ring buttons -> `onScore(kind)`, zoom source, hint "Megnyitja a X részleteit", disabled on past day | `ParaMaScores` `ParaMaBlocks.swift:23-29` | KEPT | same hint, `.disabled(disabled)` kept |
| 7 | Ring data: percent, Terhelés band, caption, a11y text, "töltöm" skeleton while waiting | `ParaMaBlocks.swift:39-60`, label `:27` | KEPT | dial -> half-gauge; no-data shows "–" |
| 8 | Terhelés `over` marker (bright bar past 100 %) | gauge capped at 100 (`:41`), text shows raw `p` (`:47`); a11y still from `ring.accessibility` | CHANGED | visual cue for >100 % lost |
| 9 | Boop message scene: title (`maiCopy .forma` headline), text, "ma HH:mm", "Beszéljük meg" -> `onChat` | `ParaMaMessage` `ParaMaBlocks.swift:70-110`, `MaPage.swift:189-197` | KEPT | |
| 10 | "Boop"/"BOOP"/"Boop üzenete"/"Boop a tegnapodról"/"Booppal" strings | "Atlas", "ATLAS", "Atlas üzenete", "Atlas a tegnapodról", "Atlasszal" | CHANGED | wording only |
| 11 | "Boop a tegnapodról" row (today only) -> `NapErtekelesSheet`, ask -> chat | `ParaMaBlocks.swift:111-127`, `MaPage.swift:91-96,195` | KEPT | |
| 12 | A heted / Heti tanulás slot (`.tanulas`) incl. dismiss, zoom ids | `paraSection` default -> old `section(.tanulas)` `MaPage.swift:214-216,357-365` | KEPT | old VK skin inside the mist |
| 13 | Szokások card, room, wizard, chain-reminder route | same via `section(.szokasok)` `MaPage.swift:350-356`; route `:74-81` | KEPT | |
| 14 | Rutin card / scene, wizard cover, page | `section(.rutinCard/.rutinScene)` `MaPage.swift:334-343,366-367` | KEPT | |
| 15 | Szakértők row | `section(.szakertok)` `MaPage.swift:348-349` | KEPT | |
| 16 | Problem card "Nem frissült…" + "Újra" (today -> `morning.load`, past -> `pick(day)`) | `PRProblem` `MaPage.swift:183-188` | KEPT | |
| 17 | Empty card (notConnected / offline / syncFailed action) -> `connecting` / `link.syncNow()` | `paraEmpty` `MaPage.swift:220-237` | KEPT | |
| 18 | Loading skeleton "A nap betöltése folyamatban" | `ParaMaPlaceholder` `ParaMaBlocks.swift:412-420` ("Töltöm a napodat") | KEPT | a11y wording changed |
| 19 | Section title "A mai napod" (also shown on past days) | `MaPage.swift:200` "A mai napod" / "A napod" | CHANGED | wording, past day now correct |
| 20 | Carousel (swipe + dots) Kaja / Sport / Egészség | one grid: food full width, sport + health side by side (`ParaMaBlocks.swift:146-157`) | MOVED | all three visible at once |
| 21 | Kaja slide -> `onKaja` = `onRoom(RoomEntry(.fuel))`; kcal / target, 3 macro bars (g), "N pont" pill (today only), a11y | food tile `ParaMaBlocks.swift:161-192` | KEPT | button now lands on the **Étel tab** (`ParaShell.swift:201-205`) instead of pushing the room |
| 22 | Kaja zoom source `ShellPage.room(fuel)` | `ParaMaBlocks.swift:148` | CHANGED | no pushed page matches any more; zoom is a no-op |
| 23 | Sport slide -> `onTab(.edzes)`; title / "N gyakorlat · kb. M perc" / time, "Indítás" (today, not done), "Kész", steps bar, rest day text | sport tile `ParaMaBlocks.swift:232-281` | KEPT | "Ma pihenőnap" also on past days (as before); label SPORT -> "Mozgás" (wording) |
| 24 | Egészség slide -> `onTab(.test)`; dial `normal/checked`, headline, sub, gap messages, skeleton, today only | health tile `ParaMaBlocks.swift:285-318`, facts `MaPage.swift:202` | KEPT | the word "normál" under the dial dropped |
| 25 | Súly load 2 s after settle (`.task` on health slide) | `MaPage.swift:205-210` | KEPT | |
| 26 | Idővonal: rows (time, title, detail, planned dashed), meal kcal + protein chips, sleep score dial, empty text, row a11y | `ParaMaTimeline` `ParaMaBlocks.swift:331-409` | KEPT | 3D art -> SF symbols, chips -> text; no row actions before or after |
| 27 | Past-day fetch / `pastFailed` / pastBrief, calendar today = live day | `MaPage.swift:299-315` | KEPT | |
| 28 | Pull-to-refresh | none before, none now | KEPT | (no change) |

---

## 2. Étel  (old `KajaPage` + `KajaEmptyState`  ->  `Para/ParaEtelPage.swift`, mounted by `KajaRoot.page` `Kaja/KajaPage.swift:224-251`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Back chevron (`vkPageBar onBack: onClose`) | none: Étel is a bar tab | CHANGED | tab root, no back needed |
| 2 | Calendar button -> `VKCalendarSheet` (hue kaja) -> `select` | header `ParaEtelPage.swift:55`; sheet `KajaPage.swift:183-189` | MOVED | |
| 3 | Page head "Kaja" + "Ma · december 7., hétfő" | none | CHANGED | owner decision; wording Kaja -> Étel |
| 4 | Week strip with score rings, `onPick` -> `select` | `PRWeekStrip` `ParaEtelPage.swift:37-55` (rings kept, a11y "pontszám N" / zárva / nincs pontszám) | KEPT | + swipe, future days disabled, "Ma" pill (NEW) |
| 5 | Stale label "Nincs net — a legutóbb mentett állapot" | `:56-59` | KEPT | |
| 6 | Dial tap -> score page; states locked / nodata / normal, `dayWord`, caption variants (kcalToUnlock, "Kevés rögzítés…", "Még nem rögzítettél…") | `:83-123` (dial button + corner arrow, `onOpen(.score)`) | KEPT | a11y "Étel-pontszám" |
| 7 | Background job cards (`KajaJobCards`: edit / retry / discard / save / retryPhoto) | `:62`, `onCard` `KajaPage.swift:237` | KEPT | |
| 8 | Minőség + Vércukorhatás small cards | `pair` `:295-324` | MOVED | now below macros |
| 9 | Search door "Receptek, ételek, kamra" -> `.search` | "Keresés" pill `:143`, a11y label/hint kept | MOVED | into the porcelain action tile; subtitle "Keress, és egy érintéssel rögzítsd" dropped (wording) |
| 10 | Weekly menu + shopping list doors (`menu` / `list`), hidden when no Rutin | `doors` `:404-427`, same `menu` condition `KajaPage.swift:238` | KEPT | |
| 11 | "Kaja-célok" card (whole card -> goals page), 3 groups, "+N további cél" | `goals` `:210-224` ("Célok") | CHANGED | whole-card tap -> corner arrow only; wording |
| 12 | Makrók card with g / % toggle | `:241-291` | KEPT | toggle now 44 pt |
| 13 | Nettó energia + scale (−1500…+1500) | `:328-349` | KEPT | gradient scale -> `PRTrack` |
| 14 | Glucose curve card ("becsült", meal dots tap -> `onMeal`), legend, only with meals | `:363-385` | KEPT | |
| 15 | "Minőségi tényezők" list: every factor, tap -> factor page | `factors` `:429-477` | CHANGED | factors without data are hidden behind a "+N tényező adat nélkül" toggle |
| 16 | Idővonal: empty text, `KVDayGrid` (+ per hour -> `onAdd`, meal cards -> `onMeal`) | `:72-77` | KEPT | hour "+" button is 34 pt (old code, unchanged) |
| 17 | Meal list in the page body | `meals` `:152-182` (+ "Idővonal óránként" jump) | NEW | |
| 18 | Log-a-meal pill "Rögzítés" (today) / "Idővonal" (past) | `:127-148` -> `composer` `KajaPage.swift:236` | NEW | |
| 19 | Pull-to-refresh `.refreshable { reload }` | `refresh:` `KajaPage.swift:239` | KEPT | |
| 20 | Loading skeleton / offline "Nincs net, és ez a nap még nincs elmentve." / error + "Újra" | `ParaEtelEmpty` `:520-545` | KEPT | |
| 21 | Sub pages (search, goals, score, factor 7-day page, meal / recipe / pantry detail), composer sheet, meal moment, undo toast, ready drawer, job watcher | unchanged in `KajaRoot` | KEPT | |
| 22 | Deep link to menu / list (chat card, Ma) | `ParaDay.etelWeek` -> `KajaPage.swift:76-80`; `ParaShell.swift:166-168,203` | KEPT | |
| 23 | Crumb "Kaja" on menu / list pages | "Étel" when `tabRoot` `KajaPage.swift:118,120` | CHANGED | wording |

---

## 3. Napló  (old `NaploPage.classicFace/content` + `NaploFourScene`/`NaploAverageCarousel`  ->  `paraFace/paraContent` + `Para/ParaNaploBlocks.swift`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Calendar button (disabled until `env`), `VKCalendarSheet` with entry marks, `pick` | header `NaploPage.swift:133` (`if env != nil`), sheet `:65-75` | MOVED | |
| 2 | Title "Napló" + date line | none | CHANGED | owner decision |
| 3 | Week strip (marks = has entry, swipe weeks) | `PRWeekStrip` `NaploPage.swift:129-132` (`.done` mark, a11y "Van / Nincs bejegyzés") | KEPT | future days disabled, "Ma" pill NEW |
| 4 | "Boop a napról" `NapErtekelesCard` (past day) | `:165` | KEPT | |
| 5 | Mai négy: done count, open-moment line, 4 moments (done time + energy, missed + "Pótlom", now, upcoming), tap done -> answers, hint line, "Most kitöltöm" -> cover, "Új bejelentkezés" | `ParaNaploFour` `ParaNaploBlocks.swift:9-114` | KEPT | drawings -> SF symbols; same callbacks `NaploPage.swift:175-177` |
| 6 | "Pótlom" is nested in a `.combine` element (VoiceOver cannot reach it separately) | `ParaNaploBlocks.swift:85-90,100` | KEPT | same defect as the old scene (`NaploFourScene.swift:117,127`), see bugs |
| 7 | "A napod átlaga" carousel (one page per answer, 4 moment dials, vs-week text) | `ParaNaploAverages` 2-column grid, moment bars `:118-169` | MOVED | carousel -> grid; dials -> thin bars with the same numbers |
| 8 | A heted row (`AHetedNaploRow`) | `hetedRow` `NaploPage.swift:182` | KEPT | |
| 9 | Journal card (draft, Mentés, "Hosszabban", keyboard bar Mentés / Kész, error text) | `NaploPage.swift:184-188`, toolbar `:80-90` | MOVED | now before the manual rows |
| 10 | Kézi rögzítés rows: Víz (+2 dl), Koffein / Alkohol steppers (7-day window), Kiegészítők (today), Sport rögzítése, markNote | `manualRows` reused `:190-191` | KEPT | old skin inside the mist |
| 11 | Automatikus rows: Lépés, Edzés (-> `onTab(.edzes)`), Kardió, Stressz, Kaja-pontszám | `autoRows` reused `:193-194` | KEPT | |
| 12 | `env == nil` placeholder + A heted row | `:138-140` | KEPT | |
| 13 | Catch-up cover (`CheckinView` / `EsteView`) | `:54-64` | KEPT | |
| 14 | Pull-to-refresh | `refresh:` `:134` | NEW | none before |
| 15 | Day state per page | now shared through `ParaDay` `:144-149` | NEW | |

---

## 4. Edzés  (old `EdzesFul/EdzesFulView.swift` + `EdzesFulScenes`  ->  `Para/ParaEdzesPage.swift` in `EdzesRoom.vilagosFace` `Edzes/EdzesRoom.swift:507-541`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Calendar button -> `actions.calendar` (sheet with marks, SportLog sheet) | header `ParaEdzesPage.swift:31`; sheets `EdzesRoom.swift:516-532` | MOVED | |
| 2 | Title "Edzés" + "dayTitle · dateLine" | none | CHANGED | owner decision |
| 3 | "Mi van a termemben" slider button (a11y same) -> `openSettings` | `controls:` dumbbell round button `:32` | MOVED | icon changed, 38 pt |
| 4 | Week strip: gym mark (done / planned / missed / rest) + sport dot, `pickDay` | `week` `:64-76` with `mark` + `dot` | KEPT | swipe by week + "Ma" pill NEW (`EdzesRoom.swift:509-510`) |
| 5 | Loading skeleton "Töltöm a mai edzésedet" | `:33-37` | KEPT | |
| 6 | Today as full-width poster (workout / pótlás) or rest-day poster with art; else plain card | one porcelain tile `todayTile` `:80-131` | CHANGED | no poster / rest-day art; same label, title, focus / line, facts, FUT chip, progress, badge |
| 7 | Primary: Indítás / Folytatom (-> `start`), "Megnézem a mai eredményt" (-> `result`) | `:139-141` | KEPT | |
| 8 | "Másik nap" / "Másik napot csinálok ma", "Aznapi mozgás", "Mégis a mai napot csinálom" | `todayActions` `:133-156` | KEPT | same conditions |
| 9 | Mezociklus card (whole card -> `openMezo`), title, split, dates, week bars, a11y | `mezoTile` `:191-208` | CHANGED | open only via corner arrow ("Mezociklus részletei"); "n. hét / N" now a value |
| 10 | Build card "Mezociklus építése / indítása" / "Rutin építése" -> `buildOrStart` | `buildTile` `:240-254` | KEPT | |
| 11 | Egyedi edzés / Egyedi sport as two big carousel cards -> `customWorkout` / `customSport` | `free()` two small tiles `:212-238` | MOVED | CTA text ("Választok", "Rögzítem") dropped, hint kept |
| 12 | "A heted" carousel: Kardió + Izom load dials, status word, band text | `loads` `:258-294` side by side | MOVED | carousel -> row |
| 13 | Sport slide: count, up to 3 rows, "Részletek" -> `openSport`, "Rögzítés" -> `logSport` | `sportTile` `:296-328` | CHANGED | "Részletek" = corner arrow only (tile body not tappable); "Rögzítés" pill kept |
| 14 | Izmok terhelése grid (mark, %, gym / sport segments, empty text) | `muscles` `:332-376` | KEPT | |
| 15 | Cached age text under poster | `:95-97` (only when no badge) | KEPT | `fulModel` always passes `ageText: nil` (`EdzesRoom.swift:~596`), as before |
| 16 | Workout player, briefing, ceremony, movement page, custom layer, other-days sheet | unchanged in `EdzesRoom` | KEPT | |

---

## 5. Test  (old `TestPage` + `TestScenes`  ->  `Para/ParaTestPage.swift`, fed by `TestTab` `Test/TestPage.swift:45-58`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Calendar button -> sheet (hue regeneracio) -> `pick` | header `TestTab` `onCalendar` | MOVED | |
| 2 | Title "Test" + date line | none | CHANGED | owner decision |
| 3 | Week strip with weigh-in marks, swipe | `Para.week(... "Volt mérlegelés.")` `ParaTestPage.swift:39` | KEPT | "Ma" pill NEW, future disabled |
| 4 | Alvás scene: whole tile + "Részletek" -> `onSleep` | `sleepTile` `:180-203` corner arrow "Alvás részletei" | CHANGED | tile body no longer tappable; "Részletek" button gone |
| 5 | Alvás data: lastNight / "Nincs éjszaka", times, status, score, 14-night bars with band | `:190-199` (`ParaNightBars`) | KEPT | |
| 6 | Alvás "Rögzítés" -> `onSleepLog` | `:200` ("Alvás rögzítése") | KEPT | |
| 7 | Súly scene: goal, kg or "–", trend + arrow, latest weigh-in + delta, to-goal, note; open -> `onWeight`; "Mérés" -> `onWeightLog` | `weightTile` `:206-250` | CHANGED | open via corner arrow only; "Mérés" kept; mini chart NEW |
| 8 | Testadatok scene: "Napi alap" kcal, goal pill, source line, footnote, 90-day sparkline, empty text, loading bar | `bodyTile` `:255-304` | KEPT | |
| 9 | Testadatok primary button: `m.wizard ? onWizard : onTestadatok` (always shown) | wizard pill only when `m.wizard` `:297-300`; otherwise the corner arrow | CHANGED | same destination, smaller target |
| 10 | Egészségfigyelő summary card: dial normal/checked, headline, sentence, loading bones, "off" chips, a11y text | `watch` `:59-96` | KEPT | order: now first, scenes after (was after Alvás scenes) |
| 11 | "Kapcsold össze" button (inside summary card) -> `onConnect` | porcelain `action` tile `:112-120`, wording "Egészség app" intro added | MOVED | |
| 12 | Testadatok nudge card (Beállítom / Most nem) | `:122-137` | CHANGED | shown only if no connect prompt (old: both could show) |
| 13 | Log shortcuts | porcelain tile "Rögzítés" (Alvás / Mérés) `:138-158` | NEW | hidden while connect / nudge shown; the tiles carry their own pills |
| 14 | Metric groups as carousels of `VKTrendCard` (chart always visible, band), group empty text | `group` list rows, tap to expand chart `:308-370` | MOVED | collapsed mini chart, expand on tap; rows without series are inert buttons |
| 15 | Wizard cover, Rutin wizard, connect cover, vitals / Súly loads, scene-phase reload, past-day brief | `TestTab` unchanged | KEPT | |

---

## 6. Score page  (old `Ma/ScoreDetailPage.swift`  ->  `Para/ParaScorePage.swift`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Back chevron -> `onBack` | `PRSubPage` back `PRChrome.swift:305` | KEPT | 38 pt target |
| 2 | Info button -> `ScoreInfoSheet` | `ParaScorePage.swift:31,60` | KEPT | |
| 3 | Title + "Ma · dec. 7." | tile title "kind" + "ma, dec. 7." `:66`; spoken "ATLAS, kind, Ma · …" `PRChrome.swift:307` | KEPT | |
| 4 | Dial 230 pt: value, word (`heroWord`), band, over, "Nincs mai adat", baseline text, a11y | `dial` `:63-94` | KEPT | `over` -> "100 fölött"; band legend NEW |
| 5 | Two value cards (+ week card), delta colour | `:34-36,96-113` | KEPT | |
| 6 | Warning, "Miért nincs adat?", Regeneráció sum card | `:37-41,45` | KEPT | |
| 7 | Boop reading card -> `onChat`, time | `ParaMaMessage` `:42-44` | CHANGED | 6-line cap (old 8); wording Boop -> Atlas |
| 8 | Score's part of the day timeline | `ParaMaTimeline` `:46` | KEPT | |
| 9 | Trends: `VKTrendCard` per trend with chart always visible | tap-to-expand rows `:47-57,128-164` | CHANGED | chart hidden until tapped; inert rows read as buttons |
| 10 | `vitals.load()` on appear | `:59` | KEPT | |

---

## 7. "+" panel  (`CaptureSheet` / `CapturePanel`  ->  `Para/ParaCapture.swift`, mounted at `Shell/ShellView.swift:143`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Dim layer, tap closes (a11y "Bezárom"), modal + escape action | `ParaCapture.swift:15-26` | KEPT | |
| 2 | Étkezés group: same `foodChips` list (Fotó, Szöveg, Vonalkód, Ital; Recept / Kamra hidden by `HiddenAreas`) -> `onPick` | `:37-42` | KEPT | |
| 3 | Gyors rögzítés doors: Víz, Kiegészítők, Edzés indítása, Sport, Súly, Check-in, Napló, Alvás (Kiadás / Emlékeztető hidden); a11y "title · sub" | `:44-49,79` | KEPT | |
| 4 | Drawn 3D glyph discs | SF symbol in white (meal) / glass (doors) disc `:61-80` | CHANGED | visual only, same `CaptureSheet.icon(pick)` |
| 5 | Pick handling (`handle(pick, afterSheet:false)`, `capturing=false` first) | `ShellView.swift:143-144` | KEPT | |
| 6 | Accessibility sizes: 4 columns | 3 columns at accessibility sizes `:32` | NEW | |

---

## 8. Shell  (old `Shell/VilagosShell.swift`  ->  `Para/ParaShell.swift` + `PRChrome.swift`)

| # | Old element | New place | Status | Note |
|---|---|---|---|---|
| 1 | Four tabs Ma / Napló / Edzés / Test (native `TabView`), `@SceneStorage("vtab")` | `PRTab` five places, `@SceneStorage("ptab")` `ParaShell.swift:6-37` | CHANGED | the saved tab key changed; first launch after update opens Ma |
| 2 | Étel as a place | `PRTab.etel` -> `ParaEtelTab` `:107-108` | NEW | food was reachable only from Ma / chat before |
| 3 | One `NavigationStack` path per tab, same page not stacked twice, zoom scope | `:56-75,213-225` | KEPT | |
| 4 | "+" as a prominent tab (selection opens capture, never switches) | `PRBar` plus button `PRChrome.swift:458-467` -> `openCapture()` `ParaShell.swift:80` | MOVED | |
| 5 | "Kérdezd Boopot" bottom accessory -> `open(.chat)` (+ mic glyph, decorative) | ATLAS entry button `PRChrome.swift:424-442` -> `open(.chat)`; folded: "Kérdezd Atlastól" + separate mic button "Kérdezd hanggal" -> `open(.chat)` | CHANGED | wording; mic is now its own button but only opens the chat |
| 6 | Bar folds on scroll down (native minimize), opens on scroll up / tap on icon | `PRPage.track` `PRChrome.swift:195-206`, `PRBar` fold `:409-422` | MOVED | own implementation, same behaviour |
| 7 | Bar hidden on every pushed page (`vkPage` hides tab bar); accessory off while pushed | `barShown` `ParaShell.swift:54` + `PRPushedMarker` via `vkPage()` | KEPT | see bug on stale `pushed` count |
| 8 | Re-tap of the selected tab: nothing special | `tap(t)` clears that tab's `paths` `:178-181` | CHANGED | (only reachable with the bar visible, i.e. when `paths` is empty already: effectively a no-op) |
| 9 | Routing: `route` / `open(.tab/.room/.score/.chat)` / `push` / `pop` / `shellPlace(for:)` / `takeDestination` / `workoutAsked` -> Edzés | `:93-95,189-225` | KEPT | |
| 10 | Food routing: `.room(fuel)` and chat `etel` / `lista` / `menu` pushed `KajaRoot` on current stack | select Étel tab, `paths = [:]`, `ParaDay.etelWeek` `:166-168,201-205` | MOVED | |
| 11 | `openScreen` names (ma, naplo, edzes, test, alvas, suly, testadatok, a_heted) | `:160-175` | KEPT | |
| 12 | Pushed pages: room (+ floating "+"), A heted, Testadatok, score, chat | `shellPage` `:124-141` | KEPT | score -> `ParaScorePage` |
| 13 | Account sheet from Ma avatar (`\.openAccount`) | gear on every `PRPage` header `PRChrome.swift:245`, env `prOpenSettings` `ParaShell.swift:89` | MOVED | owner decision; no gear on pushed `PRSubPage` pages (the old pushed pages had none either) |
| 14 | Per-page calendar button (top-left) | round calendar button in the one-row header `PRChrome.swift:244` | MOVED | |
| 15 | `MorningTriggers` background | `ParaShell.swift:92` | KEPT | |
| 16 | `BarFloor` ground fade + glow under the bar | none | CHANGED | replaced by `PRBackdrop` / own bar glass |
| 17 | Day shared across pages | `ParaDay.picked` `ParaShell.swift:25-30` | NEW | |
| 18 | DEBUG preview switches (`vtab`, `previewScore`, …) | `:227-253` | KEPT | `vtab` accepts `etel` too |

---

## Likely bugs / risks

1. **Bar can stay hidden after a programmatic tab change** — `ParaShell.swift:54` + `PRChrome.swift:471-477`. `chrome.pushed` is one counter for all tabs and hidden tabs stay mounted (`ParaShell.swift:59,69-72`), so a page pushed locally inside a tab (Étel sub-pages / meal detail, Edzés pages, Ma Szokások / Rutin) keeps counting after `open(.tab)` / `workoutAsked` / chat `openScreen` switches tabs (`paths = [:]` only clears shell pages). The bar then stays hidden on the new tab.
2. **Tile body is not tappable** — `PRSurface.swift:98-112`: `PRTile(onOpen:)` makes only the 50 pt corner arrow active. Old whole-card buttons (Mezociklus `ParaEdzesPage.swift:192`, Sport `:298`, Célok `ParaEtelPage.swift:212`, door tiles `:418`, Alvás / Súly / Testadatok `ParaTestPage.swift:182,208,264`) now ignore a tap on the body.
3. **Header buttons below 44 pt** — `PRSurface.swift:254` (`PRRoundButton` frame = `size`) with `size: 38` at `PRChrome.swift:244,245,305`, `ParaEdzesPage.swift:32`, `ParaScorePage.swift:31`: calendar, gear, back, info, "Mi van a termemben" are 38 x 38 pt.
4. **Hour "+" buttons 34 pt** — `Kaja/KajaPage.swift:1112-1117` (reused by `ParaEtelPage.swift:77`): `.frame(width: 34, height: 34)`; old code, still under 44 pt.
5. **"Pótlom" unreachable for VoiceOver** — `ParaNaploBlocks.swift:85-100`: the button sits inside a `.accessibilityElement(children: .combine)` moment, so the catch-up action is not exposed separately (same in `NaploFourScene.swift:117,127`).
6. **Inert rows announced as buttons** — `ParaTestPage.swift:329-369`, `ParaScorePage.swift:131-163`: rows with no series are still `Button`s (tap does nothing, empty hint).
7. **Dead zoom source** — `ParaMaBlocks.swift:148` and `ParaTestPage.swift:174-175,303`: `vkZoomSource(ShellPage.room(.fuel))` no longer has a destination (food switches tab); the Test ones still match pushed pages (fine).
8. **Over-100 Terhelés not visible** — `ParaMaBlocks.swift:41,47`: gauge capped at 100, number shows e.g. "118" with no over marker (old dial drew a bright bar).
9. **Mic button is the same action as ATLAS** — `ParaShell.swift:80` (`onMic: { open(.chat) }`) with the a11y label "Kérdezd hanggal" (`PRChrome.swift:449`): promises voice input but only opens the chat.
10. **"Ma pihenőnap" on a past day** — `ParaMaBlocks.swift:242` (also in the old slide `MaNapCarousel.swift:162`): wording is today-only but shown for any day.
11. **Reading text clipped** — `ParaMaBlocks.swift:93` `lineLimit(6)` on the score page's Atlas reading (old card 8 lines); long text is cut with no way to expand except the chat.
12. **Unused** — `ParaMaPage.onPlace` (`ParaStubs.swift:10`) is passed but never read; `ParaShell.tap` same-tab branch (`ParaShell.swift:179`) cannot trigger (bar hidden when `paths` is non-empty).

No past-day-shows-today's-data case was found in the new faces: Ma, Napló, Étel and Edzés rebuild from the picked day's brief / store; Test's Testadatok tile and the score pages show today's values as before (score rings are disabled on past days).
