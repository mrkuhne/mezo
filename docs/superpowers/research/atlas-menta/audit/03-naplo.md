# Audit 03 — Napló (journal / how-am-I / what-happened) main page

Read-only functional audit for a visual rebuild. All paths are relative to `ios/` unless they start with `docs/`.
Hungarian strings are quoted verbatim because they are the product copy (keep them). `A=Boop/Naplo/NaploPage.swift`.

## 1. Entry

**Root view:** `struct NaploPage: View` — `Boop/Naplo/NaploPage.swift:10`.

```swift
NaploPage(onTab: (VKTab) -> Void, onHeted: () -> Void = {})
```
- `onTab` (`A:11`): switch the bottom tab. Used by exactly one control: the *Edzés* auto row → `onTab(.edzes)` (`A:313`). Shell passes `select` (`Boop/Shell/VilagosShell.swift:87`, `select` at `:171` just writes `@SceneStorage("vtab")`).
- `onHeted` (`A:13`): open the weekly page „A heted". Shell passes `{ push(.aHeted) }` (`VilagosShell.swift:87`), which appends `ShellPage.aHeted` to the Napló tab's own `NavigationStack` path (`push` `:187`, destination built at `:104-107` as `AHetedPage(store:onClose:onHeti:)`).

**Mounting:** `VilagosShell.tabPage(.naplo)` (`VilagosShell.swift:86-87`) inside `TabView` → per-tab `NavigationStack(path:)` (`:61-72`); navigation bar hidden (`.toolbar(.hidden, for: .navigationBar)` `:66`), a `BarFloor()` overlay, page body supplies its own head. `VilagosShell` itself is mounted by `ShellView.body` (`Boop/Shell/ShellView.swift:~125`), which hangs ALL sheets/covers (see §3, §8). Napló is also reachable from outside via `BoopDestination.nap(.napok)` → `shellPlace` → `.tab(.naplo)` (`Boop/Shell/HiddenAreas.swift:74`) and Boop chat card name `"naplo"` (`VilagosShell.swift:149`); simulator `-vtab naplo`.

**Environment read by `NaploPage`** (all optional unless noted; injected in `Boop/RootView.swift:99-125` on the `ShellView` subtree, except where noted):
| Declared (A:line) | Type | Injected |
|---|---|---|
| `aHeted` (`:14`) | `AHetedStore?` | `RootView` `.environment(aHeted)` |
| `env` (`:16`) | `RitmusEnvironment?` — **nil until signed-in user's daily loop exists** (nil → skeleton, see §2) | `RootView.swift:105` `.environment(ritmus)` (`ritmus` built `.live(...)` `:246` / `.preview` `:189`) |
| `morning` (`:17`) | `MorningStore?` | `RootView` `.environment(morning)` |
| `food` `\.foodClient` (`:18`) | `FoodClient?` | `RootView` `.environment(\.foodClient, food)` |
| `openPick` `\.openPick` (`:19`) | `@MainActor @Sendable (CapturePick) -> Void` (default no-op) | **`ShellView`** `.environment(\.openPick, { handle($0, afterSheet:false) })` (`ShellView.swift:~170`) — the ONLY way the page presents the check-in cover, close cover and quick sheets |
| `scenePhase` (`:20`) | `ScenePhase` | system |
| `dayReviews` (`:25`) | `DayReviewStore?` | `RootView` `.environment(dayReviews)` |
Indirect (read by children): `TestadatokStore?` in `AHetedNaploRow` (`Boop/AHeted/AHetedEntry.swift:99`); `\.dynamicTypeSize` in `NaploRow`, `NaploFourScene`; `\.trainClient`, `\.workoutFolder`, `MorningStore`, `DayReviewStore`, `\.foodClient` in `NaploDayDetail` (`NapokTab.swift:143-147,155`).

**Local `@State`** (`A:21-34`): `etel = EtelStore()` (a private store instance just for the food day), `kaja: KajaDay?`, `selected: String?` (nil = today), `pastBrief: Brief?`, `markNote: String?`, `draft`, `saving`, `journalProblem`, `@FocusState typing`, `calendarOpen`, `catchUpCover: NaploFourCover?`.

## 2. Screen inventory, top to bottom

Page = `ScrollViewReader{ScrollView{VStack(spacing: VK.gap){ hero; VStack(spacing:10){content}.padding(.h,16) }.padding(.bottom,170)}}` on `VK.ground` (`A:36-82`). 170 pt bottom inset is room for the Boop bar + tab bar.

### 2.1 Hero (`A:176-202`) — always shown
- `VKCalendarButton` (top-left, `.disabled(env == nil)`) → opens calendar sheet (§3).
- Title „Napló" (`title2` bold, header trait) and **day line** `headDate` = `EdzesFulBuild.dateLine(day(env))` (`Boop/EdzesFul/EdzesFulBuilder.swift:60`, e.g. „december 10., csütörtök"); empty string while `env == nil`.
- **Week strip** `NaploWeekStrip` (only when `env != nil`): `NaploWeek.days(today:selected:hasEntry:)` (`Boop/Naplo/NaploRows.swift:35`) = Mon–Sun week of the selected day. Per day (`NaploWeekDay` `:11`): letter (`H K Sze Cs P Szo V`), day number, `isToday`, `isSelected`, `isFuture` (button disabled), `hasEntry` (`day <= today && NaploWeek.hasEntry(ledger)`; rule `:62`: any check-in, a close, or a non-blank journal line). Mark = gold gradient disc + checkmark when `hasEntry`, else ring (dimmer for future); selected day = rounded plate; today-not-selected = 14×3 capsule underneath; reserves a 6 pt empty row (height parity with the Edzés strip).
- Backdrop `VKHeroPanel(tone: .naplo)` (bottom-rounded mesh gradient reaching under status bar).

