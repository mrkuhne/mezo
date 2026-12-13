# Audit 03 — Napló page + Test page (read-only, 2026-12-13)

Scope: the two tabs as mounted by `VilagosShell`. Paths relative to `ios/`. Anchors `file:line` verified in this worktree (code wins over the sibling `atlas-tengerszem` audits, which matched on every point I cross-checked). UI strings are Hungarian and must stay verbatim. `BK` = `BoopKit/Sources`.

**Reading guide.** Both pages are ONE `ScrollView` under a lit hero panel (`VKHeroPanel`) holding: calendar button · page name + date line · `NaploWeekStrip`. There is NO per-day sheet and NO pager on Napló (days switch in place); the day-sheet type (`NaploDayDetail`) exists but is only reachable from the legacy Nap room (§A3). Day selection is **local `@State` per tab** — it is NOT shared across Ma/Napló/Edzés/Test.

---

# A. NAPLÓ

## A1. Composition

| Item | Detail |
|---|---|
| Entry | `struct NaploPage: View` `Boop/Naplo/NaploPage.swift:10`. Mounted `Boop/Shell/VilagosShell.swift:86-87`: `NaploPage(onTab: select, onHeted: { push(.aHeted) })` inside `tabPage(_:)`; the tab sits in `NavigationStack(path: path(t))` (:51-61), nav bar hidden, `BarFloor()` overlay, `.navigationDestination(for: ShellPage.self)`. |
| Init params | `onTab: (VKTab) -> Void` (= `select`, sets `@SceneStorage("vtab")`), `onHeted: () -> Void` (pushes `ShellPage.aHeted` on the Napló stack). |
| Environment (all injected in `Boop/RootView.swift:103-122`) | `AHetedStore?` (A heted row), `RitmusEnvironment?` (`env`: ledger, outbox, dayMarks, clock, calendar; `Boop/Ritmus/RitmusEnvironment.swift:13`), `MorningStore?` (`brief` today, `brief(for:)` past), `DayReviewStore?` (`BK/BoopCore/Napertekeles/DayReview.swift:110`), `\.foodClient` (`FoodClient?`), `\.openPick` (`Boop/Capture/CaptureSheet.swift:54`, installed `Boop/Shell/ShellView.swift:173`), `\.scenePhase`. `TestadatokStore?` is read by `AHetedNaploRow`. |
| Page-local state | `etel = EtelStore()` (page-local copy; `Boop/Etel/EtelRoom.swift:35`, `.day: FoodDay?`, `.dayProblem`, `loadDay(food:now:)` :163, `addWater(_:) async -> String` :722) · `kaja: KajaDay?` · `selected: String?` (nil = today) · `pastBrief: Brief?` · `markNote: String?` · `draft`, `saving`, `journalProblem`, `@FocusState typing` · `calendarOpen` · `catchUpCover: NaploFourCover?` (:34-37). |
| Loading | `.task(id: env identity)` :60-65 → `refresh()` :146: parallel `loadFood()` (:154 water/kaja for the shown day), `env.refreshNaplo()` (`RitmusEnvironment.swift:712`, server merge of 14-day check-ins+closes into the ledger, 5-min throttle), `env.refreshDayMarks()` (`Naplo/NaploMarks.swift:50`), `loadPastBrief()` (:162). Second task :66-68: `dayReviews?.load(d)` for any past day. Re-refresh on `scenePhase == .active` (:69) and on `env.mealDraftsTick` (:70). |
| Selected date | `day(env) = selected ?? env.today` (:132). `pick(_:)` (:135): nil when picked == today; clears `pastBrief`, `markNote`, `kaja`; reloads food + past brief. Week strip: `NaploWeek.days(today:selected:hasEntry:)` (`Naplo/NaploRows.swift:34`); swipe/VoiceOver week jump `NaploWeek.shift(d, weeks:, today:)` (:47) never past today. Calendar sheet (:87-99): `VKCalendarSheet(selected:hue:.terheles, marks: Self.entryMarks(env), latest:)` → `pick(Self.ymd(picked, calendar:))`. Future days are disabled in the strip. |

## A2. Inventory (top → bottom; `NaploPage.swift` line = where it is placed)

Day `d = day(env)`, `isToday = d == env.today`, `ledger = env.ledger.ledger(for: d)` (`BK/BoopCore/Ritmus/DayLedger.swift:222`), `brief = isToday ? morning?.brief : pastBrief`.

