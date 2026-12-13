# Functional audit — Napló (journal / how-I-am) page

Scope: `ios/Boop/Naplo/NaploPage.swift` and everything it opens. READ-ONLY audit for the Atlas/Porcelan redesign: the new layout must keep every function below. Paths are relative to `ios/`; `BK` = `BoopKit/Sources`. (`ios/Rpg/**` is a legacy mirror of the same tree; ignore it.)

Important scoping fact: **NaploPage does NOT use** `NapokTab`, `NaploCatchUpBlock`, `NaploJournalLines`, `NaploDayDetail`, `NaploCheckinSummary` (dead code, `Boop/Naplo/NaploCards.swift:10`). Those belong to the Nap room's "Napok" tab and the past-day sheet (documented in section 2.J as adjacent surfaces, because the task named them).

---
## 1. Host contract

Created in `Boop/Shell/VilagosShell.swift:86-87`:
```swift
case .naplo:
    NaploPage(onTab: select, onHeted: { push(.aHeted) })
```
Declaration (`Boop/Naplo/NaploPage.swift:10-13`):
```swift
struct NaploPage: View {
    let onTab: (VKTab) -> Void                 // used only by the Edzés row: onTab(.edzes) (switches tab)
    var onHeted: () -> Void = {}               // „A heted" row: shell pushes ShellPage.aHeted on the Napló tab's NavigationStack
```
Hosted inside the tab's own `NavigationStack(path:)` with `.toolbar(.hidden, for: .navigationBar)` and `.overlay(alignment: .bottom){ BarFloor() }` (VilagosShell.swift:48-52). `select(_:)` writes `@SceneStorage("vtab")`.

Environment the page reads (all injected app-wide in `Boop/RootView.swift:101-135`, plus ShellView):

| Property (NaploPage.swift) | Type | Created / injected |
|---|---|---|
| `aHeted` :14 | `@Environment(AHetedStore.self) AHetedStore?` (BK/BoopCore/AHeted/AHetedStore.swift:41) | RootView `@State aHeted`, `.environment(aHeted)` :119 |
| `env` :16 | `@Environment(RitmusEnvironment.self) RitmusEnvironment?` (`Boop/Ritmus/RitmusEnvironment.swift:13`, @MainActor @Observable) | RootView `@State ritmus`, `.environment(ritmus)` :105; built by `RitmusEnvironment.live(client:health:userId:…)` (:477) or `.preview(client:train:)` (Ritmus/RitmusPreview.swift) |
| `morning` :17 | `MorningStore?` (BK/BoopCore/Morning/MorningClient.swift:17) | `.environment(morning)` :104 |
| `food` :18 | `\.foodClient` → `FoodClient?` | `.environment(\.foodClient, food)` :106 |
| `openPick` :19 | `\.openPick : @MainActor @Sendable (CapturePick) -> Void` (`Boop/Capture/CaptureSheet.swift:54`) | ShellView.swift:173 `.environment(\.openPick, { handle($0, afterSheet:false) })` |
| `scenePhase` :20 | system | — |
| `dayReviews` :25 | `DayReviewStore?` (BK/BoopCore/Napertekeles/DayReview.swift:110) | `.environment(dayReviews)` :117 |
| `testadatok` (inside `AHetedNaploRow`, AHeted/AHetedEntry.swift:98) | `TestadatokStore?` | RootView |

Page-owned state: `@State etel = EtelStore()` (`Boop/Etel/EtelRoom.swift:35`), `kaja: KajaDay?`, `selected: String?` (nil = today), `pastBrief: Brief?`, `markNote: String?`, `draft: String`, `saving`, `journalProblem: String?`, `@FocusState typing`, `calendarOpen`, `catchUpCover: NaploFourCover?` (:21-34).

A new view needs exactly these: `RitmusEnvironment?`, `MorningStore?`, `DayReviewStore?`, `AHetedStore?`, `\.foodClient`, `\.openPick`, plus its own `EtelStore()` (page-private water/day read) and the two callbacks. When `env == nil` (signed-in but loop not yet built) the page shows hero + `NaploPlaceholderCards()` + `hetedRow`.

Everything is `Optional`-injected: a nil store hides its section silently (no crash).

---
## 2. Section inventory (top to bottom)

Page = `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap){ hero; VStack(spacing:10){ content(env) | placeholder }.padding(.horizontal,16) } .padding(.bottom,170) } }`, `.scrollDismissesKeyboard(.interactively)`, `.background(VK.ground)`. 170 pt bottom inset = room for Boop bar + tab bar (NaploPage.swift:36-64). Scroll anchors: `.id("manual")` (:240), `.id("auto")` (:249), `.id("heted")` (:173) (DEBUG `-naploScroll manual|auto` scrolls to them).

