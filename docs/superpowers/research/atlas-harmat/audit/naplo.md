# Napló tab — functional audit (read-only)

Paths are relative to `ios/` unless absolute. `Boop/` = app target, `BoopKit/Sources/` = packages. Everything below was
read in code on branch `spike/atlas-harmat`; items I could not verify are marked UNVERIFIED.
(`ios/Rpg*` is a legacy duplicate target of the same code; ignore it.)

## 1. Entry & wiring

- Entry: `struct NaploPage: View` — `Boop/Naplo/NaploPage.swift:10`. Built in `Boop/Shell/VilagosShell.swift:87`
  (`case .naplo`) as `NaploPage(onTab: select, onHeted: { push(.aHeted) })`. The shell is a native `TabView`
  (`VilagosShell.swift:40`), one `NavigationStack` per tab (`paths[VKTab]`), `.toolbar(.hidden, for: .navigationBar)`.
  `VilagosShell` is hosted by `ShellView` (`Boop/Shell/ShellView.swift:137`).
- Init params:
  - `let onTab: (VKTab) -> Void` (`VKTab` = `.ma/.naplo/.edzes/.test`, `BoopKit/.../BoopDesign/Vilagos/VKChrome.swift:4`).
    Only use on the page: Edzés row tap → `onTab(.edzes)` (`NaploPage.swift:312`). Shell `select(_:)` sets `@SceneStorage("vtab")`
    and does NOT clear pushed pages (`VilagosShell.swift:157`).
  - `var onHeted: () -> Void = {}` — pushes `ShellPage.aHeted` onto the visible tab's stack (`VilagosShell.swift:87,108`).
- Environment / state the page needs (all optional-observable environment objects are injected in `Boop/RootView.swift:103-119`;
  `ShellView` adds `router` + the closures below):

| Name | Type (defined) | Injected | Role |
|---|---|---|---|
| `env` | `RitmusEnvironment?` (`Boop/Ritmus/RitmusEnvironment.swift:13`, `@MainActor @Observable final class`) | `RootView.swift:105` `.environment(ritmus)` | ledger, outbox, day marks, clock, calendar, refresh. `nil` before sign-in/daily-loop ready → page shows skeleton |
| `morning` | `MorningStore?` (`BoopCore/Morning/MorningClient.swift:17`) | `RootView.swift:104` | today's brief (`brief`), `brief(for:)` for past days |
| `dayReviews` | `DayReviewStore?` (`BoopCore/Napertekeles/DayReview.swift:110`) | `RootView.swift:117` | „Boop a napról" text of past days |
| `aHeted` | `AHetedStore?` (`BoopCore/AHeted/AHetedStore.swift:41`) | `RootView.swift:119` | „A heted" entry row; row hidden when nil |
| `food` (`\.foodClient`) | `FoodClient?` | `RootView.swift:106` | water + Kaja score |
| `openPick` (`\.openPick`) | `@MainActor @Sendable (CapturePick) -> Void` (`Boop/Capture/CaptureSheet.swift:54`) | `ShellView.swift:173` `handle(pick)` | opens shell-level covers/sheets (check-in, este, quick sheets) |
| `scenePhase` | `ScenePhase` | system | `.active` → refresh |
| `@State etel` | `EtelStore()` (`Boop/Etel/EtelRoom.swift:35`) — page-private instance, only `loadDay`/`addWater` used | page | water numbers + `dayProblem` |
| `@State kaja` | `KajaDay?` (`BoopCore/Etel/KajaModels.swift:6`) | page | Kaja score / `locked` |
| `@State selected` | `String?` (`yyyy-MM-dd`; nil = today) | page | chosen day |
| `@State pastBrief` | `Brief?` | page | brief of a past day (steps / sessions) |
| `@State markNote, draft, saving, journalProblem`, `@FocusState typing`, `calendarOpen`, `catchUpCover: NaploFourCover?` | page | UI state |

- TabView children are not re-created on tab switch (TabView keeps tabs mounted), so `selected` survives tab hops; it is lost on relaunch.
- The page also puts a keyboard toolbar (`NaploPage.swift:102`): „Mentés" (only while `typing`, disabled if trimmed draft empty or `saving`) + „Kész" (`typing = false`).

## 2. Data sources

### 2.1 `RitmusEnvironment` (`Boop/Ritmus/RitmusEnvironment.swift`)
Read:
- `var today: String` (`:532`) — `yyyy-MM-dd` of `clock()` in the Gregorian device-zone calendar.
- `let calendar: Calendar` (`:~30`, Gregorian, device zone) ; `let clock: @Sendable () -> Date`; `func day(of: Date) -> String` (`:527`); `func dayDate(_ key:) -> Date?` (noon, `:535`).
- `let ledger: LedgerStore` (`BoopCore/Ritmus/DayLedger.swift:~190`, `@MainActor @Observable`): `func ledger(for date: String) -> DayLedger` (`:222`; empty `DayLedger(date:)` when no file — never nil).
- `let dayMarks: DayMarksStore` (`BoopCore/Ritmus/DayMarks.swift:28`): `counts(day:) -> [DayMarkKind: Int]` (absent kind = never set → UI shows "–"). `private(set) var marksTick: Int` — **read it (`let _ = env.marksTick`, `NaploPage.swift:254`) so SwiftUI redraws on every mark tap / server read.**
- `var refused: [UUID: OutboxItem]`, `func refusal(forCheckIn:date:) -> UUID?` (`:345`), `func showsPending(_ c: LedgerCheckIn, date:) -> Bool` (`:356`) — pending look excludes refused ones.
- `var online: Bool`, `var mealDraftsTick: Int` (page `.onChange` → reload food).
Actions/loaders:
- `func refreshNaplo(force: Bool = false) async` (`:712`) — fetches server days for last 14 days (`NaploDays.range(endingOn: today)`), merges **check-ins + close only** into the ledger (`mergeCheckInsAndClose`, journal/goal untouched). Throttled: no-op within 300 s of last good fetch unless `force`. Quietly nothing offline.
- `func refreshDayMarks() async` (`RitmusEnvironment` ext. in `Boop/Naplo/NaploMarks.swift:50`) — server markers for the 14-day span merged into `dayMarks`, pending keys keep the phone's value.
- `@discardableResult func stepDayMark(_ kind: DayMarkKind, by delta: Int, day: String? = nil) async throws -> Int?` (`NaploMarks.swift:11`) — local first, then outbox `DayMarkerPayload` (kind `.dayMarker`, `rollbackOnFailure`), then `sendNow()`. Returns nil if result would leave 0…30 (`DayMarkerPayload.maxCount = 30`). Throws → page shows `markNote`.
- `func setDayMark(_ kind:, count:, day:) async throws` (`:21`).
- `func captureJournal(text: String, at date: Date) async throws` (`:332`) — enqueue `.journal` outbox item (`rollbackOnFailure`), then `ledger.addJournal(... pending: true)` (try?), `sendSoon()`.
- `func refreshPlans(_ date:) async` (used by CheckinView), `func capture(_:payload:kind:date:)` (`:547`), `func deliver(_ id:) async -> Bool`, `func retry(_ ids: [UUID]) async`.
- `func journalLines(on date:) async throws -> [JournalLineLite]` (server journal; NOT used by `NaploPage`).

