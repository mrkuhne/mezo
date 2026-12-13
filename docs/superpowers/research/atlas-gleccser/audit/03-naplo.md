# Audit 03 — Napló tab (functional, read-only)

Paths are relative to `ios/` unless stated. Verified against the code on branch `spike/atlas-gleccser` (2026-12-13). The 2026-12-12 inventory (`15-fooldalak-funkcio.md` §2) matches the code; the only drift is that the old PÓTLÁS block / `NaploDayDetail` sheet is NOT part of this tab any more (see §3, §10).

## 1. Entry point

- Root view: `struct NaploPage: View` — `Boop/Naplo/NaploPage.swift:10`.
- Init (memberwise): `NaploPage(onTab: (VKTab) -> Void, onHeted: () -> Void = {})`. Everything else is `@State` / `@Environment`.
- Hosted by `Boop/Shell/VilagosShell.swift:86-87`:
  `case .naplo: NaploPage(onTab: select, onHeted: { push(.aHeted) })`
  - `onTab` = `VilagosShell.select(_:)` (sets `@SceneStorage("vtab")`). Napló calls it only with `.edzes` (Edzés auto row).
  - `onHeted` = `push(.aHeted)` → pushes `ShellPage.aHeted` onto the Napló tab's own `NavigationStack` → `AHetedPage(store:onClose:onHeti:)`.
- The tab sits in a `NavigationStack(path:)` with `.toolbar(.hidden, for: .navigationBar)` and a `BarFloor()` overlay; NaploPage supplies its own `VK.ground` background and `.padding(.bottom, 170)` for the Boop bar + tab bar.

### Environment / stores read by NaploPage (and children)

| Read | Type | Where defined | Injected at |
|---|---|---|---|
| `@Environment(RitmusEnvironment.self) env: RitmusEnvironment?` | `@MainActor @Observable final class RitmusEnvironment` — `Boop/Ritmus/RitmusEnvironment.swift:13` (ledger, outbox, dayMarks, clock, calendar, capture/deliver, journal, refreshNaplo…) | built in RootView (`ritmus`) | `RootView.swift:~107` `.environment(ritmus)` (preview: `RitmusEnvironment.preview` in `Boop/Ritmus/RitmusPreview.swift`) |
| `@Environment(MorningStore.self) morning: MorningStore?` | `BoopKit/Sources/BoopCore/Morning/MorningClient.swift:17` (`brief`, `brief(for: date) async throws`) | RootView `morning` | `RootView.swift` `.environment(morning)` |
| `@Environment(DayReviewStore.self) dayReviews: DayReviewStore?` | `BoopKit/.../Napertekeles/DayReview.swift:110` (`review(for:)`, `load(_:force:)`) | RootView `dayReviews` | `.environment(dayReviews)` |
| `@Environment(AHetedStore.self) aHeted: AHetedStore?` | `BoopKit/.../AHeted/AHetedStore.swift:41` | RootView `aHeted` | `.environment(aHeted)` |
| `@Environment(TestadatokStore.self)` (inside `AHetedNaploRow`) | Testadatok store | RootView `testadatok` | `.environment(testadatok)` |
| `@Environment(\.foodClient) food` | `FoodClient?` | RootView | `.environment(\.foodClient, food)` |
| `@Environment(\.openPick) openPick` | `@MainActor @Sendable (CapturePick) -> Void` — key in `Boop/Capture/CaptureSheet.swift:54` | `ShellView.swift:173` `.environment(\.openPick, { handle($0, afterSheet: false) })` | ShellView (page-level presentations, boop-ios.md §9) |
| `@Environment(\.scenePhase)` | system | | |
| `@Environment(\.dynamicTypeSize)` | system (NaploRow, NaploFourScene) | | |
| local `@State etel = EtelStore()` | `Boop/Etel/EtelRoom.swift:35` — used for day water + `addWater`; NOT an environment object | | |

Optionals: when `env == nil` (before sign-in completes) the page shows hero + `NaploPlaceholderCards()` (skeleton "Töltöm a naplódat") + `hetedRow`; calendar button disabled.

## 2. Section inventory, top to bottom

The page is one `ScrollViewReader{ScrollView{VStack(spacing: VK.gap)}}`. `hero` is full-bleed; everything else is in a `VStack(spacing:10).padding(.horizontal,16)` (scenes use `.padding(.horizontal,-16)` to bleed). `.id("manual")` / `.id("auto")` / `.id("heted")` anchors exist (DEBUG `-naploScroll manual|auto` uses them).

### 2.1 Hero (NaploPage.swift:176 `hero`)
- Backdrop `VKHeroPanel(tone: .naplo)` (amber→plum mesh, `BoopDesign/Vilagos/VKHero.swift:67`).
- `VKCalendarButton { calendarOpen = true }` (top-left, `.disabled(env == nil)`), title `Text("Napló")` (header trait), subtitle `headDate` = `EdzesFulBuild.dateLine(day)` → „december 10., csütörtök” (`Boop/EdzesFul/EdzesFulBuilder.swift:60`).
- `NaploWeekStrip(days:onPick:onWeek:)` (NaploRows.swift:68) — see §3.

### 2.2 „Boop a napról” (NaploPage.swift:218)
- `NapErtekelesCard(review: DayReview)` (`Boop/Napertekeles/NapErtekelesViews.swift:42`): Boop dot + title, chips (`DayReview.chips[].label/tone good|watch|neutral`), `review.good`, optional „Másnapra” `review.next`.
- Visible only when `!isToday` AND `dayReviews?.review(for: d) != nil`. Loaded by `.task(id: "\(selected)|env|dayReviews")` → `dayReviews?.load(d)` for non-today. No buttons. No loading/empty/error state (just absent).