### A. Hero (NaploPage.swift:176-202)
Background `VKHeroPanel(tone: .naplo)` (BK/BoopDesign/Vilagos/VKHero.swift:67; mesh gradient reaching 400 pt up under the status bar), padding 16/24.
- `VKCalendarButton{ calendarOpen = true }` (44 pt glass circle, a11y „Naptár / Nap választása"); `.disabled(env == nil)`.
- Title `Text("Napló")` title2 bold (header trait) + subtitle `headDate` = `EdzesFulBuild.dateLine(day(env))` (`Boop/EdzesFul/EdzesFulBuilder.swift:60`) → „december 10., csütörtök" (empty string when env nil).
- `NaploWeekStrip(days:onPick:onWeek:)` (only when env != nil) — see 2.B.

### B. Week strip (`Boop/Naplo/NaploRows.swift:68-140`)
Data: `NaploWeek.days(today: env.today, selected: day, hasEntry: { NaploWeek.hasEntry(env.ledger.ledger(for: $0)) })` (:36) → 7 × `NaploWeekDay{id yyyy-MM-dd, letter H/K/Sze/Cs/P/Szo/V, number "7", isToday, isSelected, isFuture, hasEntry}` for the Mon–Sun week containing the selected day.
- `hasEntry` rule (`NaploWeek.hasEntry`, :62): ledger has ≥1 check-in OR a close OR a journal line with non-blank text; forced false for future days (:41).
- Per day: letter (caption semibold; ink when selected), number (monospaced; ink3 if future), 30 pt mark: gold gradient circle + black checkmark if `hasEntry`, else ring (opacity .08 future / .18 past); invisible 6 pt spacer row (Edzés strip height parity); selected = rounded 18 fill (fg .12 + .18 stroke); today-not-selected = 14×3 gold capsule at bottom. Mark hue param `hue: VKHue = .terheles`, VoiceOver words param (`markWords`) — Test tab reuses the strip with its own hue/words.
- Dynamic type clamped `...xxLarge`.
- a11y per day: „Sze 9. Ma. Van bejegyzés." / „Még nem jött el."; container label „A hét napjai"; a11y actions „Előző hét", „Következő hét" (only if the shown week has neither today nor a future day).

### C. Content (rendered only when `env != nil`, NaploPage.swift:212-251). `d = selected ?? env.today`, `isToday`, `ledger = env.ledger.ledger(for: d)`, `brief = isToday ? morning?.brief : pastBrief`.

**C1. „Boop a napról" card** — only `!isToday` AND `dayReviews?.review(for: d) != nil`. `NapErtekelesCard(review:)` (`Boop/Napertekeles/NapErtekelesViews.swift:42`): `VKTintCard(hue: VK.terheles, strength .14, padding 20)`; `VKBoopDot(24)` + „Boop a napról" headline; `NapErtekelesChips(chips: review.chips)` when non-empty (coloured capsules: tone good→`VK.better`, watch→`VK.terheles`, neutral→`VK.ink2`); body `review.good`; „Másnapra" + `review.next` when present. Data: `DayReview{date, good, next?, chips[{label, tone}]}` (BK/BoopCore/Napertekeles/DayReview.swift:40). Loaded by `.task(id: "\(selected)|\(env != nil)|\(dayReviews != nil)")` → `dayReviews.load(d)` only for past days (NaploPage.swift:71-73); cache-first, re-ask ≥10 min.

**C2. „A nap négy bejelentkezése" scene — `NaploFourScene`** (`Boop/Naplo/NaploFourScene.swift:9`). Full-bleed (`.padding(.horizontal,-16)`), painted background (gradient terheles/alvas + blurred circle + drawing `kaja-ikon-checkin` rotated −10° top-right, `.vkSceneFade()`), padding 22/34/40.
 - Eyebrow `VKEyebrow("A nap négy bejelentkezése", VK.terheles2)`.
 - Big number `done` (72 pt rounded) + „/ 4 kész": `done` = moments whose state is `.done`.
 - If an `open` (state `.now`) moment exists: serif line „A {reggeli|déli|…}i bejelentkezés most nyitva" (`open.title.lowercased()+"i bejelentkezés most nyitva"`).
 - 4 moments in a LazyVGrid (4 cols; 2 cols at accessibility type sizes): 70 pt disc with drawing per slot (`06:30 kaja-ikon-morning`, `10:00 kaja-ikon-checkin`, `14:00 kaja-ikon-recovery`, `20:00 kaja-ikon-evening`), title (Reggel/Délben/Délután/Este), state text:
   - `.done(time, energy)`: green check badge, `HH:mm` + "\nenergia N" (energy optional); disc fill terheles .30.
   - `.missed(catchUp)`: dashed ring, „kimaradt", and a white **„Pótlom"** pill if `catchUp`.
   - `.now`: glowing terheles2 ring, „most".
   - `.upcoming(when)`: dimmed, text „10:00-tól" / „14:30 után" / „18:00-tól" (or "" for 06:30).
   - selected done moment gets an outer ring.
 - Detail: if a done moment is selected, `detail(c)` = `VKCheckInDetail` for the newest check-in of that slot (fade); else if `done > 0` hint „Koppints egy kész bejelentkezésre a válaszaidért."
 - Bottom CTA: if an open moment → white capsule **„Most kitöltöm · {title}"** (a11y hint „Elindítja a …i bejelentkezést"); else if `onNew != nil` (today only) → `VKButton("Új bejelentkezés", secondary, icon plus)`.
 - Computation: `DayFour.build(date:today:checkIns:closed:now:calendar:)` (BK/BoopCore/Ritmus/DayFour.swift:32) with `now: BoopClock.now()`. Rules: `current` = nil for non-today; today ≥18:00 → "20:00", else `CheckInMoment.moment(at:now)`. The 20:00 moment is `.done` if the day is closed or has a 20:00 check-in (time = check-in time or `now`). Past day: not done → `.missed(catchUp: daysBack ≤ 7)`. Future day → all `.upcoming`. Today: current → `.now`; opened earlier (minutes ≥ opens, or evening is current) → `.missed(catchUp:true)`; else upcoming. Opens: 10:00 / 14:31 / 18:00.
 - `VKCheckInDetail(heading:pending:answers:note:snapshot:)` (BK/BoopDesign/Vilagos/VKRitmus.swift:197) is fed: `heading "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))"`, `pending: env.showsPending(c, date: d)` (pending and not refused, RitmusEnvironment.swift:356), `answers: CheckinDone.answers(c)` (Ritmus/CheckinDone.swift:237; asked items in order incl. "pain", craving/pain chip detail), `note: c.note`, `snapshot: CheckinDone.figures(c)` (:261; pulzus, HRV + „lejjebb" word, lépés, alvás).

**C3. „A napod átlaga" carousel — `NaploAverageCarousel`** (NaploFourScene.swift:153), full-bleed, hidden entirely when `items.isEmpty`. Title `VKSectionTitle("A napod átlaga")`; `VKSceneCarousel(items:height:320)` with dots under it; at accessibility sizes folds to a vertical stack. One slide per answer that has ≥1 value today (energy→Energia, mood→Hangulat, stress→**Feszültség**, body→Test; **mental is not in this list**): chip with title, big `a.day` average („6,5", hu comma) + „/ 10 · napi átlag", comparison line `versusWeek` (green `VK.better`/red `VK.worse`: „magasabb|alacsonyabb a heti 5,8‑es átlagodnál" or „mint a heti X‑es átlagod" when |diff|<0.3; higherIsWorse flips colour; nil if either side missing), four `VKDialRing(value, max 10, size 72, endLabels false, valueText)` dials Reggel/Délben/Délután/Este (own hues; „–" and 55 % opacity if missing; slot→moment map `06:30, 10:00, 14:00, 20:00`, newest check-in per slot), drawing per answer (`kaja-ikon-load|react-good|hrv|yoga`) with gradient ground, radius 28. Data: `NaploDayAverages.build(day: ledger.checkIns, previous: NaploDayAverages.previousDays(d).map{ env.ledger.ledger(for:$0).checkIns })` (Naplo/NaploDayAverages.swift:33) — the 7 UTC-calendar days before `d`; `week` mean is over all their answers.