### 2.2 When `env == nil` (`A:42-47`)
`NaploPlaceholderCards` = `VKSkeletonList("Töltöm a naplódat", heights:[140,140,140])` (`NaploCards.swift:104`) + the „A heted" row if `aHeted != nil`. No other state; no error state for env.

### 2.3 Content (`content(_:)` `A:212-251`), `d = selected ?? env.today`, `isToday = d == env.today`, `ledger = env.ledger.ledger(for: d)` (`DayLedger`, `BoopKit/Sources/BoopCore/Ritmus/DayLedger.swift:109`), `brief = isToday ? morning?.brief : pastBrief`.

1. **„Boop a napról" card** — `NapErtekelesCard(review:)` (`Boop/Napertekeles/NapErtekelesViews.swift:42`); only when `!isToday` and `dayReviews?.review(for: d)` exists. Fields of `DayReview` (`BoopCore/Napertekeles/DayReview.swift:40`): `chips[{label, tone good|watch|neutral}]`, `good` (text), `next` (optional „Másnapra" text). Loaded by `.task(id:)` (`A:71-73`) → `dayReviews.load(d)` (cache-first, re-ask ≥10 min, `DayReviewStore.reaskAfter`). Today/future: never shown. Offline: cached text stays; no error UI. No score shown.
2. **„A nap négy bejelentkezése" scene** — `NaploFourScene` (`Naplo/NaploFourScene.swift:9`), inputs built at `A:221-233`:
   - `moments = DayFour.build(date:today:checkIns:closed:now:calendar:)` (`BoopCore/Ritmus/DayFour.swift:34`) → 4 `DayFour.Moment` slots `06:30 Reggel`, `10:00 Délben`, `14:00 Délután`, `20:00 Este`. States: `.done(time, energy?)`, `.missed(catchUp: Bool)` (catch-up only within 7 days back / today), `.upcoming(opensAt: "10:00-tól" | "14:30 után" | "18:00-tól")`, `.now` (today only: current window; from 18:00 the Este slot). The Este slot counts as done if the day is closed (`ledger.close != nil`) OR it has a 20:00 check-in.
   - Shows: big count `done` of „/ 4 kész"; when a moment is `.now`: „A {reggeli|…}i bejelentkezés most nyitva" (`open.title.lowercased()+"i"` — a naive suffix, see traps); per moment a 70 pt drawn tile (art `kaja-ikon-morning|checkin|recovery|evening`), title, and a state line: done → `naploTime(time)` + „\nenergia N"; missed → „kimaradt" (+ **Pótlom** pill if `catchUp`); now → „most"; upcoming → the `opensAt` text. Done = green check badge; now = gold glowing ring; missed = dashed ring; selected done = outer ring. 4 columns, 2×2 at accessibility type sizes.
   - Tap on a **done** tile toggles `selected` slot; below the grid the detail closure renders `VKCheckInDetail` (`BoopDesign/Vilagos/VKRitmus.swift:197`) with `heading: "\(CheckinDone.slotName(slot).uppercased()) · \(CheckinFlow.clock(capturedAt, calendar))"`, `pending: env.showsPending(c, date: d)` (shows „még a telefonon"), `answers: CheckinDone.answers(c)`, `note: c.note`, `snapshot: CheckinDone.figures(c)` (HR / HRV vs usual / steps / sleep at that moment). Detail picks the newest check-in of that slot. Hint line „Koppints egy kész bejelentkezésre a válaszaidért." when `done > 0` and none selected.
   - Primary button when a moment is open: white capsule „Most kitöltöm · {Reggel|Délben|Délután|Este}"; else, on today with all current done (`onNew != nil`), `VKButton("Új bejelentkezés", plus)`. Past days: neither (read-only, plus Pótlom pills).
3. **„A napod átlaga" carousel** — `NaploAverageCarousel(items: NaploDayAverages.build(day: ledger.checkIns, previous: previousDays(d).map{ledger.checkIns}))` (`NaploFourScene.swift:153`; builder `Naplo/NaploDayAverages.swift:32`). Hidden entirely if no item. One `VKSceneCarousel` slide (height 320) per answer present that day, order Energia · Hangulat · Feszültség (key `stress`, higher = worse) · Test: caps title, big `day` average (`naploOneDecimal`, Hungarian comma) „/ 10 · napi átlag", comparison line `versusWeek` („mint a heti 5,8‑es átlagod" within ±0.3, else „magasabb/alacsonyabb a heti X‑es átlagodnál", green/red with stress inverted), and four `VKDialRing`s (72 pt, one per moment, hues: orange, yellow, coral, `.alvas`; value = newest answer of that slot, „–" if none, dimmed). Averages = mean over all check-ins of the day; week = mean over all check-ins of the 7 preceding calendar days (UTC-calendar day strings). Drawn art per answer (`kaja-ikon-load|react-good|hrv|yoga`).
4. **„A heted" row** `hetedRow` (`A:172`) = `AHetedNaploRow(store:onOpen:)` (`Boop/AHeted/AHetedEntry.swift:95`), only when `aHeted != nil`; rendered for any selected day. Shows icon, „A heted · {store.range}", subtitle = `store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")`, a `VKDialRing` of `store.done(hasHeti:)/steps` („kész" when `store.isDone`; hidden when `steps == 0`), chevron. Tap → `onHeted`.
5. **„Kézi rögzítés" (today) / „Kézi rögzítés · ezen a napon" (past)** (`manualRows` `A:253`), anchor id `"manual"`. Each is a `NaploRow` (`NaploRows.swift:158`: glyph disc, title, value, accessory; min 58 pt; stacked layout at accessibility sizes):
   - **Víz** — value from `etel.day` (a `FoodDay` loaded by `EtelStore.loadDay(food:now:)`): `"{naploWater(consumed.water)} / {naploWater(targets.water)}"` (`naploWater`: „600 ml" / „1,2 l"); no target → just consumed; no day: „most nem elérhető" if `etel.dayProblem != nil`, else „–". Accessory `+2 dl` button (only when the day loaded) → `Task { markNote = await etel.addWater(200) }` (`Boop/Etel/EtelRoom.swift:722`: optimistic add, returns toast text „Víz +200 ml" / „Nem sikerült elküldeni — próbáld újra" / „Most nem tudom elküldeni" if no food client). Online-only (no outbox). Works for past days too (the store's `now` is that day's noon).
   - **Koffein** (`cup.and.heat.waves.fill`, unit „csésze") and **Alkohol** (`wineglass.fill`, unit „ital") via `markRow` (`:282`): value `"\(count) csésze|ital"`, or `"– csésze|ital"` when never set (dim). Accessory stepper (− hidden at 0, +) only when `markWritable(day, today)` (`:298`: from 7 days back through today; older days read-only, future none). Count source `env.dayMarks.counts(day:)` (`DayMarksStore`, `BoopCore/Ritmus/DayMarks.swift:28`), re-read on `env.marksTick`.
   - **Kiegészítők** — only when `isToday`; value „mai adagok", arrow → `openPick(.quick(.supplements))`.
   - **Sport rögzítése** — always; arrow → `openPick(.quick(.sport))`.
   - Inline `markNote` footnote under the rows (sticky error „Most nem sikerült elmenteni — próbáld újra." or the water toast) — never auto-cleared except by a later successful mark or day change (`pick` resets it).
6. **„Mai bejegyzések" (today) / „Bejegyzések" (past)** — `NaploJournalCard` (`NaploCards.swift:35`, `VKTintCard` hue alvas2): today = multiline `TextField` „Mi történt ma?" (2–6 lines, a11y label „Napló sor") + buttons **Mentés** (primary when text non-blank; label „Mentés…" while `saving`) and **Másik napra** (calendar glyph); past day = a single **Hozzáírás** button instead of field+buttons; an error line `journalProblem` (red); then lines newest first (blank-text lines hidden) each `HH:mm` + text + `icloud.slash` + a11y „Még nincs elküldve" when `line.pending`; empty text „Ma még nincs napló-sor." / „Erre a napra nincs napló-sor.". Data = `ledger.journal` ONLY (phone ledger; server lines for other devices arrive only if the ledger merge brought them — see traps). Keyboard toolbar (`A:103-112`): `Mentés` (when focused) + `Kész`.
7. **„Automatikus"** (`autoRows` `A:302`, anchor `"auto"`), numbers from `numbers(env:day:brief:)` (`A:363`) → `NaploNumbers` (`BoopCore/Ritmus/NaploNumbers.swift:5`). Placeholder logic: `loading = (brief == nil)`.
   - **Lépés** (`figure.walk`): `"{steps} / {goal}"` grouped Hungarian (`naploGrouped`), from `brief.day.steps` / `stepsGoal` (default 8000); no steps → „–" while brief loading, else „nincs adat". Ring accessory = steps/goal.
   - **Edzés** (`dumbbell.fill`): `"{n} perc"` = `NaploNumbers.gymMinutes(brief.day.session)` (only when `session.done`; `doneMinutes ?? minutes`); else „tervezett" if the brief has a session not done, else „0 perc" (dim). Arrow → `onTab(.edzes)`.
   - **Kardió** (`heart.fill`): sum of `done` sport sessions' minutes (`sportMinutes`), else „0 perc" (dim). No tap.
   - **Stressz** (`waveform.path.ecg`): latest check-in `stress` answer of the day (`NaploNumbers.latestStress`) → `"{v} / 10 · {word}"`, word = „magasabb a szokottnál" (tone worse, red `VK.worse`) / „alacsonyabb a szokottnál" (better, `VK.better`) / „a szokott szinten" (neutral with a baseline); baseline = mean of the latest stress of up to 13 preceding days, needs ≥ 3 days (`minBaselineDays`), band ±2.0 (`stressBand`); none → „nincs bejelentkezés".
   - **Kaja-pontszám** (`fork.knife`): `"{kaja.score} / 100"` + ring; `kaja` = `food.kajaDay(on:week:false)`; states „még zárva" (`kaja.locked`), „nincs pontszám" (food day loaded/failed but no score), „–" (not yet loaded).
Missing values are never shown as 0 (exception: Edzés/Kardió show „0 perc"). No separate section for food photos, close summary, energy curve or gym/close catch-up on this page (those live in `NaploDayDetail`, §5/§6).

States summary: **loading** = skeleton when `env == nil`; per-row „–" while brief/food load; **empty day** = rows with „–"/0 and journal empty-line; scene shows 0 / 4 and missed/upcoming tiles; averages carousel hidden; **error** = row-level words only (no page-level error); **offline/pending** = `icloud.slash` on journal lines, `VKCheckInDetail` „még a telefonon" for pending check-ins, optimistic mark counts, water row „most nem elérhető"; **past vs today** per §2.3 (review card, read-only scene except Pótlom, no Kiegészítők row, Hozzáírás instead of inline field, marks limited to 7 days).

## 3. Interactions

| Control | Effect | Exact symbol to call |
|---|---|---|
| Calendar button (hero) | sheet `VKCalendarSheet(selected: noon of day, hue: .terheles, marks: Self.entryMarks(env), latest: BoopClock.now())`; pick → close + `pick(ymd)` | `calendarOpen = true` (`A:179`); sheet `A:87-97`, `.vkSheetStyle()`; picks via `Self.ymd(_:calendar:)` `A:116`. `entryMarks` (`A:123`) = days of last 90 with `NaploWeek.hasEntry` |
| Week-strip day tap | change selected day | `pick(_ day: String)` (`A:135`): `selected = (day == today ? nil : day)`, resets `pastBrief`, `markNote`, `kaja`, then `loadFood()` + `loadPastBrief()` |
| Week-strip swipe (>50 pt horizontal) / VoiceOver „Előző hét" / „Következő hét" | same weekday ±1 week, clamped to today | `pick(NaploWeek.shift(d, weeks:, today:))` (`NaploRows.swift:50`) |
| Done moment tile | toggle detail inline | local `selected` slot in `NaploFourScene` (no outside call; detail closure supplies `VKCheckInDetail`) |
| „Most kitöltöm · X" | opens check-in cover (or evening close for slot `"20:00"`) | `openPick(.cover(slot == "20:00" ? .este : .checkin))` → `ShellView.handle` → `router.open(cover)` → `.fullScreenCover` renders `CheckinView(env:catchUp: nil)` / `EsteView(env:brief:)` (`ShellView.swift:~196-210`) |
| „Új bejelentkezés" (today, all done) | same cover | `openPick(.cover(.checkin))` |
| **Pótlom** pill (missed tile, ≤ 7 days) | page-level full-screen cover for that day+slot | `catchUpCover = NaploFourCover(date: d, slot:)` (`A:230`, struct `A:388`); cover `A:76-86`: slot ∈ moments → `CheckinView(env:, catchUp: .init(date:, moment:)) { catchUpCover = nil }`; else (`20:00`) `EsteView(env:, brief: today ? morning?.brief : pastBrief, date: today ? nil : date) { … }` |
| „A heted" row | push weekly page | `onHeted()` → `push(.aHeted)` |
| Víz „+2 dl" | add 200 ml | `etel.addWater(200)` → text into `markNote` |
| Koffein / Alkohol − / + | change day count | `env.stepDayMark(_ kind: DayMarkKind, by: ±1, day:)` (`Naplo/NaploMarks.swift:11`, returns new count or nil outside 0…30; throws if the phone cannot keep it → `markNote` error). Writes ledger-first (`dayMarks.set`), queues `DayMarkerPayload` in `outbox` with rollback, `sendNow()` |
| Kiegészítők row | quick sheet | `openPick(.quick(.supplements))` → `SupplementsSheet(onDone:)` (`QuickSheets.swift:~330`) in `.sheet(item: $quick)` `.vkSheetStyle([.large])` |
| Sport rögzítése row | quick sheet | `openPick(.quick(.sport))` → `SportLogSheet(tonight:lastRpe:withWhen: true)` |
| Journal **Mentés** (also keyboard bar) | save line for **today** now | `saveJournal(env)` (`A:348`) → `env.captureJournal(text:at: BoopClock.now())` (`Ritmus/RitmusEnvironment.swift:332`: enqueue outbox (rollback on failure) then `ledger.addJournal(... pending: true)` then `sendSoon()`); on success clears draft, `typing=false`; on failure `journalProblem = "Most nem sikerült elmenteni — próbáld újra."` |
| Journal **Másik napra** / **Hozzáírás** | open the journal sheet | `openPick(.quick(.journal))` → `JournalSheet(onDone:)` (see §5) |
| Edzés auto row | switch tab | `onTab(.edzes)` |
| Keyboard „Kész" | dismiss | `typing = false` |
| Pull-to-refresh | **none** (no `.refreshable`) | refresh happens on appear/foreground only (§4) |

Presentation rule (boop-ios.md §9): the page never presents quick sheets / `Checkin`/`Este` covers itself, except `catchUpCover` and the calendar sheet (own, page level). A new design must keep calling `openPick`.

## 4. Data sources

**Selected day.** Owned by `NaploPage.selected: String?` (nil = today). Changed only by `pick(_:)` (strip tap/swipe, calendar). Debug `-naploDay yyyy-MM-dd` calls `pick` on load (`A:65-68`). `RitmusEnvironment.today` (`Ritmus/RitmusEnvironment.swift:532`) = `day(of: clock())` in the owner's gregorian calendar (`env.calendar`, device zone). Selection survives only while the view lives (no SceneStorage) and is NOT reset at midnight (a still-selected old "today" becomes a past day correctly; `selected == nil` follows the new today).

**`RitmusEnvironment`** (`@MainActor @Observable`, `Ritmus/RitmusEnvironment.swift:13`) — what Napló reads/writes:
- `ledger: LedgerStore` → `ledger(for: "yyyy-MM-dd") -> DayLedger {date, checkIns[LedgerCheckIn], goal, close: LedgerClose?, journal[LedgerJournal], plans}`; `LedgerCheckIn {id, slot, capturedAt, values["energy"|"mood"|"stress"|"body"|"mental"|…: Int], note, pending, snapshot…}` (`DayLedger.swift:6`). Pending = not yet delivered by the outbox.
- `dayMarks: DayMarksStore` + `marksTick`; `stepDayMark`, `setDayMark(_:count:day:)`, `refreshDayMarks()` (`NaploMarks.swift`). Server window = `NaploDays.range(endingOn: today)` (14 days); a server read never overrides keys still queued in the outbox or tapped after the read began (`dayMarkGeneration` / `dayMarkWrittenAt`).
- `refreshNaplo(force: Bool = false)` (`:712`) — fetches the last 14 days from the server and `ledger.mergeCheckInsAndClose`; throttled to once per 300 s unless `force`. Quietly nothing offline.
- `captureJournal(text:at:)` (`:332`), `showsPending(_:date:)` (`:217`), `refusal(forCheckIn:date:)`, `journalLines(on:)` (server lines of a day), `online`, `outbox`, `clock`, `calendar`, `mealDraftsTick`.
- `refused: [UUID: OutboxItem]` + `retry(_:)` exist (items the server refused → „nem sikerült elküldeni / Újra") but **are not surfaced on this page** (only `VKCheckInDetail` consults `showsPending`).

**Loading/refresh on the page** (`A:64-76,146-170`): `.task(id: env identity)` → `refresh()` = concurrently `loadFood()`, `env.refreshNaplo()`, `env.refreshDayMarks()`, `loadPastBrief()`; re-run on `scenePhase == .active` and when `env.mealDraftsTick` changes (re-loads food only). `.task(id: "selected|env|dayReviews")` loads the day review for past days. `loadFood()`: `food.kajaDay(on: when, week: false)` in parallel with `etel.loadDay(food:now:)`; `when` = now for today, noon of the picked day otherwise; a late answer for a day no longer selected is dropped (`if day(env) == d`). `loadPastBrief()`: `morning.brief(for: d)` (`BoopCore/Morning/MorningClient.swift:101`) for past days only; today's brief is `morning?.brief`.

**Other stores / builders:** `MorningStore.brief` / `brief(for:)` → `Brief.day.{steps, stepsGoal, session{done, doneMinutes, minutes}, sport[{done, doneMinutes, minutes}]}`; `EtelStore` (`Boop/Etel/EtelRoom.swift:35`, `day: FoodDay?`, `dayProblem: FoodFetchError?`, `loadDay`, `addWater`); `KajaDay` (`BoopCore/Etel/KajaModels.swift:6`, `.score`, `.locked`); `DayReviewStore` (`BoopCore/Napertekeles/DayReview.swift:110`, `review(for:)`, `load(_:force:)`); `AHetedStore` (`BoopCore/AHeted/AHetedStore.swift`: `range`, `current?.memoir?.title`, `isDone`, `steps(hasHeti:)`, `done(hasHeti:)`, `cardOpen`).

**Pure builders (display values already computed):** `DayFour.build` (moments), `NaploDayAverages.build/previousDays` (`NaploDayAverage{title, day, week, moments[4], versusWeek}`), `NaploNumbers.init/latestStress/gymMinutes/sportMinutes`, `NaploWeek.days/shift/hasEntry`, `NaploDays.week/days/range` (`BoopCore/Ritmus/NaploDays.swift`), `NaploCheckinSummary` (`NaploCards.swift:10`; **unused by the page now**, five newest answers incl. Fej), `NaploCatchUps.compute` (`BoopCore/Ritmus/NaploCatchUps.swift:8`, drives the legacy day sheet), `CheckinDone.answers/figures/slotName`, `CheckinFlow.clock/momentName`, `EdzesFulBuild.dateLine`, `whenResolved/whenToast` (`BoopCore/When`).

## 5. Reusable building blocks

**Embeddable as-is (view-model free, taking primitives or plain models):**
- `NaploWeekStrip(days: [NaploWeekDay], onPick:, onWeek:, hue: VKHue = .terheles, markWords:)` (`NaploRows.swift:68`) — also reused by Test (`TestPage.hero`, hue/markWords params). Look-coupled (VK glass, gold marks) but contains the swipe + VoiceOver week actions worth copying.
- `NaploRow(icon:hue:title:value:valueColor:accessory:a11y:onTap:)` + `NaploRowAccessory {stepper, add, arrow, ring, none}` (`:145,158`) — the full a11y action set (stepper actions `accessibilityActions`) lives here; `VK*` look.
- `NaploFourScene(moments:calendar:checkIns:detail:onNow:onCatchUp:onNew:)` (`NaploFourScene.swift:9`), `NaploAverageCarousel(items:)` (`:153`) — logic-complete, heavily `VK`/kaja-art styled.
- `NaploJournalCard(lines:calendar:draft:typing:saving:problem:onSave:onLonger:isToday:)` (`NaploCards.swift:35`).
- `NapErtekelesCard(review:)`, `NapErtekelesChips(chips:)`, `NapErtekelesSheet(review:eyebrow:onAsk:)` (`Napertekeles/NapErtekelesViews.swift`).
- `AHetedNaploRow(store:onOpen:)` (`AHeted/AHetedEntry.swift:95`).
- `VKCheckInDetail(heading:pending:answers:note:snapshot:)` (kit, `VKRitmus.swift:197`) — the answers grid; or rebuild from `CheckinDone.answers(c) -> [CheckInDetailAnswer{label,value?,detail?}]` and `CheckinDone.figures(c) -> CheckInSnapshotFigures`.
- Kit: `VKCalendarButton(action:)` / `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (`VKCalendar.swift`), `VKSectionTitle`, `VKTintCard`, `VKSceneCarousel`, `VKDialRing`, `VKSkeletonList`, `VKHeroPanel`.
- Presented flows needing nothing but the call: `CheckinView(env:catchUp:onClose:)` (`Ritmus/CheckinView.swift:17`; `CheckinFlow.CatchUp {date, moment}` `CheckinFlow.swift:56`), `EsteView(env:brief:date:onClose:)` (`Ritmus/EsteView.swift:21`), `JournalSheet(onDone:)`, `SupplementsSheet`, `SportLogSheet`, `WorkoutAsPlannedSheet` — all via `openPick` / the existing page-level covers.

**Tightly coupled to the current look:** `NaploFourScene.moment`/`pill`, carousel `slide` (gradients, `kaja-ikon-*` art, `.vkSceneFade()`), `NaploRow` (`VKGlyphDisc`, `VKCardBackground`, `.vkTint`), hero (`VKHeroPanel`, `VKCalendarButton` glass), `NaploJournalCard` (`VKTintCard`, `VKButton`), `NaploCatchUpBlock`, `NaploMealPhotos`, `NapokTab` rows (`nkGlass`, legacy Napkelte kit).

**Day detail — `NaploDayDetail(env: RitmusEnvironment, date: String)`** (`Naplo/NapokTab.swift:137`; representative detail page, **a sheet, not a pushed page**, and **not reachable from the live Napló tab** — see §6). Blocks in order, all in `VKSheetFrame(tone: .naplo, eyebrow: "Napló", title: NaploDate.label(date,today:calendar:))` („Ma · szerda · dec. 10." / „Tegnap · …" / „szerda · dec. 3."):
1. `NaploCatchUpBlock(model:onCheckIn:onGym:onClose:)` (`NaploCatchUp.swift:106`): card „Pótlás" with 3 moment chips (done tick / „–"), one door per missing moment „Check-in pótlása: {reggeli|…}", „Edzés pótlása: {title}" (gym template day of that weekday not yet done in that Mon–Sun week and no live workout), and „A nap még nincs lezárva." + „Lezárom a napot". Window: today = only passed moments; past = all missing, close, gym, within 7 days (`NaploCatchUps.compute`).
2. `NapErtekelesCard` if a review exists (`dayReviews.review(for:)`; `.task` loads it for `date < today`).
3. `ClosedDayCard(rows: EsteFlow.summaryRows(for: close), quote: EsteFlow.quote(for: close, in: day, voiceFailed: false))` when `day.close != nil` (`Ritmus/ClosedDayCard.swift`).
4. `NaploDayEnergy` (`:207`): `VKEnergyCurveCard(title: "AZ ENERGIÁD", trailing: filledLabel, dots: check-ins with energy, selected:)` + tapped dot → `VKCheckInDetail`; only when `day.curvePoints` non-empty.
5. `NaploJournalLines(lines: catchUp.journalLines)` „A nap sorai" (ledger + server lines merged by id, `NaploCatchUpModel.mergedLines`, `NaploCatchUp.swift:56`).
6. `NaploMealPhotos(model: NaploMeals)` (`:283`) „A nap ételei": every meal with `hasPhoto` (`naploPhotoMeals`), 190 pt photo (`food.photo(mealId:)` fetched concurrently, placeholder camera glyph if not yet/never), title or `etelSlotLabel(meal.slot)` + slot label; state line via `naploPhotoNote(loaded:failed:mealCount:photoMeals:photosMissing:photosDone:)`: „Az étkezéseid képeit most nem látom." / „Az étkezések betöltése folyamatban" / „Erről a napról nincs étkezési fotód." / „Egy-két képet most nem tudtam betölteni."; section absent without a food client.
Its model `NaploCatchUpModel(env:date:train:morning:liveWorkoutFile:)` (`NaploCatchUp.swift:11`; `load() async`, `recompute()`; props `catchUps`, `doneSlots`, `journalLines`, `brief`, `gymTitle`, `gymTemplateId`, `loading`) reads `train.blockPlan()/todayWorkout/history`, `env.outbox.queue`, `env.journalLines(on:)`. Presents its own `fullScreenCover`s (`CheckinView` catch-up / `EsteView`) and gym `.sheet` (`NaploGymCover` → `WorkoutAsPlannedSheet(templateSessionId:date:title:train:onDone:)`) — the documented exception to page-level presentation. Re-syncs on `.onChange(of: env.ledger.ledger(for: date))`.

**Journal quick-log — `JournalSheet(onDone: (String?) -> Void)`** (`Capture/QuickSheets.swift:272`), presented by `ShellView.quickSheet(.journal)` (`ShellView.swift:114`) inside `.sheet(item: $quick){ … .vkSheetStyle([.large]) }`. Layout: `VKSheetFrame(tone: .naplo, eyebrow: "Gyors rögzítés", title: "Napló")`; card with „Mi történt?" multiline field (prompt „Egy sor is elég…", 3–8 lines, auto-focus on appear, keyboard „Kész"); `VWhenRow(title: "Melyik nap", hue:, choice: $when)` (`WhenChoice` now / yesterday / other, clamped to the last 7 days, `BoopCore/When/When.swift`); hint „A Napló oldalon látod a nap sorai között; az esti zárás külön kérdez rá a napra."; bottom `VKSheetFoot(title: "Mentem", busy:, disabled: text blank, error:)`. Save = `ritmus.captureJournal(text: words, at: whenResolved(when, now:, calendar: .current))` then `onDone(whenToast("Naplóba írva", choice:, now:, calendar:))` — the shell shows that string as a toast (`ShellView` `done` closure: `quick = nil; toast = text`); failure text „Nem tudtam eltenni a telefonra — próbáld újra.". Needs `RitmusEnvironment` (no-op if nil). Also opened from the „+" panel (Napló door).

## 6. Sub-pages reachable from this screen

| Destination | How opened | Kind |
|---|---|---|
| Check-in (now) | `openPick(.cover(.checkin))` | full-screen cover at `ShellView` (`CheckinView`) |
| Evening close (now) | `openPick(.cover(.este))` | full-screen cover (`EsteView`) |
| Check-in / close catch-up of a past or earlier moment | `catchUpCover` (`A:76`) | full-screen cover at `NaploPage` |
| Journal sheet | `openPick(.quick(.journal))` | sheet at `ShellView` |
| Supplements sheet | `openPick(.quick(.supplements))` (today only) | sheet at `ShellView` |
| Sport log sheet | `openPick(.quick(.sport))` | sheet at `ShellView` |
| Calendar | `calendarOpen` | sheet at `NaploPage` |
| A heted | `onHeted` → `push(.aHeted)` | pushed `AHetedPage` on Napló's NavigationStack |
| Edzés tab | `onTab(.edzes)` | tab switch |
| Day detail `NaploDayDetail` | **not opened by `NaploPage`** (the selected day renders inline). Only used by `NapRoomPage` Napok / `MaiView` (`Nap/NapRoom.swift:76`, `Nap/MaiView.swift:185`; reachable via the unreferenced `KezdolapView`'s `.nap` route) and the debug `-previewOpen naploDay` (`ShellView.swift:~187`). Treat as a legacy sheet whose unique features (gym catch-up, close summary, energy curve, meal photos) have no home on the live page. |
| `NapokTab` (14-day list, `NaploDayRowView`, `NaploEmptyDayRow`, `MiniEnergyLine`) | legacy Nap room only | not part of the live Napló tab |
Szokások (habit marks) are **not** present on Napló: no `Szokasok`/`HabitStore` reference in `Boop/Naplo/**` (only `RitmusRouter.openSzokasok` → Ma). The "marks" on Napló are the Koffein/Alkohol day markers (`DayMarkKind`).

## 7. Simulator preview

Launch (DEBUG): `xcrun simctl launch --terminate-running-process <sim> io.mrkuhne.boop -preview shell -vtab naplo [flags]` (README `ios/README.md:42`; `--terminate-running-process` or the flags are ignored). `-preview shell` builds `RitmusEnvironment.preview` (`Ritmus/RitmusEnvironment+Preview` = `Ritmus/RitmusPreview.swift:12`): empty throwaway ledger unless flags below; `PreviewTransport` answers brief/food/review.
| Flag | Effect |
|---|---|
| `-vtab naplo` | opens the Napló tab (`VilagosShell.swift:~198`) |
| `-naploDay yyyy-MM-dd` | picks that day on load (`A:65`) — a past day shows Pótlom pills, read-only scene, review card (if the preview server has one), Hozzáírás |
| `-naploScroll manual\|auto` | scrolls to the Kézi / Automatikus section 0.9 s after load (`A:56`) |
| `-naploCalendar YES` | opens the calendar sheet |
| `-previewPhase napkozben\|este` | seeds today's 06:30 + 10:00 check-ins (energy 7/6, stress 3/5, note on the second) → done tiles, detail, averages carousel; clock 13:40 / 21:10 (`RitmusPreview.swift:17,56-71`) |
| `-previewOpen este\|esteDone` | clock 21:32; `esteDone` adds a close + journal line (pending when offline) → Este tile done, journal line shown; `-previewOpen checkin` clock 16:02 (+ the same two check-ins) |
| `-previewOffline YES` | no net: journal/marks/check-ins stay pending (`icloud.slash`, „még a telefonon"), water row loses its accessory/„most nem elérhető" depending on food client, `refreshNaplo` quiet |
| `-previewOpen journal\|supplements\|sport\|capture` | opens that quick sheet / the „+" panel straight away (`ShellView.swift:~270`); `-previewWhen tegnap` presets the sheet's Melyik nap to yesterday |
| `-previewOpen checkin -previewCatchup YES` | check-in as yesterday's dél catch-up |
| `-previewOpen naploDay` | the legacy `NaploDayDetail` sheet for yesterday (PÓTLÁS block, close/energy/journal/meal sections) |
| `-previewAHeted naplo` | selects Napló to show the „A heted" entry row (`VilagosShell.swift:~203`); `page\|reward\|empty\|offline` open the page |
| `-holdLoading YES` | affects Ma/Kaja/Testadatok skeletons, **not** Napló (`ReviewSwitch.holdLoading` is not read in `Boop/Naplo`) |
| `-boop.appearance light` | light look |
Not seeded by any flag: an empty ledger for today (default `-preview shell` already shows it: 0 / 4, nothing missing before 10:00), a journal line on a *past* day, a `refused` outbox item, marks > 0 (tap them), food photos (needs `-previewHome etel -etelDay photo` for the Étel side; Napló's own photo section only exists in the legacy sheet).

## 8. Traps

1. **Presentations hang at page/shell level** (boop-ios.md §9; `NaploPage` docstring `A:3-9`). Never `.sheet`/`.fullScreenCover` a quick sheet or Check-in/Este from inside a card or a scroll row; call `openPick`. The two page-owned presentations (`catchUpCover`, calendar) hang on `NaploPage`'s root. Pushed pages hide the tab bar via `.vkPage()`; the „Kérdezd Boopot" accessory is disabled while a page is pushed (`VilagosShell.swift` `askBoopAccessory(shown:)`, mezo-r36n9.367).
2. **`.refreshable` leaks into every sheet below it** (boop-ios.md §9, mezo-r36n9.156): apply it to the page view itself before any `.sheet` chain — Napló currently has none.
3. **Optimistic ledger-first writes.** Journal/marks/check-ins show instantly and are `pending` until the outbox delivers; marks restore the previous count on enqueue failure (`NaploMarks.swift:34-44`). A new design must keep calling `captureJournal` / `stepDayMark` (never write the ledger directly) or the outbox, retries and server merge break.
4. **Day-marker window:** `markWritable` = today-6…today only (server takes 7 days back to tomorrow, owner zone); older days must render read-only. Max count 30 (`DayMarkerPayload.maxCount`), `nil` return = silent no-op. Counts are "never set" (nil → „– csésze") vs 0.
5. **`refreshNaplo` covers only the last 14 days** (`NaploDays.span`) and is throttled to 300 s; the 90-day calendar dots (`entryMarks`) and week-strip ticks for older days reflect only what the phone's ledger holds (local captures / earlier merges), so old weeks look empty even if the server has data. Past-day brief/food are fetched per day on demand (no cache layer on this page; blank until answers).
6. **Stale-answer guards:** `pick` nils `kaja` and `pastBrief`; `loadFood`/`loadPastBrief` drop answers for a no-longer-selected day (final review I-2). Keep that if the selected day moves into another model.
7. **Journal list is ledger-only.** `NaploJournalCard(lines: ledger.journal)` does not merge `env.journalLines(on:)` (server lines written on another device / for a past day); the legacy `NaploCatchUpModel.mergedLines` does. „Erre a napra nincs napló-sor." can therefore be wrong for a past day. Blank-text lines (voice notes awaiting transcript, `text == nil`) are hidden.
8. **Evening slot logic:** Este is `.done` if the day is closed even without a 20:00 check-in (time then falls back to `now`); from 18:00 the *current* moment is Este, and earlier unfilled moments become `missed(catchUp: true)`. The „most nyitva" sentence appends „i" to the lowercased title („reggeli", „délbeni"?, „délutáni", „esti") — „Délben"+"i" = „délbeni" is the existing wording; keep or fix deliberately. Past-day Este catch-up goes through `EsteView(date:)` and stamps 21:00 (`esteCatchUpInstant`); other catch-ups stamp the moment's own time (boop-ios.md §9, mezo-r36n9.159) — never use „now".
9. **Gym/close catch-up and meal photos are absent from the live page** (only in `NaploDayDetail`). A redesign that claims "no function lost" must decide whether to bring them back (the data builders `NaploCatchUps`, `NaploMeals` exist) — the current page's `NaploCheckinSummary` (`NaploCards.swift:10`) and `NaploEmptyDayRow` are dead code on this page.
10. **Water is online-only** (`FoodClient.water`, no outbox; `failedWater` keeps a client ref so retrying the same amount is idempotent). The row shows no accessory until the food day loaded; a failed add rolls back unless a refresh replaced the day.
11. **Accessibility contract carried by the rows:** `NaploRow` collapses children and exposes `accessibilityActions` for stepper/add (visible buttons are `accessibilityHidden`); strip day buttons have custom labels; scene tiles `.combine` with state text; carousel slides are `.ignore` with a composed label; icons keep size while text grows (`dynamicTypeSize(...xxLarge)`); strip and scene fold to 2×2 / stacked at accessibility sizes. Also: no emoji, no „Mezo" in visible strings (project rule).
12. **Debug-only hooks** (`-naploScroll`, `-naploDay`, `-naploCalendar`) are `#if DEBUG` and rely on the `.id("manual")` / `.id("auto")` anchors and `ScrollViewReader`; keep ids if the sections move.
13. **`NaploDays.previousDays` / `NaploWeek.shiftDays` use a UTC calendar** (no DST edge) while `env.calendar` is device-zone gregorian; both operate on `yyyy-MM-dd` strings, so mixing `Date` arithmetic in a new design can shift a day.
14. **Persisted state:** none on this page (selected day, draft text and scroll are in-memory; `@SceneStorage("vtab")` only remembers the tab). The draft journal text is lost on tab teardown? — the `TabView` keeps tabs mounted, so it survives tab switches but not app relaunch.

## Open uncertainties
- Exact `ShellView.swift` line numbers for `openPick`/covers are approximate (`~`); verified by reading but not re-anchored per line.
- Whether `KezdolapView`/`NapRoom` can still be reached in a shipped build (only code references found; they are described as "unreferenced" in `ShellView`).
- Sizes/assets of `kaja-ikon-*` art were not audited (assets catalogue not opened).