### 2.2 Ledger models (`BoopCore/Ritmus/DayLedger.swift`)
- `LedgerCheckIn` (`:6`): `id: UUID, slot: String ("06:30"|"10:00"|"14:00"|"20:00"), capturedAt: Date, values: [String: Int]` (1–10 scale answers, keys `energy mood stress body mental rested soreness motivation hunger craving digestion connection day`), `pain: Bool?, painRegions: [String], painIntensity: Int?, cravingKinds: [String], askedItems: [String], quickExit: Bool, note: String?, pending: Bool, snapshot: CheckInSnapshotValue?` (watch values: `hrBpm, hrvMs, hrvUsualMs, steps, sleepMinutes`).
- `LedgerClose` (`:54`): `eveningEnergy: Int?, dayRating: Int? (1–5), goalText, goalOutcome ("done"|"partial"|"no"), journalId, pending, planGoals, journalText, boopLine, web: Bool?, dayBalance: Int? (1–10)`.
- `LedgerJournal` (`:88`): `id, capturedAt: Date, text: String? (nil = voice note awaiting transcript), pending: Bool`.
- `DayLedger` (`:109`): `date, checkIns, goal: LedgerGoal?, close: LedgerClose?, journal: [LedgerJournal], plans`, `curvePoints`, `currentGoal`.

