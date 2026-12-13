> Baseline inventory reused read-only from the sibling experiment branch `spike/atlas-tengerszem` (same baseline commit `ebdd02570`, written 2026-12-13). Paths/lines are valid for this branch too. Zúzmara-specific parity mapping lives in `../03-funkcioterkep.md`.

# Audit 03 — the Napló tab page (read-only inventory, 2026-12-13)

Scope: the Napló tab as mounted by `VilagosShell`. All paths relative to `ios/`. Anchors are `file:line` (verified against this worktree, branch `spike/atlas-tengerszem`). UI strings are Hungarian and must stay verbatim.

**Reading guide.** `NaploPage` is ONE `ScrollView` of: hero (head + week strip) → optional "Boop a napról" (past days) → `NaploFourScene` → `NaploAverageCarousel` → A heted row → "Kézi rögzítés" rows → "Bejegyzések" journal card → "Automatikus" rows. There is NO per-day sheet, NO pager between days, NO pull-to-refresh. Days switch in place (`selected`).

---

## 1. Entry

| Item | Anchor / signature |
|---|---|
| Root view | `struct NaploPage: View` — `Boop/Naplo/NaploPage.swift:10` |
| Init params | `let onTab: (VKTab) -> Void` (:11) · `var onHeted: () -> Void = {}` (:13) |
| Mounted by | `Boop/Shell/VilagosShell.swift:86-87`: `case .naplo: NaploPage(onTab: select, onHeted: { push(.aHeted) })` inside `tabPage(_:)`, within `Tab(t.title…) { NavigationStack(path: path(t)) { tabPage(t).overlay(alignment:.bottom){BarFloor()}.toolbar(.hidden, for:.navigationBar).navigationDestination(for: ShellPage.self) … } }` (:51-61). Native `TabView(selection:)`, `.tabBarMinimizeBehavior(.onScrollDown)`, `.askBoopAccessory`. `onTab` = `select(_:)` (sets `@SceneStorage("vtab") tabRaw`, :140ish). `onHeted` pushes `ShellPage.aHeted` on the Napló tab's own stack. |
| Tab value | `VKTab.naplo` (`BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4`), title "Napló", symbol `book.closed.fill`. |

### Environment / injected state (all injected app-wide in `Boop/RootView.swift:103-119`)

| Property in page | Type | Where created | Notes |
|---|---|---|---|
| `env` (NaploPage.swift:16) | `@Environment(RitmusEnvironment.self) RitmusEnvironment?` | `RootView` (`ritmus`, :105); `Boop/Ritmus/RitmusEnvironment.swift:13` (`@MainActor @Observable final class`) | nil while signing in → page shows `NaploPlaceholderCards` + `hetedRow` only (:44-47), calendar button `.disabled`. Preview: `RitmusEnvironment.preview(client:train:)` (`Boop/Ritmus/RitmusPreview.swift`). |
| `morning` (:17) | `MorningStore?` (`BoopKit/.../Morning/MorningClient.swift:17`) | RootView :186/:245 | `brief` for today (steps, gym, sport); `brief(for:) async throws -> Brief` for past days. |
| `dayReviews` (:25) | `DayReviewStore?` (`BoopKit/.../Napertekeles/DayReview.swift:110`) | RootView :212/:254 | "Boop a napról". |
| `aHeted` (:14) | `AHetedStore?` (`BoopKit/.../AHeted/AHetedStore.swift:41`) | RootView :259 | the A heted row. Row hidden if nil. |
| `food` (:18) | `\.foodClient` `FoodClient?` | RootView :106 | Kaja score, water day. |
| `openPick` (:19) | `\.openPick: @MainActor @Sendable (CapturePick) -> Void` (`Boop/Capture/CaptureSheet.swift:54`) | `Boop/Shell/ShellView.swift:173` `.environment(\.openPick, { handle($0, afterSheet:false) })` | The ONLY route to shell-level covers/sheets. |
| `scenePhase` (:20) | `\.scenePhase` | system | `.active` → `refresh()` (:74). |
| `etel` (:21) | `@State EtelStore()` (`Boop/Etel/EtelRoom.swift:35`) | page-local | `etel.day: FoodDay?`, `etel.dayProblem: FoodFetchError?`, `loadDay(food:now:)`, `addWater(_ ml:Int) async -> String`. Page-local copy, NOT the Étel room's store. |
| Page `@State` | `kaja: KajaDay?` · `selected: String?` (nil = today) · `pastBrief: Brief?` · `markNote: String?` · `draft = ""` · `saving` · `journalProblem: String?` · `@FocusState typing` · `calendarOpen` · `catchUpCover: NaploFourCover?` (:23-34) | | |
| Hidden dependency | `RitmusEnvironment.ledger: LedgerStore` (`ledger(for: String) -> DayLedger`), `.dayMarks: DayMarksStore`, `.marksTick`, `.mealDraftsTick`, `.calendar`, `.today`, `.clock`, `.outbox` | | Read in `content(_:)`. |

Nothing is passed by init besides the two closures. The page does not own a ViewModel; logic = private funcs in `NaploPage` + pure builders (§9).

---

## 2. Composition, top to bottom

Layout: `ScrollViewReader{ScrollView{VStack(spacing: VK.gap){ hero; VStack(spacing:10){…}.padding(.horizontal,16) }.padding(.bottom,170)}}` (:36-52), `.scrollIndicators(.hidden)`, `.scrollDismissesKeyboard(.interactively)`, `.background(VK.ground.ignoresSafeArea())`. 170 pt bottom pad = room for Boop bar + tab bar. `BarFloor()` overlay is added by the shell.

### 2.0 Page states (`env == nil`)
`NaploPlaceholderCards` (`NaploCards.swift:106`) = `VKSkeletonList("Töltöm a naplódat", heights:[140,140,140])` + `hetedRow`. No error/offline state at page level: failures are silent per-section (see below).

### 2.1 Hero — `private var hero` (:176-205)
- `VStack(alignment:.leading, spacing:20)`, `.padding(.horizontal,16).padding(.bottom,24)`, `.background { VKHeroPanel(tone: .naplo) }` (warm amber→plum mesh, `BoopKit/.../Vilagos/VKHero.swift:67`, `VKHeroTone.naplo`).
- Row: `VKCalendarButton { calendarOpen = true }` (`.disabled(env == nil)`) · title block: `Text("Napló")` (`.title2.weight(.bold)`, header trait) + `Text(headDate)` (`.subheadline`, ink2); `headDate = EdzesFulBuild.dateLine(day(env))` (`Boop/EdzesFul/EdzesFulBuilder.swift:60`) → "december 10., csütörtök" style (`"\(months[m]) \(d)., \(dayNames[i])"`).
- Below (env present): `NaploWeekStrip(days:onPick:onWeek:)` — see §4.