**C4. „A heted" row** — `hetedRow` (:172): only if `aHeted != nil`; `AHetedNaploRow(store:onOpen:)` (`Boop/AHeted/AHetedEntry.swift:95`): drawing `kaja-ikon-journal` 44, „A heted · {store.range}", subtitle `store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")`, `VKDialRing` (hue .alvas, 44) of `done/steps` (or „kész") when `steps > 0` (`store.steps(hasHeti:)`, `store.done(hasHeti:)`, `ahHasHeti(store, testadatok)`), chevron; tap → `onHeted` → shell pushes `.aHeted`. Shown every day (also placeholder state).

**C5. „Kézi rögzítés" section** — `VKSectionTitle(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon")`; rows via `manualRows` (NaploPage.swift:253). Row component `NaploRow` (see §5). Redraw trigger `let _ = env.marksTick`.
  1. **Víz** (`drop.fill`, `VK.fat`): value = `etel.day.map{ (ml: Int(consumed.water.rounded()), target: Int(targets.water.rounded())) }` → `target>0 ? "{naploWater(ml)} / {naploWater(target)}" : naploWater(ml)`; none & `etel.dayProblem != nil` → „most nem elérhető"; else „–". Accessory `.add("+2 dl")` only when water data exists; action `Task{ markNote = await etel.addWater(200) }` (optimistic, rolls back on failure; returns toast text e.g. „Víz +200 ml" / „Nem sikerült elküldeni — próbáld újra" → shown as `markNote` footnote). a11y „Víz: …, a cél …" / „Víz: nincs adat". Loaded by `loadFood()` (`etel.loadDay(food:now:)`).
  2. **Koffein** (`cup.and.heat.waves.fill`, `VK.terheles2`; unit „csésze", „Egy csésze") and 3. **Alkohol** (`wineglass.fill`, `VK.protein`; unit „ital", „Egy ital") via `markRow(...)` (:282): value `"\(count) \(unit)"` or „– unit" (ink3 when never set); a11y „Koffein: N csésze". Accessory `.stepper` only when `canWrite` (`markWritable(day,today)` :298 = day within today−7…today); `−` only when count>0. Both call `mark(env, kind, delta ±1, day)` → `env.stepDayMark` (0…30 clamp; failure → markNote „Most nem sikerült elmenteni — próbáld újra."). Data `env.dayMarks.counts(day: d)[kind]` (never 0 default for display; nil = „–").
  4. **Kiegészítők** (`pills.fill`, `VK.regen2`, value „mai adagok", arrow) — **today only**; tap `openPick(.quick(.supplements))`.
  5. **Sport rögzítése** (`figure.run`, `VK.regen`, value nil, arrow) — tap `openPick(.quick(.sport))` (all days; the sheet has its own „Mikor?").
  6. `markNote` footnote (ink3, `.updatesFrequently`) when non-nil (cleared on `pick`, on successful mark).

**C6. „Mai bejegyzések" / „Bejegyzések" journal card — `NaploJournalCard`** (`Naplo/NaploCards.swift:35`): `VKTintCard(hue: VK.alvas2, strength .18)`.
  - Today: multiline `TextField` (prompt „Mi történt ma?", 2…6 lines, a11y „Napló sor", focus bound to page `typing`), then actions in `ViewThatFits` (HStack else VStack): **„Mentés"** (`VKButton`, primary when non-blank, shows „Mentés…" while `saving`, disabled when blank/saving → `onSave` = `saveJournal(env)`) and **„Másik napra"** (secondary, calendar icon → `onLonger` = `openPick(.quick(.journal))`).
  - Past day: no field; single **„Hozzáírás"** button (`square.and.pencil`, → `openPick(.quick(.journal))`).
  - `problem` footnote in `VK.worse` („Most nem sikerült elmenteni — próbáld újra.").
  - List: `lines` = `ledger.journal` filtered to non-blank text, newest first; row = `HH:mm` (monospaced, ink3) + text (body, ink .9) + `icloud.slash` icon if `line.pending` (a11y „Még nincs elküldve"). Empty text: „Ma még nincs napló-sor." / „Erre a napra nincs napló-sor."
  - Keyboard toolbar (NaploPage.swift:102-112): „Mentés" (same save; disabled if blank/saving; only while `typing`) + „Kész" (dismiss focus).
  - Save: `env.captureJournal(text:at: BoopClock.now())` (RitmusEnvironment.swift:332: outbox enqueue kind `.journal` + ledger `addJournal` pending), clears draft, `typing=false`. NB: always stamps *now* (today); past days write through the `JournalSheet` instead (it has a „Melyik nap" `VWhenRow`).

**C7. „Automatikus" section** — `VKSectionTitle("Automatikus").id("auto")`; `autoRows(env, day: d, brief: brief?.date == d ? brief : nil)` (:302). `loading = (brief == nil)`. Computed by `NaploNumbers` (`BK/BoopCore/Ritmus/NaploNumbers.swift`) via `numbers(env,day:,brief:)` (:363). Rows:
  1. **Lépés** (`figure.walk`, `VK.terheles`): value `"{naploGrouped(steps)} / {naploGrouped(goal)}"` (hu_HU grouping „8 000"); none → „–" while loading else „nincs adat". Accessory `.ring(steps/max(goal,1))`. Source `brief.day.steps`, goal `brief.day.stepsGoal ?? 8000`.
  2. **Edzés** (`dumbbell.fill`, `VK.terheles2`): `"{n} perc"` from `NaploNumbers.gymMinutes(brief.day.session)` (done sessions only: `doneMinutes ?? minutes`); else „tervezett" if a session is planned, else „0 perc" (ink3). **Tappable** (arrow) → `onTab(.edzes)`.
  3. **Kardió** (`heart.fill`, `VK.regen`): sum of `NaploNumbers.sportMinutes(brief.day.sport)` (done only) → „N perc" else „0 perc". Not tappable.
  4. **Stressz** (`waveform.path.ecg`, `VK.worse`) `stressRow` (:324): `NaploNumbers.Stress{value 1–10, tone, baseline}`; value text „N / 10 · {magasabb a szokottnál | alacsonyabb a szokottnál | a szokott szinten}" (word tone-coloured `VK.worse`/`VK.better`/ink2); none → „nincs bejelentkezés". Stress = latest `values["stress"]` of the day's check-ins; baseline = mean of the previous 13 days' latest stress (`NaploDays.range(endingOn:d)` minus d), ≥3 days needed, band ±2.0. Not tappable.
  5. **Kaja-pontszám** (`fork.knife`, `VK.carbs`): `"{score} / 100"` + `.ring(score/100)`; else „még zárva" (`kaja.locked`), „nincs pontszám" (food day loaded or problem), „–". Source `kaja?.score` from `food.kajaDay(on:week:false)`.

### D. Placeholder / error / offline
- `env == nil`: `NaploPlaceholderCards()` = `VKSkeletonList("Töltöm a naplódat", heights:[140,140,140])` + hetedRow; calendar button disabled; no week strip.
- No dedicated error/offline screen: each row degrades to „–", „nincs adat", „most nem elérhető"; unsent journal lines show `icloud.slash`; check-in detail shows „még a telefonon" when pending; marks queue offline (outbox) and are shown at once from the phone file.
- Ledger/dayMarks are phone-local, so the page renders offline from cached data; `refreshNaplo()` is a quiet no-op offline.

### J. Adjacent surfaces (NOT on NaploPage; documented because requested)
- **Napok tab** (`Naplo/NapokTab.swift:9`) in the Nap room (`Nap/NapRoom.swift:71`, `Nap/MaiView.swift:174`), `NapokTab(open: (String)->Void)`: last 14 days as glass rows (`NaploDays.range/sources/rows/weekEntries`), `NaploDayRowView` (label, offline glyph, rating word, goal + outcome, `MiniEnergyLine`, one journal line) or `NaploEmptyDayRow`; row tap → host presents `NaploDayDetail`.
- **`NaploDayDetail(env:date:)`** (NapokTab.swift:121): sheet `VKSheetFrame(tone:.naplo…)` with `NaploCatchUpBlock` (PÓTLÁS: moment chips, „Check-in pótlása: …", „Edzés pótlása: …" → `NaploGymCover`/`WorkoutAsPlannedSheet`, „Lezárom a napot"), `NapErtekelesCard`, `ClosedDayCard`, `NaploDayEnergy` (`VKEnergyCurveCard`), `NaploJournalLines`, `NaploMealPhotos` (`NaploMeals`). Driven by `NaploCatchUpModel(env:date:train:morning:liveWorkoutFile:)` (NaploCatchUp.swift:11). Covers hang on the sheet itself.

---
## 3. Controls and routes

| # | Control | Action (path:line) |
|---|---|---|
| 1 | Calendar button (hero) | `calendarOpen = true` → `.sheet` `VKCalendarSheet(selected: noon(day), hue: .terheles, marks: entryMarks(env), latest: now){ picked in calendarOpen=false; pick(ymd(picked)) }.vkSheetStyle()` (NaploPage.swift:87-97). Sheet: month chevrons, day cells (future dimmed/not pickable), „Ma" button (`onPick(Date())`), dots = days in last 90 with entries (`entryMarks` :123). |
| 2 | Week-strip day button ×7 | `pick(day.id)` (:135); disabled for future days. |
| 3 | Week-strip horizontal drag (≥24 pt min, |dx|>50 and mostly horizontal) | `onWeek(±1)` → `pick(NaploWeek.shift(d, weeks:, today:))` same weekday ±7 days, clamped to today. a11y actions „Előző hét"/„Következő hét". |
| 4 | Four-scene: tap a **done** moment | toggles `selected` slot → shows `VKCheckInDetail` (local @State in scene). |
| 5 | **„Pótlom"** pill (missed + catchUp) | `onCatchUp(slot)` → `catchUpCover = NaploFourCover(date: d, slot:)` → `.fullScreenCover(item:)` (:76-86): slot ∈ 06:30/10:00/14:00 → `CheckinView(env:, catchUp: .init(date:, moment:)){ catchUpCover=nil }`; slot 20:00 → `EsteView(env:, brief: today ? morning?.brief : pastBrief, date: today ? nil : date){…}`. |
| 6 | **„Most kitöltöm · {moment}"** | `onNow(slot)` → `openPick(.cover(slot == "20:00" ? .este : .checkin))` → shell `router.open(cover)` → ShellView full-screen cover `CheckinView`/`EsteView` (ShellView.swift:222-233). |
| 7 | **„Új bejelentkezés"** (today, no open moment) | `onNew` → `openPick(.cover(.checkin))`. |
| 8 | A heted row | `onHeted()` → `push(.aHeted)` on the Napló stack → `AHetedPage(store:onClose:pop,onHeti:{push(.testadatok(.het))})` (VilagosShell.swift:122-127). |
| 9 | Víz „+2 dl" button (also a11y action) | `etel.addWater(200)` → `markNote`. |
| 10 | Koffein − / + ; Alkohol − / + (also a11y actions „Egy csésze hozzáadása/levonása", „Egy ital …") | `mark(env, kind, delta, day)` → `env.stepDayMark(kind, by:, day:)` (Naplo/NaploMarks.swift:11): writes phone copy first, enqueues `DayMarkerPayload` (outbox kind `.dayMarker`, rollback on failure), `sendNow()`. − hidden at 0; + unbounded to 30 (returns nil past 30, silently). Only for days within today−7…today. |
| 11 | Kiegészítők row (today) | `openPick(.quick(.supplements))` → shell `quick = .supplements` → `SupplementsSheet(onDone:)` `.vkSheetStyle([.large])` (ShellView.swift:176-178, 87-103). |
| 12 | Sport rögzítése row | `openPick(.quick(.sport))` → `SportLogSheet(tonight:lastRpe:withWhen:true){…}`; toast „{sport} · N perc rögzítve". |
| 13 | Journal field + „Mentés" + keyboard-bar „Mentés" | `saveJournal(env)` (:348). |
| 14 | „Másik napra" (today) / „Hozzáírás" (past) | `openPick(.quick(.journal))` → `JournalSheet(onDone:)` (Capture/QuickSheets.swift:272; text + `VWhenRow("Melyik nap")`; `captureJournal(text:at: whenResolved(...))`; toast „Naplóba írva"). |
| 15 | Keyboard-bar „Kész" | `typing = false`. |
| 16 | Edzés row (arrow) | `onTab(.edzes)` → shell `select(.edzes)`. |
| 17 | `VKCheckInDetail` | read-only (no controls). |
| 18 | Carousel (`VKSceneCarousel`) | horizontal paging scroll (`viewAligned`), dots; no taps. |

Not present: no long-press, no swipe-to-delete on journal lines, no pull-to-refresh (refresh is automatic, see §4), no context menus. Scroll is dismiss-keyboard-interactively.

Automatic refresh triggers: `.task(id: env identity)` → `refresh()` = parallel `loadFood()` + `env.refreshNaplo()` (server days merged; no-op if <5 min since last good fetch) + `env.refreshDayMarks()` (server marker merge; keeps pending writes) + `loadPastBrief()`; `scenePhase → .active` → `refresh()`; `env.mealDraftsTick` change → `loadFood()`; selected-day change → `.task(id:)` loads the day review.

---
## 4. Date handling

- `@State private var selected: String?` — **`nil` means today**; otherwise `"yyyy-MM-dd"` (the ledger's Gregorian calendar, device zone). `day(env) = selected ?? env.today` (:133). `env.today` = `day(of: env.clock())` (RitmusEnvironment.swift:532).
- Only mutator: `pick(_ day:)` (:135): if `day == env.today` → `selected = nil`; no-op if unchanged; then clears `pastBrief`, `markNote`, `kaja` (never show previous day's score), and `Task{ loadFood(); loadPastBrief() }`. Callers: week strip tap, week swipe/a11y, calendar sheet, DEBUG `-naploDay yyyy-MM-dd`.
- The selected day is **not** persisted (resets to today on relaunch; page state persists as long as the tab stays alive — TabView keeps visited tabs).
- Future days: strip buttons disabled; calendar `latest: BoopClock.now()`; `NaploWeek.shift` clamps to today.
- Date arithmetic helpers (pure, UTC-based, no DST edges): `NaploDays.days/range/week(containing:)` (BK/BoopCore/Ritmus/NaploDays.swift:78-122), `NaploDayAverages.previousDays`, `NaploCatchUpModel.noon(_:calendar:)` (NaploCatchUp.swift:48; local noon `Date` of a yyyy-MM-dd), `NaploPage.ymd(_:calendar:)`.
- Past-day behaviour: brief loaded with `morning.brief(for: d)` (does not replace the store's brief; guarded `selected == d`); food read at local noon of that day (`etel.loadDay(food:now: noon)`, `food.kajaDay(on: noon, week:false)`; late answers for another day dropped :161); „Boop a napról" card appears; four-scene becomes read-only (no „most", no „Új bejelentkezés"; missed moments within 7 days get „Pótlom"); journal field replaced by „Hozzáírás"; „Kiegészítők" row hidden; section titles change; marks writable only within the last 7 days (older: stepper hidden, count only); „Lépés/Edzés/Kardió" come from that day's brief (`brief?.date == d` guard, else "loading" look); water +2 dl writes to that past day's noon.
- Reach back: week strip/calendar unlimited for browsing, but ledger data exists for ~14 days from `refreshNaplo` (range `NaploDays.span = 14`), calendar dots for 90 days (from phone files).

---
## 5. Reusable building blocks (call these, do not re-implement)

### Pure models / builders (BoopCore, `BK/BoopCore/Ritmus/`)
- `DayFour.build(date:String, today:String, checkIns:[LedgerCheckIn], closed:Bool, now:Date, calendar:Calendar) -> [DayFour.Moment]` — `DayFour.swift:32`; `Moment{slot,title,state}`, `State = .done(time:energy:) | .missed(catchUp:) | .upcoming(opensAt:) | .now`; `catchUpDays = 7`, `eveningFrom = 18*60`.
- `NaploNumbers(kaja:stressToday:stressHistory:gymMinutes:sportMinutes:steps:stepsGoal:)` + statics `latestStress(_:)`, `gymMinutes(_ Brief.Session?)`, `sportMinutes(_ [Brief.Sport])`; members `kaja, stress{value,tone,baseline}, edzes, kardio, steps, stepsGoal` — `NaploNumbers.swift:5-63` (`minBaselineDays 3`, `stressBand 2.0`).
- `NaploDays` — `days(from:to:)`, `range(endingOn:count:)` (default 14), `week(containing:)`, `rows(...)`, `sources(from:)`, `weekEntries(rows:today:)`, `ratingWord(_:)` — `NaploDays.swift:44+`.
- `DayMarksStore.counts(day:) -> [DayMarkKind:Int]`; `DayMarkKind {caffeine="CAFFEINE", alcohol="ALCOHOL"}`; `DayMarkerPayload.maxCount = 30` — `DayMarks.swift`.
- `DayLedger{date, checkIns, goal, close, journal, plans, currentGoal, curvePoints}`, `LedgerCheckIn{id, slot, capturedAt, values[String:Int], pain…, askedItems, note, pending, snapshot}`, `LedgerJournal{id, capturedAt, text?, pending}` — `DayLedger.swift:6-130`. Read via `env.ledger.ledger(for: "yyyy-MM-dd")`.
- `CheckInMoment` (`CheckInSlot.swift:7`; `.slotId`, `.moment(at:calendar:)`), `DayReview`, `DayReviewStore.review(for:)/load(_:force:)`, `KajaDay{score, locked, …}`, `Brief` (`Brief.swift`: `.date`, `.day.steps/.stepsGoal/.session{done,doneMinutes,minutes}/.sport[]`).
- `RitmusEnvironment` API used: `ledger`, `today`, `calendar`, `clock`, `dayMarks`, `marksTick`, `mealDraftsTick`, `refreshNaplo(force:)`, `refreshDayMarks()`, `stepDayMark(_:by:day:) async throws -> Int?`, `setDayMark(_:count:day:)`, `captureJournal(text:at:)`, `showsPending(_:date:)`, `journalLines(on:)`, `day(of:)`.

### Page-layer builders (app target `Boop/Naplo/`)
- `NaploWeek.days(today:selected:hasEntry:) -> [NaploWeekDay]`, `.shift(_:weeks:today:)`, `.hasEntry(_ DayLedger)`, `.letters` — `NaploRows.swift:32-66`.
- `NaploDayAverages.build(day:previous:) -> [NaploDayAverage]`, `.previousDays(_:)`, `.slots`, `.answers`; `NaploDayAverage{id,title,higherIsWorse,moments:[Int?],day,week,versusWeek}` — `NaploDayAverages.swift`. `naploOneDecimal(_:)`.
- `NaploCatchUpModel` (@MainActor @Observable) `init(env:date:train:morning:liveWorkoutFile:)`, `load()`, `recompute()`, `catchUps`, `doneSlots`, `journalLines`, `brief`, `gymTitle`, static `noon(_:calendar:)`, `weekdayLabel(of:calendar:)`, `mergedLines(local:server:)` — `NaploCatchUp.swift:11`.
- Formatters: `naploTime(_:calendar:) -> "14:10"` (NaploPage.swift:378), `naploWater(_ ml:Int)` („1,2 l"/„600 ml"), `naploGrouped(_:)` (hu grouping), `EdzesFulBuild.dateLine(_:)`, `CheckinDone.slotName(_:)`, `CheckinDone.answers(_:)`, `CheckinDone.figures(_:)`, `CheckinFlow.clock(_:_:)`, `CheckinFlow.momentName(_:)`.
- Statics on the page: `NaploPage.ymd(_:calendar:)`, `NaploPage.entryMarks(_ env) -> Set<String>`, `NaploPage.markWritable(_:today:)` — reusable if made accessible.

### Reusable views
- `NaploRow(icon:String, hue:Color, title:String, value:String?, valueColor:Color = VK.ink2, accessory: NaploRowAccessory = .none, a11y:String? = nil, onTap:(() -> Void)? = nil)` — `NaploRows.swift:158`; `NaploRowAccessory = .stepper(minus:plus:plusLabel:minusLabel:) | .add(String, a11y:, ()->Void) | .arrow | .ring(Double) | .none`. Row = 34 pt `VKGlyphDisc` + title + value + accessory, min height 58, `VKCardBackground(radius:18)` + `.vkTint(hue, at:.leading, strength:.13)`; stacks vertically at accessibility type sizes; a11y actions for stepper/add.
- `NaploWeekStrip(days:onPick:onWeek:hue:markWords:)` — `NaploRows.swift:68` (shared with Test tab).
- `NaploFourScene(moments:calendar:checkIns:detail:(LedgerCheckIn)->AnyView, onNow:(String)->Void, onCatchUp:(String)->Void, onNew:(()->Void)? = nil)` — `NaploFourScene.swift:9`.
- `NaploAverageCarousel(items:[NaploDayAverage])` — :153; static `moments` dial hues.
- `NaploJournalCard(lines:[LedgerJournal], calendar:, draft:Binding<String>, typing:FocusState<Bool>.Binding, saving:, problem:String?, onSave:, onLonger:, isToday: = true)` — `NaploCards.swift:35`.
- `NaploPlaceholderCards()` — :106. `NapErtekelesCard(review:)` — `Napertekeles/NapErtekelesViews.swift:42` (+ `NapErtekelesChips`, `NapErtekelesFlow`). `AHetedNaploRow(store:onOpen:)` — `AHeted/AHetedEntry.swift:95`.
- Kit (`BK/BoopDesign/Vilagos/`): `VKCalendarButton(action:)` + `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (VKCalendar.swift:5,24); `VKHeroPanel(tone: VKHeroTone)` with `.naplo` (VKHero.swift:67); `VKSectionTitle(_:)` (VKCard.swift:48); `VKTintCard(hue:at:strength:padding:content:)` (VKArea.swift:168); `VKCardBackground(radius:)`; `VKGlyphDisc(icon:hue:size:art:)` (VKSheet.swift:205); `VKButton(_:primary:icon:trailing:busy:height:action:)` / `(_:style:…)` (VKSheet.swift:73) + `.vkHug()`; `VKEyebrow(_:_:)` (VKScene.swift:87); `VKSceneCarousel(items:widthFraction:height:fullBleed:page:)` (VKScene.swift:8); `.vkSceneFade()`; `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)` (VKDialRing.swift:71); `VKCheckInDetail(heading:pending:answers:note:snapshot:)` (VKRitmus.swift:197); `VKSkeletonList(_:heights:)` (VKSkeleton.swift:92); `VKPressStyle`; `.vkSheetStyle(_ detents)` (VKSheet.swift:326); `VKHue`, `VK.*` tokens (`ground, ink, ink2, ink3, fg, better, worse, terheles(2), regen(2), alvas(2), fat, carbs, protein, hairline, track, gap`).
- Full-screen flows reused as-is: `CheckinView(env:catchUp:onClose:)` (Ritmus/CheckinView.swift:11, init :16), `EsteView(env:brief:date:onClose:)` (Ritmus/EsteView.swift:10, init :22), `CheckinFlow.CatchUp{date, moment}` (CheckinFlow.swift:56).
- Tab enum `VKTab {ma, naplo, edzes, test}` (BK/BoopDesign/Vilagos/VKChrome.swift:4).