| # | Element | Data (units) | Computed in | Shown when | Tap / gesture → exact call | Target |
|---|---|---|---|---|---|---|
| 1 | Calendar button `VKCalendarButton` (:180) | — | — | always; `.disabled(env == nil)` | `calendarOpen = true` | `VKCalendarSheet` (page `.sheet`) |
| 2 | Title "Napló" + date line (:181-186) | `EdzesFulBuild.dateLine(d)` „december 10., csütörtök" | `headDate` :200 | always | — | — |
| 3 | `NaploWeekStrip` Mon–Sun (:190; `Naplo/NaploRows.swift:77`) | per day: letter (H K Sze Cs P Szo V), day number, isToday/isSelected/isFuture, `hasEntry` (gold check disc) | `NaploWeek.days`; `hasEntry` = `NaploWeek.hasEntry(ledger)` (check-in OR close OR non-empty journal) | `env != nil` | tap day → `pick(id)`; horizontal drag (>50 pt) → `onWeek(±1)` → `pick(NaploWeek.shift(d, weeks:, today:))`; a11y actions „Előző hét"/„Következő hét" | in place |
| 4 | "Boop a napról" `NapErtekelesCard(review:)` (:218-220; `Boop/Napertekeles/NapErtekelesViews.swift:42`) | `DayReview`: `chips[(label,tone)]`, `good`, `next?` | `dayReviews?.review(for: d)` | `!isToday` and review exists | none | — |
| 5 | `NaploFourScene` "A nap négy bejelentkezése" (:221-233; `Naplo/NaploFourScene.swift:10`) | big `done` count / 4; 4 moments {slot 06:30·10:00·14:00·20:00, title Reggel·Délben·Délután·Este, state done(time, energy 1-10?) · missed(catchUp: Bool) · now · upcoming("10:00-tól"/"14:30 után"/"18:00-tól")}; open-moment line „A …i bejelentkezés most nyitva" | `DayFour.build(date:today:checkIns:closed:now:calendar:)` `BK/BoopCore/Ritmus/DayFour.swift:34` | always (env present) | done moment tap → local `selected = slot` toggles inline `VKCheckInDetail`; **Most kitöltöm** → `onNow(slot)` = `openPick(.cover(slot == "20:00" ? .este : .checkin))`; **Pótlom** pill → `onCatchUp(slot)` = `catchUpCover = NaploFourCover(date: d, slot: slot)`; **Új bejelentkezés** (today, no open moment) → `onNew` = `openPick(.cover(.checkin))` | shell `CheckinView`/`EsteView` cover; catch-up cover on the page (A3) |
| 6 | Inline check-in detail (inside 5, :223-226) | heading „SLOT · HH:mm", pending flag, `CheckinDone.answers(c)` → `[CheckInDetailAnswer(label,value,detail)]` (3-col grid), `note`, watch snapshot `CheckinDone.figures(c)` (HR bpm, HRV ms/„lejjebb", steps, sleep min) | `Boop/Ritmus/CheckinDone.swift:237/261/268`; `env.showsPending(c, date:)` `RitmusEnvironment.swift:356` | a done moment selected | — | — |
| 7 | `NaploAverageCarousel` "A napod átlaga" (:234-237; `NaploFourScene.swift:~120`) | per answer energy/mood/stress(„Feszültség")/body: `day` mean 0-10 (1 decimal hu), `week` mean of previous 7 days, `moments[4]` (Int?), `versusWeek` text+good flag | `NaploDayAverages.build(day:previous:)` + `.previousDays(d)` (`Naplo/NaploDayAverages.swift:27,53`) | only answers with ≥1 value that day (empty array → section absent) | swipe carousel | — |
| 8 | A heted row `AHetedNaploRow` (:238 / :172; `Boop/AHeted/AHetedEntry.swift:95`) | `store.range`, memoir title, dial `done/steps` or „kész" | `AHetedStore` | `aHeted != nil` (also shown in the env==nil placeholder) | `onOpen` = `onHeted` → `push(.aHeted)` | `AHetedPage` pushed on Napló stack |
| 9 | Section "Kézi rögzítés" (/ „· ezen a napon") `.id("manual")` (:240) | — | — | always | — | — |
| 10 | Víz `NaploRow` (:261-268) | `etel.day.consumed.water` ml / `targets.water` ml → `naploWater()` „1,2 l"/„600 ml"; „–" / „most nem elérhető" | `etel.day` (FoodDay) | always | **+2 dl** `.add` → `Task { markNote = await etel.addWater(200) }`; hidden while `etel.day == nil` | writes via `FoodClient.water`; note text shown under rows |
| 11 | Koffein row (`markRow` :282) | `env.dayMarks.counts(day:)[.caffeine]` cups („csésze"), 0…30 | `DayMarksStore` | always | stepper −/+ → `Task { try await env.stepDayMark(.caffeine, by: ±1, day: d) }` (`NaploMarks.swift:10`); failure → `markNote = "Most nem sikerült elmenteni — próbáld újra."` | outbox (`DayMarkerPayload`) |
| 12 | Alkohol row | same, `.alcohol`, unit „ital" | same | always | same, `kind: .alcohol` | same |
|  | (write gate) | `NaploPage.markWritable(d, today:)` :298: day ≥ 7 days back and ≤ today; else no stepper (read only) | | | | |
| 13 | Kiegészítők row (:272) | „mai adagok" | — | **today only** | `openPick(.quick(.supplements))` | shell `SupplementsSheet` |
| 14 | Sport rögzítése row (:275) | — | — | always | `openPick(.quick(.sport))` | shell `SportLogSheet` |
| 15 | `markNote` footnote (:277) | String? | `@State` | non-nil | — | — |
| 16 | Section "Mai bejegyzések"/"Bejegyzések" + `NaploJournalCard` (:242-246; `Naplo/NaploCards.swift:35`) | lines `[LedgerJournal(id, capturedAt, text?, pending)]` newest first, non-empty only; `naploTime()` HH:mm; pending → `icloud.slash` | `ledger.journal` | always | today: TextField (`draft`, 2–6 lines) → **Mentés** `Task { await saveJournal(env) }` → `env.captureJournal(text:at: BoopClock.now())` (:348); **Másik napra** → `onLonger` = `openPick(.quick(.journal))`; past day: **Hozzáírás** → same `openPick(.quick(.journal))`; keyboard-bar Mentés/Kész (toolbar :101-111); empty copy „Ma még nincs napló-sor." / „Erre a napra nincs napló-sor." | shell `JournalSheet` |
| 17 | Section "Automatikus" `.id("auto")` (:248) | — | — | always | — | — |
| 18 | Lépés row (:302 `autoRows`) | `brief.day.steps` / `stepsGoal` (default 8000), `naploGrouped()` „8 000"; `.ring(steps/goal)` | `numbers(env,day:,brief:)` :363 → `NaploNumbers` (`BK/BoopCore/Ritmus/NaploNumbers.swift:5`) | always; text „–" while `brief == nil` (loading), „nincs adat" when brief loaded w/o steps | — | — |
| 19 | Edzés row | `n.edzes` min (finished gym: `doneMinutes ?? minutes`), else „tervezett" if a session is planned, else „0 perc" | `NaploNumbers.gymMinutes(brief.day.session)` | always | `onTab(.edzes)` | switches to Edzés tab |
| 20 | Kardió row | sum of finished `brief.day.sport` min (`NaploNumbers.sportMinutes`), „0 perc" if none | | always | — | — |
| 21 | Stressz row (`stressRow` :324) | latest check-in STRESS 1-10 → „N / 10"; tone worse/better/neutral vs mean of up to 7 earlier days (band ±2.0, needs ≥3 days) → words „magasabb a szokottnál" / „alacsonyabb a szokottnál" / „a szokott szinten"; colour `VK.worse`/`VK.better` | `NaploNumbers.latestStress`, `.Stress` | always; „nincs bejelentkezés" if none | — | — |
| 22 | Kaja-pontszám row | `kaja.score` 0-100 `.ring`; „még zárva" if `kaja.locked`; „nincs pontszám"; „–" before load | `food.kajaDay(on: when, week: false)` (:157), `when` = now (today) or noon of d | always | — | — |
| 23 | Placeholder (env nil) | `VKSkeletonList("Töltöm a naplódat", heights:[140,140,140])` (`NaploCards.swift:~108`) + A heted row | — | `env == nil` | — | — |

Not in the page (present only in the day sheet, §A3): energy-curve card, close summary (`ClosedDayCard`), meal photos, PÓTLÁS block, journal "A nap sorai".

## A3. Sub-pages / sheets / covers

| Type | How opened (exact) | Reusable as-is? |
|---|---|---|
| `CheckinView(env:catchUp:onClose:)` (`Boop/Ritmus/CheckinView.swift:11`) | today: `openPick(.cover(.checkin))` → `router.open` → `ShellView` fullScreenCover (`Shell/ShellView.swift:~205`); catch-up: `catchUpCover` `fullScreenCover(item:)` on NaploPage (:73-85) with `CheckinView(env:, catchUp: .init(date:, moment:))` | Yes, view-agnostic (own full-screen flow). Catch-up cover is page-private: lift `NaploFourCover` + the cover builder |
| `EsteView(env:brief:date:onClose:)` (`Boop/Ritmus/EsteView.swift:23`) | `openPick(.cover(.este))` or catch-up cover with `date` | Yes |
| `VKCalendarSheet` | page `.sheet(isPresented: $calendarOpen)` + `.vkSheetStyle()` (`BK/BoopDesign/Vilagos/VKCalendar.swift:24`, `init(selected:hue:marks:latest:onPick:)`) | Yes (kit) |
| Quick sheets `JournalSheet`, `SupplementsSheet`, `SportLogSheet` | `openPick(.quick(.journal/.supplements/.sport))` — enum `QuickLog` (`CaptureSheet.swift:27`: water, supplements, sport, weight, sleep, journal) → `ShellView.quickSheet` (:100) | Yes; any skin just calls `openPick` |
| `AHetedPage` | `onHeted()` = `push(.aHeted)` | Yes |
| Edzés tab | `onTab(.edzes)` | Yes |
| `NaploDayDetail(env:date:)` (`Naplo/NapokTab.swift:~145`) — the "day sheet" | NOT opened by `NaploPage`. Reached from `NapokTab` (`NapRoom.swift:71` `NapokOnlyRoom`, `Nap/MaiView.swift:174`) and DEBUG `-previewOpen naploDay` (`ShellView`: `previewNaploDay`) | Yes standalone: needs `RitmusEnvironment` + `\.trainClient`, `MorningStore`, `DayReviewStore`, `\.foodClient`, `\.workoutFolder`. Contains: `NaploCatchUpBlock`, `NapErtekelesCard`, `ClosedDayCard(rows: EsteFlow.summaryRows(for:), quote: EsteFlow.quote(...))`, `NaploDayEnergy` (`VKEnergyCurveCard` + `VKCheckInDetail`), `NaploJournalLines`, `NaploMealPhotos` (`NaploMeals.load(food:date:calendar:)`), gym catch-up `NaploGymCover`→`WorkoutAsPlannedSheet`. **If Horizont wants a day detail it must mount this itself.** |
| `NaploCatchUpModel` (`Naplo/NaploCatchUp.swift:10`) | `NaploCatchUpModel(env:date:train:morning:liveWorkoutFile:)`, `await load()`, `recompute()`; props `catchUps`, `doneSlots`, `journalLines`, `brief`, `gymTitle`, `gymTemplateId`, `loading` | Yes (pure model) |
| `NapokTab` list (14 days) | `NaploDays.rows(...)` `BK/BoopCore/Ritmus/NaploDays.swift:56` | Data builder reusable; the view uses `nk*` (Napkelte) styling |

## A4. States

| State | Detection | Show | Preview flag |
|---|---|---|---|
| Not signed in / env nil | `env == nil` | `NaploPlaceholderCards` skeleton + hetedRow; calendar disabled | — |
| Loading food | `etel.day == nil && etel.dayProblem == nil` | water „–", no +2 dl; kaja „–" | — |
| Food error / offline | `etel.dayProblem != nil` | water „most nem elérhető"; kaja „nincs pontszám" | `-previewOffline YES` (DEBUG, shared) |
| Brief loading / missing | `brief == nil` for the day | steps „–" vs „nincs adat" | — |
| Empty day | no check-ins | scene shows 0/4, moments missed/upcoming; averages absent; journal empty copy | — |
| Past day | `selected != nil` | review card; no new check-in/supplements; journal read-only + Hozzáírás; stepper only within 7 days | `-naploDay yyyy-MM-dd` |
| Future day | strip disabled | cannot select | — |
| Pending/offline writes | `LedgerCheckIn.pending`, `LedgerJournal.pending` | detail header „még a telefonon", journal `icloud.slash` | — |
| Write failure | `markNote`, `journalProblem` | Hungarian retry line | — |
| HealthKit | Napló reads no HealthKit directly (steps via server `Brief`); no permission UI on this page | — | — |

Other DEBUG flags in code (not all in README): `-naploScroll manual|auto` (:57), `-naploDay`, `-naploCalendar YES` (:101), `-vtab naplo` (`VilagosShell.swift` `applyPreview`), `-previewAHeted naplo`, `-previewOpen naploDay|checkin|checkinDone|este|esteDone|journal|…` (README :71-85), `-previewCatchup YES`.

## A5. RE-SKIN SEAMS — Napló

The page body is one 300-line view whose data work is in **file-private funcs and pure builders**. A new skin keeps the same `@Environment` set and either (a) copies the state + private funcs below, or (b) lifts them into an `@Observable NaploDayModel`.

**Reusable pure builders / models (call as-is, no view dependency):**

| Seam | Signature / key properties (units) | Anchor |
|---|---|---|
| `DayFour.build` → `[DayFour.Moment]` | `Moment{slot,title,state}`; `State = .done(time: Date, energy: Int?)/.missed(catchUp: Bool)/.upcoming(opensAt: String)/.now`; `catchUpDays = 7`, evening opens 18:00 | `BK/BoopCore/Ritmus/DayFour.swift:34` |
| `NaploDayAverages.build(day:previous:)` → `[NaploDayAverage]` | `id,title,higherIsWorse,moments:[Int?](4),day:Double?(0-10),week:Double?,versusWeek:(text,good)?` | `Naplo/NaploDayAverages.swift:27`; `.previousDays(_:)` :53; `naploOneDecimal` |
| `NaploNumbers.init(kaja:stressToday:stressHistory:gymMinutes:sportMinutes:steps:stepsGoal:)` | `kaja:Int?(0-100) stress:{value 1-10, tone, baseline}? edzes:Int?(min) kardio:Int?(min) steps:Int? stepsGoal:Int` + statics `latestStress`, `gymMinutes`, `sportMinutes` | `BK/BoopCore/Ritmus/NaploNumbers.swift:5` |
| `NaploCheckinSummary(_ checkIns)` | newest value per item energy/mood/stress/body/mental (1-10), `time`, `count` | `Naplo/NaploCards.swift:8` (currently unused by the page — available) |
| `NaploWeek.days/shift/hasEntry`, `NaploWeekDay` | day id, letter, number, flags | `Naplo/NaploRows.swift:19-72` |
| `NaploDays.days/week/range(endingOn:count:)/rows/sources` | date string arithmetic (UTC Gregorian, `yyyy-MM-dd`) | `BK/BoopCore/Ritmus/NaploDays.swift` |
| `NaploPage.ymd`, `.entryMarks(env)`, `.markWritable(d,today:)` | `static` (callable without the view) | `NaploPage.swift:117,123,298` |
| `NaploCatchUpModel` | see A3 | `Naplo/NaploCatchUp.swift:10` |
| `CheckinDone.answers/figures/slotName`, `CheckinFlow.clock`, `env.showsPending` | detail-grid data | `Boop/Ritmus/CheckinDone.swift:237-268` |
| `naploWater(ml)`, `naploGrouped(n)`, `naploTime(date,calendar:)` | formatters | `NaploRows.swift:~258`, `NaploPage.swift:~387` |

**View-private actions that need lifting** (all in `NaploPage`): `pick(_:)` :135 (selection + state reset), `refresh()` :146, `loadFood()` :154 (kaja + etel day, stale-answer guard `if day(env) == d`), `loadPastBrief()` :162, `mark(_:_:delta:day:)` :339 (→ `env.stepDayMark`), `saveJournal(_:)` :348 (→ `env.captureJournal(text:at:)`), `numbers(_:day:brief:)` :363 (stress history = last 7 days `NaploDays.range(endingOn:d).from…d`), the `water` tuple (:255) and `etel.addWater(200)`. The two `.task(id:)` blocks (:60-68) and the `scenePhase` / `mealDraftsTick` observers (:69-70) must be reproduced.

**Embeddable subviews unchanged:** `NaploWeekStrip` (also used by Test; params `days,onPick,onWeek,hue,markWords`), `NaploRow` + `NaploRowAccessory` (.stepper/.add/.arrow/.ring/.none), `NaploFourScene` (takes `moments, calendar, checkIns, detail:(LedgerCheckIn)->AnyView, onNow, onCatchUp, onNew`), `NaploAverageCarousel(items:)`, `NaploJournalCard(lines:calendar:draft:typing:saving:problem:onSave:onLonger:isToday:)`, `NapErtekelesCard(review:)`, `AHetedNaploRow(store:onOpen:)`, `VKCheckInDetail`, `VKCalendarSheet`, `VKEnergyCurveCard`, `VKDialRing`, `VKSceneCarousel`. These use `VK*` glass/kit styling — a new skin re-styles by writing its own views over the same data.

**Actions to invoke from a new view:** `openPick(.cover(.checkin))`, `openPick(.cover(.este))`, `openPick(.quick(.journal|.supplements|.sport|.water|.weight|.sleep))`, `onTab(.edzes)`, `onHeted()`, `try await env.stepDayMark(kind, by:, day:)`, `try await env.setDayMark(kind,count:,day:)`, `try await env.captureJournal(text:at:)`, `await etel.addWater(200)`, `await env.refreshNaplo(force:)`, `await dayReviews?.load(d, force:)`.

## A6. Body/anatomy
None on Napló. (Body-map vectors are used on Edzés/Sport — see §C.)

## A7. Traps — Napló
1. Day is **local to the page** (`selected`, nil = today). Not shared with Ma/Edzés/Test; a "shared day" must be introduced, not found.
2. The "day sheet" (`NaploDayDetail`) is legacy-only; the tab shows everything in place. Energy curve, close summary and meal photos are NOT on the page.
3. `env.marksTick` must be read in the view body (`let _ = env.marksTick`, :254) or steppers don't redraw.
4. Stale-answer guards: `kaja`/`pastBrief` are set only if the picked day still matches; replicate or flicker/wrong-day data appears (final review I-2).
5. `catchUpCover` is a page-level `fullScreenCover`; presentations must hang at page/shell level (boop-ios.md §9), never inside a card/carousel.
6. `NaploFourScene` hard-codes asset names (`kaja-ikon-morning/-checkin/-recovery/-evening`); `NaploAverageCarousel` uses `kaja-ikon-load/-react-good/-hrv/-yoga` and `VKDialRing`.
7. Water uses a page-local `EtelStore`; `addWater` does an optimistic local mutation with retry ref (`failedWater`) — keep one store per page instance.
8. Journal save is also in the keyboard toolbar (:101); the keyboard bar covers inline buttons.
9. `.padding(.horizontal, -16)` on the scene/carousel to go full-bleed out of the 16 pt column; `.padding(.bottom, 170)` for Boop bar + tab bar; `.id("manual")`/`.id("auto")` are scroll anchors for the preview flag.
10. Strings: Hungarian copy is embedded (stress words, empty lines); `nincs adat` vs `–` distinction is semantic (loading vs missing).

---

# B. TEST (body)

## B1. Composition

| Item | Detail |
|---|---|
| Entry | `struct TestTab: View` `Boop/Test/TestPage.swift:7` (stateful wrapper) → `struct TestPage: View` :124 (pure presentation over `TestState`). Mounted `VilagosShell.swift:94-97`: `TestTab(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) }, onWeight: { open(.room(RoomEntry(.suly), over: .test)) }, onTestadatok: { push(.testadatok(.page)) })`. |
| Environment | `TestadatokStore?`, `VitalsStore?` (`BK/BoopCore/Vitals/VitalsStore.swift:7`), `SulyStore?` (`BK/BoopCore/Suly/SulyStore.swift:35`), `RitmusEnvironment?` (only `weightTick`), `MorningStore?`, `HealthLink?` (`Boop/Connect/HealthLink.swift:10`), `RutinHub?`, `\.openPick`, `\.scenePhase`. |
| Loading | `.task(id: vitals != nil) { await vitals?.load() }` (reads HealthKit: 90 days of daily totals + 31 nights; 10-min throttle; **never at launch, only when the tab appears**), `.task(id: testadatok != nil)` → `testadatok?.load()` + nudge flag from `UserDefaults(TDNudge.key(userId))`, `.task(id: suly != nil) { await suly?.load() }`, `.onChange(ritmus?.weightTick) → suly.load(force: true)`, `.onChange(scenePhase == .active) → vitals.load()`. |
| Selected date | `pastDay: String?` (nil = today), `today` = `vitals.today` else `testDay(Date())` (:~104). `pick(_ date: Date?)` :96: dates ≥ today collapse to nil; for a past day loads `morning.brief(for:)` into `pastBrief`. Same strip/calendar chrome as Napló: `TestWeek.days(today:selected:weighIns:)` (:351) = `NaploWeek.days` with a gold→**green** `hue: .regeneracio` mark on days with a weigh-in (`suly.snapshot.logs.date.prefix(10)`). Calendar sheet :73: `VKCalendarSheet(selected:, hue: .regeneracio, latest: Date())` (no marks). |
| State building | `TestTab.state` (:109): `bodyInputs(vitals:suly:brief:today:past:)` (`Test/TestData.swift:17`) → `testState(inputs, load:, brief:, today:, sulyProblem:, sulyAge:)` (:110) → `TestState{hero, sleep, weight, groups}`. **`TestPage` receives only `TestState` + closures, so the whole page is already a pure function of one value.** Past day: Súly snapshot clipped by `sulyAsOf(_:day:)` (:35); vitals judged by `vitals.readings(on: today)`; sleep "last night" from the day's brief. |

## B2. Inventory

| # | Element | Data (units) | Computed in | Shown when | Tap → exact call | Target |
|---|---|---|---|---|---|---|
| 1 | Calendar button + "Test" + date line (`TestPage.hero` :180) | `dateLine = EdzesFulBuild.dateLine(selected)` | `TestTab` | always | `onCalendar` → `calendarOpen = true` | `VKCalendarSheet` |
| 2 | `NaploWeekStrip(hue: .regeneracio)` | Mon–Sun, mark = a weigh-in that day; VO words „Volt/Nem volt mérlegelés." | `TestWeek.days` | `!week.isEmpty` | `onPickDay` → `pick(testNoon(id))`; `onWeek` → `pick(testNoon(NaploWeek.shift(selected, weeks:, today:)))` | in place |
| 3 | Hero panel tone | `state.hero.tone` `VKHeroTone`: `.regeneracio` (all normal) / `.terheles` (something off) / `.nodata` | `testHero` `TestData.swift:118` | always | — | — |
| 4 | `TestSceneCarousel` (full-bleed, 450 pt, 3 scenes; `Test/TestScenes.swift:57`) `.id("sleep")` | order fixed `TestScene.allCases` = sleep, weight, body (`Test/TestScenesModel.swift:4`) | — | always | swipe | — |
| 4a | Scene **Alvás · tegnap éjjel** (`sleepTile` :87) | `Sleep.lastNight` „7 ó 12 p" (from minutes), `times` „23:10 – 06:22" (brief bedtime–wakeup), `status` (TestStatus: normál / rövidebb / hosszabb / tanulom n/need / nincs mérés), `score` Alvás 0-100 „N pont" (`dailyScores(brief)` kind `.alvas`), `nights:[Double?]` 14 nights in **minutes**, `band: ClosedRange<Double>` usual length (min) → `TestNightBars` | `testSleep` :143; `sleepReading(nights:serverLastNight:today:)` | always (shows „Nincs éjszaka" if none) | body button → `onSleep()`; **Részletek** `onSleep`; **Rögzítés** `onSleepLog` = `openPick(.quick(.sleep))`; zoom source `ShellPage.room(RoomEntry(.alvas))` | `AlvasRoom` pushed over Test tab (`Nap/AlvasRoom.swift`: segments Ma/Hét/Előzmények), sheet `SleepLogSheet` |
| 4b | Scene **Súly** (`weightTile` :114) | `goal` „Cél: 78 kg · fogyás" (or „Rutin: …"), `kg` trend kg „82,4" (hu), `pace` „−0,4 kg / hét" + `paceColor` + `paceUp` arrow, `latestKg`+`latestWhen` „Ma mérve/Tegnap mérve/N napja mérve", `latestDelta` „+1,3 kg a trendhez"/„pont a trenden", `toGoal` „Még 2,1 kg a célig"/„Elérted a célt", `note` offline/unreachable | `testWeight` :162; `weightReading(snapshot,today:)` `BK/BoopCore/Vitals/Body.swift:168/189` | always | body/Részletek `onWeight()`; **Mérés** `onWeightLog` = `openPick(.quick(.weight))`; zoom `ShellPage.room(RoomEntry(.suly))` | `SulyRoom` (`Boop/Suly/SulyRoom.swift:8`, segments Ma/Test/Napló) pushed; `WeightSheet` |
| 4c | Scene **Testadatok és célok** (`bodyTile` :160) | `hasData`: „Napi alap" `energy.baseKcal` kcal (`tdKcal`), goal pill (`TDGoalSummary(season:)`), source line „Tanult alap/Képlet szerint · mai keret N kcal", spark of `history.weeks[].appliedBaseKcal`, footnote (no goal · alvásigény · N adat hiányzik · age); skeleton while `store.loading`; else intro text | `testBodyScene(...)` `TestScenesModel.swift:22`, `tdMissing(...)` | always | body button → `onTestadatok()`; primary pill → `wizard ? onWizard : onTestadatok` („Kitöltöm lépésről lépésre"/„Megnyitom") | `TestadatokRoot(.page)` pushed; wizard cover |
| 5 | Egészségfigyelő `summaryCard` (:204) `.id("summary")` | `hero.headline`, `sentence`, `dial (normal, checked)` → `VKDialRing` „n/m" word „normál", `off:[String]` red chips (names of off-range values), `connect: Bool`, `loading` | `testHero` + `bodySummary(vitals:sleep:sparse:)` (`Body.swift:244`), text `bodySummaryText` | always (skeleton if `hero.loading`) | **Kapcsold össze** (`connect`) → `connecting = true` → `.connectCover(link, isPresented:)` (`Connect/ConnectCard.swift:52` → `ConnectFlow`) | HealthKit connect cover |
| 6 | `TDNudgeCard` (once-only) | — | `TDNudge.shouldShow(profile:hasGoal:seasonKnown:loaded:offline:done:)` (`Testadatok/TDShared.swift:70`) | `showNudge` | Start → `answerNudge(); wizard = true`; Later → `answerNudge()` (stores `UserDefaults TDNudge.key(userId)`) | wizard |
| 7 | Group carousels (`TestGroupCarousel` per `state.groups`) | 3 groups: `comp` Testösszetétel (Testzsír %, Izomtömeg kg — scale via `suly.snapshot.fatPct/leanKg`), `heart` Szív és légzés (Nyugalmi pulzus /perc, HRV ms, Légzésszám /perc, Véroxigén %), `other` Erőnlét és hőmérséklet (Csuklóhőmérséklet °C relative to usual, VO₂max ml/kg/perc). Metric: `id,icon,title(„… · 30 nap"/„· 90 nap"),value,unit,status,series:[Double?],band,hue,accessibility,measured` | `testGroups` :193, `vitalMetric` :~230, `sparseMetric` | each group; if no metric `measured` → one `VKCard` with `group.empty` copy | none (cards are not tappable) | — |

## B3. Sub-pages / sheets reachable

| Type | How opened | Reusable as-is? |
|---|---|---|
| `AlvasRoom` (via `NapView(initialRoom:.alvas)`) | `onSleep` → `open(.room(RoomEntry(.alvas), over: .test))` → `push(.room(e), on: .test)`; `ShellPage.room` zoom `vkZoomSource(ShellPage.room(RoomEntry(.alvas)))` | Yes, pushed as a shell page; skin only calls `onSleep` |
| `SulyRoom` | `onWeight` → `open(.room(RoomEntry(.suly), over: .test))` | Yes. Also has its own Ma/Test/Napló segments; `SulyStore` props: `snapshot, score, head, bmi, ageText, offline, problem, loading`, `load(force:)` |
| `TestadatokRoot(start: TDLayerStart, onClose:)` → `TestadatokPage(store:suly:onClose:onHeti:onWizard:)` (`Testadatok/TestadatokPage.swift:14/90`) | `onTestadatok` → `push(.testadatok(.page))`; `.het` starts on `HetiTanulasPage`; `.wizard` auto-opens wizard | Yes (self-contained; cards Cél, Tanult alap, Testadatok [Nem, születés, magasság, testzsír, aktivitás, horgony], Alvás, Kaja; sheets `TDEditSheet`, `TDGoalSheet`, `DietSettingsSheet`, `RhythmSheet`; `TDWizard`/`RutinWizardCover`) |
| Wizard cover | `wizard = true` → `fullScreenCover`: `RutinFeature.enabled && rutin` → `RutinWizardCover(launch: rutin.startLaunch(), hub:) { Task { await testadatok?.load() } }` else `TDWizard(store:suly:first:1,onClose:)` (TestPage.swift:62-70) | Yes; page-level cover, keep at tab level |
| Quick sheets | `openPick(.quick(.sleep))` → `SleepLogSheet`; `openPick(.quick(.weight))` → `WeightSheet` | Yes |
| `VKCalendarSheet` | `.sheet(isPresented: $calendarOpen)` | Yes |
| Connect cover | `.connectCover(link, isPresented: $connecting)` | Yes (HealthKit authorization lives in `ConnectFlow` → `HealthLink.requestPermissions()` `HealthLink.swift:~33`) |
| Heti tanulás | via `TestadatokPage` `onHeti` or `ShellPage.testadatok(.het)` (Ma's Monday card) | Yes |

(`Regeneracio`/`Súly`-score pages: `ScoreDetailPage(kind:)` is pushed from Ma, not from Test. There is no `Regeneracio` folder in `Boop/`; the `.regeneracio` name is only a hue/tone and `ScoreKind`.)

## B4. States

| State | Detection | Show | Flag |
|---|---|---|---|
| Health loading | `testLoad(vitals) == .loading` (`vitals == nil || !vitals.loaded`) | hero `loading` skeleton („Betöltöm…"); sleep status nil | `-holdLoading YES` (Testadatok skeleton only) |
| **HealthKit not connected / denied** | `vitals.unavailable` (read failed, nothing ever read) → `.unavailable` | hero „Nem látom az Egészség adataidat" + **Kapcsold össze** (`hero.connect`); tone `.nodata`; groups' metric cards `.none` | `-previewTest nohealth`, `-previewVitals none` |
| Calibrating | `VitalReading.calibrating` (have/need days) | status „Még tanulom · n/7 nap" (`TestStatus.learning`); hero „Még tanulom a szokásodat" when all calibrating | `-previewTest empty`, `-previewVitals calibrating` |
| No fresh reading | `.ready`, no summary | hero „Ma még nincs friss mérés" | — |
| Off-range | `summary.off` non-empty | hero tone `.terheles`, red chips, `status .worse(...)` | `-previewTest off`, `-previewVitals off` |
| Súly unreachable/offline | `suly.problem`, `suly.ageText` | weight `note` „A súlyodat most nem érem el." / „N órás adat, nincs net" | — |
| Testadatok loading / none / offline | `store.loading`, `store.profile == nil`, `store.offline`, `store.problem` | tile skeleton / intro text with wizard CTA; page: `TDSkeletonCard`s, `TDOfflineLine`, `problemCard` with *Újra próbálom* | `-previewTestadatok empty|nudge|page|wizard|het`, `-tdSheet goal|sex|…`, `-tdScroll body|sleep|kaja` |
| Past day | `pastDay != nil` | vitals via `readings(on:)`, Súly via `sulyAsOf`, "Alvás · tegnap éjjel" uses that day's brief; sleep `times`/`score` need `pastBrief` (nil until loaded) | `-testDay yyyy-MM-dd`, `-testCalendar YES` |
| Whole-page spike data | — | `TestState.preview("default"|"off"|"empty"|"nohealth")` (`Test/TestState.swift:~100`, DEBUG) | `-previewTest default|off|empty|nohealth` (bypasses all stores — ideal for skin screenshots), `-testScroll sleep|comp|heart|other` |

## B5. RE-SKIN SEAMS — Test

**The single best seam: `TestState` (`Test/TestState.swift:7`) is a plain value; `TestPage(state:…)` is presentation only.** A new skin = a new `TestPage` replacement receiving the same `TestState` + same closure set; `TestTab` (data + stores + covers) stays as-is. `TestState.preview(_)` provides ready fixtures for every state.

| Type | Key view-ready properties (units) | Anchor |
|---|---|---|
| `TestState.Hero` | `headline`, `sentence`, `dial:(normal:Int, checked:Int)?`, `off:[String]`, `tone: VKHeroTone`, `connect: Bool`, `loading: Bool` | `TestState.swift:8` |
| `TestState.Sleep` | `lastNight: String?` „7 ó 12 p", `times: String?`, `score: Int?` 0-100, `nights:[Double?]` (14, **minutes**, oldest first), `band: ClosedRange<Double>?` (min), `status: TestStatus?` | :18 |
| `TestState.Weight` | `kg` (trend, hu decimals), `pace` „−0,4 kg / hét", `paceColor`, `paceUp: Bool?`, `goal`, `series:[Double]` (30 d trend kg), `lastWeighIn`, `latestKg`, `latestWhen`, `latestDelta`, `toGoal`, `note` | :26 |
| `TestState.Group{id,title,empty,metrics}` / `Metric{id,icon,title,value,unit,status,series:[Double?],band,hue,accessibility,measured}` | 30-day series (RHR bpm, HRV ms, resp /min, SpO₂ %, wrist-temp °C delta) or 90-day sparse (body-fat %, lean kg, VO₂max) | :40-54 |
| `TestStatus{text,color,icon}` | factories `.normal .better .worse(_) .learning(have,need) .stale(_) .none` | :63 |
| `testState(...)`, `bodyInputs(...)`, `testLoad(_)`, `sulyAsOf`, `testNoon`, `testDay` | pure/`@MainActor` builders (stores in, value out) | `Test/TestData.swift:17,35,53,93,110` |
| `TestBodyScene` / `testBodyScene(baseKcal:targetKcal:learned:hasGoal:missing:needMin:ageText:)` | `base` „2 183"/„–", `sourceLine`, `footnote`, `wizard`, `primaryLabel` | `Test/TestScenesModel.swift:11,22` — the Testadatok scene's inputs read straight from `TestadatokStore` inside `bodyTile` (`energy.baseKcal/targetKcal/baseSource`, `profile`, `season`, `history.weeks[].appliedBaseKcal`, `sleep.targetMinutes`, `ageText`, `loading`) so a skin needs the store **in addition to** `TestState` |
| `TestTab` actions to keep | `pick(_ date: Date?)` :96, `answerNudge()` :37, `wizard`, `connecting`, `calendarOpen`; closures `onSleep/onWeight/onTestadatok` come from the shell | `TestPage.swift:7-122` |

**Embeddable subviews unchanged:** `TestNightBars(nights:band:hue:light:)` (Canvas, `TestPage.swift:~300`), `TestGroupCarousel(group:)` (`VKSceneCarousel` + `VKTrendCard(icon,title,value,unit,status,series,band,hue,accessibility)`, `BK/BoopDesign/Vilagos/VKChart.swift:84`), `NaploWeekStrip`, `VKDialRing`, `VKStatus`, `TDNudgeCard`, `TDSpark`, `TDPill`, `TDGoalSummary`, `TestActionRow`. `TestSceneCarousel` hard-codes zoom sources (`vkZoomSource(ShellPage.…)`) — keep them for the zoom transition, or drop (the push still works).

**Pitfalls for lifting:** `bodyTile` reads the store directly (not via `TestState`); the page needs `testadatok: TestadatokStore?` passed through (`TestPage` has the param). `VKHeroPanel(tone: state.hero.tone)` colours the whole head from state.

## B6. Body / anatomy assets (both pages and what they reach)

- **Napló and Test pages contain no human figure or muscle map.** Art on them is drawn icons: `kaja-ikon-morning/-checkin/-recovery/-evening`, `-load`, `-react-good`, `-hrv`, `-yoga`, `-journal` (Napló); `kaja-ikon-sleep`, `-weight`, `-target` (Test scenes), in `Boop/Assets.xcassets/Kaja/*.imageset` (also `-body-fat, -ecg, -heart-rate, -steps, -sleep-time, -deep-sleep, -trend, -supplements, -caffeine, -bed, …` are available).
- Body/muscle figure exists elsewhere as **vector paths, not asset images**: `BK/BoopDesign/Napkelte/BodyGeometry.gen.swift` (generated from MuscleMap, MIT, `NKBodyView {front, back}`), drawn by `NKBodyMap(heat,hue:,views:)` (`Napkelte/BodyMap.swift:92`; shape table `NKBodyMapShapes.tokenShapes` e.g. `chest-mid→chest`, `quad→quadriceps…`) and `VKMuscleMark(muscles:level:first:second:firstShare:crop:)` (`Vilagos/VKMuscleMark.swift`). Used by `Boop/Sport/Test/SportTest.swift:69`, `Edzes/*` (EdzesRoom, MezoHomeParts, MezoDetailPage, FinderDetail, NapiMozgasPage, WorkoutCeremonyDetails). **One unisex front/back figure; no male/female variants.**
- Sex in the profile: `TDProfile.sex` `"M"`/`"F"` (nil = not given) from `TestadatokStore.profile` (`BK/BoopCore/Testadatok`), edited in `TDEditor.sex` (`Testadatok/TestadatokSheets.swift:10-131`: `male = p?.sex != "F"`, saved `edit.sex = male ? "M" : "F"`) and the wizard (`TDWizard.swift:100,262`); shown in `TestadatokPage.swift:396` as „Nő"/„Férfi"/„Nincs megadva". It is currently used only for the energy calculation — **nothing picks art from it.** Onboarding also writes `BiometricProfileUpsertRequest.sex` (`BK/BoopCore/OnboardingModel.swift:42`). A Horizont figure with sex variants must read `testadatok?.profile?.sex` (default male when nil/unknown, same as the editor) and ship its own assets.

## B7. Traps — Test
1. `TestPage` is pure but `bodyTile` and `TestSceneCarousel` read `TestadatokStore` directly → a replacement must keep `testadatok` param.
2. Vitals are read only when the tab appears (`.task`) and on foreground; never at launch. `today` comes from `vitals.today` (empty until first load → falls back to `testDay(Date())`).
3. `pick` collapses any date ≥ today to nil; past days: sleep "last night" row empty until `pastBrief` arrives; Súly is clipped by `sulyAsOf` (rate computed from the trend only, `weeklyRate…` nil).
4. `.unavailable` takes precedence over an older scale reading so the page never says "all normal" without Health (`testHero` comment :119).
5. Zoom transitions: `vkZoomSource(ShellPage.room(RoomEntry(.alvas|.suly)))` / `.testadatok(.page)` must match the shell's `.vkZoomPage(p)` ids.
6. Calendar on Test passes no `marks`; the strip marks weigh-ins only (not sleep/vitals days).
7. Sleep minutes in `nights` are minutes, `band` also minutes; `TestNightBars` draws a missing night as a dotted stub, never 0 — keep that rule.
8. Hungarian copy and decimal commas: always go through `testNum/testKg/testSigned` (`hu_HU`), `tdKcal`.
9. Wizard cover is chosen by `RutinFeature.enabled`; keep both branches.
10. `-previewTest` returns before reading any store: good for visuals, but it hides data-wiring bugs — verify once with real stores/`-previewVitals`.

---

## Shared chrome notes
- Napló and Test heroes share: `VKCalendarButton`, title `.title2.bold` + `.subheadline` date (`VK.ink`, `VK.ink2`), `NaploWeekStrip`, `.background { VKHeroPanel(tone:) }` (Napló `.naplo`, Test `state.hero.tone`), 16 pt column, `VK.gap`, bottom padding 170 for the Boop accessory + tab bar. `NaploWeekStrip` caps Dynamic Type at `.xxLarge`; cards fold to stacks at accessibility sizes (`typeSize.isAccessibilitySize`).
- Any new tab body must keep: `.background(VK.ground.ignoresSafeArea())`, presentations at page level, `openPick` for shell sheets, and the `NavigationStack` pushes through the shell closures (never push inside the page).