### 2.3 Derived-number helpers (pure, in BoopCore — reuse as is)
- `DayFour.build(date:today:checkIns:closed:now:calendar:) -> [DayFour.Moment]` (`BoopCore/Ritmus/DayFour.swift:32`). `Moment{slot,title,state}`; `State = .done(time: Date, energy: Int?) | .missed(catchUp: Bool) | .upcoming(opensAt: String) | .now`. Slots/titles: 06:30 Reggel, 10:00 Délben, 14:00 Délután, 20:00 Este. Catch-up window `DayFour.catchUpDays = 7` (past days only if ≤ 7 days back; today's missed moments always catch-up-able). Evening opens 18:00 (`eveningFrom`); evening is `.done` when a `20:00` check-in OR the close exists.
- `NaploDayAverages.build(day: [LedgerCheckIn], previous: [[LedgerCheckIn]]) -> [NaploDayAverage]` (`Boop/Naplo/NaploDayAverages.swift:33`); `previousDays(_ day:) -> [String]` (7 days before). `NaploDayAverage{id,title,higherIsWorse,moments:[Int?](4),day:Double?,week:Double?, versusWeek:(text,good)?}`. Answers: energy "Energia", mood "Hangulat", stress "Feszültség"(higherIsWorse), body "Test"; an answer with no value that day is dropped. Day value = mean of ALL check-ins' values; per-moment = newest in that slot.
- `NaploNumbers(kaja:stressToday:stressHistory:gymMinutes:sportMinutes:steps:stepsGoal:)` (`BoopCore/Ritmus/NaploNumbers.swift:5`): `kaja: Int?, stress: Stress?{value,tone(.better/.worse/.neutral),baseline}, edzes: Int?, kardio: Int?, steps: Int?, stepsGoal: Int`. Statics `latestStress([LedgerCheckIn])`, `gymMinutes(Brief.Session?)`, `sportMinutes([Brief.Sport])`. Stress compares with the average of the previous 13 days' latest stress (needs ≥ 3 days; band ±2.0).
- `NaploWeek.days(today:selected:hasEntry:) -> [NaploWeekDay]`, `NaploWeek.shift(_:weeks:today:)`, `NaploWeek.hasEntry(DayLedger)` (`Boop/Naplo/NaploRows.swift:32-66`).
- `NaploDays.range(endingOn:count:)` / `week(containing:)` / `days(from:to:)` (`BoopCore/Ritmus/NaploDays.swift`), `NaploDays.span = 14`.
- `NaploCatchUpModel.noon(_ day:, calendar:) -> Date?` (`NaploCatchUp.swift:48`), `EdzesFulBuild.dateLine(_ ymd:) -> String` (`Boop/EdzesFul/EdzesFulBuilder.swift:60`, „december 10., csütörtök" – month name lowercase + day + weekday).
- `CheckinDone.answers(_ c:) -> [CheckInDetailAnswer]`, `CheckinDone.figures(_ c:) -> CheckInSnapshotFigures`, `CheckinDone.slotName(_ slot:) -> String` (Reggel/Délben/Délután/Este), `CheckinFlow.clock(_ date:, _ calendar:) -> "HH:mm"` (`Boop/Ritmus/CheckinDone.swift:~215-260`).
- `naploTime(_ date:, calendar:)`, `naploWater(_ ml: Int)` („1,2 l"/„600 ml"), `naploGrouped(_ n:)` (hu grouping), `naploOneDecimal(_ v: Double)` (hu comma) — free funcs in `NaploPage.swift:378`, `NaploRows.swift:276,281`, `NaploDayAverages.swift:50`.

### 2.4 `MorningStore` (`BoopCore/Morning/MorningClient.swift`)
- `private(set) var brief: Brief?` (today). `func brief(for day: String) async throws -> Brief` (`:101`, does **not** touch `brief`). Used fields: `brief.date`, `brief.day.steps: Int?` (nil = no wearable day), `brief.day.stepsGoal: Int` (default 8000 when brief nil), `brief.day.session: Brief.Session?{title,time,plannedTime,minutes,done,doneMinutes,avgHr}`, `brief.day.sport: [Brief.Sport]{sport,time,minutes,done,doneMinutes,avgHr}`, `brief.energy.hourly`.
- Loaded by `MorningTriggers` in the shell (`VilagosShell.swift:73`) — the page never triggers today's load.

### 2.5 Food (`FoodClient` env + page-private `EtelStore`)
- `food.kajaDay(on: Date, week: false) async throws -> KajaDay` (`BoopCore/Etel/KajaClient.swift:18`): `score: Int?` (0–100), `locked: Bool`, `kcalToUnlock`.
- `EtelStore.loadDay(food:now:)` (`EtelRoom.swift:163`) sets `day: FoodDay?` (`consumed.water`, `targets.water` — Double, **ml**), `dayProblem: FoodFetchError?`.
- `EtelStore.addWater(_ ml: Int) async -> String` (`:722`) — optimistic add, POST via `food.water(...)`, returns note ("Víz +200 ml" / "Nem sikerült elküldeni — próbáld újra"; "Most nem tudom elküldeni" when no day yet). **Water is a direct server call, not through the outbox** (no offline queue).
- Water/Kaja for a past day: `loadFood()` uses noon of the picked day (`NaploPage.swift:154-162`).

### 2.6 Others
- `DayReviewStore.review(for: String) -> DayReview?` (`{date, good: String, next: String?, chips: [Chip{label,tone .good/.watch/.neutral}]}`), `load(_ date:, force:) async` (cache-first, re-ask ≥10 min, only for days < today).
- `AHetedStore`: `reviewed: String (Monday)`, `range: String`, `current: AHetedWeek?` (`memoir?.title`), `isDone`, `steps(hasHeti:)`, `done(hasHeti:)` (`BoopCore/AHeted/AHetedStore.swift`); helper `ahHasHeti(store, testadatok)` (`Boop/AHeted/AHetedEntry.swift:16`) needs `TestadatokStore?` from env.

### 2.7 When loading triggers (`NaploPage.swift`)
- `.task(id: env.map(ObjectIdentifier.init))` (`:65`): (DEBUG `-naploDay` → `pick`), then `refresh()` = parallel `loadFood()`, `env.refreshNaplo()`, `env.refreshDayMarks()`, `loadPastBrief()`. Re-runs when `env` first appears (daily loop arrives after first frame).
- `.task(id: "\(selected)|\(env != nil)|\(dayReviews != nil)")` (`:71`): `dayReviews.load(d)` for a past selected day.
- `.onChange(of: scenePhase) == .active` → `refresh()`.
- `.onChange(of: env?.mealDraftsTick)` → `loadFood()`.
- `pick(_:)` (`:135`): sets `selected` (nil for today), clears `pastBrief`, `markNote`, `kaja`; then `loadFood()` + `loadPastBrief()`. Late answers for a no-longer-picked day are dropped (`:161,167`).
- Nothing is loaded on pull-to-refresh (no `.refreshable`).

## 3. Content inventory (on-screen order)

Root: `ScrollViewReader{ScrollView{VStack(spacing: VK.gap){ hero ; VStack(10){ content | skeleton+hetedRow }.padding(.horizontal,16)}.padding(.bottom,170)}}`, `.scrollIndicators(.hidden)`, `.scrollDismissesKeyboard(.interactively)`, background `VK.ground`. 170 pt bottom inset is for the floating Boop bar + tab bar. Scroll ids: `"heted"`, `"manual"`, `"auto"` (used by DEBUG `-naploScroll`).

### 3.1 Hero (`NaploPage.swift:176`) — background `VKHeroPanel(tone: .naplo)` (amber→plum mesh, reaches up under status bar)
1. `VKCalendarButton{ calendarOpen = true }` (44 pt glass circle, a11y „Naptár"/„Nap választása"); `.disabled(env == nil)`. Opens calendar sheet (§6).
2. Title „Napló" (`.title2.bold`, header trait) + `headDate` = `EdzesFulBuild.dateLine(day)` of the shown day (empty before env). No „Ma"/„Tegnap" word.
3. Week strip `NaploWeekStrip` (§7.1) when `env != nil`: Mon–Sun of the shown day; `onPick: pick`, `onWeek: { pick(NaploWeek.shift(d, weeks:, today:)) }`.

### 3.2 No `env` (loading / not ready)
`NaploPlaceholderCards()` = `VKSkeletonList("Töltöm a naplódat", heights: [140,140,140])` + `hetedRow` (A heted row still shows if `aHeted` exists).

### 3.3 `content(env)` — `d = selected ?? env.today`, `isToday = d == env.today`, `ledger = env.ledger.ledger(for: d)`, `brief = isToday ? morning?.brief : pastBrief`
1. **„Boop a napról"** `NapErtekelesCard(review:)` (`Boop/Napertekeles/NapErtekelesViews.swift:42`) — only when `!isToday && dayReviews?.review(for: d) != nil`. Shows Boop dot + „Boop a napról", chips (colored by tone good=VK.better, watch=VK.terheles, neutral=VK.ink2), `review.good`, and „Másnapra" + `review.next` when present. Read-only (no taps). Header trait on title; chips a11y label = joined labels.
2. **„A nap négy bejelentkezése"** `NaploFourScene` (§7.2), full-width (`.padding(.horizontal, -16)`). Inputs: `moments: DayFour.build(...)`, `calendar`, `checkIns: ledger.checkIns`, `detail:` closure building `VKCheckInDetail(heading: "<SLOTNAME UPPER> · HH:mm", pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note, snapshot: CheckinDone.figures(c))`, `onNow`, `onCatchUp`, `onNew` (today only).
   - Big „N / 4 kész" (N = moments with `.done`), line „A <title lower>i bejelentkezés most nyitva" when a moment is `.now`.
   - Four moment tiles (70 pt circle with art `kaja-ikon-morning|checkin|recovery|evening`, title, state text):
     - done: tick badge, text `HH:mm` + `\nenergia N` (if energy answered); **tap toggles inline detail** (`VKCheckInDetail` of the newest check-in of that slot; tap again hides). Footnote „Koppints egy kész bejelentkezésre a válaszaidért." when any done and none selected.
     - now: glowing ring, „most".
     - missed: dashed ring, „kimaradt", and when `catchUp == true` a white „Pótlom" pill → `onCatchUp(slot)`.
     - upcoming: text `opensAt` („10:00-tól", „14:30 után", „18:00-tól").
   - Primary button „Most kitöltöm · <title>" (white capsule, 54 pt) when a moment is `.now` → `onNow(slot)`; else if `onNew != nil` (today, nothing open): `VKButton("Új bejelentkezés", primary: false, icon: "plus")` → `onNew`.
3. **„A napod átlaga"** `NaploAverageCarousel(items: NaploDayAverages.build(...))` — hidden when no items (§7.3).
4. **A heted row** `AHetedNaploRow(store:onOpen: onHeted).id("heted")` (only if `aHeted != nil`; same row every day regardless of selected day).
5. **Section „Kézi rögzítés" / „Kézi rögzítés · ezen a napon"** (`VKSectionTitle`, id `"manual"`) then `manualRows`:
   - **Víz** (`drop.fill`, VK.fat): value `"<consumed> / <target>"` via `naploWater` (target omitted when 0) ; `"most nem elérhető"` when `etel.dayProblem != nil`, else „–". Accessory `.add("+2 dl")` (only when day loaded) → `Task { markNote = await etel.addWater(200) }` (works on past days too — see traps). a11y „Víz: …, a cél …" / „Víz: nincs adat"; custom action „Két deci víz hozzáadása".
   - **Koffein** (`cup.and.heat.waves.fill`, VK.terheles2) and **Alkohol** (`wineglass.fill`, VK.protein): value `"<n> csésze"` / `"<n> ital"` or `"– csésze"`/`"– ital"` (count nil = never set, grey). Accessory `.stepper(minus, plus)` only when `canWrite` (`NaploPage.markWritable(d, today)`: `today-7 … today`, 8 days; older days read-only). Minus hidden/disabled at 0 (or when count nil). Tap → `mark(env, kind, delta: ±1, day: d)` → `env.stepDayMark`. Failure → `markNote = "Most nem sikerült elmenteni — próbáld újra."`. VoiceOver actions „Egy csésze/ital hozzáadása / levonása".
   - **Kiegészítők** (`pills.fill`, VK.regen2, value „mai adagok", arrow) — **today only** → `openPick(.quick(.supplements))`.
   - **Sport rögzítése** (`figure.run`, VK.regen, no value, arrow) → `openPick(.quick(.sport))` (any day, but the sheet logs per its own „Mikor?" picker).
   - `markNote` footnote (`.updatesFrequently`) shown under the rows; cleared on successful mark, on `pick`.
6. **Section „Mai bejegyzések" / „Bejegyzések"** + `NaploJournalCard` (`Boop/Naplo/NaploCards.swift:35`), `VKTintCard(hue: VK.alvas2, strength: 0.18)`:
   - Today: multiline `TextField` prompt „Mi történt ma?" (2…6 lines, a11y „Napló sor", bound to `draft`/`typing`), buttons `VKButton(saving ? "Mentés…" : "Mentés", primary: !words.isEmpty, icon: "checkmark")` (disabled when empty or saving) → `saveJournal(env)`; `VKButton("Másik napra", icon: "calendar")` → `openPick(.quick(.journal))`.
   - Past day: only `VKButton("Hozzáírás", icon: "square.and.pencil")` → `openPick(.quick(.journal))` (the text box is hidden; the JournalSheet has „Melyik nap" picker).
   - `journalProblem` red footnote.
   - Lines: `ledger.journal` with non-empty trimmed text, newest first; each `HH:mm` + text + `icloud.slash` (a11y „Még nincs elküldve") when `pending`. Empty → „Ma még nincs napló-sor." / „Erre a napra nincs napló-sor.". Lines with `text == nil` (voice awaiting transcript) are hidden.
   - Saving: `saveJournal` trims, guards empty/`saving`, `env.captureJournal(text:, at: BoopClock.now())`, clears `draft`, `typing=false`; failure → `journalProblem = "Most nem sikerült elmenteni — próbáld újra."`. **Always stamps "now" (today)**, never the shown day (only reachable for today anyway).
7. **Section „Automatikus"** (id `"auto"`) then `autoRows` using `numbers(env, day:, brief: brief?.date == d ? brief : nil)`:
   - **Lépés** (`figure.walk`, VK.terheles): `"<steps grouped> / <goal grouped>"`; nil steps → „–" while brief nil (loading) else „nincs adat"; accessory `.ring(steps/goal)`.
   - **Edzés** (`dumbbell.fill`, VK.terheles2): `"<n> perc"` (finished gym minutes: `doneMinutes ?? minutes`) / „tervezett" (a session exists but not done) / „0 perc"; arrow; tap → `onTab(.edzes)`.
   - **Kardió** (`heart.fill`, VK.regen): `"<sum> perc"` of done sport sessions, else „0 perc"; not tappable.
   - **Stressz** (`waveform.path.ecg`, VK.worse): `"<v> / 10"` + ` · magasabb a szokottnál | alacsonyabb a szokottnál | a szokott szinten` (word only with baseline; color VK.worse/VK.better/VK.ink2); no check-in → „nincs bejelentkezés". Value = latest stress answer of the day.
   - **Kaja-pontszám** (`fork.knife`, VK.carbs): `"<score> / 100"` + ring; else „még zárva" (`kaja.locked`), „nincs pontszám" (day loaded, no score), „–" (loading).
   - Heads-up: in `autoRows`, `brief` passed in is nil when the brief's `date != d` (stale brief shows as loading, not wrong).

Nothing else is on the page (no energy curve, no meal photos, no goal row, no close summary on this page — see §6/§10 for where those live).

## 4. States

| State | Behaviour |
|---|---|
| env nil | hero w/o strip, skeleton cards, heted row; calendar button disabled |
| today, nothing logged | scene 0/4 with `.now`/`.upcoming`/`.missed(catchUp:true)` moments; averages hidden; journal „Ma még nincs napló-sor."; rows show „–" counts, „nincs bejelentkezés" |
| past day | `selected != nil`: `NapErtekelesCard` (if review), moments done/`missed(catchUp ≤7d)`/`missed(false)`, no „Új bejelentkezés", no journal text box (→ „Hozzáírás"), no „Kiegészítők" row, marks writable only ≤ 7 days back |
| future day | not selectable (strip disables future days; calendar `latest: now`) |
| brief loading (past) | Lépés „–", Edzés „0 perc" until `pastBrief` arrives; failure of `brief(for:)` is swallowed (`try?`) → stays „–"/"0 perc", never „nincs adat" because `loading = brief == nil` is permanent → UNVERIFIED UX but code-verified: Lépés shows „–" forever on failure |
| food failed | Víz „most nem elérhető", no +2 dl accessory; Kaja „nincs pontszám" |
| offline | ledger/dayMarks local-first; check-ins & journal show pending dot/`icloud.slash`; `refreshNaplo`/`refreshDayMarks` quietly no-op; water add fails with „Nem sikerült elküldeni — próbáld újra" |
| outbox pending/refused | check-in detail `pending:` from `env.showsPending`; refused check-ins show in `CheckinDone` (RefusedRow with *Újra*), **not** on the Napló page |
| feature flags | none on the page. `HiddenAreas.isHidden(pick)` (`ShellView.swift:66`) silently drops a pick for hidden areas (applies to `openPick`) |
| reduce motion / Dynamic Type | see §9 |

## 5. Date handling

- Day key = `String "yyyy-MM-dd"` in the owner's (device) zone; `env.today` follows `env.clock()`; `selected == nil` means "today" and therefore automatically follows midnight rollover (a selected non-today day stays fixed).
- Week strip: `NaploWeekStrip(days: [NaploWeekDay], onPick:, onWeek:, hue: VKHue = .terheles, markWords:)` (`NaploRows.swift:68`). `NaploWeekDay{id, letter (H K Sze Cs P Szo V), number, isToday, isSelected, isFuture, hasEntry}`; Mon–Sun week of the SHOWN day (`NaploDays.week(containing:)`, UTC calendar arithmetic). Mark = gold gradient disc + checkmark when `hasEntry` (any check-in, a close, or a non-empty journal line in the phone's ledger), else hollow ring; future days dimmed and `.disabled`. Today when not selected gets a small gold capsule underline. Selected day: rounded glass fill. Horizontal swipe (>50 pt, mostly horizontal, `DragGesture(minimumDistance: 24)`) = previous/next week via `NaploWeek.shift` (same weekday, clamped to today). Strip is clamped to `...xxLarge` Dynamic Type.
- Calendar: `VKCalendarSheet(selected: Date, hue: .terheles, marks: Set<String>, latest: Date?, onPick: (Date)->Void)` (`BoopDesign/Vilagos/VKCalendar.swift:24`) in a `.sheet`, `.vkSheetStyle()`. `selected` = noon of the shown day; `marks = NaploPage.entryMarks(env)` (last 90 days where `NaploWeek.hasEntry(ledger)`; only days with a phone-side ledger file can be marked); `latest = BoopClock.now()`. Pick → `calendarOpen=false`, `pick(Self.ymd(picked, calendar:))`. The sheet has its own „Ma" button (calls `onPick(Date())`).
- What a day change reloads: `loadFood()` (water, Kaja), `loadPastBrief()` (past only), `dayReviews.load(d)` (via task id). It does **not** call `refreshDay` / `refreshNaplo` / `journalLines` for that day.
- Day-marks writable window `markWritable`: `NaploDays.range(endingOn: today, count: 8).from … today`.

## 6. Reachable routes

| Trigger | Presentation | View (file) | Inputs |
|---|---|---|---|
| Calendar button | `.sheet(isPresented:)` on page (`NaploPage.swift:87`) | `VKCalendarSheet` | above |
| „Pótlom" on a missed non-evening slot | `.fullScreenCover(item: $catchUpCover)` on page (`:76`) | `CheckinView(env:, catchUp: CheckinFlow.CatchUp(date:, moment:), onClose:)` (`Boop/Ritmus/CheckinView.swift:17`) | `NaploFourCover{date,slot}`; slot→`CheckInMoment` via `slotId` |
| „Pótlom" on Este (20:00) | same cover | `EsteView(env:, brief: today ? morning?.brief : pastBrief, date: today ? nil : date, onClose:)` (`Boop/Ritmus/EsteView.swift:23`) | |
| „Most kitöltöm" / „Új bejelentkezés" | `openPick(.cover(.checkin))` → `RitmusRouter.open` → **ShellView** `.fullScreenCover(item: router.cover)` (`ShellView.swift:208`) | `CheckinView(env:, catchUp: nil)` / `EsteView(env:, brief: morning?.brief)` | `slot == "20:00" ? .este : .checkin`; the shown moment is **chosen by the clock at open**, not by the slot passed |
| Journal „Másik napra"/„Hozzáírás" | `openPick(.quick(.journal))` → ShellView `.sheet(item: $quick)` (`:188`, `quickSheet(.journal)`) | `JournalSheet(onDone:)` (`Boop/Capture/QuickSheets.swift:272`): text, `VWhenRow` „Melyik nap", „Mentem" → `ritmus.captureJournal(text:, at: whenResolved(...))`, toast „Naplóba írva" | no day passed in — the sheet picks its own day (default `.previewDefault`, i.e. today unless chosen) |
| Kiegészítők row | `.quick(.supplements)` | `SupplementsSheet` (`QuickSheets.swift`) | |
| Sport rögzítése | `.quick(.sport)` | `SportLogSheet(tonight:lastRpe:withWhen: true)` | |
| Edzés row | `onTab(.edzes)` | tab switch | |
| A heted row | `onHeted()` → `push(.aHeted)` | `AHetedPage(store:, onClose: pop, onHeti: { push(.testadatok(.het)) })` (`Boop/AHeted/AHetedPage.swift`, `VilagosShell.swift:108`), pushed on Napló's NavigationStack | |
| Check-in done (payoff) | inside the `CheckinView` cover | `CheckinDone` (see §8) | |

Not on this page but in the same feature: `NapokTab` (14-day list: `Boop/Naplo/NapokTab.swift:9`) and `NaploDayDetail` (day sheet with `NaploCatchUpBlock` PÓTLÁS, `ClosedDayCard`, `NaploDayEnergy` (`VKEnergyCurveCard`), `NaploJournalLines`, `NaploMealPhotos`, gym catch-up `NaploGymCover`) are used by `Boop/Nap/NapRoom.swift:71,76` and `Boop/Nap/MaiView.swift:174,185` (the older Nap room), **not by `NaploPage`**. `NaploCheckinSummary` (NaploCards.swift:10) is not referenced by the page either (tests only). If the rebuilt page should absorb those functions (gym catch-up, closed-day summary, energy dots, meal photos, server-only journal lines), they must be consciously carried over — they are not on the current Napló tab.

## 7. Embeddable subviews with logic/drawing

### 7.1 `NaploWeekStrip` — `Boop/Naplo/NaploRows.swift:68` (also used by the Test tab with `hue`/`markWords`).
`init(days:onPick:onWeek:hue:markWords:)` (memberwise). Provides swipe gesture, VoiceOver actions „Előző hét"/„Következő hét", per-day labels. Data builder `NaploWeek.days(today:selected:hasEntry:)`.

### 7.2 `NaploFourScene` — `Boop/Naplo/NaploFourScene.swift:9`
```swift
struct NaploFourScene: View {
  let moments: [DayFour.Moment]; let calendar: Calendar; let checkIns: [LedgerCheckIn]
  let detail: (LedgerCheckIn) -> AnyView
  let onNow: (String) -> Void; let onCatchUp: (String) -> Void
  var onNew: (() -> Void)? = nil }
```
Owns `@State selected` (which done tile's detail is open), the 2×2 grid at accessibility sizes, scene gradient + `kaja-ikon-checkin` art + `.vkSceneFade()`. Visual re-style requires re-implementing the tile/detail toggle or reusing it.

### 7.3 `NaploAverageCarousel(items: [NaploDayAverage])` — `NaploFourScene.swift:153`
`VKSceneCarousel(items:, height: 320)` (`BoopDesign/Vilagos/VKScene.swift:8`: `init(items:widthFraction: 0.88, height:, fullBleed: false, page:)`; folds to a vertical stack at accessibility sizes, dots under it). Each slide: caps title, big `a.day` (`naploOneDecimal`) + „/ 10 · napi átlag", `versusWeek.text` (good → VK.better, else VK.worse), art by id (`kaja-ikon-load|react-good|hrv|yoga`), four `VKDialRing(value:max:10,size:72,endLabels:false,valueText:, accessibilityName:)` for Reggel/Délben/Délután/Este (colors in `NaploAverageCarousel.moments`, nil → „–" at 55 % opacity). a11y: one combined label per slide.

### 7.4 Dials / rows
- `VKDialRing` (`BoopDesign/Vilagos/VKDialRing.swift:71`): `init(value: Double?, max: Double = 100, word: String?, hue: VKHue, band:, state:, size: CGFloat, endLabels: Bool = true, valueText: String? = nil, accessibilityName:, over: Bool, followsTouch: Bool)`.
- `NaploRow` (`NaploRows.swift:158`): `icon, hue: Color, title, value: String?, valueColor, accessory: NaploRowAccessory (.stepper(minus:plus:plusLabel:minusLabel:) | .add(String, a11y:, action) | .arrow | .ring(Double) | .none), a11y, onTap`; builds glyph disc `VKGlyphDisc(icon:hue:size:34)`, glass `VKCardBackground(radius: 18)` + `vkTint`, `VKPressStyle`, `.accessibilityActions` for stepper/add. Re-styling = new view fed the same `title/value/accessory` data.
- `NaploJournalCard(lines:calendar:draft:typing:saving:problem:onSave:onLonger:isToday:)` (`NaploCards.swift:35`) — takes `@Binding draft` and `FocusState<Bool>.Binding typing`.
- `NapErtekelesCard(review:)`, `NapErtekelesChips(chips:)`, `NapErtekelesFlow` layout (`NapErtekelesViews.swift:42,..`).
- `VKCheckInDetail(heading:pending:answers:note:snapshot:)` (`BoopDesign/Vilagos/VKRitmus.swift:197`): answers grid (3 columns, value „—" if none, option detail e.g. pain regions), note in „…” quotes, „AZ ÓRÁD EKKOR" row (pulzus, HRV + „lejjebb"/usual, lépés, alvás).
- `AHetedNaploRow(store:onOpen:)` (`AHeted/AHetedEntry.swift:95`) — uses `VKDialRing(size: 44)` showing `done/steps` or „kész".
- `VKCalendarButton`, `VKCalendarSheet`, `VKHeroPanel(tone:)`, `VKSectionTitle`, `VKSkeletonList`, `VKTintCard`, `VKButton`, `VKEyebrow`, `VKGlyphDisc`.
- Check-in screens reusable as-is: `CheckinQuestionScreen` (§8), `CheckinDial(value:label:hue:size:low:high:chosen:onChange:)` (`Ritmus/Checkin/CheckinPalette.swift:65`), `CheckinFigure(kind:value:hue:variant:)` (`Checkin/CheckinFigure.swift:8`, 16 drawn figures, decorative), `CheckinMeshGround(look:)`, `CheckinPalette.look(key)`, `BoopMoodView(mood:size:)`, `CheckinChartPager`, `CheckinInfoPager`, `ChipFlow` layout (`CheckinView.swift:56`).

## 8. The check-in flow („Mai négy", the app's key data-entry flow)

### 8.1 Entry points
1. Napló: „Most kitöltöm · <title>" (`onNow(slot)`), „Új bejelentkezés" (today, no open moment) → `openPick(.cover(.checkin|.este))` → `RitmusRouter.open(cover)` (`Boop/Ritmus/RitmusRouter.swift:32`) → `ShellView.fullScreenCover(item: router.cover)` (`ShellView.swift:208`) → `CheckinView(env: ritmus, catchUp: nil)` / `EsteView(env: ritmus, brief: morning?.brief)`. Falls back to `coverFallback(hue:)` when `ritmus == nil`.
2. Napló „Pótlom": page-level cover with catch-up (`NaploPage.swift:76`).
3. Elsewhere: Ma rows/lens pill, "+" panel (`CapturePick.cover`), notifications (`RitmusRouter.shared`, `RitmusCover(route:)`: `boop://checkin|este`), `RitmusReminders` (`Boop/Ritmus/RitmusReminders.swift`, local notifications kept in line with the ledger by the shell). DEBUG: `-previewOpen checkin|checkinDone|este|esteDone`.

### 8.2 Moment/slot rules
`CheckInMoment` (`BoopCore/Ritmus/CheckInSlot.swift:7`): `.reggel`(<10:00)→"06:30", `.delben`(10:00–14:30)→"10:00", `.delutan`(>14:30)→"14:00". A check-in never writes "20:00"; only the evening close does. `CheckinFlow` takes the moment from the clock at open (`CheckInMoment.moment(at: now)`) but **re-decides moment and day at save time** from `env.clock()` (opened 14:29, saved 14:31 → délután; after midnight → new day), except for catch-up (fixed day+moment, stamped at `moment.time(on: date)`).

### 8.3 `CheckinFlow` (`Boop/Ritmus/CheckinFlow.swift:11`, `@MainActor @Observable`)
`init(env:, catchUp: CatchUp? = nil)`; `struct CatchUp{date: String, moment: CheckInMoment}`.
Read-only for a view: `questions: [CheckInQuestion]`, `index`, `current`, `value: Int` (dial), `picked: [String]`, `painStage` (`.gate/.details`), `isLast`, `canGoBack`, `canQuickExit`, `saving`, `saveProblem: String?`, `saved: Saved?{checkIn: LedgerCheckIn, payload: CheckInPayload, date}`, `offline: Bool`, `line: Line (.waiting|.line(String)|.offline(String)|.none)`, `momentLabel` („Délután · 16:02" / catch-up label), `savedTimeLabel`, `overwriteNotice: String?` („A délit már kitöltötted 12:40-kor — felülírod?"), `isCatchUp`, `previous: Int?`.
Actions: `setValue(Int)`, `next() async`, `skip() async`, `answerPain(Bool) async`, `toggleOption(String)`, `back()`, `quickExit() async`, `refreshQuestions()`, `addNote(String) async -> Bool`, `addVoiceNote(fileName:) async -> VoiceNoteOutcome (.transcribed(String)|.waiting|.failed)`.
Pure logic: `QuestionFlow` (`BoopCore/Ritmus/QuestionFlow.swift:6`, value type shared with the evening close).

### 8.4 Step by step
1. Open → `CheckinView` (`Ritmus/CheckinView.swift:11`) `@State flow = CheckinFlow(env:, catchUp:)`; `.task`: `env.refreshPlans(flow.date)` then `flow.refreshQuestions()` (swaps in the server's item set only while nothing is answered and index == 0).
2. Questions: `CheckInQuestions.questions(slot:today:lastForSlot:)` (`BoopCore/Ritmus/CheckInQuestions.swift:54-105`): the server's plan cached per date (`ledger.plans[slot]`) → last cached plan for the slot → built-in (`always` = energy, mood, stress, body, mental, motivation, hunger, craving; + 06:30: rested, soreness, pain; 10:00: digestion; 14:00: digestion, pain; 20:00: digestion, connection, day). Copy (label, question, low/high anchors) is in `CheckInQuestions.copy`. Kinds: `.scale` (1–10), `.pain` (gate Nem/Igen → 12 region chips → intensity dial), `.craving` (scale + 4 kind chips EDES/SOS/ZSIROS/BARMIT).
3. Per question (`CheckinQuestionScreen`, `Ritmus/Checkin/CheckinQuestionScreen.swift:9`): mesh ground in the item's hue (`CheckinPalette.look(key)`), top bar [back chevron (index>0) or close chevron „Bezárom"] · progress capsules („N. kérdés a M-ből") · „Most csak ennyi" glass pill (from the 2nd item, not for catch-up) else the `momentLabel`; header = LABEL caps, optional subtitle („Ahogy akkor voltál." in catch-up), the question (title.bold), overwrite notice on the 1st item; drawn `CheckinFigure` acting out the value; big `CheckinDial` (drag 26 pt/step or tap on arc; haptic rigid; start = the day's last answer else 5); low/high anchors; buttons „Kihagyom" and „Tovább"/„Kész" (last). Pain gate: „Nem"/„Igen" + „Kihagyom". Chips area for craving/pain. Edge-swipe (24 pt left strip, >60 pt right) = back. `saving` disables buttons; `saveProblem` text shown in white footnote.
   Full signature of the screen: `CheckinQuestionScreen(questions:index:value:painGate:picked:canGoBack:canQuickExit:saving:isLast:trailingLabel:subtitle:notice:problem:onClose:onBack:onSetValue:onNext:onSkip:onPain:onToggle:onQuickExit:)` — a pure, store-free view; the evening close reuses it.
4. Back navigation: `QuestionFlow.back()` returns to the previous item with its answer; an unconfirmed moved dial is remembered (`pending`). Back arrow only when `canGoBack` (index > 0) and not saving.
5. Save triggers: last item `next()`/`skip()`/pain „Nem" (`run.next()` true) → `save(quickExit: false)`; „Most csak ennyi" → `save(quickExit: true)` (asked = answered + skipped + the shown one).
6. `save`: builds `CheckInPayload(slot:values:pain:painRegions:painIntensity:cravingKinds:askedItems:adaptiveItem:nil,quickExit:snapshot:)` + `LedgerCheckIn(id: UUID(), ...)`, watch snapshot via `env.snapshot(at:)`; `env.capture(checkIn, payload:, date:)` (`RitmusEnvironment.swift:547`): **ledger first (pending: true) → `outbox.enqueue(OutboxItem kind .checkIn)`**; drops older queued writes of the same slot (full replace), re-targets a waiting voice note. Disk failure → `saveProblem = "Nem sikerült elmenteni a telefonra. Próbáld újra."`, stays on the question screen. Success → `saved` set, then `settle`: `env.deliver(id)` (flush now) → `env.checkInLine(date:slot:)` (Boop's sentence) / offline calm line `calmLine` / `.none`.
7. Summary/payoff = `CheckinDone(env:flow:motion:onClose:)` (`Ritmus/CheckinDone.swift:9`): hero `VKHeroPanel` with `BoopMoodView` (mood from `CheckinSummaryModel`), title/why, four pills (Reggel/Délben/Délután/Este done), `VKOfflineChip` when `flow.offline`; Boop card with `flow.line`; `CheckinChartPager` (per-item day chart, tap dot → `VKCheckInDetail` + `RefusedRow` with *Újra* → `env.retry([id])` if refused); `CheckinInfoPager` (readiness choice via `summary.choose(lighter:)`, capacity proposals via `KapacitasStore.accept/decline`); „Mondj hozzá egy mondatot" `VKVoiceRecorderRow` (typed → `flow.addNote(text)` → `env.capture(kind: .checkInNote)`; voice → `env.recorder` start/stop → transcript → `addNote` or `flow.addVoiceNote(fileName:)` queued as `.voice` outbox item); „Kész" → `onClose`. DEBUG: `-previewOpen checkinDone` runs `flow.previewSave()`.
8. What is saved & where: `LedgerStore` day file `<ledgerDir>/<date>.json` (check-in replaces its slot), `Outbox` (`.checkIn`, later `.checkInNote`, `.voice`), delivered by `OutboxSender` (`RitmusClient`); delivery clears `pending` via `ledger.markSent` and bumps `env.checkInTick` (Ma regeneráció re-reads).
9. After close, Napló reflects automatically through `env.ledger` observation (the page reads `ledger.ledger(for:)` in body; no manual refresh).

### 8.5 Evening close (`EsteView` / `EsteFlow`, `Ritmus/EsteView.swift`, `Ritmus/EsteFlow.swift:11`)
`EsteView(env:, brief:, date: String? = nil, onClose:)`. Phase `.questions` (the 20:00 plan minus `day`, reusing `CheckinQuestionScreen`; trailing label „ESTE · HH:mm" / „PÓTLÁS · ESTE"), then `.page`: lit head („ESTI ZÁRÁS · EGY PERC / Zárjuk le a napot", catch-up „PÓTLÁS · <day>"), four numbered steps (ESTI BEJELENTKEZÉS with *Módosítom*, A NAP CÉLJA with *Sikerült/Részben/Nem* + Boop's goals, A NAP MÉRLEGE 1–10 dial/orbs **required**, MESÉLJ voice/typed optional) and *Lezárom a napot* (`flow.canClose = balance != nil && !delivering`). `closeDay()` writes ledger first, then queues close → journal line → relink; already-closed day opens on the summary („LEZÁRVA · 21:33 / Jó éjszakát", Boop's line, „A MAI NAPOD" rows from `EsteFlow.summaryRows(for:)`, bedtime line, *Kész*, *Módosítom*, *Újra* for refused sends). Past-day catch-up closes stamp at 21:00. Evening day = previous day when opened before 04:00 (`EsteFlow.eveningDay`).

### 8.6 Check-in preview content
`CheckinFlow.previewSave` preset values `energy 5, mood 6, stress 6, body 6, mental 4`, others 7.

## 9. Accessibility already present (keep)

- Header trait: „Napló" title (`NaploPage.swift:185`), „A nap négy bejelentkezése" eyebrow, review card title, question headings.
- `VKCalendarButton`: label „Naptár", hint „Nap választása".
- Week strip: container label „A hete napjai"→ actual „A hét napjai"; per-day label „H 7. Ma. Van bejegyzés." / „Még nem jött el."; selected trait; custom actions „Előző hét"/„Következő hét" (next only when week doesn't contain today/future).
- Four-scene: each tile `.combine` + explicit label („Reggel: kész 07:20-kor, energia 7", „kimaradt, pótolható", „most kitölthető", upcoming text); done tiles carry `.isButton`; big counter `.combine`; „Most kitöltöm" hint „Elindítja a <title>i bejelentkezést"; decorative art `accessibilityHidden`; 2×2 grid at accessibility sizes.
- Averages: slide `.ignore` with one full sentence label; carousel folds to vertical at accessibility sizes; page labels „i. / n".
- `NaploRow`: `.ignore` + `a11y` label per row, `.isButton` when tappable, `accessibilityActions` for stepper/+2 dl („Egy csésze hozzáadása/levonása", „Két deci víz hozzáadása"), glyph and accessory hidden; stacked title/value at accessibility sizes; accessory clamped `xxxLarge`, glyph `xxLarge`.
- Journal: field label „Napló sor"; pending icon label „Még nincs elküldve"; `markNote` has `.updatesFrequently`.
- Check-in screens: dial adjustable ±1 with label/low/high spoken; progress capsules labelled; close/back buttons labelled „Bezárom"/„Vissza az előző kérdésre"; `tight` layout for AX1+ on short screens (figure hidden, dial smaller); buttons clamped to AX1; sensory feedback on chips; hero `.isHeader`.
- Reduce Motion: respected in `VKSceneCarousel` and `AHeted*` glow; `CheckinFigure` shows value state only.
- Scroll dismisses keyboard interactively; keyboard toolbar „Mentés"/„Kész".
- Copy rules: Hungarian, no emoji, never „Mezo" in a visible string.

## 10. Traps / non-obvious behaviour

1. **`env` may be nil** (daily loop attaches after first frame) — every use is guarded; a new view must render a skeleton and re-run its load when `env` appears (`.task(id: env.map(ObjectIdentifier.init))`).
2. **`marksTick` must be read** in the view body or counters never redraw (`@ObservationIgnored` storage behind it). `let _ = env.marksTick`.
3. `ledger(for:)` returns an empty ledger for unknown days — an old calendar day (older than the 14-day server span, or a week-strip jump) shows 0/4 with all moments missed (`catchUp: false` when > 7 days), and week-strip/calendar marks only exist for days the phone ever stored. The page never calls `env.refreshDay(date)` or `journalLines(on:)` for a picked day; `refreshNaplo` merges check-ins/close only, so **server-written journal lines of past days do not appear** on this page (the removed day sheet merged them via `NaploCatchUpModel`).
4. `DayFour` current moment: `.now` uses `CheckInMoment.moment(at:)` except 18:00+ → Este; moments before the current one that are not done become `missed(catchUp: true)`; Reggel is never `.upcoming` (opens=0).
5. „Most kitöltöm" passes a slot but the cover ignores it: `CheckinFlow` re-derives the moment from the clock (consistent with `DayFour` boundaries 10:00 / 14:30 / 18:00).
6. The check-in „Pótlom" cover is attached to the **page** (`fullScreenCover(item:)`), the normal check-in to the **shell** (`router.cover`) — keep presentations at those levels (boop-ios.md §9); covers must not hang inside `NavigationStack` pushes (shell comment `VilagosShell.swift:6`).
7. `EsteView` catch-up for today passes `date: nil` (`c.date == env.today`), for past days passes the date and `pastBrief` (which may still be nil if the brief has not loaded).
8. Water: `etel.addWater(200)` writes **today's** water with `date: now` of the last `loadDay` (`EtelStore.now` = noon of the picked day for past days) — it is the page's own `EtelStore`, which was loaded for the shown day, so +2 dl on a past day goes to that day (UNVERIFIED server acceptance window). Optimistic UI, retry token `failedWater` keeps the same client ref.
9. `markWritable` is 8 days; older days show counts without steppers. A `nil` count means „never set" (not 0) → show „–"; minus appears only when count > 0.
10. Kaja score: `n.kaja` comes from `kaja?.score`; `kaja` is cleared on every `pick` so the previous day's score never flashes (`NaploPage.swift:142`).
11. Edzés minutes count only finished sessions (`done == true`); „tervezett" = a session exists but not done; Kardió is the sum of done sport sessions; stress history uses 13 previous days (`NaploDays.range(endingOn: d)` excluding d).
12. Stale-brief guard: `brief?.date == d ? brief : nil` — today's brief is dropped at midnight until `MorningStore` reloads (`loading` look).
13. `NaploJournalCard` keeps its `typing` FocusState via `FocusState<Bool>.Binding` — a new journal composer must share `draft`, `typing`, `saving`, `journalProblem` with the keyboard-toolbar „Mentés" in `NaploPage` (`:102`).
14. Averages use ALL check-ins of the day for the big number (including multiple per slot) but only the newest per slot for dials; the week baseline averages every value of the 7 previous days.
15. `VKHeroPanel` is drawn with `.padding(.top, -400)` to fill under the status bar; the hero container has `.padding(.bottom, 24)`.
16. `captureJournal` writes outbox first, ledger second (`try?`) — a ledger write failure is silent; the line then appears only after server round-trip.
17. `onTab` is the only cross-tab callback; row taps to other areas must use it, `onHeted`, or `openPick`/`RitmusRouter` (no direct navigation).
18. `RitmusRouter.shared` is also driven by notifications; `ShellView.covered` blocks the workout player while a cover is up.

## 11. DEBUG preview flags (all `#if DEBUG`)

| Flag | Effect | Where |
|---|---|---|
| `-preview shell` (any `preview` key) | `RootView` builds `RitmusEnvironment.preview(...)` on a throwaway ledger/outbox (`boop-preview-ritmus` in caches), `PreviewTransport` client, invented events/goals/snapshot (HR 78, HRV 38, steps 7 420, sleep 432 min) | `Boop/RootView.swift:182`, `Ritmus/RitmusPreview.swift:12` |
| `-previewOffline YES` | `env.online = false`; closes/check-ins stay pending; recorder keeps a fake recording | `RitmusPreview.swift:62`, `PreviewNoteRecorder` |
| `-previewOpen checkin\|checkinDone\|este\|esteDone` | clock fixed to 16:02 (checkin) / 21:32 (este); seeds a 06:30 and 10:00 check-in (with note) and (este*) a goal; `esteDone` also a closed day with a journal line and plan goals | `RitmusPreview.swift:15-100`, `ShellView.swift:296-315` |
| `-previewPhase napkozben\|este` | same seeding of the morning + noon check-ins without opening a cover | `RitmusPreview.swift:19,66` |
| `-previewOpen naploDay` | opens `NaploDayDetail` for yesterday | `ShellView.swift:310` |
| `-previewOpen journal\|water\|supplements\|sport\|weight\|sleep` | opens that quick sheet | `ShellView.swift:313` |
| `-vtab ma\|naplo\|edzes\|test` | selects the tab at launch | `VilagosShell.swift:~193` |
| `-naploScroll manual\|auto\|heted` | scrolls to a section after 0.9 s | `NaploPage.swift:55-62` |
| `-naploDay yyyy-MM-dd` | picks that day at launch | `NaploPage.swift:66-68` |
| `-naploCalendar YES` | opens the calendar sheet | `NaploPage.swift:98-101` |
| `-previewAHeted naplo` (+ `card\|page\|reward\|empty\|offline`, `-hetedAnswered N`, `-hetedHetiDone YES`) | selects Napló / seeds `AHetedPreview.store` with invented week data | `VilagosShell.swift:~200`, `AHeted/AHetedPreview.swift` |
| `-previewMealMoment`, `-reminders …` | meal toast / reminder screens (not Napló) | `ShellView.swift` |

Preview data for the page: ledger days only contain what the preview seeds (today's two check-ins, optional close); the `naplo:` source is `ritmus.fetchNaplo(from:to:)` over `PreviewTransport` (UNVERIFIED what days it returns); `food`, `morning`, `dayReviews` come from the preview client (UNVERIFIED which fixtures exist for each).

## 12. Minimal API a new view needs (summary)

Data (read in body, all `@Observable`): `RitmusEnvironment` (`today`, `calendar`, `clock`, `ledger.ledger(for:)`, `dayMarks.counts(day:)` + `marksTick`, `showsPending(_:date:)`), `MorningStore` (`brief`, `brief(for:)`), `DayReviewStore` (`review(for:)`, `load`), `AHetedStore` (+ `TestadatokStore?`), `EtelStore().day/dayProblem`, `KajaDay`.
Pure builders: `DayFour.build`, `NaploDayAverages.build/previousDays`, `NaploNumbers(...)` + statics, `NaploWeek.days/shift/hasEntry`, `NaploPage.entryMarks/markWritable/ymd`, `NaploDays.range/week/days`, `EdzesFulBuild.dateLine`, `CheckinDone.answers/figures/slotName`, `CheckinFlow.clock`, `naploTime/naploWater/naploGrouped/naploOneDecimal`.
Actions: `pick(day)` (reset `kaja`, `pastBrief`, `markNote`, reload food + past brief), `refresh()`, `env.stepDayMark(kind, by:, day:)`, `etel.addWater(200)`, `env.captureJournal(text:at:)`, `openPick(.cover(.checkin|.este))`, `openPick(.quick(.journal|.supplements|.sport))`, catch-up cover (`CheckinView(env:catchUp:onClose:)` / `EsteView(env:brief:date:onClose:)`), `onTab(.edzes)`, `onHeted()`, calendar sheet.
Lifecycle hooks to replicate: task on `env` identity, task on selected day for `dayReviews.load`, `scenePhase == .active` refresh, `env.mealDraftsTick` change → `loadFood`.