### 2.2 "Boop a napról" — AI card (past days only) (:215-220)
Condition: `!isToday, let review = dayReviews?.review(for: d)`. `NapErtekelesCard(review: DayReview)` (`Boop/Napertekeles/NapErtekelesViews.swift:42`): `VKTintCard(hue: VK.terheles, strength 0.14, padding 20)`; head `VKBoopDot(24)` + "Boop a napról" (headline, header trait); `NapErtekelesChips(chips)` if non-empty (coloured capsules, tone good=VK.better / watch=VK.terheles / neutral=ink2, wraps via `NapErtekelesFlow: Layout`); `review.good` paragraph; if `review.next`: "Másnapra" (footnote semibold) + text. No tap. See §8.

### 2.3 "A nap négy bejelentkezése" — `NaploFourScene` (`Naplo/NaploFourScene.swift:9`; used :221-233, `.padding(.horizontal,-16)` = full bleed)
Init:
```swift
NaploFourScene(moments: [DayFour.Moment], calendar: Calendar, checkIns: [LedgerCheckIn],
               detail: (LedgerCheckIn) -> AnyView,
               onNow: (String) -> Void, onCatchUp: (String) -> Void, onNew: (() -> Void)? = nil)
```
Data: `moments = DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil, now: BoopClock.now(), calendar: env.calendar)` (`BoopKit/.../Ritmus/DayFour.swift`).
Content (all in one gradient scene with `kaja-ikon-checkin` art top-right, `.vkSceneFade()`; padding 22/34/40):
1. `VKEyebrow("A nap négy bejelentkezése", VK.terheles2)` (header).
2. Big count `"\(done)"` (72 pt rounded semibold) + `"/ 4 kész"` (title2). `done` = moments whose state is `.done`.
3. If a moment is `.now`: `"A \(title.lowercased())i bejelentkezés most nyitva"` (serif title3, e.g. "A reggeli…" — NB: naive suffix, `title` is Reggel/Délben/Délután/Este → "reggeli/délbeni/délutáni/esti"? Actual code appends "i" to lowercased title: "reggeli", "délbeni", "délutáni", "estei" — verify wording if restyled).
4. Four moment tiles (`LazyVGrid`, 4 columns; at accessibility Dynamic Type sizes 2 × 2). Each 70 pt disc with drawn icon: slot → asset `06:30 kaja-ikon-morning`, `10:00 kaja-ikon-checkin`, `14:00 kaja-ikon-recovery`, `20:00 kaja-ikon-evening`. Title (Reggel / Délben / Délután / Este) + state text:
   | `DayFour.State` | Look | Caption |
   |---|---|---|
   | `.done(time, energy)` | filled disc VK.terheles 0.30, green check badge | `HH:mm` (`naploTime`) + `\nenergia N` when energy != nil |
   | `.now` | glowing VK.terheles2 ring | "most" |
   | `.missed(catchUp: Bool)` | dashed ring, art at 45 % | "kimaradt" + pill **"Pótlom"** if `catchUp` |
   | `.upcoming(opensAt)` | art at 45 % | label: Délben "10:00-tól", Délután "14:30 után", Este "18:00-tól"; Reggel "" |
5. Tap on a DONE tile toggles `selected` slot → shows `detail(c)` (newest check-in of that slot) with opacity transition (`.animation .easeInOut 0.25`). Footnote "Koppints egy kész bejelentkezésre a válaszaidért." when `done > 0` and none selected.
6. Primary CTA: if an open (`.now`) moment: white capsule **"Most kitöltöm · \(open.title)"** (`arrow.right`), hint "Elindítja a …i bejelentkezést" → `onNow(open.slot)`. Else if `onNew != nil` (today only): `VKButton("Új bejelentkezés", primary:false, icon:"plus")` → `onNew`.

`detail` closure (page :223-227) builds `VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))", pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note, snapshot: CheckinDone.figures(c))` (`BoopKit/.../Vilagos/VKRitmus.swift:197`): 3-column answers (value big + label + optional detail e.g. pain regions/craving kinds), optional `„note”`, hairline, "AZ ÓRÁD EKKOR" four cells: pulzus · HRV (+ "lejjebb"/usual label via `snapshotHrvLabel`) · lépés · alvás (`snapshotSleep`); pending → offline glyph + "még a telefonon".

`DayFour.build` rules (`DayFour.swift`): `current` = nil for non-today; else "20:00" if minutes ≥ 18:00 else `CheckInMoment.moment(at:)`.slotId. Per slot (opens: Reggel 0, Délben 10:00, Délután 14:31, Este 18:00): Este is `.done` if `closed` OR a 20:00 check-in exists (time falls back to `now`); any slot with a check-in = `.done`; future date = `.upcoming`; past date = `.missed(catchUp: daysBack <= 7)`; today: `.now` if current slot, `.missed(true)` if past its open (or current is Este), else `.upcoming`. `catchUpDays = 7`.

### 2.4 "A napod átlaga" — `NaploAverageCarousel` (`NaploFourScene.swift:153`; used :234-237 `.padding(.horizontal,-16)`)
`NaploAverageCarousel(items: NaploDayAverages.build(day: ledger.checkIns, previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns }))`. Hidden entirely when `items.isEmpty` (no check-in answered energy/mood/stress/body that day).
- Title `VKSectionTitle("A napod átlaga")` + `VKSceneCarousel(items, height: 320)` (`BoopKit/.../Vilagos/VKScene.swift:8`: horizontal paging `ScrollView(.horizontal)` with `containerRelativeFrame` 0.88 width, page dots, `scrollPosition`; at accessibility Dynamic Type it degrades to a vertical stack).
- One slide per answer present that day, in order: **Energia** (`energy`), **Hangulat** (`mood`), **Feszültség** (`stress`, higherIsWorse), **Test** (`body`). Look table: energy `kaja-ikon-load` terheles/terheles2 · mood `kaja-ikon-react-good` regen/regen2 · stress `kaja-ikon-hrv` worse/terheles2 · body `kaja-ikon-yoga` alvas/alvas2.
- Slide content: uppercase pill title (caption bold, tracking 1.6); big `naploOneDecimal(day)` (56 pt, hu comma, "–" if nil) + "/ 10 · napi átlag"; `versusWeek` line (green `VK.better` / red `VK.worse`): `"mint a heti X,Y‑es átlagod"` when |diff|<0.3 (good), else `"magasabb|alacsonyabb a heti X,Y‑es átlagodnál"` (good flips for stress); four `VKDialRing(value:max:10, size:72, endLabels:false, valueText: "N"|"–")` with captions Reggel · Délben · Délután · Este in their own hues (`moments` static: orange, yellow, coral, `.alvas`); missing moment 55 % opacity, ink3 caption.
- Computation `NaploDayAverages.build` (`NaploDayAverages.swift:33`): per answer key, `moments[i]` = value of newest check-in in slot `["06:30","10:00","14:00","20:00"][i]`; `day` = mean of ALL check-in values that day (not per-moment); `week` = mean of all values across the 7 previous calendar days (`previousDays`, UTC arithmetic). Answers with no value today are dropped.
- a11y: slide is one element: "Energia: napi átlag 6,5, magasabb a heti …, Reggel 7, Délben –…".