### 2.3 „A nap négy bejelentkezése” — `NaploFourScene` (NaploFourScene.swift:9)
- Inputs from page (NaploPage.swift:221-233): `moments: DayFour.build(date:today:checkIns:closed:now:calendar:)`, `calendar`, `checkIns: ledger.checkIns`, `detail:` closure, `onNow`, `onCatchUp`, `onNew`.
- Data: eyebrow „A nap négy bejelentkezése”; big count `done` (= moments with `.done`) „/ 4 kész”; if a moment is `.now`: „A <title lower>i bejelentkezés most nyitva”; four moments in a `LazyVGrid` (4 cols; 2 cols at accessibility type sizes). Moments (slot · title): `06:30 Reggel`, `10:00 Délben`, `14:00 Délután`, `20:00 Este`; art `kaja-ikon-morning|checkin|recovery|evening`.
- Moment state (`DayFour.State`, `BoopKit/.../Ritmus/DayFour.swift`):
  - `.done(time, energy)` → check badge, `HH:mm` + „energia N” (energy = `values["energy"]`, nil → omitted). 20:00 is done if the day is closed (`ledger.close != nil`, time falls back to `now`) or a 20:00 check-in exists.
  - `.now` → glowing ring, „most”. Only on today: `minutes >= 18*60` → Este; else `CheckInMoment.moment(at: now)` (<10:00 reggel, ≤14:30 délben, else délután).
  - `.missed(catchUp: Bool)` → dashed ring, „kimaradt”, pill „Pótlom” if `catchUp` (today: moment already passed; past day: `daysBack <= 7`). Future day never shown (future not selectable).
  - `.upcoming(opensAt)` → label „10:00-tól” / „14:30 után” / „18:00-tól”.
- Actions:
  - Tap a `.done` moment → toggles `@State selected` slot → shows `detail(c)` (latest check-in of that slot) under the grid with fade. Hint line „Koppints egy kész bejelentkezésre a válaszaidért.” shown if `done > 0` and none selected.
  - `detail` = `VKCheckInDetail(heading: "<SLOT NAME> · HH:mm", pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note, snapshot: CheckinDone.figures(c))` (BoopDesign/Vilagos/VKRitmus.swift:197): answer grid (3 cols), note „…”, „AZ ÓRÁD EKKOR” pulzus/HRV/lépés/alvás, „még a telefonon” offline chip when pending.
  - Big white capsule „Most kitöltöm · <title>” (only when a `.now` moment exists) → `onNow(slot)` → `openPick(.cover(slot == "20:00" ? .este : .checkin))`.
  - Else, today only: `VKButton("Új bejelentkezés", primary:false, icon:"plus")` → `onNew` → `openPick(.cover(.checkin))` (a fresh check-in overwrites the current moment).
  - „Pótlom” pill → `onCatchUp(slot)` → `catchUpCover = NaploFourCover(date: d, slot: slot)` → `fullScreenCover` at page level (NaploPage.swift:79-90): slot ∈ {06:30,10:00,14:00} → `CheckinView(env:catchUp: .init(date:moment:)) { catchUpCover = nil }`; slot 20:00 → `EsteView(env:brief:date:)` (brief = `morning?.brief` for today, `pastBrief` otherwise; `date: nil` for today).
- No "past day read-only" flag: past days show same strip but `onNew` is nil, no `.now`, and pills only inside the 7-day window.
- A decorative gradient + drawing `kaja-ikon-checkin` behind; `.vkSceneFade()`.

### 2.4 „A napod átlaga” — `NaploAverageCarousel` (NaploFourScene.swift:153)
- `items: NaploDayAverages.build(day: ledger.checkIns, previous: NaploDayAverages.previousDays(d).map{ledger.checkIns})` (NaploDayAverages.swift:26-46). Section is **absent** when no item (`!items.isEmpty`).
- One page per answer, in order: `energy` Energia, `mood` Hangulat, `stress` Feszültség (higherIsWorse), `body` Test; an answer with no value on the day is dropped.
- Each page: pill title, big day mean (`naploOneDecimal`, hu comma, „/ 10 · napi átlag”), `versusWeek` line (mean of previous 7 days; |diff|<0.3 → „mint a heti 5,8‑es átlagod”, else „magasabb/alacsonyabb a heti …‑es átlagodnál”, colored good/worse by `higherIsWorse`), four `VKDialRing` dials Reggel/Délben/Délután/Este = newest value in each slot (`NaploDayAverage.moments: [Int?]`, nil → „–”, 55 % opacity).
- Container `VKSceneCarousel(items:height:320)` (BoopDesign/Vilagos/VKScene.swift:8; folds to a vertical stack at accessibility sizes). Read-only. Titled with `VKSectionTitle("A napod átlaga")`.

### 2.5 „A heted” row — `hetedRow` (NaploPage.swift:172, 238)
- `AHetedNaploRow(store: aHeted, onOpen: onHeted).id("heted")` (`Boop/AHeted/AHetedEntry.swift:95`): journal drawing, „A heted · <store.range>”, subtitle `store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")`, `VKDialRing` „n/m” or „kész”, chevron. Shown always when `aHeted != nil` (also in the skeleton state). Tap → `onHeted()` → `push(.aHeted)`.