---
## 6. Preview / fixture data

Launch (simulator): `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell -vtab naplo [flags]` (ios/README.md:42-52). `-preview shell` → RootView.swift:182 builds `PreviewTransport()` client, `RitmusEnvironment.preview(client:train:)` (Ritmus/RitmusPreview.swift) on a throwaway cache folder (`boop-preview-ritmus`, wiped each launch), `MorningStore`, `FoodClient`, `DayReviewStore(client: DayReviewClient(raw: tdRaw))`, `AHetedStore` etc. `PreviewTransport` (Connect/PreviewTransport.swift) serves invented JSON incl. closes for days −1…−9 (journal text, ratings, a web close; line ~1420) used by `naplo:` (`fetchNaplo`) and `journal:` sources. `dayMarkersSource` is set only by `live` (RitmusEnvironment.swift:502), so in preview day marks are phone-local only (still tappable).
Flags relevant to this page:
- `-vtab naplo` — opens the tab (VilagosShell.swift:200). `-previewAHeted naplo` — also selects Napló to show the A heted row (:206).
- `-naploDay yyyy-MM-dd` (DEBUG, NaploPage.swift:67) — opens a past day. `-naploScroll manual|auto` (:57) — scrolls to a section after 0.9 s. `-naploCalendar YES` (:100) — opens the calendar sheet.
- `-previewPhase napkozben|este` or `-previewOpen checkin…|este|esteDone` — seeds today with a 07:20 and a 12:40 check-in (incl. note, snapshots), clock 16:02 (checkin…) or 21:32 (este…); `esteDone` seeds a closed day with a journal line (RitmusPreview.swift:60-90). Without these the ledger starts empty (empty states). Closing/opening also sets the goal.
- `-previewOpen naploDay` (ShellView.swift:310) opens yesterday's `NaploDayDetail` sheet. `-previewOpen checkin|checkinDone|este|capture|water|supplements|sport|weight|sleep|journal` open the covers/sheets this page links to (ShellView.swift:305-320).
- `-previewOffline YES` (no net, everything stays pending → pending icons/„még a telefonon"); `-holdLoading YES` (skeleton looks, Ma/Kaja/Testadatok); `-previewOpen chatAnswer…` (chat). Light/dark via simulator appearance.
- Tests: BoopTests for `NaploWeek`, `NaploDayAverages`, `DayFour`, `NaploNumbers`, `NaploCatchUp*` live in `ios/BoopTests/`.

---
## 7. Traps

1. **Presentations hang at page level.** The page owns its own `.fullScreenCover(item: $catchUpCover)` and `.sheet(isPresented: $calendarOpen)`; the sheets/covers for „+", quick log, check-in, Esté live on the shell via `openPick` (boop-ios.md §9). Do not present them from inside a card/scene or from a scrolling subview; do not move `.sheet`/`.fullScreenCover` onto an element that can re-render away. Pushed pages (A heted, rooms) go on the tab's `NavigationStack` (not presentations) so shell sheets stay free.
2. **Keyboard toolbar is attached to the page body** (`.toolbar { ToolbarItemGroup(placement:.keyboard) }`) and the `@FocusState typing` is passed into `NaploJournalCard` as `FocusState<Bool>.Binding`; the field must keep that binding or the „Mentés" key-bar button and „Kész" stop working. The card's own buttons would be hidden by the keyboard (reason the save is duplicated).
3. **`selected == nil` means today** and `pick()` normalises today → nil; comparing `selected` to a string for "is today" is wrong — always use `day(env)` / `isToday`. `env.today` is computed from `env.clock()` (preview clock is shifted), never `Date()`; use `BoopClock.now()` for „now" like the page.
4. **`kaja`, `pastBrief`, `markNote` are reset on every pick**; late async answers are guarded (`day(env) == d`, `selected == d`). A new layout loading these must keep the guards or a stale day shows.
5. **Today's brief comes from `morning?.brief`, past from `pastBrief`**, and rows additionally require `brief?.date == d` — without that check a midnight rollover shows yesterday's steps.
6. **`etel` is a page-private `EtelStore`**; only `loadDay` is used (no plan/photos). `addWater` mutates `etel.day` optimistically and writes on `etel`'s `now` (the shown day's noon for past days).
7. **`env.marksTick` must be read in the manual-rows builder** (`let _ = env.marksTick`) because `dayMarks` is a non-observable class; removing that line stops the counts redrawing after taps.
8. **Mark writes**: the whole count is sent (last write wins); writable only today−7…today; `stepDayMark` returns nil silently outside 0…30 (no feedback). Offline marks stay in the outbox; `refreshDayMarks` never overwrites pending/newer taps.
9. **Catch-up routing.** Today's earlier missed moments are `.missed(catchUp:true)` (7-day window for older days); the 06:30 catch-up opens `CheckinView` with `CatchUp(date:moment:)`, the 20:00 one opens `EsteView(date:)` (nil date for today). `CheckInMoment.allCases` has only 3 cases (no evening); slot→moment lookup `CheckInMoment.allCases.first{ $0.slotId == slot }` is how the page tells check-in from close.
10. **Scene art is asset-based** (`kaja-ikon-morning|checkin|recovery|evening|load|react-good|hrv|yoga`, `kaja-ikon-journal`): a re-skin needs the same assets or new ones registered in the asset catalogue; `VKGlyphDisc` falls back to a gloss stand-in when art is missing.
11. **Scene/carousel are full-bleed** via `.padding(.horizontal, -16)` inside a 16-pt padded stack, and the carousel itself re-adds `-16`; moving them out of that stack changes widths. The hero `VKHeroPanel` uses `.padding(.top, -400)` to reach under the status bar — keep it as `.background` of the hero.
12. **Bottom inset 170** prevents the Boop bar/tab bar covering the last row; the tab bar minimises on scroll (`tabBarMinimizeBehavior(.onScrollDown)`), so the page must remain a vertical `ScrollView` directly under the tab content.
13. **Accessibility is functional, not decorative**: every row combines children and exposes stepper/add as custom actions (accessory buttons are `accessibilityHidden`); dynamic type clamps (strip `…xxLarge`, glyph `…xxLarge`, accessory `…xxxLarge`) and stack changes at `isAccessibilitySize` (rows, four-scene 2×2, carousel → vertical stack). Keep when re-skinning.
14. **No emoji, no „Mezo" in visible strings**; all copy is Hungarian and listed above verbatim.
15. `NaploCheckinSummary` (NaploCards.swift:10) and the Napok/day-sheet types are not wired to the page; do not treat them as part of the function set to preserve unless the redesign adds those surfaces.