### 2.5 "A heted" row (:238, `hetedRow` :172)
`AHetedNaploRow(store: AHetedStore, onOpen: onHeted).id("heted")` (`Boop/AHeted/AHetedEntry.swift:95`). Glass row: icon `kaja-ikon-journal` 44; `"A heted · " + store.range`; subtitle `store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")` (2 lines); if `steps > 0` a `VKDialRing` 44 (`store.isDone ? "kész" : "\(done)/\(steps)"`, hue `.alvas`); chevron. Hint "Megnyitja a heted". Always visible when the store exists (every day, every selected day — it does NOT change with the chosen day). `steps = store.steps(hasHeti: ahHasHeti(store, testadatok))`. Needs `@Environment(TestadatokStore.self)`.

### 2.6 "Kézi rögzítés" (today) / "Kézi rögzítés · ezen a napon" (past) — `manualRows` (:253)
`VKSectionTitle(...)` `.id("manual")`. Reads `env.marksTick` to redraw. Rows are `NaploRow` (`NaploRows.swift:158`: 34 pt `VKGlyphDisc`, title `.body.semibold`, value `.subheadline` monospaced, accessory; min height 58; `VKCardBackground(18)` + tint; at accessibility sizes title/value stack; whole row is a button only when `onTap` given).
1. **Víz** (`drop.fill`, VK.fat). `water = etel.day.map{(ml: Int(consumed.water.rounded()), target: Int(targets.water.rounded()))}`. Value: `target>0 ? "\(naploWater(ml)) / \(naploWater(target))" : naploWater(ml)`; nil → `etel.dayProblem != nil ? "most nem elérhető" : "–"`. `naploWater`: <1000 → "600 ml", else "1,2 l". Accessory `.add("+2 dl", a11y:"Két deci víz hozzáadása")` only when `water != nil` → `markNote = await etel.addWater(200)` (returns "Víz +200 ml" or "Nem sikerült elküldeni — próbáld újra"; "Most nem tudom elküldeni" when no day). a11y `"Víz: <ml>, a cél <target>"` / "Víz: nincs adat". Available on past days too (writes at that day's noon timestamp — `loadFood` set `etel.now`).
2. **Koffein** (`cup.and.heat.waves.fill`, VK.terheles2) — `markRow(.caffeine)`: value `"\(n) csésze"` or `"– csésze"` (ink3) when never set; `.stepper(minus: n>0, plus, "Egy csésze hozzáadása"/"…levonása")` only if `canWrite`.
3. **Alkohol** (`wineglass.fill`, VK.protein) — unit "ital", labels "Egy ital hozzáadása/levonása".
   `canWrite = markWritable(d, today)` = `d >= NaploDays.range(endingOn: today, count: 8).from && d <= today` (today and 7 days back). Older days: read-only, no stepper.
4. **Kiegészítők** (`pills.fill`, VK.regen2) — TODAY ONLY; value "mai adagok", `.arrow`; tap → `openPick(.quick(.supplements))`. a11y "Kiegészítők. Megnyitja a mai adagokat."
5. **Sport rögzítése** (`figure.run`, VK.regen) — value nil, `.arrow`; tap → `openPick(.quick(.sport))`. Present on every day (but the sheet logs for "now"/its own Mikor row, not the selected day).
6. `markNote` footnote (ink3, `.updatesFrequently`) — set by `addWater` or "Most nem sikerült elmenteni — próbáld újra." after a failed stepper write; cleared by next successful mark / day change.

### 2.7 "Mai bejegyzések" (today) / "Bejegyzések" (past) — `NaploJournalCard` (`NaploCards.swift:35`; used :243-248)
```swift
NaploJournalCard(lines: [LedgerJournal], calendar: Calendar, draft: Binding<String>, typing: FocusState<Bool>.Binding,
                 saving: Bool, problem: String?, onSave: () -> Void, onLonger: () -> Void, isToday: Bool = true)
```
`VKTintCard(hue: VK.alvas2, strength 0.18)`.
- TODAY: multi-line `TextField` (prompt "Mi történt ma?", `lineLimit(2...6)`, a11y "Napló sor", focus `typing`) + `ViewThatFits` row/column of `VKButton(saving ? "Mentés…" : "Mentés", primary: !words.isEmpty, icon:"checkmark")` (disabled when empty/saving) and `VKButton("Másik napra", primary:false, icon:"calendar")` → `onLonger`.
- PAST: only `VKButton("Hozzáírás", primary:false, icon:"square.and.pencil")` → `onLonger` (same destination).
- `problem` footnote (VK.worse): "Most nem sikerült elmenteni — próbáld újra."
- Lines: `lines.filter(non-empty text).sorted(capturedAt desc)`; each row: `HH:mm` (footnote semibold monospaced ink3) + text (`.body`, 90 %) + `icloud.slash` glyph (a11y "Még nincs elküldve") when `line.pending`. Empty text: "Ma még nincs napló-sor." / "Erre a napra nincs napló-sor." Voice-note placeholders (`text == nil`) are filtered out (not shown while waiting for transcript).
- Source of `lines` = `ledger.journal` ONLY (see Traps T1).

### 2.8 "Automatikus" — `autoRows` (:302; `VKSectionTitle("Automatikus").id("auto")`), read-only (except Edzés)
Numbers = `NaploNumbers` (`BoopKit/.../Ritmus/NaploNumbers.swift`) built in `numbers(env, day:, brief:)` (:363). `brief` passed = today's `morning?.brief` or `pastBrief`, **only if `brief.date == d`**; `loading = brief == nil`.
| Row | Icon/hue | Value | Accessory / tap |
|---|---|---|---|
| **Lépés** | `figure.walk` terheles | `"\(naploGrouped(steps)) / \(naploGrouped(stepsGoal))"` (hu grouping, e.g. "8 000"); nil → loading ? "–" : "nincs adat". `stepsGoal = brief.day.stepsGoal ?? 8000` | `.ring(steps/goal)`; no tap |
| **Edzés** | `dumbbell.fill` terheles2 | `"\(n) perc"` (finished gym: `doneMinutes ?? minutes` if `session.done`); else `brief?.day.session != nil ? "tervezett" : "0 perc"` (ink3 when no minutes) | `.arrow`; tap `onTab(.edzes)` |
| **Kardió** | `heart.fill` regen | sum of finished sport minutes `"\(n) perc"` else "0 perc" | none |
| **Stressz** | `waveform.path.ecg` worse | `"\(v) / 10"` + " · " + word: tone worse "magasabb a szokottnál", better "alacsonyabb a szokottnál", neutral "a szokott szinten" (only with baseline); none → "nincs bejelentkezés". Colour worse/better/ink2 | none |
| **Kaja-pontszám** | `fork.knife` carbs | `"\(score) / 100"`; else `kaja?.locked == true ? "még zárva" : (etel.day != nil \|\| etel.dayProblem != nil ? "nincs pontszám" : "–")` | `.ring(score/100)`; no tap |
Stress = newest `stress` answer of the day vs mean of newest stress per day over the previous 13 days (`NaploDays.range(endingOn: d)` 14-day span minus d); needs ≥3 history days (`minBaselineDays`) else neutral, baseline nil; band ±2.0 (`stressBand`); stress scale higher = worse.

---

## 3. Interaction inventory (22 items)

| # | Control | Where | Action / destination |
|---|---|---|---|
| 1 | Calendar button | hero (:181) | `calendarOpen = true` → `.sheet(isPresented:)` `VKCalendarSheet(selected: noon(day) ?? now, hue: .terheles, marks: NaploPage.entryMarks(env), latest: BoopClock.now(), onPick:)` + `.vkSheetStyle()` (:87-98). On pick: `calendarOpen=false; pick(ymd)`. Sheet has month chevrons ("Előző/Következő hónap"), picked day lit, today ringed, dots on `marks`, future dimmed, "Ma" button (`onPick(Date())`). |
| 2 | Week-strip day (×7) | `NaploWeekStrip` | `pick(day.id)`; future days `.disabled`. |
| 3 | Week-strip horizontal swipe | strip `.gesture(DragGesture(minimumDistance:24))`, |dx|>50 and |dx|>|dy| | `onWeek(±1)` → `pick(NaploWeek.shift(d, weeks:, today:))` (same weekday, clamped to today). VoiceOver actions "Előző hét" / "Következő hét" (next only if the shown week has no today/future day). |
| 4 | Done moment tile tap | FourScene | toggles inline `VKCheckInDetail`. |
| 5 | "Pótlom" pill | missed tile with catch-up | `onCatchUp(slot)` → `catchUpCover = NaploFourCover(date: d, slot:)` → page-level `.fullScreenCover(item:)` (:76-86): slot ∈ reggel/délben/délután (`CheckInMoment.slotId`) → `CheckinView(env:, catchUp: CheckinFlow.CatchUp(date:, moment:), onClose: { catchUpCover = nil })`; slot "20:00" → `EsteView(env:, brief: today ? morning?.brief : pastBrief, date: today ? nil : date, onClose:)`. |
| 6 | "Most kitöltöm · X" | FourScene | `openPick(.cover(slot == "20:00" ? .este : .checkin))` → shell `router.open(cover)` → `ShellView` `.fullScreenCover(item: router.cover)` → `CheckinView(env: ritmus, catchUp: preview-only, onClose: router.close)` / `EsteView(env:, brief: morning?.brief, onClose:)`. |
| 7 | "Új bejelentkezés" | FourScene (today, no open moment) | `openPick(.cover(.checkin))` (overwrites the moment's slot: CheckinFlow shows "A … már kitöltötted HH:mm-kor — felülírod?"). |
| 8 | Average carousel swipe | `VKSceneCarousel` | pages only (no model action). |
| 9 | A heted row | `AHetedNaploRow` | `onHeted()` → `push(.aHeted)` → `AHetedPage(store:onClose:onHeti:)` on the Napló stack (`VilagosShell.swift:~125`). |
| 10 | Víz "+2 dl" | row accessory | `Task { markNote = await etel.addWater(200) }` (`EtelStore.addWater(_ ml: Int) async -> String`). Also a11y action. |
| 11 | Koffein − / + | stepper | `mark(env, .caffeine, delta: ∓1, day: d)` → `env.stepDayMark(_ kind: DayMarkKind, by: Int, day: String? = nil) async throws -> Int?` (`Naplo/NaploMarks.swift`); error → `markNote`. Minus hidden at 0. a11y actions via `.accessibilityActions`. |
| 12 | Alkohol − / + | stepper | same with `.alcohol`. |
| 13 | Kiegészítők row (today) | `NaploRow` onTap | `openPick(.quick(.supplements))` → shell `.sheet(item: $quick)` `SupplementsSheet(onDone:)` `.vkSheetStyle([.large])`. |
| 14 | Sport rögzítése row | onTap | `openPick(.quick(.sport))` → `SportLogSheet(tonight: sportStore?.week?.tonight, lastRpe:, withWhen: true) { payload in … }` (ShellView.swift:105-111). |
| 15 | Journal TextField | card | edits `draft`; `typing` focus. |
| 16 | "Mentés" (card) | card | `Task { await saveJournal(env) }` → `env.captureJournal(text:at: BoopClock.now()) async throws` (RitmusEnvironment.swift:332): enqueues outbox `.journal` item for `day(of: now)` then `ledger.addJournal(LedgerJournal(id,capturedAt,text,pending:true), date:)`, `sendSoon()`. Success: `draft=""`, `journalProblem=nil`, `typing=false`. Failure: `journalProblem = "Most nem sikerült elmenteni — próbáld újra."`. NB: always saves under REAL today, even if a past day is shown (form only exists for today). |
| 17 | Keyboard toolbar "Mentés" / "Kész" | `.toolbar{ ToolbarItemGroup(placement:.keyboard) }` (:102-112) | same `saveJournal` (disabled when empty/saving; shown only when `typing`) / `typing=false`. |
| 18 | "Másik napra" (today) / "Hozzáírás" (past) | card | `openPick(.quick(.journal))` → shell `JournalSheet(onDone:)` (`Boop/Capture/QuickSheets.swift:272`): `VKSheetFrame(tone:.naplo, eyebrow:, title:"Napló")`, field "Mi történt?" prompt "Egy sor is elég…" (3…8 lines), `VWhenRow(title:"Melyik nap", …)` (Most / Tegnap / other date within `whenEarliest`), hint, foot "Mentem" → `ritmus.captureJournal(text:, at: whenResolved(...))`, toast "Naplóba írva …". It does NOT prefill the page's selected day (Trap T3). |
| 19 | Edzés row | autoRows | `onTab(.edzes)` → `select(.edzes)` (tab switch). |
| 20 | Scene phase → active | page | `refresh()` (:74). |
| 21 | Meal draft arrival | `env.mealDraftsTick` change | `loadFood()` (:75). |
| 22 | Scroll-down | system | folds tab bar (`tabBarMinimizeBehavior(.onScrollDown)`); keyboard dismiss interactively. |

Non-interactive: Lépés, Kardió, Stressz, Kaja-pontszám rows, "Boop a napról" card, average slides, section titles. **No pull-to-refresh, no long-press, no context menu, no swipe actions anywhere on the page.**

Shell-level (not page code, always present): "+" capture panel (`CapturePanel`/`CaptureSheet`; doors Víz · Kiegészítők · Edzés indítása · Sport · Súly · Check-in · Napló · Alvás, meal chips Fotó/Szöveg/Vonalkód/Ital), "Kérdezd Boopot" bottom accessory → `open(.chat)` push `BoopTabView`.

---

## 4. Header, week strip, calendar, day switching

- Title "Napló"; date line `EdzesFulBuild.dateLine(selectedDay)`; calendar button left; no other controls. No settings / account button.
- `NaploWeekStrip(days: [NaploWeekDay], onPick: (String)->Void, onWeek: (Int)->Void = {_ in}, hue: VKHue = .terheles, markWords: (yes:String,no:String) = ("Van bejegyzés.","Nincs bejegyzés."))` (`NaploRows.swift:68`) — the Test tab reuses it with another hue.
- Days: `NaploWeek.days(today:selected:hasEntry:)` — the Mon–Sun week of the SELECTED day (`NaploDays.week(containing:)`), letters `H K Sze Cs P Szo V`, day number, `isToday`, `isSelected`, `isFuture` (day > today), `hasEntry` (only for day <= today).
- Cell look: letter (caption), number (subheadline), 30 pt mark: **gold filled disc with check = `hasEntry`**, hollow ring otherwise (ring 8 % opacity when future, 18 % else); a 14×3 gold capsule under today when it is not selected; selected = rounded 18 pt fill (12 % white) + stroke; a 6 pt spacer row reserved so the strip equals the Edzés strip height. `.dynamicTypeSize(...xxLarge)`.
- **Mark meaning** (`NaploWeek.hasEntry(_ ledger: DayLedger)`, :62): the phone's ledger for that day has ≥1 check-in, OR a `close`, OR a journal line with non-blank text. It does NOT include meals, water, marks, sport or training. A11y per cell: `"\(letter) \(number). [Ma.] Van bejegyzés./Nincs bejegyzés./Még nem jött el."`, traits button (+selected), container label "A hét napjai".
- Calendar marks: `NaploPage.entryMarks(env) -> Set<String>` (:123): the last 90 days (today and 89 back) satisfying the same `hasEntry`. Calendar `latest` = now (future unpickable). Picked date → `ymd(date, calendar: env.calendar)`.
- **What changes when another day is selected (`pick(_:)` :135):** `selected = (day == today ? nil : day)`; `pastBrief=nil; markNote=nil; kaja=nil`; then `loadFood()` + `loadPastBrief()`. Effects: title row date; `NapErtekelesCard` appears (if review cached/loaded); Four scene becomes read-only with missed/pótlom logic, no "Új bejelentkezés"; averages recompute for that day; section titles switch to past wording; Kiegészítők row disappears; marks steppers only inside the 8-day window; journal card becomes "Hozzáírás"; auto rows use `pastBrief` (nil until loaded: Lépés "–", Edzés "0 perc"!). `.task(id: "\(selected)|env|dayReviews")` calls `dayReviews?.load(d)` for non-today. `hetedRow` unchanged.
- `ymd` helper `static func ymd(_ date: Date, calendar: Calendar) -> String` (:116). `day(env) = selected ?? env.today`.

---

## 5. Journal entry flows

| Flow | Entry point | View / init | Offline / persistence |
|---|---|---|---|
| One-line journal (typed) | inline field on Napló (today only) | `NaploJournalCard` → `env.captureJournal` | ledger-first, outbox `.journal`; shows at once with `icloud.slash` until delivered; no net = still saved; error only if disk/outbox enqueue fails. |
| Longer / other day journal | "Másik napra" / "Hozzáírás"; "+" door "Napló" | `JournalSheet(onDone: (String?) -> Void)` (shell sheet, `QuickSheets.swift:272`) | same `captureJournal` with `whenResolved(when, now:, calendar:)` (stamps a past `capturedAt`; the ledger key = `day(of: date)`). No voice. |
| Check-in (reggel/dél/délután) | Four scene "Most kitöltöm"/"Új bejelentkezés" (shell cover) or "Pótlom" (page cover) | `CheckinView(env: RitmusEnvironment, catchUp: CheckinFlow.CatchUp? = nil, onClose: () -> Void)` (`Boop/Ritmus/CheckinView.swift:17`); flow `CheckinFlow(env:catchUp:)` (`CheckinFlow.swift:64`) — server-planned items per slot (`CheckInQuestions.questions(slot:today:lastForSlot:)`, built-in fallback `builtIn`: always = energy, mood, stress, body, mental, motivation, hunger, craving; 06:30 + rested, soreness, pain; 10:00 + digestion; 14:00 + digestion, pain; 20:00 + digestion, connection, day), dial answers 1–10, *Tovább* / *Kihagyom* / back / "Most csak ennyi" (from 2nd item), pain gate + regions, craving chips; saving writes ledger (pending) then outbox; payoff `CheckinDone` (`Boop/Ritmus/CheckinDone.swift`): hero with `BoopMoodView`/`mood.title`/`why`, four pills, `boopCard` (Boop's line: `CheckinFlow.Line` waiting/line/offline/none), `CheckinChartPager`, detail (+ `RefusedRow` "Újra"), `CheckinInfoPager` cards (readiness choice, Kapacitás proposals accept/decline), `VKVoiceRecorderRow(prompt:"Mondj hozzá egy mondatot")` (voice or typed note → check-in note), "Kész". Catch-up stamps at the moment's own time; subtitle "Ahogy akkor voltál." | Saved offline with "még a telefonon" chip (`VKOfflineChip`); Boop line later ("calm line"). Overwrite notice when slot done. |
| Evening close (Este) | Four scene (Este now, `onNow("20:00")`) or "Pótlom" on the 20:00 tile | `EsteView(env: RitmusEnvironment, brief: Brief?, date: String? = nil, onClose: () -> Void)` (`Boop/Ritmus/EsteView.swift:21`); `EsteFlow(env:brief:date:)`: phase `.questions` (the 20:00 server items minus `day`, via `CheckinQuestionScreen`; trailing label "ESTE · HH:mm" / "PÓTLÁS · ESTE") then `.page` with four numbered steps: 1 "ESTI BEJELENTKEZÉS" (+ "Módosítom"), 2 "A NAP CÉLJA" (goal text from Ma or "Ma nem tűztél ki célt."; outcomes Sikerült/Részben/Nem; "Boop céljai · maguktól" ticks), 3 "A NAP MÉRLEGE" 1–10 dial ("Milyen volt a napod összességében?", Nagyon rossz–Nagyon jó; REQUIRED), 4 "MESÉLJ" (optional, voice `VKVoiceRecorderRow(prompt:"Mesélj a napodról")` or typed); button "Lezárom a napot" (enabled only with balance), footnote "A napot a nap mérlege zárja le, a többi elhagyható." Closed summary: "LEZÁRVA · HH:mm", "Jó éjszakát", Boop's sentence (`boopText`), rows `EsteFlow.summaryRows` (A nap mérlege `n / 10` or rating word; A nap célja; Energia este; Boop céljai a / b), journal quote, `bedtimeLine` ("22:15-kor szólok a lefekvés miatt"), "Kész" + "Módosítom". Offline: "A napod a telefonon van. Amint lesz net, elküldöm…"; refused: "A napod a telefonon van, de most nem sikerült elküldeni." + Újra. Catch-up close stamped 21:00 that evening. | pending close + `refusedLine`; `closeRefusals(on:)`. |
| Day rating | exists ONLY inside the evening close (`dayBalance` 1–10, plus legacy 1–5 `dayRating` words Nehéz…Remek) | | The Napló page itself shows no rating; the week strip/calendars do not mark it. |
| Photos | none on this page. Meal photos lived in the retired per-day sheet (`NaploMealPhotos`, §6). | | |
| Gym catch-up (Megvolt) | NOT on the page (retired block `NaploCatchUpBlock` in the Nap room; §6) | `WorkoutAsPlannedSheet(templateSessionId:date:title:train:onDone:)` (`Boop/Edzes/WorkoutAsPlanned.swift:91`) | |
| Catch-up of missed moments for past days | "Pótlom" pill only (7-day window, today's missed ones too). Past close ("Lezárom a napot" PÓTLÁS door) is NOT reachable except by tapping the Este tile's "Pótlom" — Este past day with no check-in/close is `.missed(catchUp: ≤7 days)`. | | |

---

## 6. The day's record: what a day shows and how past days are browsed

The "day record" IS the Napló page re-pointed at `selected`. It shows: (past) Boop review; four check-ins (+ detail with answers, note, watch figures); averages; manual rows (víz, koffein, alkohol, sport shortcut); journal lines; automatic rows (steps, gym minutes, cardio minutes, stress, Kaja score). Browsing = week strip (tap / swipe weeks) + calendar sheet (90-day dots). There is no list of days and no pager between days on this page.

**NOT on the page (exists only in retired code; do not "rediscover" as page features):**
- `Naplo/NapokTab.swift` (`NapokTab`, `NaploDate.label`, `NaploDayRowView`, `MiniEnergyLine`, `NaploDayDetail`, `NaploDayEnergy`, `NaploMeals`, `NaploMealPhotos`) and `Naplo/NaploCatchUp.swift` (`NaploCatchUpModel`, `NaploCatchUpBlock` = "Pótlás" card with moment chips, "Check-in pótlása: …", "Edzés pótlása: …", "Lezárom a napot", `NaploJournalLines` "A nap sorai", `NaploEmptyDayRow`, `NaploGymCover`) are used only by the Nap room (`Boop/Nap/NapRoom.swift:71,76`, `Boop/Nap/MaiView.swift:174,185`) behind `KezdolapView`, which the new shell no longer references (ShellView.swift:136 comment), and by `-previewOpen naploDay` (`ShellView.swift:194`). So since the Világos shell, **the day-sheet features are gone from the tab**: meal photos of the day ("A nap ételei"), the day's energy curve card ("AZ ENERGIÁD" `VKEnergyCurveCard`), `ClosedDayCard` (close summary rows + journal quote), Pótlás block incl. gym catch-up and past close door, server journal lines merge (`mergedLines`), 14-day list with rating word/goal/outcome/mini energy line. Decide explicitly whether the rebuild keeps them gone.
- `NaploCheckinSummary` (`NaploCards.swift:10`): defined + tested, not rendered anywhere on the page.

---

## 7. Navigation routes out, deep links, launch into the page

Routes out (complete):
1. Calendar sheet (page `.sheet`).
2. Catch-up cover: `CheckinView` or `EsteView` (page `.fullScreenCover(item: $catchUpCover)`).
3. Check-in cover (shell, via `openPick(.cover(.checkin))`).
4. Evening close cover (shell, `.cover(.este)`).
5. Supplements sheet (shell, `.quick(.supplements)`).
6. Sport log sheet (shell, `.quick(.sport)`).
7. Journal sheet (shell, `.quick(.journal)`).
8. A heted (push `ShellPage.aHeted` → `AHetedPage`; it can push `.testadatok(.het)` via `onHeti`).
9. Edzés tab (`onTab(.edzes)`).
10. (shell chrome) "+" panel, Kérdezd Boopot chat push, tab switches.
Water add and marks do not navigate.

Deep links / external routes into Napló: `shellPlace(for:)` (`Boop/Shell/HiddenAreas.swift:70`): `BoopDestination.nap(.napok)` → `.tab(.naplo)`; `VilagosShell.openScreen("naplo")` → `open(.tab(.naplo))` (Boop chat action cards, `.407`); notification `boop://checkin` / `boop://este` (`RitmusCover(route:)`) open the shell cover over whatever tab; `@SceneStorage("vtab")` restores the tab. Going to a tab resets all tab stacks (`paths = [:]`).

---

## 8. AI on the page

| Feature | Type | Source | Rendering |
|---|---|---|---|
| "Boop a napról" (past days) | `DayReview {date, good, next?, chips:[Chip{label, tone good/watch/neutral}]}` (`BoopKit/.../Napertekeles/DayReview.swift`), built only from wire `state == "scored"` with ≥1 paragraph; chips mentioning points ("pont", "pontszám"…) are dropped; no score shown (#213) | `GET /api/me/day/{date}/evaluation` via `DayReviewClient.evaluation(_:)`; `DayReviewStore.load(_ date:, force:)` (cache-first `ServerCache` endpoint "naperteke", maxAge 30 days; re-ask ≥10 min; today/future ignored) | `NapErtekelesCard` top of the content, past days only; absent = nothing drawn. |
| Check-in "Boop line" | `CheckinFlow.Line` | `RitmusClient.checkInLine` | only in the check-in cover payoff, not on the page. |
| Close "Boop sentence" | `env.closeLines[date]` / `closed.boopLine` | `closeLineSource` | only in `EsteView`. |
| A heted memoir title | `store.current?.memoir?.title` | `AHetedClient.memoirs()` | the row subtitle. |
| Averages "vs the week" text | local computation (not AI) | | |
No AI observations/questions are rendered inline on the page itself beyond the above.

---

## 9. API reference (types the view consumes)

| Type (file) | Key members |
|---|---|
| `RitmusEnvironment` (`Boop/Ritmus/RitmusEnvironment.swift`) | `ledger: LedgerStore`; `today: String`; `day(of: Date) -> String`; `calendar: Calendar`; `clock: () -> Date`; `dayMarks: DayMarksStore`; `marksTick: Int`; `mealDraftsTick: Int`; `online: Bool`; `outbox: Outbox`; `refreshNaplo(force: Bool = false) async` (:712; 14-day span `NaploDays.range(endingOn: today)`, skip if <300 s since last good fetch; merges check-ins + close only via `ledger.mergeCheckInsAndClose`); `refreshDayMarks() async` (NaploMarks.swift:50; server markers merged unless pending/just-tapped); `stepDayMark(_:by:day:) async throws -> Int?` (clamped 0…30 = `DayMarkerPayload.maxCount`; local-first, rolls back on enqueue failure); `setDayMark(_:count:day:)`; `captureJournal(text: String, at: Date) async throws`; `showsPending(_ c: LedgerCheckIn, date: String) -> Bool` (`c.pending && refusal == nil`); `refusal(forCheckIn:date:) -> UUID?`; `journalLines(on:) async throws -> [JournalLineLite]` (unused by the page); `refreshDay(_:) async` (not called by page). |
| `LedgerStore` / `DayLedger` (`BoopKit/.../Ritmus/DayLedger.swift`) | `ledger(for: String) -> DayLedger`; `DayLedger { date, checkIns: [LedgerCheckIn], goal: LedgerGoal?, close: LedgerClose?, journal: [LedgerJournal], plans }`; `curvePoints`. |
| `LedgerCheckIn` | `id, slot ("06:30"/"10:00"/"14:00"/"20:00"), capturedAt, values: [String: Int], pain?, painRegions, painIntensity?, cravingKinds, askedItems, quickExit, note?, pending, snapshot: CheckInSnapshotValue?` |
| `LedgerJournal` | `id, capturedAt, text: String?, pending` |
| `LedgerClose` | `capturedAt, eveningEnergy?, dayRating?(1–5), goalText?, goalOutcome?, journalId?, pending, planGoals?, journalText?, boopLine?, web?, dayBalance?(1–10)` |
| `DayFour` (`.../DayFour.swift`) | `build(date:today:checkIns:closed:now:calendar:) -> [Moment]`; `Moment{slot,title,state}`; `State{done(time,energy?) / missed(catchUp) / upcoming(opensAt) / now}`; `catchUpDays = 7`; `eveningFrom = 1080` |
| `NaploDayAverages` / `NaploDayAverage` (`Boop/Naplo/NaploDayAverages.swift`) | `build(day:previous:) -> [NaploDayAverage]`; `previousDays(_:) -> [String]` (7 UTC days); `NaploDayAverage{id,title,higherIsWorse,moments:[Int?],day:Double?,week:Double?,versusWeek:(text,good)?}`; `naploOneDecimal(_:)` |
| `NaploNumbers` (`.../NaploNumbers.swift`) | `init(kaja:stressToday:stressHistory:gymMinutes:sportMinutes:steps:stepsGoal:)`; `.kaja,.stress{value,tone,baseline},.edzes,.kardio,.steps,.stepsGoal`; statics `latestStress(_:)`, `gymMinutes(_ session: Brief.Session?)`, `sportMinutes(_ [Brief.Sport])`; `minBaselineDays=3`, `stressBand=2.0` |
| `NaploDays` (`.../NaploDays.swift`) | `span=14`; `days(from:to:)`; `range(endingOn:count:)`; `week(containing:) -> (from,to)` Mon–Sun; `ratingWords`; `rows/sources/weekEntries` (legacy list) |
| `NaploWeek` / `NaploWeekDay` (`Boop/Naplo/NaploRows.swift`) | `days(today:selected:hasEntry:)`, `shift(_:weeks:today:)`, `hasEntry(_:)`, `letters` |
| `DayMarkKind` / `DayMarksStore` (`.../DayMarks.swift`) | `enum {caffeine="CAFFEINE", alcohol="ALCOHOL"}`; `counts(day:) -> [DayMarkKind:Int]` (absent = never set → "–"); `set/clear/merge`; file `day-marks.json`, prune >45 days; outbox kind `.dayMarker`; server `PUT /api/day-markers/{day}/{kind}` whole-count, last write wins. Server accepts 7 days back to tomorrow (owner zone) → `markWritable`. |
| `Brief` (`BoopKit/.../Morning/Brief.swift`) | page uses `brief.date`, `brief.day.steps: Int?`, `.stepsGoal: Int`, `.session: Session?{title,minutes?,done,doneMinutes?}`, `.sport: [Sport]{sport,time,minutes?,done,doneMinutes?}` |
| `FoodDay` / `KajaDay` | `etel.day?.consumed.water: Double (ml)`, `.targets.water`; `KajaDay{date, locked: Bool, score: Int?, …}` via `food.kajaDay(on: Date, week: Bool) async throws`; `food.day(Date)` |
| `DayReview` / `DayReviewStore` | §8 |
| `AHetedStore` | `range: String`, `current?.memoir?.title`, `isDone`, `steps(hasHeti:)`, `done(hasHeti:)` |
| `CapturePick` / `QuickLog` / `RitmusCover` | `.cover(RitmusCover{checkin,este})`, `.quick(QuickLog{water,supplements,sport,weight,sleep,journal})`, `.meal`, `.area(Hue)`, `.penzExpense`, `.reminder` |
| Kit views | `VKCalendarButton(action:)`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)`, `VKHeroPanel(tone:)`, `VKSceneCarousel(items:widthFraction:height:fullBleed:page:)`, `VKDialRing(value:max:word:hue:band:size:endLabels:valueText:accessibilityName:)`, `VKTintCard(hue:at:strength:padding:)`, `VKSectionTitle(_:)`, `VKEyebrow(_:_:)`, `VKButton(_:primary:icon:action:)`, `VKSkeletonList(_:heights:)`, `VKCheckInDetail`, `VKGlyphDisc`, `vkSceneFade()` |
| Formatters | `naploTime(_:calendar:)` "HH:mm"; `naploWater(_ ml: Int)`; `naploGrouped(_ n: Int)` (hu); `naploOneDecimal(_ v: Double)`; `EdzesFulBuild.dateLine(_ ymd:)` |
| Page-local | `NaploFourCover: Identifiable {date, slot}`; `NaploRowAccessory {stepper, add, arrow, ring, none}`; `NaploRow(icon:hue:title:value:valueColor:accessory:a11y:onTap:)` |

---

## 10. DEBUG launch flags (all after `-preview shell`; README `ios/README.md:42-86`)

Launch: `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell …`
| Flag | Effect on Napló |
|---|---|
| `-vtab naplo` | opens the Napló tab (`VilagosShell.applyPreview`, :197-207) |
| `-naploDay yyyy-MM-dd` | after env is ready `pick(day)` → that past day (NaploPage:65-68) |
| `-naploScroll manual\|auto` | scrolls to `.id("manual")` / `.id("auto")` after 0.9 s (:55-63) |
| `-naploCalendar YES` | opens the calendar sheet (:99-101) |
| `-previewOpen checkin` / `checkinDone` / `este` / `esteDone` | opens the shell covers; clock 16:02 (checkin) / 21:32 (este); seeds morning (07:20 energy 7…) + noon (12:40 note) check-ins today; esteDone = closed with journal line (RitmusPreview.swift) |
| `-previewPhase napkozben\|este` | seeds the two earlier check-ins today without opening a cover (reggel/napközben/este clock for Ma) |
| `-previewOpen checkin -previewCatchup YES` | check-in as yesterday's missed dél (CheckinView via ShellView.previewCatchUp) |
| `-previewOpen journal\|supplements\|sport\|water\|weight\|sleep` | opens that quick sheet; `-previewWhen tegnap` presets Mikor = yesterday |
| `-previewOpen naploDay` | opens the RETIRED per-day sheet (`NaploDayDetail`) for yesterday (PÓTLÁS block, meals) |
| `-previewAHeted naplo` | selects the Napló tab to show the A heted entry row (also `page\|reward\|empty\|offline` open A heted over Ma) |
| `-previewOffline YES` | `env.online=false`, mic keeps a fake recording, closes stay pending |
| `-holdLoading YES` | Ma/Kaja/Testadatok loading looks (not Napló) |
| `-previewOpen capture` | the "+" panel |
No flag forces: the Kaja `locked` state, the dayProblem ("most nem elérhető") state, an empty week, or a day review (needs `PreviewTransport` to answer the evaluation call — check `Boop/Connect/PreviewTransport.swift` before relying on it).

---

## 11. Accessibility, motion, tests

Accessibility already present: header traits (title "Napló", FourScene eyebrow, section titles); Four scene: tile = one element with state label, done tile `.isButton`, big count `.combine`, CTA hint; at accessibility Dynamic Type tiles 2×2; `NaploRow` collapses title/value into a vertical stack at accessibility sizes, `.accessibilityActions` expose "+2 dl" / stepper plus/minus (accessory views are `accessibilityHidden`), icon capped `…xxLarge`, accessory `…xxxLarge`; week strip `.dynamicTypeSize(...xxLarge)`, per-day labels, container actions Előző/Következő hét; avg slides one combined label; journal TextField label "Napló sor"; pending glyph labelled "Még nincs elküldve"; carousel degrades to stack at accessibility sizes; calendar button label "Naptár"/hint "Nap választása"; `markNote` `.updatesFrequently`. Motion: `.animation(.easeInOut(0.25), value: selected)` in FourScene; `.contentTransition(.numericText())` on row values; carousel respects `accessibilityReduceMotion` (`VKSceneCarousel`); no other animation on the page.

Tests: `BoopTests/NaploPageTests.swift` (NaploCheckinSummary, week strip, shift, markWritable), `NaploDayAveragesTests.swift`, `NaploMarksTests.swift` (stepDayMark/refreshDayMarks), `NaploCatchUpModelTests.swift` (retired model), `CheckinFlowTests`, `CheckinDoneModelTests`, `CheckinDialTests`, `EsteFlowTests`, `EdzesFulBuilderTests` (dateLine). BoopKit: `DayFourTests`, `NaploNumbersTests`, `NaploDaysTests`, `NaploWeekEntriesTests`, `NaploCatchUpsTests`, `DayReviewTests`, `DayLedgerTests`, `CheckInCatchUpTests`, `CheckInQuestionsTests`, `CheckInSlotTests`. No UI/snapshot test for the page itself.

---

## 12. Traps for a rebuild

- **T1 — Journal lines are ledger-only.** `NaploJournalCard(lines: ledger.journal)`. `refreshNaplo` merges only check-ins + close (`mergedCheckInsAndClose` deliberately keeps journal as-is); the server's journal lines of a day reach the ledger only via `refreshDay(date)` (Ma phases for today :233, `EsteFlow` :389, push cards RitmusEnvironment :439/:450). The retired sheet merged server lines (`NaploCatchUpModel.journalLines`); the tab does not, so a past day's lines written on another device / web may be missing. Keep or fix consciously.
- **T2 — `saveJournal` always writes "now"** (real today), form only for today. Do not show the inline field on a past day without choosing the target day.
- **T3 — "Hozzáírás" / "Másik napra" open `JournalSheet` defaulting to Most** (`WhenChoice.previewDefault`), not the shown past day.
- **T4 — Presentations hang at two levels.** Catch-up cover + calendar sheet are on `NaploPage`; every other sheet/cover (check-in, close, supplements, sport, journal) is shell-level through `openPick`. Per boop-ios.md §9 / VilagosShell header: never present from pushed pages/stack; the shell's sheets and covers must stay free. A new look must keep using `\.openPick`, not own sheets, and keep the catch-up cover on the page (it needs `catchUpCover` state tied to the selected day).
- **T5 — Reads per appear.** `.task(id: env identity)`: `refresh()` = `loadFood()` + `env.refreshNaplo()` (5-min throttle) + `env.refreshDayMarks()` + `loadPastBrief()`; re-runs on scenePhase `.active` and on `mealDraftsTick`. `.task(id:"selected|env|dayReviews")` → `dayReviews.load`. No refresh on tab re-select (TabView keeps the page alive — `@State` such as `selected`, `draft`, `etel` persists while on other tabs).
- **T6 — Stale async answers.** `loadFood` drops a late answer if the day changed (`if day(env) == d`); `loadPastBrief` likewise; `kaja = nil` on every pick. Keep the guards.
- **T7 — `autoRows` brief guard** `brief?.date == d`: a yesterday-dated `morning.brief` (around midnight) shows today's Lépés as "–" until it refreshes; `Edzés` shows "0 perc" while `pastBrief` is still loading.
- **T8 — `etel` is page-local** (`EtelStore()` per page); water `+2 dl` mutates only that copy and the server (`food.water(ml:date:clientRef:capturedAt:)` at the day's noon for past days); the Étel room re-reads on its own.
- **T9 — Marks vs. offline.** `stepDayMark` is local-first (phone shows at once), rolled back only if the enqueue fails; reading `env.marksTick` in `manualRows` is what makes the rows redraw — a rebuilt row must read it too (via `let _ = env.marksTick`).
- **T10 — DayFour "now" uses `BoopClock.now()`** (not `env.clock`); previews with a fake clock only move `env.clock`. `DayFour.eveningFrom`=18:00, délután opens at 14:31 (14:30 belongs to délben).
- **T11 — FourScene `selected` slot is internal `@State`**; `detail` picks the newest check-in of that slot; switching day does not clear it (selection id is the slot, not the day).
- **T12 — Hero panel** `VKHeroPanel` is `padding(.top,-400)` and the page ground is `VK.ground`; the scene views use `.padding(.horizontal,-16)` to escape the 16 pt content inset — a new layout must reproduce full-bleed behaviour or these overflow.
- **T13 — Never "Mezo", no emoji in strings;** Hungarian copy listed above is the contract. Section titles carry `.id("manual")`/`.id("auto")`/`.id("heted")` used by `-naploScroll` and `ScrollViewReader`.
- **T14 — Dead-but-tested code** (`NaploCheckinSummary`, `NaploCatchUp*`, `NapokTab*`) is referenced by tests and the Nap room; do not delete as part of the view rebuild.