### 2.6 „Kézi rögzítés” (title „Kézi rögzítés · ezen a napon” on past days) — NaploPage.swift:240, `manualRows` :253
All rows are `NaploRow` (NaploRows.swift:158). `let _ = env.marksTick` forces redraw on day-mark changes.
1. **Víz** (`drop.fill`, VK.fat): value `"<water> / <target>"` via `naploWater(ml)` (`≥1000 → "1,2 l"`, else `"600 ml"`) from `etel.day.consumed.water` / `targets.water` (rounded ml); target 0 → water only. No day yet: `etel.dayProblem != nil ? "most nem elérhető" : "–"`. Accessory `.add("+2 dl")` (only when `etel.day != nil`) → `markNote = await etel.addWater(200)` (`EtelRoom.swift:722`; optimistic, **online-only, no outbox**; failure text „Nem sikerült elküldeni — próbáld újra”, success „Víz +200 ml”). Works for past days too (food day loaded for the selected day at noon).
2. **Koffein** (`cup.and.heat.waves.fill`, `VK.terheles2`) — unit „csésze"; 3. **Alkohol** (`wineglass.fill`, `VK.protein`) — unit „ital". `markRow(env, kind, day:count:canWrite:)` (:282). Value `"N csésze"` / `"– csésze"` (count nil = never set). Accessory `.stepper(minus: c>0 ? … : nil, plus:)` only if `canWrite = NaploPage.markWritable(d, today)` (:298: `day >= NaploDays.range(endingOn: today, count: 8).from && day <= today` = today and the 7 days before; older → no accessory, read-only). Plus/minus → `mark(env, kind, delta: ±1, day:)` → `env.stepDayMark(kind, by: delta, day: day)` (NaploMarks.swift:11; count clamped 0…`DayMarkerPayload.maxCount`=30, returns nil at limits; local write first, outbox item `DayMarkerPayload(day:kind:count:)`, rollback + throw on failure). Failure → `markNote = "Most nem sikerült elmenteni — próbáld újra."`.
4. **Kiegészítők** (`pills.fill`, `VK.regen2`, „mai adagok", `.arrow`) — **today only** (`if isToday`) → `openPick(.quick(.supplements))`.
5. **Sport rögzítése** (`figure.run`, `VK.regen`, `.arrow`) — every day → `openPick(.quick(.sport))` (sheet always logs „Mikor?" chooser inside; sheet = `SportLogSheet(... withWhen: true)`).
6. `markNote` footnote (`.updatesFrequently`) when set (shared by water and marks; cleared on `pick()` and on a successful mark).

### 2.7 „Mai bejegyzések” / „Bejegyzések” — `NaploJournalCard` (NaploCards.swift:35; page NaploPage.swift:243)
- `VKTintCard(hue: VK.alvas2, strength: 0.18)`.
- Today: multi-line `TextField` prompt „Mi történt ma?" (2…6 lines, a11y „Napló sor"), then actions: `VKButton("Mentés"/"Mentés…", primary: !words.isEmpty, icon: "checkmark")` (disabled when empty/saving) → `saveJournal(env)`; `VKButton("Másik napra", icon:"calendar")` → `onLonger` → `openPick(.quick(.journal))` (JournalSheet with „Melyik nap” chooser). Keyboard toolbar (NaploPage.swift:110): „Mentés” (when `typing`) + „Kész”.
- Past day: instead of the field, `VKButton("Hozzáírás", icon:"square.and.pencil")` → `onLonger` (same journal sheet).
- `problem` footnote (VK.worse): „Most nem sikerült elmenteni — próbáld újra.”
- Lines: `ledger.journal` with non-empty trimmed `text`, newest first; each `HH:mm` (`naploTime`) + text + `icloud.slash` (a11y „Még nincs elküldve”) when `line.pending`. Empty: „Ma még nincs napló-sor.” / „Erre a napra nincs napló-sor.”.
- NB: voice notes (`LedgerJournal.text == nil`) are hidden until transcribed.
- Server-only lines for a past day are NOT merged here (only the ledger; `env.journalLines(on:)` is used by the old day sheet, `NaploCatchUpModel`). The ledger is filled by `refreshNaplo` (14-day merge).

### 2.8 „Automatikus” (NaploPage.swift:249, `autoRows` :302) — all read-only except Edzés
`numbers(env, day:, brief:)` (:363) builds `NaploNumbers` (BoopKit/.../NaploNumbers.swift). `brief = isToday ? morning?.brief : pastBrief`, accepted only if `brief.date == d`; `loading = brief == nil`.
1. **Lépés** (`figure.walk`): `"<steps grouped> / <goal grouped>"` (`naploGrouped`, hu space) from `brief.day.steps / stepsGoal (default 8000)`; ring accessory = steps/goal. Missing: `"–"` while loading else `"nincs adat"`.
2. **Edzés** (`dumbbell.fill`, `.arrow`, tappable): `"N perc"` (`NaploNumbers.gymMinutes(brief.day.session)` = finished session `doneMinutes ?? minutes`); else `"tervezett"` if a session is planned, else `"0 perc"`. Tap → `onTab(.edzes)`.
3. **Kardió** (`heart.fill`): sum of finished sport sessions' minutes (`sportMinutes(brief.day.sport)`) or `"0 perc"`.
4. **Stressz** (`waveform.path.ecg`): `stressRow` (:324): latest `values["stress"]` of the day (`NaploNumbers.latestStress`); `"N / 10"` + word „magasabb a szokottnál” (worse, colour `VK.worse`) / „alacsonyabb a szokottnál” (better, `VK.better`) / „a szokott szinten”; baseline = mean of the previous 14 days' latest stress (`NaploDays.range(endingOn: d)` minus d), needs ≥3 days, band ±2. No answer: „nincs bejelentkezés”.
5. **Kaja-pontszám** (`fork.knife`, ring): `"N / 100"` from `kaja?.score` (`KajaDay.score`, `food.kajaDay(on:week:false)`); else „még zárva” if `kaja.locked`, „nincs pontszám” if the food day or its error is known, `"–"` while loading.

## 3. Date handling

- Selected day lives in `NaploPage.@State selected: String?` (`yyyy-MM-dd`; **nil = today**). `day(env) = selected ?? env.today` (NaploPage.swift:133). Today is `env.today` = `day(of: env.clock())` (device calendar; preview env uses a faked clock).
- `pick(_ day:)` (:135): normalises today→nil, no-op if unchanged, clears `pastBrief`, `markNote`, `kaja`, then `Task{ loadFood(); loadPastBrief() }`. Called by week-strip tap, week swipe, calendar pick, DEBUG `-naploDay`.
- Week strip: `NaploWeek.days(today:selected:hasEntry:)` (NaploRows.swift:36) → Mon–Sun week of the selected day (`NaploDays.week(containing:)`), letters `H K Sze Cs P Szo V`; `NaploWeekDay{id, letter, number, isToday, isSelected, isFuture, hasEntry}`. Future days disabled (`isFuture`). `hasEntry` (`NaploWeek.hasEntry(ledger)`) = any check-in OR close OR non-empty journal line → gold check disc, else ring; today underlined if not selected. Swipe (>50 pt, horizontal) or VoiceOver actions „Előző hét”/„Következő hét” → `onWeek(±1)` → `pick(NaploWeek.shift(d, weeks:, today:))` (same weekday ±7d, clamped to today; forward action hidden if today/future in view).
- Calendar: `VKCalendarButton` → `calendarOpen` → `.sheet` `VKCalendarSheet(selected: noon(d), hue: .terheles, marks: Self.entryMarks(env), latest: BoopClock.now()) { picked in calendarOpen=false; pick(Self.ymd(picked, calendar:)) }.vkSheetStyle()` (BoopDesign/Vilagos/VKCalendar.swift:24). `entryMarks` = days of last 90 with `hasEntry`. No lower limit besides data; future not pickable (`latest`).
- Data window: `env.refreshNaplo()` merges server check-ins/closes for `NaploDays.range(endingOn: today)` = last **14** days (`NaploDays.span`), throttled to once per 300 s unless `force`; days older than 14 show only what the phone ledger holds (usually empty). Day markers merged for the same span (`refreshDayMarks`).
- How a past day "opens": not a sheet — the SAME page re-renders for that day (titles switch to „… ezen a napon”, „Bejegyzések”, review card appears, `onNew`/Kiegészítők hidden, mark steppers only inside 7 days). There is **no PÓTLÁS block** on this tab; catch-up is the „Pótlom” pills in the four-moment scene (7-day window, `DayFour.catchUpDays`).
- Refresh triggers: `.task(id: env identity)` → `refresh()` (food + `env.refreshNaplo()` + `env.refreshDayMarks()` + `loadPastBrief()`); `scenePhase == .active`; `env.mealDraftsTick` → `loadFood()`. Late answers for a no-longer-selected day are dropped (`if day(env) == d`, `if selected == d`).

## 4. Routes out (all via page-level presentations in `ShellView`, except where noted)

| Trigger | Call | Lands on |
|---|---|---|
| Calendar button | `calendarOpen = true` | sheet `VKCalendarSheet` (local to NaploPage) |
| „Most kitöltöm” (not Este) / „Új bejelentkezés” | `openPick(.cover(.checkin))` → `ShellView.handle` → `router.open(.checkin)` | full-screen `CheckinView(env:catchUp: nil)` (`ShellView.swift` cover switch) |
| „Most kitöltöm” (Este, 20:00) | `openPick(.cover(.este))` → `router.open(.este)` | full-screen `EsteView(env:brief: morning?.brief)` |
| „Pótlom” on a check-in moment | `catchUpCover = NaploFourCover(date,slot)` | NaploPage's own `fullScreenCover`: `CheckinView(env:catchUp:)` |
| „Pótlom” on Este | same | `EsteView(env:brief:date:)` (close stamped 21:00 on that day, `esteCatchUpInstant`) |
| Journal „Másik napra” / „Hozzáírás” | `openPick(.quick(.journal))` | `quick` sheet → `JournalSheet(onDone:)` (`Boop/Capture/QuickSheets.swift:272`), `captureJournal(text:, at: whenResolved(...))`; toast „Naplóba írva” |
| Kiegészítők row (today) | `openPick(.quick(.supplements))` | `SupplementsSheet` |
| Sport rögzítése | `openPick(.quick(.sport))` | `SportLogSheet(... withWhen: true)` |
| Edzés auto row | `onTab(.edzes)` → `VilagosShell.select(.edzes)` | Edzés tab |
| A heted row | `onHeted()` → `push(.aHeted)` | `AHetedPage` pushed on Napló stack |
| Past-day checkin dot detail | local expand only | — |
| Check-in „Kész” inside covers | `router.close()` | back to Napló (state refreshes through ledger observation) |
Not reachable from NaploPage any more: `NaploDayDetail` / `NapokTab` / `NaploCatchUpBlock` / `NaploGymCover` (still compiled, hosted in the Nap room `Boop/Nap/NapRoom.swift:71`, `MaiView.swift:174`, and DEBUG `-previewOpen naploDay` in ShellView). Gym catch-up („Edzés pótlása”), „Lezárom a napot” door and meal photos exist only there.

Also reachable only through the shell, not from this page: the global „+” (capture panel, includes „Napló · egy sor, bármikor” → `.quick(.journal)`, „Check-in” → `.cover(.checkin)`), notification deep links `boop://checkin`/`boop://este` → `RitmusRouter.shared.open`, chat card `openScreen("naplo")` → `open(.tab(.naplo))`.

## 5. Data-entry flows

### 5.1 Check-in (the representative flow — most detail)
Views / files:
- `CheckinView` (`Boop/Ritmus/CheckinView.swift`): `init(env: RitmusEnvironment, catchUp: CheckinFlow.CatchUp? = nil, onClose: @escaping () -> Void)`; owns `@State flow: CheckinFlow`, `OrbMotion`; shows `CheckinQuestionScreen` until `flow.saved != nil`, then `CheckinDone` (payoff).
- `CheckinQuestionScreen` (`Boop/Ritmus/Checkin/CheckinQuestionScreen.swift`) — shared with the evening close. Props: `questions, index, value, painGate, picked, canGoBack, canQuickExit, saving, isLast, trailingLabel, subtitle, notice, problem` + closures `onClose, onBack, onSetValue(Int), onNext, onSkip, onPain(Bool), onToggle(String), onQuickExit`. Pieces: `CheckinMeshGround(look:)`, `CheckinFigure(kind:value:hue:variant:)` (drawn figure acting the value out), `CheckinDial(value:label:hue:size:low:high:)` (drag/tap, 1–10), `VKChip`, `ChipFlow` layout, progress capsules, `VKCloseButton`, `VKButton`. Palette per item: `CheckinPalette.look(key)` (`Checkin/CheckinPalette.swift`).
- Done screen `CheckinDone` (`Boop/Ritmus/CheckinDone.swift`): `BoopMoodView` mood hero, Boop's line (`flow.line`), `CheckinChartPager`, `CheckinInfoPager`, voice/typed note row (`VKVoiceRecorderRow`), „Kész”. Model: `CheckinSummaryModel`.
Model API (`CheckinFlow`, `Boop/Ritmus/CheckinFlow.swift`, `@MainActor @Observable`): `init(env:catchUp:)`; reads `questions, index, value, painStage (.gate/.details), picked, canGoBack, canQuickExit, isLast, saving, saveProblem, saved: Saved?, offline, line: Line, overwriteNotice, momentLabel, isCatchUp`; actions `setValue(Int)`, `next() async`, `skip() async`, `answerPain(Bool) async`, `toggleOption(String)`, `back()`, `quickExit() async`, `refreshQuestions()`, `addNote(String) async -> Bool`, `addVoiceNote(fileName:) async -> VoiceNoteOutcome`. Pure run logic in `QuestionFlow` (BoopKit `Ritmus/QuestionFlow.swift`): `index`, `value` (clamped 1…10), `answers`, `showsPainGate`, `next()/skip()/painNo()/painYesTapped()/back()`, `values`, `askedItems`, `shownItems`, `pain`, `painRegions`, `painIntensity`, `cravingKinds`.
Questions: `CheckinFlow.questions(env:date:slot:)` → `CheckInQuestions.questions(slot:today:lastForSlot:)` (BoopKit `Ritmus/CheckInQuestions.swift`): server plan cached per date (`ledger.plans[slot].items`) → last cached plan for the slot → built-in (`always = energy, mood, stress, body, mental, motivation, hunger, craving` + per slot: 06:30 `rested, soreness, pain`; 10:00 `digestion`; 14:00 `digestion, pain`; 20:00 `digestion, connection, day` with `day` skipped in the evening run). Items (key · label · 1/10 anchors · kind): energy Energia Üres/Tele; mood Hangulat Nagyon rossz/Nagyon jó; stress Feszültség Nyugodt/Túlfeszült (higher = worse); body Fizikai fáradtság Nagyon fáradt/Egyáltalán nem; mental Fejtisztaság Köd/Éles; rested Kipihentség; soreness Izomláz; pain Fájdalom (`.pain`: Nem/Igen gate → 12 region chips FEJ…EGYEB → intensity dial); motivation; hunger; craving Sóvárgás (`.craving`: dial + 4 kind chips EDES/SOS/ZSIROS/BARMIT); digestion; connection; day. All scales are integers 1–10, dial starts at the day's last answer (`CheckInQuestions.startValue`) else 5.
Steps: (1) open (cover, clock decides `CheckInMoment.moment(at:)`: <10:00 reggel `06:30`, ≤14:30 délben `10:00`, else délután `14:00`; catch-up fixes day+moment); overwrite notice on item 0 if slot already done („A délit már kitöltötted 12:40-kor — felülírod?”); `env.refreshPlans(date)` then `refreshQuestions()`. (2) per item: dial → *Tovább* (`next`) / *Kihagyom* (`skip`) / back arrow or left-edge swipe (`back`) / „Most csak ennyi” from 2nd item (`quickExit`, hidden in catch-up). Last item button = „Kész”. (3) `save(quickExit:)`: capturedAt = `env.clock()` (catch-up: `moment.time(on: date)`), moment/date re-derived from capture time, `env.snapshot(at:)` (Health: hr, hrv, steps, sleep), builds `CheckInPayload(slot, values, pain, painRegions, painIntensity, cravingKinds, askedItems, adaptiveItem: nil, quickExit, snapshot)` + `LedgerCheckIn`; `try await env.capture(checkIn, payload:, date:)` = ledger `saveCheckIn` (pending) + `outbox.enqueue(OutboxItem(kind: .checkIn …))`, replacing same-slot queued items (RitmusEnvironment.swift:547). Disk failure → `saveProblem` „Nem sikerült elmenteni a telefonra. Próbáld újra.”. (4) `settle`: `env.deliver(id)` (`outbox.flush`); online → `env.checkInLine(date:slot:)` = Boop's sentence (`.line`); offline → `.offline(calmLine)`; model rested → `.none`. (5) payoff; optional note → `addNote` re-captures with `kind: .checkInNote` (same id), or `addVoiceNote` queues a `.voice` outbox item. Offline-first: the Napló shows the check-in immediately from the ledger (pending → „még a telefonon” in `VKCheckInDetail`, dashed dot elsewhere); `RefusedRow`/`env.refusal(forCheckIn:)` offers *Újra* when the server refused.

### 5.2 Evening close
`EsteView(env:brief:date:onClose:)` + `EsteFlow` (`Boop/Ritmus/EsteView.swift`, `EsteFlow.swift`): phase `.questions` (the 20:00 plan set via `CheckinQuestionScreen`, trailing label „ESTE · HH:mm” / „PÓTLÁS · ESTE”) → `.page`: energy now, goal outcome (`done|partial|no` = Sikerült/Részben/Nem + Boop's own `planGoals`), „A nap mérlege” 1–10 (`balance`, required: `canClose = balance != nil && !delivering`), *Mesélj* (voice/typed → `Journal` typed/heard/recording), *Lezárom a napot*. Writes ledger close (pending), queues close + journal (+ relink) in the outbox; Boop's sentence online, `offlineLine` offline; closed day opens on summary (`showsSummary`), *Módosítom* reopens. Evening day = previous day before 04:00 (`EsteFlow.eveningDay`). Catch-up variant: `date:` set, stamped 21:00 (`esteCatchUpInstant`).

### 5.3 Journal note
Inline: `NaploJournalCard` draft (`@State draft`) → `saveJournal(env)` (NaploPage.swift:348): trims, guards empty/`saving`, `env.captureJournal(text:at: BoopClock.now())` (RitmusEnvironment.swift:332: outbox `.journal` item with `JournalPayload(text:)` rollbackOnFailure, then `ledger.addJournal(LedgerJournal(id:,capturedAt:,text:,pending:true), date:)`, `sendSoon()`); clears draft, `typing=false`; failure → `journalProblem`. Long form: `JournalSheet` (QuickSheets.swift:272; „Egy sor is elég…”, `VWhenRow` „Melyik nap” → `whenResolved`; `VKSheetFoot` „Mentem”; toast „Naplóba írva”). Past-day „Hozzáírás” goes to the sheet (it has the day chooser; the sheet does not preselect the Napló's day — `WhenChoice` default).

### 5.4 Catch-up (from the Napló)
Pill „Pótlom” → `NaploFourCover` → check-in cover with `CheckinFlow.CatchUp(date:moment:)` (eyebrow `catchUpLabel(date:moment:today:calendar:)` „PÓTLÁS · TEGNAP · DÉL", subtitle „Ahogy akkor voltál.", no quick-exit) or `EsteView(date:)`. Saved at the moment's own clock time on that day; Health snapshot at that instant. Window: today passed moments, or past days up to 7 days back (`DayFour.catchUpDays`, `NaploCatchUps` for the old sheet).

### 5.5 Day markers and water
Marks: §2.6. Offline-first via outbox `OutboxKind.dayMarker` (group `daymark|day|kind`), phone copy in `DayMarksStore` (`day-marks.json`); `refreshDayMarks()` merges server values except keys still queued or written after the read started (`dayMarkGeneration`/`dayMarkWrittenAt`). Water is direct server write (not offline-safe).

## 6. AI content on the page
- **Boop a napról** (past days): server-written day evaluation, `DayReview{good, next, chips[label,tone]}` from `DayReviewStore` (wire `DayReviewClient.evaluation(date)`, cached via `ServerCache`); text only, no actions.
- **A heted** row title = `store.current?.memoir?.title` (AI weekly memoir headline).
- Inside the check-in cover (not on the page): Boop's line after saving (`env.checkInLine`), mood hero, insights; evening close: Boop's sentence (`env.refreshCloseLine`). No chat input on the page; the global Boop bar (`askBoopAccessory`) is shell-level.

## 7. Reusable building blocks (call these, don't re-implement)

Pure builders / state (BoopKit, `BoopCore`):
- `DayFour.build(date:today:checkIns:closed:now:calendar:) -> [DayFour.Moment]` (`Ritmus/DayFour.swift:~33`); `Moment{slot,title,state}`, `State{.done(time:energy:), .missed(catchUp:), .upcoming(opensAt:), .now}`; `DayFour.catchUpDays = 7`, `eveningFrom = 18*60`.
- `NaploDays`: `range(endingOn:count:)`, `days(from:to:)`, `week(containing:)`, `span = 14`, `ratingWords`, `rows(closes:checkIns:from:to:)`, `weekEntries` (`Ritmus/NaploDays.swift`).
- `NaploNumbers(kaja:stressToday:stressHistory:gymMinutes:sportMinutes:steps:stepsGoal:)`, `.latestStress(_:)`, `.gymMinutes(_:)`, `.sportMinutes(_:)`, `Tone` (`Ritmus/NaploNumbers.swift`).
- `NaploCatchUps.compute(...)`, `catchUpLabel(date:moment:today:calendar:)`, `esteCatchUpInstant(on:calendar:)` (`Ritmus/NaploCatchUps.swift`).
- `CheckInMoment` (`reggel/delben/delutan`, `.slotId`, `.time(on:calendar:)`, `.catchUpName`, `moment(at:calendar:)`) (`Ritmus/CheckInSlot.swift`); `CheckInQuestions`, `QuestionFlow`, `LedgerCheckIn`/`LedgerJournal`/`LedgerClose`/`DayLedger` (`Ritmus/DayLedger.swift`: `checkIns, close, journal, plans, curvePoints`), `DayMarkKind {.caffeine,.alcohol}`, `DayMarksStore.counts(day:)`, `DayMarkerPayload`.
- `DayReviewStore.review(for:)/load(_:)`, `AHetedStore` (`range`, `current`, `isDone`, `steps(hasHeti:)`, `done(hasHeti:)`), `MorningStore.brief` / `brief(for:)`, `KajaDay`, `EtelStore.loadDay/addWater`.
App-level (Boop target):
- `NaploWeek.days/shift/hasEntry`, `NaploWeekDay`, `NaploWeekStrip(days:onPick:onWeek:hue:markWords:)` (NaploRows.swift:32-141; reused by Test tab with its own hue/words), `NaploDayAverages.build/previousDays`, `NaploDayAverage.versusWeek`, `naploOneDecimal`, `naploWater`, `naploGrouped`, `naploTime`, `NaploPage.ymd(_:calendar:)`, `NaploPage.entryMarks(env)`, `NaploPage.markWritable(_:today:)` (all `static`, internal), `NaploCatchUpModel.noon(_:calendar:)`, `NaploDate.label(_:today:calendar:)` (NapokTab.swift), `EdzesFulBuild.dateLine(_:)`.
- `RitmusEnvironment`: `today`, `day(of:)`, `ledger.ledger(for:)`, `ledger.lastCachedPlan`, `dayMarks.counts(day:)`, `marksTick`, `stepDayMark(_:by:day:)`, `setDayMark`, `refreshDayMarks()`, `refreshNaplo(force:)`, `captureJournal(text:at:)`, `capture(_:payload:kind:date:)`, `deliver(_:)`, `isWaiting(_:)`, `showsPending(_:date:)`, `refusal(forCheckIn:date:)`, `retry(_:)`, `checkInLine(date:slot:)`, `snapshot(at:)`, `refreshPlans(_:)`, `journalLines(on:)`, `calendar`, `clock`.
- Detail pieces: `VKCheckInDetail(heading:pending:answers:note:snapshot:)`, `CheckinDone.answers(_:) -> [CheckInDetailAnswer]`, `CheckinDone.figures(_:)`, `CheckinDone.slotName(_:)`, `CheckinFlow.clock(_:_:)`, `CheckinFlow.momentName(_:)`, `ClosedDayCard`/`EsteFlow.summaryRows(for:)`, `RefusedRow`.
- Row / card kit: `NaploRow(icon:hue:title:value:valueColor:accessory:a11y:onTap:)` with `NaploRowAccessory {.stepper(minus:plus:plusLabel:minusLabel:), .add(_:a11y:_:), .arrow, .ring(Double), .none}`; `NaploJournalCard`; `NaploPlaceholderCards`; `NapErtekelesCard(review:)`; `AHetedNaploRow(store:onOpen:)`.
- BoopDesign (`BoopKit/Sources/BoopDesign/Vilagos/`): `VKHeroPanel(tone: .naplo)`, `VKCalendarButton`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)`, `VKSceneCarousel(items:widthFraction:height:fullBleed:page:)`, `VKDialRing(value:max:word:hue:size:endLabels:valueText:accessibilityName:)`, `VKEyebrow`, `VKSectionTitle`, `VKTintCard(hue:strength:padding:)`, `VKButton(_:primary:icon:action:)` + `.vkHug()`, `VKGlyphDisc(icon:hue:size:art:)`, `VKCardBackground(radius:)`, `.vkTint(_:at:strength:radius:)`, `VKSkeletonList(_:heights:)`, `VKSheetFrame`, `VKPressStyle`, `.vkSheetStyle()`, `.vkSceneFade()`, tokens `VK.*`, `VKHue` (`.terheles`, `.alvas`, `.kaja`; strong/light), `VKTab` (`.ma .naplo .edzes .test`). Check-in kit: `CheckinQuestionScreen`, `CheckinDial`, `CheckinFigure`, `CheckinPalette`, `CheckinMeshGround`, `ChipFlow`, `VKChip`, `VKCloseButton`.

## 8. Preview / fixtures (DEBUG; launch `xcrun simctl launch <sim> io.mrkuhne.boop <args>`)
- Base: `-preview shell` (signs in a local preview user; Ritmus env from `RitmusEnvironment.preview`, `PreviewTransport`), `-vtab naplo` (opens the tab), optional `-boop.appearance light|dark`.
- Data in the ledger: the preview ledger starts EMPTY unless `-previewOpen checkin*|este*` (clock 16:02 / 21:32) or `-previewPhase napkozben|este` — these seed today's 06:30 + 10:00 check-ins (energy 7/6, mood 8/7, stress 3/5, body 7/6, mental 8/6, hunger 7, a note on the 10:00 one, Health snapshots). `-previewOpen esteDone` additionally seeds goal + close + journal line (also `-previewOpen este` seeds the goal).
  - Rich Napló: `-preview shell -vtab naplo -previewPhase napkozben` (4-moment scene with 2 done + Délután open-ish/«most» depending on real clock; averages carousel; Boop line absent) or `-previewPhase este` (all but the evening done → *Most kitöltöm · Este* at the faked clock? — clock is only faked by `-previewOpen`; `-previewPhase` only seeds data, the clock is the real one, so the „most” moment follows the device time).
  - Deterministic: `-preview shell -vtab naplo -previewOpen esteDone` (clock 21:32, close done, three seeded entries; note: also opens the Este cover on launch — dismiss it).
- Napló-specific: `-naploDay yyyy-MM-dd` (opens that day via `pick`), `-naploScroll manual|auto` (scrolls to the section after 0.9 s), `-naploCalendar YES` (opens the calendar sheet).
- States: `-previewOffline YES` (everything stays pending: dashed/„még a telefonon", journal `icloud.slash`, steppers still work locally); `-previewRefuse YES` (server 400s: refused rows with Újra); `-holdLoading YES` (Ma/Kaja/Testadatok skeletons only — NOT Napló); `-previewAHeted naplo` (the A heted row entry point; `page|reward|empty|offline` open A heted over Ma); env-nil skeleton state can only be seen very early at launch (no flag).
- Catch-up / past day: `-previewOpen checkin -previewCatchup YES` (check-in as yesterday's dél catch-up); `-naploDay <yesterday>` shows missed moments with „Pótlom” pills (ledger empty for that day unless seeded); `-previewOpen naploDay` opens the legacy day sheet (PÓTLÁS block) — not this page; `-previewWhen tegnap` for the journal sheet.
- Related quick sheets: `-previewOpen journal|supplements|sport|water` (open the target sheet from the shell).
- Food/automatic rows use the preview food/brief transport (invented numbers); Kaja score, steps, session come from `PreviewTransport`'s brief.

## 9. Accessibility to keep
- Header trait on „Napló” title, `VKEyebrow`, section titles; `NaploFourScene` moments are combined elements with explicit labels (`a11y(m)`: „Reggel: kész 07:20-kor, energia 7”, „…kimaradt, pótolható”, „…most kitölthető”, „…18:00-tól”) and `.isButton` only when done; big count `.combine`; „Most kitöltöm” has a hint.
- Week strip: container „A hét napjai” with custom actions „Előző hét”/„Következő hét”; each day „H 7. Ma. Van bejegyzés.” + `.isSelected` trait; future days disabled; strip capped at `.xxLarge`.
- `NaploRow`: whole row is one accessibility element with explicit `a11y` text; stepper/add controls exposed as accessibility actions (`plusLabel` „Egy csésze hozzáadása”, `minusLabel` „… levonása”, `a11y` „Két deci víz hozzáadása”); icon `accessibilityHidden`; at accessibility type sizes the value wraps under the title (`isAccessibilitySize`), accessory capped at `.xxxLarge`, icon at `.xxLarge`.
- Carousel slides have a full spoken summary (title, day mean, vs-week line, four moments); `VKSceneCarousel` and the four-moment grid fold to vertical/2×2 at accessibility sizes.
- Journal field label „Napló sor”, pending icon label „Még nincs elküldve”; `markNote` is `.updatesFrequently`; keyboard toolbar „Mentés”/„Kész”; `.scrollDismissesKeyboard(.interactively)`.
- Check-in cover: progress „N. kérdés a M-ből”, back/close labels, dial label, swipe-from-edge back, VKChip toggles with selection haptic, tight-layout fallback at AX1+ on short screens.
- Never emoji; no „Mezo” in visible strings; reduced motion respected in kit components.

## 10. Traps (easy to lose in a rewrite)
1. **`selected == nil` means today.** All "isToday" logic keys off `day == env.today`; a rewrite that stores a concrete date loses auto-rollover at midnight.
2. **Past-day rules** are scattered: `onNew`/Kiegészítők/inline journal field are today-only; mark steppers only within `markWritable` (today..today-7); „Pótlom” only ≤7 days back; `NapErtekelesCard` only for non-today; titles switch to „… ezen a napon”/„Bejegyzések”. Water „+2 dl” is NOT day-gated (writes to the selected past day via `etel.now`).
3. **Last-answer-wins slots:** four-moment/averages use the newest check-in per slot; `NaploCheckinSummary` (dead on this page) merges newest per item. Evening 20:00 is done by a check-in OR a close; „Új bejelentkezés” cover opens as the clock's moment (never `20:00`; CheckInMoment has only 3 values).
4. **`.este` vs `.checkin` routing for Pótlom is by slot string** (`CheckInMoment.allCases.first{slotId==slot}` else Este). Today before 04:00 the evening belongs to yesterday inside `EsteFlow`, not the page.
5. **Two presentation mechanisms:** shell covers/sheets via `openPick` (check-in, este, quick sheets) vs NaploPage's own `.fullScreenCover(item: $catchUpCover)` and `.sheet(isPresented: $calendarOpen)`. Keep catch-up local (it needs the day) and everything else through `openPick`; never present from inside a pushed page (boop-ios.md §9).
6. **Stale async results:** `pick()` must reset `kaja`, `pastBrief`, `markNote`; `loadFood`/`loadPastBrief` drop late answers; `.task(id:)` keys include `env`, `selected`, `dayReviews` — re-create them or the review/food never load.
7. **`env.marksTick` read** (`let _ = env.marksTick`) is what redraws mark rows; dropping it freezes the counts. `dayMarks.counts(day:)` returns nil for „never set” (shows „– csésze”), different from 0.
8. **Offline semantics:** check-ins, journal, marks, close are outbox-backed (instant ledger write, `pending` flag, rollback on failure); water is online-only and optimistic-with-undo. Don't turn water into an outbox write or marks into direct calls.
9. **Voice-note journal lines have `text == nil`** and are filtered out; pending lines show the `icloud.slash` badge; `NaploJournalCard` only reads the phone ledger (server-only journal lines for older days appear only after `refreshNaplo` merges them; `NaploCatchUpModel.mergedLines` is the old sheet's extra path).
10. **`refreshNaplo` is throttled to 5 min** (use `force: true` for a pull-to-refresh style action; none exists today). 14-day window only.
11. **Stress colouring** needs ≥3 history days; tone words are part of the contract; Edzés „tervezett”/„0 perc” fallbacks, Kaja „még zárva” vs „nincs pontszám” vs „–” all matter (never show 0 for missing).
12. **Keyboard toolbar** (Mentés/Kész) lives on the page `.toolbar(.keyboard)`; the bottom bar ignores the keyboard safe area, so inline journal needs the toolbar save.
13. DEBUG-only hooks (`-naploDay`, `-naploScroll`, `-naploCalendar`) and `.id("manual")/.id("auto")/.id("heted")` anchors are what review screenshots use.
14. Dead/legacy in this folder: `NaploCheckinSummary`, `NaploCatchUpBlock`, `NaploCatchUpModel`, `NaploJournalLines`, `NaploEmptyDayRow`, `NaploGymCover`, `NapokTab`, `NaploDayDetail`, `NaploMeals/NaploMealPhotos` are used only by the old day sheet / Nap room — a redesign of the tab does not need them, but a past-day "sheet" design must re-expose gym catch-up, „Lezárom a napot” door and meal photos if those functions are required (today they are not reachable from the Napló tab).
15. Hero panel `VKHeroPanel` uses `.padding(.top, -400)` to reach under the status bar; hero content has its own `padding(.top, 6)` and the page has no navigation bar.
