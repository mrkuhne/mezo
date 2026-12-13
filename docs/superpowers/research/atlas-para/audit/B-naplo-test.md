# B — Function parity audit: Napló + Test main pages

Worktree: `/Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/laughing-maxwell-fd613c`, branch `spike/atlas-para`. All paths below are relative to `ios/` unless noted. Verified against the code in this worktree (HEAD `ebdd02570`). Head-start doc (`15-fooldalak-funkcio-osszefoglalo.md` §2, §4) was cross-checked line by line — it is **accurate** for what it covers; deltas are listed in §Z.

Terms: "VK" = the Vilagos design kit (`BoopKit/Sources/BoopDesign/Vilagos/*`). `RitmusEnvironment` = "env". Hungarian strings are quoted verbatim.

---------------------------------------------------------------------------------------------------------------
## 0. Shell, hosting, and the two page views

`Boop/Shell/VilagosShell.swift` hosts four tabs (`VKTab` = ma, naplo, edzes, test; `BoopKit/.../VKChrome.swift:4`; tab icons: naplo `book.closed.fill`, test `heart.fill`). Each tab has its own `NavigationStack(path: paths[tab])` (`VilagosShell.swift:46`), navigation bar hidden; a `BarFloor()` gradient overlays the page bottom (:48); the "Kérdezd Boopot" `tabViewBottomAccessory` and the separate "+" `Tab("Rögzítés")` (:60) are shell chrome, not page content. `.tabBarMinimizeBehavior(.onScrollDown)` (:62) makes scroll collapse the bar.

`tabPage(_:)` (`VilagosShell.swift:81-99`):
- `.naplo` → `NaploPage(onTab: select, onHeted: { push(.aHeted) })` (:87)
- `.test` → **`TestTab`** (NOT `TestPage`; `TestPage` is its inner presentation view) `TestTab(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) }, onWeight: { open(.room(RoomEntry(.suly), over: .test)) }, onTestadatok: { push(.testadatok(.page)) })` (:95-97)

Pushed pages (`ShellPage`, :227): `.room(RoomEntry)`, `.score(ScoreKind)`, `.chat`, `.testadatok(TDLayerStart)`, `.aHeted`. Pushed pages get `.vkZoomPage(p).vkPage()` and the bottom accessory is switched off while the stack is non-empty (:63). `shellPage` (:102): `.room` → `roomPage` (Kaja for `.fuel`, else `NapView(initialRoom:)` with `roomEntry`/`closeRoom` env; plus a `VKFloatingPlus` overlay), `.aHeted` → `AHetedPage(store:onClose:onHeti:)` (only if the `AHetedStore` env exists), `.testadatok(start)` → `TestadatokRoot(start:onClose:)`.

`ShellView` (`Boop/Shell/ShellView.swift`) hangs ALL page-level presentations (sheets/covers) that the pages trigger via `@Environment(\.openPick)`. `openPick` is injected at `ShellView.swift:173`: `.environment(\.openPick, { handle($0, afterSheet: false) })`.

### CapturePick / openPick destinations used by these two pages (`Boop/Capture/CaptureSheet.swift:6`)
`enum CapturePick { cover(RitmusCover), meal(...), penzExpense, quick(QuickLog), area(Hue), reminder }`; `enum QuickLog { water, supplements, sport, weight, sleep, journal }` (:27). `RitmusCover` = `.checkin` / `.este`.
- `openPick(.cover(.checkin))` → `router.open(cover)` → shell `fullScreenCover(item: router.cover)` (`ShellView.swift:~204`): `.checkin` → `CheckinView(env: ritmus, catchUp: Self.previewCatchUp(ritmus)) { router.close() }`; `.este` → `EsteView(env: ritmus, brief: morning?.brief) { router.close() }`; fallback `coverFallback` when `ritmus == nil`.
- `openPick(.quick(k))` → `quick = k` → `.sheet(item: $quick)` → `quickSheet(k).vkSheetStyle([.large])` (`ShellView.swift:~120-137, 168`): `.water` WaterSheet, `.supplements` SupplementsSheet, `.sport` SportLogSheet (pre-filled with `sportStore.week.tonight`, `withWhen: true`), `.weight` WeightSheet, `.sleep` SleepLogSheet, `.journal` JournalSheet. Each closes itself with a toast string (`vkToast`).
- `HiddenAreas.isHidden(pick)` (`Boop/Shell/HiddenAreas.swift`) never blocks `.cover` / `.quick` (all visible). Hidden areas (unreachable): penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok (`menu` is un-hidden since .417).

---------------------------------------------------------------------------------------------------------------
# PART 1 — NAPLÓ (`Boop/Naplo/NaploPage.swift`)

## 1.1 Public init / environment (what a replacement view must be fed)

```swift
struct NaploPage: View {                                     // NaploPage.swift:10
    let onTab: (VKTab) -> Void                               // only used by the "Edzés" auto row -> onTab(.edzes)
    var onHeted: () -> Void = {}                             // opens A heted (shell: push(.aHeted))
    @Environment(AHetedStore.self)     private var aHeted: AHetedStore?        // optional
    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?   // THE source of day data; nil => skeleton
    @Environment(MorningStore.self)    private var morning: MorningStore?      // today's Brief
    @Environment(\.foodClient)         private var food                        // FoodClient? (water/kaja day)
    @Environment(\.openPick)           private var openPick
    @Environment(\.scenePhase)         private var scenePhase
    @Environment(DayReviewStore.self)  private var dayReviews: DayReviewStore? // "Boop a napról"
    // private @State: etel = EtelStore() (own instance), kaja: KajaDay?, selected: String?, pastBrief: Brief?,
    //   markNote, draft, saving, journalProblem, @FocusState typing, calendarOpen, catchUpCover: NaploFourCover?
}
```
Injection sites: all env objects come from `RootView.swift:103-126` (`.environment(link/morning/ritmus/...)`; `.environment(\.foodClient, food)` etc.). `AHetedStore` env `RootView.swift:119`; `DayReviewStore` `:117`.
Stores NOT used by the Napló page: `HabitStore`/`szokasok` (see §1.9), `SulyStore`, `TestadatokStore`, `VitalsStore`.

Selected day: `@State selected: String?` (nil = today) `NaploPage.swift:24`; `day(env) = selected ?? env.today` (:133). `env.today` = `day(of: clock())` (`RitmusEnvironment.swift:532`; day string `yyyy-MM-dd` in env.calendar = gregorian in owner's zone).

## 1.2 Page structure, top to bottom (`body` :36, `hero` :176, `content(_:)` :212)

Scroll container: `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap){ hero; VStack(spacing:10){ content or placeholder }.padding(.horizontal,16) } .padding(.bottom,170) } }` (`.scrollIndicators(.hidden)`, `.scrollDismissesKeyboard(.interactively)`); background `VK.ground`. No pull-to-refresh (`.refreshable` absent on Napló). No section ids except `"manual"`, `"auto"`, `"heted"` (scroll targets for the debug hook).

### A. Hero (`hero` :176) — `VKHeroPanel(tone: .naplo)` background
| Data / control | Source | Anchor |
|---|---|---|
| `VKCalendarButton` (top-left glass circle, a11y "Naptár"/"Nap választása"), disabled while `env == nil` | `calendarOpen = true` → sheet (§1.8) | :181-182 |
| Title "Napló" (title2 bold, header trait) | static | :184 |
| Day line `headDate` = `EdzesFulBuild.dateLine(day(env))`, e.g. "december 10., csütörtök" | selected day | :186, :205 |
| `NaploWeekStrip` (Mon–Sun, see §1.7) | `NaploWeek.days(today:selected:hasEntry:)` | :191-196 |

### B. Content when `env == nil` (:42-47): `NaploPlaceholderCards()` = `VKSkeletonList("Töltöm a naplódat", heights:[140,140,140])` (`NaploCards.swift:106`) + `hetedRow`.

### C. Content when `env != nil` (`content(env)`), in this exact order
Let `d = day(env)`, `isToday = d == env.today`, `ledger = env.ledger.ledger(for: d)` (a `DayLedger`: `.checkIns:[LedgerCheckIn]`, `.close`, `.journal:[LedgerJournal]`, `.plans`, `.goal`), `brief = isToday ? morning?.brief : pastBrief`.

1. **"Boop a napról"** `NapErtekelesCard(review:)` (`Boop/Napertekeles/NapErtekelesViews.swift:42`) — only `!isToday` AND `dayReviews?.review(for: d) != nil` (:218). Contents: `VKBoopDot` + header "Boop a napról"; `NapErtekelesChips` (coloured capsules: tone good=`VK.better`, watch=`VK.terheles`, neutral=`VK.ink2`; a11y = labels joined); paragraph `review.good`; if `review.next` → footnote "Másnapra" + text. No buttons. Model: `DayReview{date, good, next?, chips[Chip{label,tone}]}` (`BoopKit/.../Napertekeles/DayReview.swift`). A review exists only for `state == "scored"` days with prose; highlights mentioning points are filtered out (score is deliberately never shown). Loaded by `.task(id: "\(selected)|\(env != nil)|\(dayReviews != nil)")` → `dayReviews.load(d)` for past days only (:71-73); `DayReviewStore` is cache-first (`ServerCache` endpoint "naperteke", maxAge 30 days), re-asks at most every 10 min; `GET /api/me/day/{date}/evaluation`. **This is the page's only AI-written content.**
2. **`NaploFourScene`** "A nap négy bejelentkezése" (`NaploFourScene.swift`; full-bleed, `.padding(.horizontal,-16)` :233).
   - Data `moments = DayFour.build(date:today:checkIns:closed:now:calendar:)` (`BoopKit/.../Ritmus/DayFour.swift:32`) → 4 `Moment{slot,title,state}`: slots/titles `06:30 Reggel`, `10:00 Délben`, `14:00 Délután`, `20:00 Este`. States: `.done(time, energy?)`, `.missed(catchUp: Bool)`, `.now`, `.upcoming(opensAt:)` with labels "" (Reggel), "10:00-tól", "14:30 után", "18:00-tól". Rules: Este is `.done` if the day is closed OR a 20:00 check-in exists; future day ⇒ all `.upcoming`; past day ⇒ `.missed(catchUp: daysBack <= 7)`; today: the "current" slot = evening slot from 18:00 (`eveningFrom = 1080` min) else `CheckInMoment.moment(at:)`; non-current earlier slots whose opening minute passed (`14:31` for délután) ⇒ `.missed(catchUp:true)`; others `.upcoming`.
   - Big counter `"\(done)"` (72 pt) + "/ 4 kész"; if a moment is `.now`: serif line "A \(title.lowercased())i bejelentkezés most nyitva" (e.g. "A reggeli…", "A délbeni…" — note: grammar is `title + "i"`, so Délben → "délbeni", Délután → "délutáni", Este → "esti").
   - Eyebrow `VKEyebrow("A nap négy bejelentkezése")` (header trait). Backdrop gradient + glow + art `kaja-ikon-checkin` rotated top-right (`.vkSceneFade()`).
   - Four moment tiles (LazyVGrid 4 cols; 2×2 at accessibility Dynamic Type): circle 70 pt with art per slot (`kaja-ikon-morning`, `-checkin`, `-recovery`, `-evening`); done = tinted disc + green check badge (`VK.better`), now = glowing `VK.terheles2` ring + "most", missed = dashed ring + "kimaradt" (+ **"Pótlom" pill** when `catchUp`), upcoming = opens-at text; done shows "HH:mm" + "\nenergia N". Selected done tile gets an extra outline ring.
   - **Tap a DONE tile** toggles `selected` slot → inline `detail(c)` (the checkIn with the latest `capturedAt` in that slot) rendered as `VKCheckInDetail(heading: "<SLOTNAME UPPER> · HH:mm", pending: env.showsPending(c,date:d), answers: CheckinDone.answers(c), note: c.note, snapshot: CheckinDone.figures(c))` (`NaploPage.swift:225-229`; view `BoopKit/.../VKRitmus.swift:197`): answers in 3 columns (value/label/optional detail), optional "„note”", then "AZ ÓRÁD EKKOR" row = pulzus · HRV (label via `snapshotHrvLabel`) · lépés · alvás; pending shows "még a telefonon" with offline glyph. Footnote when `done>0` and none selected: "Koppints egy kész bejelentkezésre a válaszaidért."
   - **Big button** (only if a `.now` moment): `Label("Most kitöltöm · <title>", arrow.right)` white capsule → `onNow(slot)` → `openPick(.cover(slot == "20:00" ? .este : .checkin))` (:230). a11y hint "Elindítja a \(title)i bejelentkezést".
   - **"Új bejelentkezés"** `VKButton(primary:false, icon:"plus")` when no moment is `.now` AND `onNew != nil` (today only): `openPick(.cover(.checkin))` (:232). (Overwrites the current slot's check-in; the flow shows "A délit már kitöltötted HH:mm-kor — felülírod?".)
   - **"Pótlom"** → `onCatchUp(slot)` → `catchUpCover = NaploFourCover(date: d, slot:)` (:231) → `fullScreenCover(item:)` (:76): slot "20:00" → `EsteView(env:, brief: today ? morning?.brief : pastBrief, date: today ? nil : c.date)`; other slots → `CheckinView(env:, catchUp: .init(date:, moment:))`. Window: today's earlier moments and past days up to 7 days back (`DayFour.catchUpDays`). Future days: no button.
   - A11y: each tile `.combine` with explicit label ("Reggel: kész 07:20-kor, energia 7" / "…: kimaradt, pótolható" / "…: most kitölthető" / "…: 10:00-tól"); done tiles carry `.isButton`.
3. **`NaploAverageCarousel`** "A napod átlaga" (`NaploFourScene.swift:153`) — rendered only when `items` non-empty (i.e. at least one check-in answer that day). `VKSceneCarousel(items:, height: 320)` ⇒ horizontal paging slides with page dots (folds to a VStack at accessibility Dynamic Type). Items = `NaploDayAverages.build(day: ledger.checkIns, previous: previousDays(d) ×7 ledgers)` (`NaploDayAverages.swift:33`): one slide per answer key that has ≥1 value that day, in order **energy "Energia", mood "Hangulat", stress "Feszültség" (higher=worse), body "Test"** (note: here body = "Test", while the check-in question calls it "Fizikai fáradtság"). Each slide: pill title (uppercased), big `day` mean (1 decimal, hu comma) + "/ 10 · napi átlag", comparison line `versusWeek` (vs mean of previous 7 days' values: |diff|<0.3 ⇒ "mint a heti X,X‑es átlagod" (good); else "magasabb/alacsonyabb a heti X,X‑es átlagodnál", green/red by `higherIsWorse`; line absent when either side nil), and 4 `VKDialRing`s (72 pt, value 1–10, "–" if none; labelled Reggel/Délben/Délután/Este in custom hues) = newest answer per slot (`slots = ["06:30","10:00","14:00","20:00"]`). Per-slide art: `kaja-ikon-load` (energy), `-react-good` (mood), `-hrv` (stress), `-yoga` (body; note: asset name is `kaja-ikon-yoga`, not in the `Assets.xcassets/Kaja` listing I grepped — see Unverified). Not tappable. a11y: single combined label per slide ("<Title>: napi átlag X, <vs line>, Reggel N, …").
4. **`hetedRow`** (:238) = `AHetedNaploRow(store: aHeted, onOpen: onHeted)` (`Boop/AHeted/AHetedEntry.swift:95`), only if the `AHetedStore` env is non-nil. Row: icon `kaja-ikon-journal`, "A heted · <store.range>", subtitle `store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")`, `VKDialRing` 44 pt with "n/m" (`store.done/steps(hasHeti:)`) or "kész", chevron. Tap → `onHeted` → shell `push(.aHeted)` → `AHetedPage(store:onClose:onHeti:)` (`VilagosShell.swift:108-111`; `onHeti` pushes `.testadatok(.het)`). Also shown under the skeleton when `env == nil`. The same row is NOT day-dependent (shows the last closed/current week regardless of the selected day). In DEBUG preview the store is nil unless `-previewAHeted <mode>` is passed (`RootView.swift` aHeted = nil otherwise) ⇒ the row is absent in default preview.
5. **Section title** `VKSectionTitle(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon").id("manual")` then `manualRows` (:253):
   - **Víz** `NaploRow(icon:"drop.fill", hue VK.fat)`: value = `"\(naploWater(consumed)) / \(naploWater(target))"` (e.g. "1,2 l / 2,5 l"; `naploWater` → "600 ml" or "1,2 l") from `etel.day` (`EtelStore.day`: `consumed.water`, `targets.water`, in ml, rounded); no target ⇒ only consumed; no data ⇒ "–" or "most nem elérhető" (when `etel.dayProblem != nil`). Accessory `.add("+2 dl")` (only when day data exists; a11y "Két deci víz hozzáadása") → `Task { markNote = await etel.addWater(200) }` — `etel` is loaded with `etel.loadDay(food:now:)` for the shown day (`loadFood()` :154 passes noon of the selected past day), and `EtelStore.addWater` (`Boop/Etel/EtelRoom.swift:722`) optimistically bumps `day.consumed.water`, then `food.water(ml:date: now, clientRef:, capturedAt: Date())` — so on a past day the water is booked to that day (noon) and a failed send reverts the number and returns "Nem sikerült elküldeni — próbáld újra" (a retry reuses the same clientRef). Success note "Víz +200 ml". Result string (or nil) shown below the rows as `markNote` footnote.
   - **Koffein** (`cup.and.heat.waves.fill`, `VK.terheles2`) and **Alkohol** (`wineglass.fill`, `VK.protein`): `markRow` :282. Value `"\(n) csésze"` / `"\(n) ital"`, or "– csésze"/"– ital" when never set (dim colour). Accessory `.stepper(minus, plus)` shown only if `markWritable(d, today)` (:298: `d >= today−7 && d <= today`, i.e. today and the 7 days back; older days read-only). minus hidden/disabled at 0. Calls `mark(env, kind, delta ±1, day: d)` → `env.stepDayMark(kind, by:, day:)` (`Naplo/NaploMarks.swift:11`): clamps 0…30 (`DayMarkerPayload.maxCount`), writes phone copy first (`DayMarksStore`, per-user `day-marks.json`, pruned >45 days), queues `DayMarkerPayload` in the outbox (kind `.dayMarker`, whole count, last write wins; `rollbackOnFailure: true`), `sendNow()`. On error `markNote = "Most nem sikerült elmenteni — próbáld újra."`. Server refresh: `env.refreshDayMarks()` (`PUT /api/day-markers/{day}/{kind}`; read via `RitmusClient.fetchDayMarkers`). VoiceOver: row has custom accessibility actions "<Egy csésze/Egy ital> hozzáadása/levonása".
   - **Kiegészítők** (`pills.fill`, `VK.regen2`) value "mai adagok", `.arrow`, **today only** (`if isToday`, :269) → `openPick(.quick(.supplements))` (SupplementsSheet: per-group "Bevettem"/"Bevéve" toggles via `EtelStore.toggle(group)`; empty state `VKNote` "Még nincs kiegészítő listád"; skeleton "Töltöm a listádat").
   - **Sport rögzítése** (`figure.run`, `VK.regen`), no value, `.arrow`, every day (no day passed — the sheet has its own "Mikor?" picker) → `openPick(.quick(.sport))`.
   - `markNote` footnote (accessibility `.updatesFrequently`).
   - Row component `NaploRow` (`NaploRows.swift:158`): `VKGlyphDisc` 34 pt + title (body semibold) + value (subheadline monospacedDigit, `.numericText` transition) + accessory (`.stepper`, `.add(label,a11y,action)`, `.arrow` (circle with arrow.right), `.ring(0…1)`, `.none`), `VKCardBackground(radius:18)` + `vkTint(hue, .leading, 0.13)`, min height 58, whole row a Button (`VKPressStyle`) when `onTap` given; at accessibility sizes title/value stack vertically. All rows `accessibilityElement(.ignore)` with explicit label.
6. **Section title** `isToday ? "Mai bejegyzések" : "Bejegyzések"` then **`NaploJournalCard`** (`NaploCards.swift:35`, `VKTintCard(hue: VK.alvas2, strength 0.18)`):
   - Today: multiline `TextField` (prompt "Mi történt ma?", 2…6 lines, a11y label "Napló sor", `@FocusState typing`), then actions (`ViewThatFits`): `VKButton "Mentés"` (shows "Mentés…" while saving; primary when text non-empty; disabled if empty/saving) → `saveJournal(env)`; `VKButton "Másik napra"` (calendar icon) → `onLonger` → `openPick(.quick(.journal))` (JournalSheet: multi-line "Mi történt?" + `VWhenRow "Melyik nap" ` + "Mentem"; keyboard "Kész").
   - Past day: only `VKButton "Hozzáírás"` (square.and.pencil, secondary) → `openPick(.quick(.journal))` (the sheet's "Melyik nap" picker decides the day; the current page's selected day is NOT passed through).
   - `saveJournal` (:348): trims; `env.captureJournal(text:, at: BoopClock.now())` (writes `LedgerJournal` to phone ledger first, then outbox `.journal` item); success clears `draft`, `journalProblem=nil`, drops focus; failure `journalProblem = "Most nem sikerült elmenteni — próbáld újra."` (shown red/worse, footnote). NOTE: the inline Mentés always stamps *now* (the "today"); the field is only shown today.
   - Keyboard accessory (`.toolbar(placement:.keyboard)`, :102-112): "Mentés" (while typing; disabled when empty/saving) and "Kész" (dismiss).
   - Lines list: `ledger.journal` filtered to non-empty text, newest first; each row = "HH:mm" (footnote semibold monospaced, `naploTime`) + body text + `icloud.slash` (a11y "Még nincs elküldve") when `line.pending`. Empty: "Ma még nincs napló-sor." / "Erre a napra nincs napló-sor.". Note: past-day lines come only from the phone's local ledger (+ whatever `refreshNaplo` merged); the sheet-style server fetch `env.journalLines(on:)` is used only by `NaploCatchUpModel` (legacy day sheet) — see §1.9.
7. **Section title "Automatikus"** `.id("auto")` + `autoRows` (:302). `brief` is passed only if `brief?.date == d`; `loading = (brief == nil)`.
   Values from `numbers(...)` (:363) → `NaploNumbers(kaja: kaja?.score, stressToday: latestStress(d), stressHistory:` the latest stress answer of each of the 13 days before `d` (`NaploDays.range(endingOn: d)` = 14-day span `NaploDays.span`, minus `d` itself), `gymMinutes: NaploNumbers.gymMinutes(brief?.day.session)`, `sportMinutes: sportMinutes(brief?.day.sport ?? [])`, `steps: brief?.day.steps`, `stepsGoal: brief?.day.stepsGoal ?? 8000`).
   - **Lépés** (`figure.walk`, `VK.terheles`): value `"\(naploGrouped(steps)) / \(naploGrouped(goal))"` (hu grouping "8 000"); none ⇒ "–" while loading else "nincs adat"; accessory `.ring(steps/goal)`; not tappable.
   - **Edzés** (`dumbbell.fill`, `VK.terheles2`): `"\(edzes) perc"` (= done gym session `doneMinutes ?? minutes`), else "tervezett" if the brief has a session (not done), else "0 perc" (dim); `.arrow` → `onTab(.edzes)` (switch to Edzés tab; `select(.edzes)` — does NOT close pushed pages on other tabs).
   - **Kardió** (`heart.fill`, `VK.regen`): sum of done sport minutes `"\(n) perc"` else "0 perc"; not tappable.
   - **Stressz** (`waveform.path.ecg`, `VK.worse`; `stressRow` :324): latest stress answer of the day "N / 10" + " · magasabb a szokottnál" (tone worse: value ≥ avg+2, red `VK.worse`) / " · alacsonyabb a szokottnál" (≤ avg−2, green `VK.better`) / " · a szokott szinten" (neutral and baseline exists). Baseline needs ≥3 prior days (`minBaselineDays`). None ⇒ "nincs bejelentkezés". Not tappable.
   - **Kaja-pontszám** (`fork.knife`, `VK.carbs`): `"\(score) / 100"` + `.ring`; else "még zárva" if `kaja.locked`, "nincs pontszám" if food day loaded/problem, else "–". `kaja` = `food.kajaDay(on: when, week: false)` (same score the Kaja page shows). Not tappable.

### D. Bottom padding 170 (room for bar). There is no footer content.

## 1.3 Buttons / gestures inventory (Napló)
| Element | Gesture | Effect | Anchor |
|---|---|---|---|
| Calendar button | tap | sheet `VKCalendarSheet` (§1.8) | NaploPage :181 |
| Week strip day | tap | `pick(day)` (future days disabled) | NaploRows :82 |
| Week strip | horizontal drag (≥24 pt min distance, |dx|>50, dx>|dy|) | ±1 week via `NaploWeek.shift` (clamped to today) | NaploRows :116 |
| Week strip | VoiceOver actions "Előző hét"/"Következő hét" | same | :122 |
| Done check-in tile | tap | expand/collapse answers | FourScene :126 |
| "Most kitöltöm · X" | tap | check-in cover (esti ⇒ EsteView) | :61 |
| "Új bejelentkezés" | tap | check-in cover | :70 |
| "Pótlom" | tap | catch-up cover | :117 |
| "A heted" row | tap | push A heted | AHetedEntry :103 |
| Víz "+2 dl" | tap | `etel.addWater(200)` | NaploPage :263 |
| Koffein/Alkohol −/+ | tap | `env.stepDayMark(±1)` | :290 |
| Kiegészítők row (today) | tap | SupplementsSheet | :271 |
| Sport rögzítése row | tap | SportLogSheet | :274 |
| Journal "Mentés" / keyboard "Mentés" | tap | `captureJournal` | :106, Cards :83 |
| Journal "Másik napra"/"Hozzáírás" | tap | JournalSheet | Cards :85/:68 |
| Edzés auto row | tap | Edzés tab | :312 |
No swipe actions, no long-press menus, no haptics code on these two pages (no `sensoryFeedback`/`UIImpactFeedbackGenerator` in Naplo/ or Test/ — only `VKPressStyle` visual press), no pull-to-refresh. Reduce motion: handled inside kit components (`VKSceneCarousel`, shell), not in these files.

## 1.4 Navigation out of / into Napló
OUT: calendar sheet (in-page re-selection), CheckinView cover, EsteView cover (+ catch-up variants), Supplements/Sport/Journal sheets (via shell), A heted push (`.aHeted`), Edzés tab (`onTab(.edzes)`).
INTO: tab bar; `BoopDestination` "naplo" from chat cards `openScreen("naplo")` → `open(.tab(.naplo))` (`VilagosShell.swift:143`, closes all pushed pages); notification routes via `RitmusRouter` (`shellPlace(for:)`); DEBUG `-vtab naplo`, `-previewAHeted naplo`. The Ma page, Edzés, etc. call `onTab(.naplo)`/router to arrive.
NOT reachable from the Napló page: habits (Szokások), Napértékelés standalone page, `NaploDayDetail` sheet (`Boop/Naplo/NapokTab.swift:137`; used only by legacy `Boop/Nap/NapRoom.swift:71-76`, `Boop/Nap/MaiView.swift:174-185`, and the DEBUG `-previewOpen naploDay` sheet at `ShellView.swift:192`).

## 1.5 Conditional content matrix (Napló)
| Condition | Effect |
|---|---|
| `env == nil` (not signed in / bootstrapping) | skeleton "Töltöm a naplódat" ×3 + A heted row; calendar button disabled |
| `isToday` | "Új bejelentkezés" button (only when no open moment), Kiegészítők row, journal TextField, titles "Kézi rögzítés"/"Mai bejegyzések" |
| past day | "Boop a napról" card (if review exists), titles "…· ezen a napon"/"Bejegyzések", journal = "Hozzáírás" button, no Kiegészítők row, no "Új bejelentkezés" |
| day older than today−7 | koffein/alkohol steppers hidden (read-only values) |
| no check-in answers on the day | "A napod átlaga" carousel absent; "N / 4 kész" shows 0 |
| `aHeted == nil` | no A heted row |
| `etel.day == nil` | Víz "–", no "+2 dl" |
| `brief == nil` for the day | Lépés "–", Edzés "0 perc"/"tervezett" logic falls through |
| no sex/profile dependence; no feature switch; no hidden area on this page. |
Past-day brief: `loadPastBrief()` (:164) via `morning.brief(for: d)`; stale answer guarded `if selected == d`.

## 1.6 Loading / empty / error / offline / stale (Napló)
- Initial: skeleton (env nil). Data arrives per section: `refresh()` (:146) runs `loadFood()`, `env.refreshNaplo()`, `env.refreshDayMarks()`, `loadPastBrief()` concurrently — on first appear (`.task(id: env identity)`) and every time `scenePhase == .active` (:74) and when `env.mealDraftsTick` changes (:75, reloads food). No visible spinner; rows show "–".
- `env.refreshNaplo()` (`RitmusEnvironment.swift:712`): last 14 days (`NaploDays.range`) from `naploSource`; throttled to once per 300 s unless forced; **failure is silent** (`guard let days = try? …`) ⇒ phone's ledger stays. Check-ins/journal/close are "phone-first" (ledger saved before the outbox sends).
- Per-row offline: pending check-in detail shows "még a telefonon"; journal line shows `icloud.slash`; Víz shows "most nem elérhető" when food read fails; Kaja shows "–"/"nincs pontszám"; marks save locally and queue, errors only if the phone's disk write fails.
- Empty states: journal "Ma még nincs napló-sor." / "Erre a napra nincs napló-sor."; stress "nincs bejelentkezés"; steps "nincs adat"; carousel simply absent.
- No global offline banner on Napló (unlike the head-start doc's "nincs net" mention, which belongs to Ma). `env.online` exists (`RitmusEnvironment.swift:45`) but NaploPage does not read it.

## 1.7 Date handling / week strip (Napló)
- State: `selected: String?` in `NaploPage` (page-local; resets when the view is recreated; no shared "selected day" across tabs — Test keeps its own `pastDay`).
- `pick(_:)` (:135): sets `selected` (nil if today), clears `pastBrief`, `markNote`, `kaja`; reloads food + past brief.
- Strip model `NaploWeek.days(today:selected:hasEntry:)` (`NaploRows.swift:36`): Mon–Sun week containing `selected` (`NaploDays.week(containing:)`); letters `["H","K","Sze","Cs","P","Szo","V"]`; `NaploWeekDay{id,letter,number,isToday,isSelected,isFuture,hasEntry}`.
  - **Mark meaning (Napló)**: filled gold gradient circle with black checkmark = the day has an entry: `NaploWeek.hasEntry(ledger)` = any check-in, or a close, or a non-empty journal line (`NaploRows.swift:62`); empty ring = none (dimmer for future); only past/today days can have a mark. Selected day = rounded highlight; today (when not selected) = short gold capsule under the cell. A hidden 6 pt row keeps height equal to the Edzés strip. Future days: disabled. Hue param `hue: VKHue = .terheles` (Test passes `.regeneracio` + custom `markWords`). a11y per day: "<letter> <n>. Ma. Van bejegyzés./Nincs bejegyzés./Még nem jött el." Container label "A hét napjai". Dynamic Type capped at `.xxLarge`.
  - Week swipe/`onWeek`: `NaploWeek.shift(d, weeks:, today:)` keeps the weekday, clamps to today.
- Calendar sheet (`:87`): `VKCalendarSheet(selected: noon(d), hue: .terheles, marks: Self.entryMarks(env), latest: BoopClock.now())` → `pick(Self.ymd(picked))`; `entryMarks` = days among the last 90 with `NaploWeek.hasEntry`. Months navigated by chevrons, "Ma" jumps back; future dimmed. `.vkSheetStyle()`. (`BoopKit/.../VKCalendar.swift:24`).
- Midnight: `env.today` is recomputed from `env.clock()` each render; `selected` is not rolled over at midnight.

## 1.8 Edit / capture flows reachable from Napló (entry → steps → save call)

**(a) Check-in (Reggel/Délben/Délután)** — entry "Most kitöltöm"/"Új bejelentkezés" → `CheckinView(env:catchUp:onClose:)` (`Boop/Ritmus/CheckinView.swift:11`) full-screen cover. `CheckinFlow` (`CheckinFlow.swift`): slot's questions from `CheckInQuestions.questions(slot:today:lastForSlot:)` = today's cached server plan → last cached plan for the slot → built-in (`builtIn` in `BoopKit/.../CheckInQuestions.swift:~84`: 06:30 = energy,mood,stress,body,mental,motivation,hunger,craving + rested,soreness,pain; 10:00 = always + digestion; 14:00 = always + digestion,pain; 20:00 = always + digestion,connection,day). Item copy (label/question/low/high): energy "Energia" / mood "Hangulat" / stress "Feszültség" / body "Fizikai fáradtság" / mental "Fejtisztaság" / rested "Kipihentség" / soreness "Izomláz" / pain "Fájdalom"(gate Nem/Igen → 12 body regions FEJ,NYAK,VALL,KONYOK,CSUKLO_KEZ,FELSO_HAT,DEREK,CSIPO,HAS,TERD,BOKA_LABFEJ,EGYEB + intensity) / motivation / hunger / craving (kinds EDES,SOS,ZSIROS,BARMIT) / digestion / connection / day. Screen (`CheckinQuestionScreen`, moving gradient ground, drawn figure `CheckinFigure`, a big dial 1–10 by drag/tap): buttons *Tovább*, *Kihagyom*, back arrow / left-edge swipe, "Most csak ennyi" (quick exit from the 2nd item; hidden in catch-up), close. Save = `env.capture(checkIn, payload: CheckInPayload(slot, values, pain…, askedItems, quickExit, snapshot), date:)` (ledger first, outbox `.checkIn`), `env.snapshot(at:)` adds Health figures (hr, hrv, steps, sleepMinutes); slot/day re-decided from capture time (catch-up: stamped at the moment's own time via `CheckInMoment.time(on:)`). Payoff screen `CheckinDone` (`Boop/Ritmus/CheckinDone.swift`): hero orb, Boop's one-line (`env.checkInLine(date:slot:)`, states waiting / line / offline calm line / none), `CheckinChartPager` (tap a dot → that check-in's detail + `RefusedRow` "Újra" if server refused), `CheckinInfoPager` cards (readiness choice `chooseReadiness`, Kapacitás proposals accept/decline, patterns), voice/typed "Mondj hozzá egy mondatot" → `CheckinFlow.addNote` (`.checkInNote` outbox) or `addVoiceNote`, *Kész*. Errors: "Nem sikerült elmenteni a telefonra. Próbáld újra." Offline: `offline=true` + calm line "Megvan. Amint lesz net, megnézem a …".
**(b) Evening close** — `EsteView(env:brief:date:onClose)` (`Boop/Ritmus/EsteView.swift`) with `EsteFlow` (`EsteFlow.swift`): phase 1 evening check-in questions (energy first; `day` item omitted), phase 2 page: goal of the day (`GoalSuggestion`s from calendar/past goals, outcome Sikerült/Részben/Nem), "A nap mérlege" 1–10 (required; `ratingWords` "Nehéz…Remek" for the Napló list), *Mesélj* (voice/typed journal), "Lezárom a napot". Close writes ledger first, then queues close + journal(+voice) + relink; Boop's close line online (`env.refreshCloseLine`) or `EsteFlow.offlineLine`; closed day opens on summary (`ClosedDayCard`) with *Módosítom*. Catch-up for a past day (`date:` given) stamps the close at 21:00 that day. Opens from Napló only via the Este moment ("Most kitöltöm · Este"/"Pótlom").
**(c) Journal line** — inline TextField → `env.captureJournal(text:at:)` (`RitmusEnvironment.swift:332`: new UUID, `ledger.addJournal` on today's day-of-`at`, outbox `.journal`); or JournalSheet with "Melyik nap" (`VWhenRow`/`WhenChoice`, `whenResolved`).
**(d) Day marks** — see §1.2 C5.
**(e) Water** — `etel.addWater(200)`; or WaterSheet from "+" (amounts 100/200/300/500/750 ml → `food.water(ml:date:clientRef:capturedAt:)`).
**(f) Supplements / Sport** sheets (SupplementsSheet toggles `EtelStore.toggle(group)`; SportLogSheet payload `SportSessionPayload`, `sportStore.noteLogged`).
**Habit tick:** NOT available on Napló (see §1.9).
**Weight / measurements:** NOT on Napló (Test and "+" menu only).

## 1.9 What else is in `Boop/Naplo/` and what is actually wired
- `NaploPage.swift` — the tab (live).
- `NaploRows.swift` — `NaploWeekStrip`, `NaploRow` (shared with Test).
- `NaploCards.swift` — `NaploJournalCard` (live), `NaploPlaceholderCards` (live), **`NaploCheckinSummary` (struct; no view in this folder uses it; legacy)**.
- `NaploFourScene.swift` — `NaploFourScene`, `NaploAverageCarousel` (live).
- `NaploDayAverages.swift`, `NaploMarks.swift` (live).
- `NaploCatchUp.swift` — `NaploCatchUpModel`, `NaploCatchUpBlock` ("Pótlás" tinted card: moment chips reggeli/déli/délutáni with ✓/–, "Check-in pótlása: …" rows, "Edzés pótlása: <title>" row → `WorkoutAsPlannedSheet`, "A nap még nincs lezárva." + "Lezárom a napot"), `NaploJournalLines` ("A nap sorai"), `NaploEmptyDayRow`, `NaploGymCover` — **used only by `NaploDayDetail` (legacy day sheet), which the current Napló page no longer opens.** The new page replaced it with the in-page four-moment scene ("Pótlom") and has NO gym-catch-up ("Edzés pótlása") door any more — verify before dropping: the gym-as-planned catch-up for past days is currently unreachable from the main Napló page (only via legacy room code / `-previewOpen naploDay`).
- `NapokTab.swift` — `NapokTab` (14-day list, legacy: used by `Boop/Nap/NapRoom.swift:71`, `MaiView.swift:174`), `NaploDate.label`, `NaploDayRowView`, `NaploDayDetail` (legacy day sheet: `VKSheetFrame(tone:.naplo)` with catch-up block, `NapErtekelesCard`, `ClosedDayCard`, `NaploDayEnergy` curve via `VKEnergyCurveCard` with tappable dots, journal lines, `NaploMealPhotos` (the day's meal photos with `food.photo(mealId:)`)). **Meal photos of a day are therefore not shown anywhere on the new Napló page.** (also not the day's energy curve.)
- **Szokások (habits):** nothing in `Boop/Naplo/**` references habits. Habits are wired on **Ma** only: `Boop/Ma/MaPage.swift:91-101, 108, 222, 245` (`SzokasokMaCard(store:onOpenRoom:…)`, `SzokasokRoom(store:onOpenLog:)`, wizard `SzokasVarazslo`), gated by `SzokasokFeature.enabled` (`Boop/Szokasok/SzokasokFeature.swift:7`, `defaultOn = true`; `-szokasokEnabled YES|NO`). Store: `HabitStore` env (`RootView.swift:121`; live `HabitClient(raw:)`; preview `HabitStore(client: nil, cache:, drafts:)` primed by `SzokasokPreview.primeCache`). Szokások files present: SzokasokRoom, SzokasHabitPage, SzokasVarazslo (+Parts), LancSzerkeszto, BoopJavasolSheet, SzokasReminders, SzokasokMaCard, SzokasokKit, SzokasokPreview. The head-start doc also lists no habits on Napló — consistent. A redesigned Napló that wants a habit tick would have to take `HabitStore` from env (not currently injected there).
- `AHeted/**` — only entry point: `AHetedNaploRow` (above) and `AHetedEntry.swift` also holds the Ma card variant. Page = `AHetedPage`, `AHetedParts`, `AHetedReward`, `AHetedPreview` (`-previewAHeted page|reward|empty|offline|card|naplo`).

## 1.10 AI-related content (Napló)
1. "Boop a napról" (`NapErtekelesCard`): server evaluation of a finished day (prose + highlight chips; "Másnapra" = next-day tip). Past days only. Server-written; the phone never shows its score.
2. Check-in payoff (`CheckinDone`): Boop's one-line via `env.checkInLine(date:slot:)`; adaptive item "why" (`CheckInPlanLite.adaptiveItem/adaptiveWhy`, e.g. preview "Edzésnap van — azt figyelem…") — appears inside the check-in flow, not on the page.
3. Evening close: Boop's close line (`closeLine`), "Mesélj" voice transcription (`env.heardSpeech`, `transcribe`).
4. A heted row (memoir title is AI/server-written: `store.current?.memoir?.title`).
5. No observations / proposals / "miért?" on Napló itself (those are on Ma: `Boop/Nap/ObservationStack.swift`, `ProposalDesk.swift`).

## 1.11 Imagery on Napló
Drawn 3D PNG assets (`Assets.xcassets/Kaja/kaja-ikon-*.imageset`): `kaja-ikon-checkin` (hero art + "Új bejelentkezés"), `-morning`, `-checkin`, `-recovery`, `-evening` (the four moments), `-load`, `-react-good`, `-hrv`, `-yoga` (average slides), `-journal` (A heted row). `VKGlyphDisc` SF Symbols for rows. No muscle map, no body figure, no sex variant on Napló. (Check-in flow has `CheckinFigure` drawn figures incl. a generic body outline for pain — `Boop/Ritmus/Checkin/CheckinFigure.swift:284` — no sex variant; pain regions are chips, not a body map.)


---------------------------------------------------------------------------------------------------------------
# PART 2 — TEST (`Boop/Test/*`)

Files: `TestPage.swift` (contains `TestTab` = the stateful tab, `TestPage` = the presentation view, `TestActionRow`, `TestNightBars`, `TestWeek`), `TestScenes.swift` (`TestGroupCarousel`, `TestSceneTile`, `TestSceneCarousel`), `TestScenesModel.swift` (`TestScene`, `TestBodyScene`, `testBodyScene(...)`), `TestState.swift` (`TestState` view-model + `TestStatus` + DEBUG `TestState.preview`), `TestData.swift` (`BodyInputs`, `bodyInputs(...)`, `sulyAsOf`, `testState(...)` and every status/format builder).

## 2.1 Public init / environment

```swift
struct TestTab: View {                                          // TestPage.swift:7  (what the shell mounts)
    let onSleep: () -> Void                                     // shell: open(.room(RoomEntry(.alvas), over: .test))
    let onWeight: () -> Void                                    // shell: open(.room(RoomEntry(.suly), over: .test))
    var onTestadatok: () -> Void = {}                           // shell: push(.testadatok(.page))
    @Environment(TestadatokStore.self) testadatok: TestadatokStore?
    @Environment(VitalsStore.self)     vitals: VitalsStore?
    @Environment(SulyStore.self)       suly: SulyStore?
    @Environment(RitmusEnvironment.self) ritmus: RitmusEnvironment?   // only .weightTick is read
    @Environment(MorningStore.self)    morning: MorningStore?
    @Environment(HealthLink.self)      link: HealthLink?               // userId for the nudge key; connect cover
    @Environment(RutinHub.self)        rutin: RutinHub?
    @Environment(\.openPick) openPick;  @Environment(\.scenePhase) scenePhase
    // @State: connecting, pastDay: String?, pastBrief: Brief?, calendarOpen, wizard, nudgeDone (default true)
}

struct TestPage: View {                                         // TestPage.swift:~118  (pure presentation, takes ONE built state)
    let state: TestState
    var onCalendar: () -> Void = {}
    var dateLine: String = ""                                   // EdzesFulBuild.dateLine(selected)
    var week: [NaploWeekDay] = []                               // TestWeek.days(today:selected:weighIns:)
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
    let onSleep, onSleepLog, onWeight, onWeightLog, onConnect: () -> Void
    var testadatok: TestadatokStore? = nil                      // read directly by the Testadatok scene tile
    var showNudge = false
    var onTestadatok, onWizard, onNudgeStart, onNudgeLater: () -> Void = {}
}
struct TestSceneCarousel: View {                                // TestScenes.swift:57
    let state: TestState; let testadatok: TestadatokStore?
    let onSleep, onSleepLog, onWeight, onWeightLog, onTestadatok, onWizard: () -> Void
}
```
`TestPage` is fed by `TestTab.state` (private computed var). A replacement view can take the same `TestState` (built by `testState(_:load:brief:today:sulyProblem:sulyAge:)`, `TestData.swift:110`) plus `TestadatokStore?` and the callbacks.
Stores injected from `RootView.swift:103-126` (`.environment(suly)`, `(testadatok)`, `(vitals)`, `(rutin)`, `(link)`, `(morning)`, `(ritmus)`). `VitalsStore` live reader = `HealthKitReader` (`VitalsStore(reader:)`); preview reader `Boop/Ma/PreviewVitalsReader.swift`. Loading triggers (`TestTab.body`, :40-80): `.task(id: vitals != nil){ vitals.load() }`; `.task(id: testadatok != nil){ read nudge key from UserDefaults; testadatok.load() }`; `.task(id: suly != nil){ suly.load() }`; `.onChange(of: ritmus?.weightTick){ suly.load(force:true) }`; `.onChange(of: scenePhase == .active){ vitals.load() }`. No pull-to-refresh. Not at app launch (tab mounts on first selection).

## 2.2 Selected day / date handling (Test)
- `pastDay: String?` page-local (nil = live today). `today` = `vitals.today` if set, else `testDay(Date())` (device calendar — **not** `BoopClock`/`env.calendar`, differs from Napló).
- `pick(_ date: Date?)` (:~98): a day ≥ today ⇒ nil (live page); a past day sets `pastDay`, clears `pastBrief`, loads `morning.brief(for: day)` (stale-guarded).
- Past day state: `bodyInputs(vitals:suly:brief:today:day, past:true)` ⇒ `sulyAsOf(snapshot, day:)` (trend cut off at that day, last-4w rate recomputed from the trend itself, logs ≤ day, fat/lean samples before day+1; `weeklyRate*` nil; season kept (target not dated)); vitals via `vitals.readings(on: day)`; sleep from `sleepReading(nights:serverLastNight:today:)` with `serverNight` only if `brief.date == day`; `sulyAge` suppressed for past days. **The Testadatok scene tile and the Egészségfigyelő nudge are NOT day-dependent** (live `TestadatokStore`).
- Week strip: `TestWeek.days(today:selected:weighIns:)` (`TestPage.swift` bottom) = `NaploWeek.days` with mark = a weigh-in on that day (`Set(suly.snapshot.logs.map { String($0.date.prefix(10)) })`); hue `.regeneracio` (green), a11y words "Volt mérlegelés."/"Nem volt mérlegelés."; day tap `onPickDay` → `pick(testNoon(id))`; swipe/actions → `pick(testNoon(NaploWeek.shift(selected, weeks, today)))`. The strip is hidden if `week.isEmpty` (never empty in practice).
- Calendar: `VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .regeneracio, latest: Date())` — **no `marks:`** (no dots), unlike Napló. Pick → `pick(picked)`.
- Day label: `EdzesFulBuild.dateLine(selected)`.

## 2.3 Page structure, top to bottom (`TestPage.body`)

Scroll: `ScrollViewReader{ScrollView{VStack(spacing: VK.gap){ hero; VStack{ carousel(.id("sleep")); summaryCard(.id("summary")); [TDNudgeCard]; ForEach(groups){ TestGroupCarousel.id(g.id) } }.padding(.horizontal,16) }.padding(.bottom,170)}}`; background `VK.ground`.

### A. Hero (`hero`, `VKHeroPanel(tone: state.hero.tone)`)
Calendar button (`VKCalendarButton`), "Test" title2 bold (header trait), date line, `NaploWeekStrip` (hue `.regeneracio`). The hero panel **tone** follows `state.hero.tone`: `.regeneracio` (green; all in range), `.terheles` (amber/orange; any off-range values), `.nodata` (grey; loading/unavailable/learning/none).

### B. Scene carousel `TestSceneCarousel` (`VKSceneCarousel(items: TestScene.allCases, height: 450, fullBleed: true)` — one scene per screen width, snap paging, dots; at accessibility Dynamic Type folds to a vertical stack). Order fixed: `sleep, weight, body` (`TestScenesModel.swift:4`). Each tile = `TestSceneTile(a:b:art:)`: 2-colour gradient, big blurred circle, drawn art 140 pt top-right rotated −10° (`kaja-ikon-sleep`, `kaja-ikon-weight`, `kaja-ikon-target` — in `Assets.xcassets/Ikon/` & `Kaja/`), `.vkSceneFade()`. Each tile registers a zoom source (`vkZoomSource(ShellPage.room(RoomEntry(.alvas)))` / `.suly` / `ShellPage.testadatok(.page)`) so the pushed page zooms out of it.

**B1. Alvás scene** (a=`VK.alvas`, b=`VK.alvas2`; `sleepTile` :87)
| Datum | Source | Detail |
|---|---|---|
| Eyebrow "Alvás · tegnap éjjel" | static | stays the same on past days |
| Big text `s.lastNight` or "Nincs éjszaka" | `testSleep` (TestData.swift:143): `SleepReading.lastNight` minutes → "\(m/60) ó \(m%60) p" e.g. "7 ó 12 p" | night from `VitalsStore.nights` (HealthKit) or `brief.day.sleep.totalMin` when `brief.date == today` |
| Times `s.times` "23:10 – 06:22" | `brief.day.sleep.bedtime`/`wakeup` of the **brief for the shown day** | only if both present |
| Status `VKStatus` | `SleepReading.status`: `.inRange` "Normál tartomány" (green check); `.shorter` "Rövidebb a szokásosnál" (red); `.longer` "Hosszabb a szokásosnál" (grey up arrow); `.calibrating` "Még tanulom · have/need nap"; `.missing`/none ⇒ no pill | `TestStatus` |
| Score "\(n) pont" | `dailyScores(brief).first{ $0.kind == .alvas }?.percent` (`BoopKit/.../Scores/DailyScores.swift:42`) | the Alvás score |
| `TestNightBars` (120 pt Canvas) — 14 nights oldest→newest as rounded bars; faint band = usual length (`SleepReading.normal`); last night lit with glow in `alvas`/`alvas2`; in-band bars `VK.curveBase`, out-of-band bars `alvas2`; missing night = dotted stub (never 0). Shown only if any night present. a11y hidden (the combined label comes from texts) |
Buttons: whole upper block is a `Button(action: onSleep)` (a11y hint "Megnyitja az éjszaka részleteit", `.accessibilityElement(.combine)`); `TestActionRow(primary:"Részletek"→onSleep, secondary:"Rögzítés"→onSleepLog)` (white capsule + quiet capsule; `ViewThatFits` HStack→VStack). `onSleepLog` = `openPick(.quick(.sleep))` → `SleepLogSheet` (see §2.8).

**B2. Súly scene** (a=`VK.terheles2`, b=`VK.terheles`; `weightTile` :114; data `testWeight(_:problem:age:)` TestData.swift:162, from `WeightReading` of `weightReading(suly.snapshot, today:)`)
- Eyebrow "Súly"; goal line `w.goal`: "Cél: 78 kg · fogyás|izomépítés|súlytartás" when a season exists (`hasSeason`; `targetKg` present) else "Rutin: <word>"; nil without a season.
- Hero number `w.kg` (trend weight, 1 decimal hu "82,4", 60 pt) + "kg" (or "–" without data).
- Pace line `"Trend · −0,4 kg / hét"` (+ arrow.up.right / arrow.down.right when |rate|≥0.05; colour from `w.verdict`: better `VK.better`, worse `VK.worse`, neutral `VK.ink2`).
- Latest weigh-in block: `"\(latestWhen): \(latestKg) kg"` ("Ma mérve"/"Tegnap mérve"/"N napja mérve") and `latestDelta` ("+1,3 kg a trendhez"/"−0,2 kg a trendhez"/"pont a trenden").
- `toGoal` with flag icon: "Még X,X kg a célig" / "Elérted a célt" (season only; sign by course cut/bulk/maintain).
- Footnote `w.note`: "A súlyodat most nem érem el." (suly.problem and no trend) or "\(age) adat, nincs net" (offline cache age, `suly.ageText`, live day only).
- NOTE: `TestState.Weight.series` (30-day trend) and `lastWeighIn` are computed but **not drawn** in the new scene (no chart on the Súly tile).
- Buttons: block = `Button(action: onWeight)` (hint "Megnyitja a Súly részleteit"); `TestActionRow("Részletek"→onWeight, "Mérés"→onWeightLog)`; `onWeightLog` = `openPick(.quick(.weight))` → `WeightSheet`.

**B3. Testadatok és célok scene** (a=`VK.regen`, b=`VK.alvas`; `bodyTile` :160; reads `TestadatokStore` directly — live, never past-day):
- `goal = TDGoalSummary(season: store.season)`; `series = store.history.weeks.map { Double($0.appliedBaseKcal) }`; `missing = tdMissing(profile:hasGoal:sleep:)` (sex, height, birthDate, activity, goal); `hasData = profile != nil || energy != nil`; `m = testBodyScene(baseKcal: energy.baseKcal, targetKcal: energy.targetKcal, learned: energy.baseSource == "learned", hasGoal:, missing: count, needMin: sleep.targetMinutes ?? season.sleepNeedMin, ageText: store.ageText)`.
- With data: label "Napi alap", big `m.base` + "kcal" (`tdKcal`, thin-space grouping), goal pill `TDPill(goal.pill, icon: goal.trajectory.symbol)` (if a goal exists), `m.sourceLine` ("Tanult alap · mai keret 2 183 kcal" / "Képlet szerint · …"), `TDSpark` sparkline of weekly applied base kcal (only if >1 point), footnote `m.footnote` = joined of "Még nincs célod", "alvásigény …" (`tdNeedText`), "N adat hiányzik", offline age text. Loading (`store.loading`) ⇒ 54 pt skeleton bar (a11y "Betöltés"); no data & not loading ⇒ "Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet."
- Buttons: upper block `Button(onTestadatok)` (push Testadatok page); capsule button: if `m.wizard` (any missing item) → label "Kitöltöm lépésről lépésre" → `onWizard` (`wizard = true` ⇒ cover §2.8) else "Megnyitom" → `onTestadatok`.

### C. "Egészségfigyelő" summary card (`summaryCard`, `VKGlassCard(padding:20)`, `.id("summary")`)
`state.hero` (`testHero` TestData.swift:118): 
| State | Headline / sentence | Dial | Extra |
|---|---|---|---|
| summary exists and Health available | `bodySummaryText(s)` (e.g. "Minden a megszokott tartományban" / "9 mért érték, mind a saját szokásos sávodban."; off-range ⇒ e.g. "Nyugalmi pulzus magasabb, HRV alacsonyabb a szokásosnál" + explanation sentence) | `VKDialRing(value: normal, max: checked, word:"normál", size 96, valueText "n/m")` | red chips (Circle + name) per off-range item (`s.off.map(\.item.name)`; hidden from VO because the combined label covers them); `ViewThatFits` row/column |
| Health unavailable (`vitals.unavailable`) | "Nem látom az Egészség adataidat" / "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve." | none | **"Kapcsold össze" button** → `onConnect` → `connecting = true` → `.connectCover(link, isPresented:)` (HealthKit authorization / `HealthLink`) |
| not loaded | "Betöltöm…" / "Az Egészség adataidat olvasom." | none | skeleton bones with shimmer (`VKSkeleton`) |
| ready, calibrating series present | "Még tanulom a szokásodat" / "Egy hét mérés után látom, mi a szokásos neked." | none | tone `.nodata` |
| ready, nothing | "Ma még nincs friss mérés" / "Ha az óra szinkronizált, itt látod, a szokásos sávodban vagy-e." | none | |
Eyebrow "EGÉSZSÉGFIGYELŐ". Accessibility: card `.ignore` + a single label "Egészségfigyelő. <headline>. <sentence> N a M értékből normál.". At accessibility sizes the dial moves below the words. `BodySummary` = `bodySummary(vitals:sleep:sparse:)` (`BoopKit/.../Vitals/Body.swift`); the same summary feeds Ma's Egészségfigyelő via `maHealthSummary`/`maHealthSub` (TestData.swift:100-107).

### D. Testadatok nudge `TDNudgeCard` (`TestadatokCards.swift:53`)
Shown when `showNudge` = `TDNudge.shouldShow(profile:hasGoal:seasonKnown:loaded:offline:done:)` (`TDShared.swift:67`): profile loaded, not offline, nudge not answered (`UserDefaults "testadatok.nudge.done.<userUUID>"` per account), and (no goal && season read answered live) or `profile.activityLevel == nil`. Content: `VKBoopDot`, "Pontosabb napi keret pár perc alatt", "Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél."; buttons "Beállítom" (→ `onNudgeStart` = sets the key + opens wizard) and a second "later" button (→ `onNudgeLater` = sets the key, card fades out; label text defined at `TestadatokCards.swift:~84+`, not read — see Unverified). DEBUG `-previewTestadatok nudge` forces it.

### E. Metric group carousels (`TestGroupCarousel`, one per `state.groups`; ids "comp","heart","other")
`VKSectionTitle(title)`; if any metric `measured` ⇒ `VKSceneCarousel(items: metrics, widthFraction: 0.82)` of `VKTrendCard(icon,title,value,unit,status,series,band,hue,accessibility)` with `.vkTint(hue, 0.30)` (peeking cards + dots); else a single `VKCard` with the group's empty text. **Cards are not tappable** (no detail page). Groups (`testGroups` TestData.swift:193):
1. "Testösszetétel" — Testzsír (`drop.fill`, "Testzsír · 90 nap", unit "%", 1 decimal) and Izomtömeg (`figure.strengthtraining.traditional`, "Izomtömeg · 90 nap", "kg") from `suly.snapshot.fatPct/leanKg` (Feelfit via HealthKit samples); empty text "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg."
2. "Szív és légzés" — Nyugalmi pulzus (`heart.fill`, "/perc"), HRV (`waveform.path.ecg`, "ms"), Légzésszám (`lungs.fill`, "/perc", 1 decimal), Véroxigén (`drop.degreesign.fill`, "%") — all "· 30 nap"; empty "Az órád éjszakai mérései itt jelennek meg."
3. "Erőnlét és hőmérséklet" — Csuklóhőmérséklet (`thermometer.medium`, "°C"; value = deviation from the personal baseline "+0,1", series/band shifted by baseline; "· 30 nap"), VO₂max (`figure.run`, "ml/kg/perc", integer, "· 90 nap"); empty "A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri."
Status line (`TestStatus`, text/colour/icon): `.normal` "Normál tartomány"; `.better` "A szokásosnál jobb"; `.worse("Magasabb/Alacsonyabb a szokásosnál")` red; `.learning(have, need)` "Még tanulom · h/n nap"; `.stale("N napja mérve")` (sparse metrics older than fresh window); `.none` "Nincs mérés"; vitals: missing ⇒ "Ma nincs mérés" (grey). A11y label per card: "<name>, <value> <unit>|nincs mai adat, <status>".

## 2.4 Navigation out of / into Test
OUT: Alvás room (push `.room(RoomEntry(.alvas))` on the Test stack, `AlvasRoom`), Súly room (push `.room(RoomEntry(.suly))`, `SulyRoom`), Testadatok page (push `.testadatok(.page)`), wizard (cover), SleepLogSheet / WeightSheet (shell sheets via `openPick`), Health connect cover (`connectCover`), calendar sheet. `RoomEntry` pushes show a `VKFloatingPlus` overlay and hide the tab bar.
INTO: tab bar; `openScreen("test")`, `"alvas"` (push room on current tab), `"suly"`, `"testadatok"` (`VilagosShell.swift:140-153`, chat card screens); Ma's Egészségfigyelő card → `onTab(.test)`; A heted → `onHeti` → `.testadatok(.het)` and Ma's Monday card `onHeti` → `push(.testadatok(.het))`; DEBUG `-vtab test`, `-previewTestadatok page|wizard|het|empty|nudge`, `-previewRoom alvas|suly`.
The `open(.room(e, over: .test))` path selects the Test tab first, then pushes (`VilagosShell.swift:172`).

## 2.5 What each destination's first screen contains (entry points only)
- **Alvás room** `Boop/Nap/AlvasRoom.swift` (mounted through `NapView(initialRoom: .alvas)` → `MaiView` drill; `NapView.swift:84`): needs `brief` (from `MorningStore`; preview forces brief). Head `VKPageHead("Alvás", line:"Tegnap éjjel")` + `VKDialRing` 190 pt of the sleep score (`maiCopy(brief,.alvas).score`), headline/sentence from `maiCopy`; segments **Ma · Hét · Előzmények**. "Ma": card "Az éjszaka" (+ `VKButton(DrillText.sleepDetail)` → `onLink(.sleep)` → DetailSheet), `VKStatRow` (alvás hh:mm · mély alvás p with trend vs week · nyugalmi pulzus bpm), hypnogram "Az éjszaka menete" (if `roomShowsHypnogram`), `VKIconGrid("Az alvás terület")` (Lefekvés reminder row with bell on/off + time, more items), `VKAskRow("Kérdezd meg Boopot az alvásodról")` → chat; plus a "tonight" path card (`stepCard`, bedtime-reminder pill "Emlékeztess" toggles `ctx.toggleReminder`, `BedtimeReminder`). Back = `closeRoom`; info button → `ScoreInfoSheet(kind:.alvas)`. DEBUG `-previewRoomTab <tab>`.
- **Súly room** `Boop/Suly/SulyRoom.swift` (needs `SulyStore`): hero `VKPageHead("Súly")`, pace `VKDialRing` 170 pt (`store.score`, "Ütem"), head text from `store.head` (or problem/loading), segments **Ma · Test · Napló** (`@SceneStorage "suly.tab"`), `SulyMa/SulyTest/SulyNaplo` (`SulyTabs.swift`), "+" round button → `openPick(.quick(.weight))`, **pull-to-refresh** `store.load(force:true)`, info sheets `sulyRuleInfo`/`sulyBodyInfo`, "Évad" link `openDestination(.room(RoomEntry(.evad, tab:"Terv")))` (hidden area ⇒ blocked), ask-Boop → chat. DEBUG `-sulyTab Ma|Test|Napló`, `-sulyState …`. Drawn faces `SulyFaces.swift` (decorative).
- **Testadatok** (`Boop/Testadatok/TestadatokPage.swift`): `TestadatokRoot(start: .page|.het|.wizard, onClose:)` → `TestadatokPage(store:suly:onClose:onHeti:onWizard:)` (hero, offline line "Nincs internet · <age>. Megnézni lehet, módosítani csak nettel.", goalCard, learnedCard, bodyCard, sleepCard, kajaCard, bottom button "Megnyitom a Rutint" (Rutin on) / "Végigmegyek a beállításon", `HetiTanulasPage` pushed via `navigationDestination(isPresented: $heti)`); edit sheets `TDEditSheet` (editors sex "Nem" (Férfi/Nő via `TDSexChoice`), birth, height, bodyFat, activity, anchor), `TDGoalSheet`, `DietSettingsSheet`, rhythm. Wizard = `fullScreenCover`: `RutinWizardCover(launch:hub:)` when `RutinFeature.enabled` (default **on**, `Boop/Rutin/RutinHub.swift:7-13`, `-rutinEnabled YES|NO`) **else** `TDWizard(store:suly:first:1,onClose:)` (8 steps: welcome, sex/height/birth, weight (+body fat), activity, goal, tempo, sleep anchor, save; steps 2-4 save at "Tovább", goal+tempo+anchor saved together at step 8; `TestadatokStore.saveProfile(TDProfileEdit)`, `applyGoal`). In the Test tab the wizard cover is hosted on the TestTab itself (:~66): same Rutin-or-TDWizard choice; on close `testadatok.load()` is re-run (Rutin path).
- **Quick sheets from Test**: `SleepLogSheet` (Lefekvés/Ébredés `DatePicker`s default 23:00/07:00, computed length via `sleepDurationHours`, `VKStepper "Milyen volt (1–10)"` (nil until touched; first + press sets 7), `VWhenRow "Melyik reggel ébredtél"`, "Rögzítem" → `ritmus.captureSleep(SleepLogPayload(date: morning, bedtime, wakeup, durationH, quality))`; errors "A két időpont egyforma." / "Nem tudtam eltenni a telefonra — próbáld újra."); `WeightSheet` (finger ruler `VKScale` 30…250 kg step 0.1 starting at `UserDefaults "quick.weightKg"` or 80, "Melyik nap" `VWhenRow`, "Rögzítem" → `ritmus.captureWeight(kg:at:)` which rounds to 0.1, writes ledger/outbox and bumps `weightTick`; Test listens to `weightTick` and force-reloads `SulyStore`; saves `quick.weightKg`; toast "Súly X kg rögzítve").

## 2.6 Conditional content matrix (Test)
| Condition | Effect |
|---|---|
| `vitals == nil` / `!vitals.loaded` | `TestLoad.loading`: hero "Betöltöm…" skeleton; sleep status nil; metric status nil |
| `vitals.unavailable` (no Health permission) | hero "Nem látom…" + "Kapcsold össze" button; summary suppressed even if scale data exists (explicit rule, TestData.swift:119) |
| past day picked | Alvás/Súly/vitals as-of that day; Testadatok scene + nudge stay live; sleep eyebrow text unchanged; offline-age note dropped |
| no season/Rutin | Súly goal line nil, no "toGoal" |
| profile/goal missing | Testadatok scene button = wizard; nudge card (per account, once) |
| `suly.problem != nil` & no trend | Súly note "A súlyodat most nem érem el." |
| no sleep night | "Nincs éjszaka" and no bars |
| group with nothing `measured` | one quiet empty line instead of carousel |
| Dynamic Type accessibility size | scene carousel and group carousels fold into vertical stacks; dial moves under text; chips stack |
| `RutinFeature.enabled` | wizard entry opens Rutin wizard instead of `TDWizard`; Testadatok page bottom button label changes |
| Profile sex (`TDProfile.sex` "M"/"F", `BoopKit/.../TestadatokWire.swift:13`) | **No visual dependence on the Test tab.** Sex is only edited in `TDEditSheet(.sex)` / `TDWizard` (default Férfi when unset: `male = p.sex != "F"`) and used server-side for TDEE/BMR. There are no sex-specific figures anywhere on Napló or Test. |
| Hidden areas | nothing on Test is behind `HiddenAreas`; Súly room's "Évad" link and any Évad/Forma/Kapacitás doors are hidden |

## 2.7 Loading / empty / error / offline / stale (Test)
- Vitals: HealthKit read (`VitalsStore.load()`), states `loaded`, `unavailable`, `nights`, `readings`, `vo2`; per-metric statuses as in §2.3E; sparse (fat/lean/VO₂) "N napja mérve" when older than fresh window (`SparseReading.fresh/ageDays`).
- Súly: `SulyStore` cache-first (`ServerCache`, `maxAge` 14 days), `offline` + `age` ⇒ `suly.ageText` appended as "<age> adat, nincs net"; `problem` ⇒ note.
- Testadatok: `store.loading` skeleton, `store.offline` + `ageText`, `store.problem`. The Testadatok page (not tab) shows `TDOfflineLine` and `problemCard`.
- No toast on Test itself; toasts come from shell sheets (`vkToast`).
- No dedicated error banner for Health read failure beyond the hero's "unavailable".

## 2.8 Edit / capture flows reachable from Test
1. Sleep manual log (SleepLogSheet) — §2.5.
2. Weight entry (WeightSheet) — §2.5. Weigh-ins appear as marks on the week strip (`suly.snapshot.logs`) and update the Súly tile after `weightTick`.
3. Body measurements (sex/height/birth/body fat/activity/goal/sleep anchor/diet) — only inside Testadatok page sheets or wizard (not directly from the tab): `TestadatokStore.saveProfile` (PUT biometrics profile, full replace via `TDProfile.merged`), `applyGoal`, `DietSettingsSheet` (food client `dietSettings()`/`fuelSettings()`), sleep goal editing via `rhythm` sheet. Body fat can be adopted from Health (`healthFat`, last 30 days, "adopting").
4. Health connect (`HealthLink`/`connectCover`).
5. No habit tick, no check-in on Test.

## 2.9 AI-related content on Test
- None generated on the page itself: the Egészségfigyelő sentence is rule-based (`bodySummaryText`), statuses are statistical ("a saját szokásos sávod" = personal baseline). No observations/proposals/"miért?" on Test. Related AI content reachable through it: Alvás room's `VKAskRow` → chat; Rutin wizard; Heti tanulás page (weekly learned base, "A heted").

## 2.10 Imagery on Test
Drawn 3D art: `kaja-ikon-sleep`, `kaja-ikon-weight`, `kaja-ikon-target` (scene art). SF Symbols for metric cards. Custom Canvas: `TestNightBars` (14-night bars), `TDSpark` (weekly base kcal), `VKTrendCard` series line + band, `VKDialRing`. **No muscle maps, no body figure / anatomy imagery, no male/female variant on Test or Napló.** Muscle imagery exists only in Edzés (out of scope: `Boop/Edzes/**`, `Boop/Rutin/RutinMotion.swift`). Profile sex lives in `TDProfile.sex` (`TestadatokStore.profile`; "M" / "F"; also `SulyPreview` returns `{"sex":"M","heightCm":180,"birthDate":"1990-05-01"}`).

---------------------------------------------------------------------------------------------------------------
# PART 3 — DEBUG preview machinery (exact forms)

Bundle id `io.mrkuhne.boop` (`ios/README.md:42`). Pattern: `xcrun simctl launch <sim-udid> io.mrkuhne.boop -preview shell [args…]` (each `-key value` becomes a UserDefaults argument-domain value; DEBUG builds only). `-preview shell` (`BoopApp.swift:58` → `Session.debugPreview("shell")`, `Me(name:"Dani", onboarded:true, timezone:"Europe/Budapest")`) signs in a local preview user and swaps every store for a preview one (`RootView.swift:182-246`): `PreviewTransport` answers the API, `RitmusEnvironment.preview(...)` (throw-away ledger+outbox in caches `boop-preview-ritmus`, wiped each launch), `SulyPreview.store`, `TestadatokStore` over `PreviewTransport`, `DayReviewStore(DayReviewClient(raw: PreviewTransport))`, `VitalsStore(PreviewVitalsReader())`, `HabitStore(client:nil)`, `aHeted` nil unless `-previewAHeted`. Needed even for the new view to show data without network.

Select the tab: `-vtab ma|naplo|edzes|test` (`VilagosShell.swift:200`; not in README). Persisted `@SceneStorage("vtab")` — a stale value can override; pass `-vtab` every time.

**Napló** (read in `NaploPage.swift`):
- `-naploDay yyyy-MM-dd` → opens that day (applied after env is available, before refresh; :67). Fixtures exist for yesterday… -9: `PreviewTransport.pastCheckInDays` (`PreviewTransport.swift:1438`): −1: 06:30 e7, 10:00 e6, 14:00 e5; −2: 06:30 e5, 14:00 e4; −3: 06:30 e6, 10:00 e7; −4: 06:30 e4, 10:00 e3, 14:00 e4; −5: 06:30 e8, 10:00 e8; −9: 10:00 e5 (answers only `energy`: slotTime, state "done", savedAt) and `pastCloses` (−1 rating 4 energy 4 goal "Ügyfélprezentáció 14:00" done + journal; −2 web close, no rating, partial, 2-line journal; −4 rating 2; −5 rating 5; …). Server journal/day-evaluation/day-marker endpoints for past days: `getDayEvaluation` and day markers have no fixture in `PreviewTransport` (not found by grep) ⇒ "Boop a napról" will likely NOT appear in preview and marks start empty (UNVERIFIED — see below). The day brief answers any date (`morningBrief(date:)`).
- `-naploScroll manual|auto` scroll to the section (900 ms delay; ids "manual","auto","heted"), `-naploCalendar YES` opens the calendar sheet.
- To get today's data: `-previewPhase napkozben|este` (seeds today's 06:30 + 10:00 check-ins, clock 13:40/21:10 — NB README says Ma clock; `RitmusEnvironment.preview` reads `previewPhase` ∈ {napkozben,este} to seed ledger), `-previewOpen checkin…` (clock 16:02, seeds same two check-ins: values energy 7/6, mood 8/7, stress 3/5, body 7/6, mental 8/6, notes), `-previewOpen este|esteDone` (clock 21:32, goal; esteDone = closed with journal line "Jól ment a prezentáció…" and 3 plan goals), `-previewOpen checkinDone` (auto-answers + saves; `CheckinView.swift:32`), `-previewOpen journal|water|supplements|sport|weight|sleep` (opens that quick sheet), `-previewOpen naploDay` (legacy day sheet for yesterday), `-previewOpen capture|account`, `-previewOffline YES` (writes/Boop lines stay on the phone; Testadatok reads cut; `env.online=false`), `-previewNotify checkin|este`.
- `-previewAHeted card|naplo|page|reward|empty|offline` creates the `AHetedStore` (otherwise the A heted row is absent); `naplo` also selects the Napló tab (`VilagosShell.swift:206`).
- Habits preview: `-szokasokPreview …`, `-szokasokEnabled YES|NO`, `-szokasScroll` (Ma only).
Example full command forms:
`xcrun simctl launch booted io.mrkuhne.boop -preview shell -vtab naplo -previewPhase napkozben`
`xcrun simctl launch booted io.mrkuhne.boop -preview shell -vtab naplo -naploDay <yyyy-MM-dd of yesterday> -previewAHeted card`

**Test** (read in `TestPage.swift`, `TestState.swift`, `VilagosShell.swift`, `PreviewVitalsReader.swift`, `RootView`):
- `-previewTest default|off|empty|nohealth` → bypasses all stores and shows the canned `TestState.preview(mode)` (`TestState.swift:78`; default = all in range with 82,4 kg / −0,4 kg/hét / 7 ó 12 p / 86 pont / 9/9 normál; `off` = RHR+HRV off-range, short night; `empty` = "Még tanulom…", `nohealth` = connect state). NOTE: `previewTest` replaces `state` only — the Testadatok scene tile still reads the real (preview) `TestadatokStore`; the week strip still reads `suly`.
- Real-data preview: `-previewVitals none|calibrating|off` (default: all in range) + `SulyPreview` (`-sulyState full|noseason|empty|offline|error`; weigh-ins 56 days, trend 84,1 kg, season 84,1 → 82 kg, −0,4 kg/hét plan) + `-previewTestadatok page|wizard|het|macard|nudge|empty` (set-up user 178 cm, 18 % fat, "Vegyes", learned base 2183 kcal; `empty` = no profile/goal/learned week, add `-evadState empty`; `empty`/`nudge` select the Test tab, add `-tdOpen page` to push the page; `-previewTestadatok nudge` shows the nudge).
- `-testDay yyyy-MM-dd` past day, `-testCalendar YES`, `-testScroll sleep|summary|comp|heart|other`.
- Destinations: `-previewTestadatok page|wizard|het` (`VilagosShell.swift:210`), `-previewRoom alvas|suly|etel|sport` + `-previewRoomSub`, `-previewRoomTab <seg>` (Alvás), `-sulyTab Ma|Test|Napló`, `-tdSheet goal|sex|birth|height|bodyFat|activity|anchor|diet`, `-tdScroll body|sleep|kaja`, `-tdStep 1…8`, `-rutinEnabled YES|NO`, `-rutinDraft half`.
Example: `xcrun simctl launch booted io.mrkuhne.boop -preview shell -vtab test -previewTest default` (canned) or `… -vtab test -previewVitals off -sulyState full -previewTestadatok macard` (store-driven).
Unit-test-style fixtures: `BoopTests/` (e.g. `TestWeekTests`, `MaHeadDateTests`) exist for the pure builders; `BoopKit/Tests/BoopCoreTests/DayFourTests.swift`, `NaploCatchUpsTests.swift`.

---------------------------------------------------------------------------------------------------------------
# PART Z — Staleness / delta flags and things to know

1. **Head-start doc §2/§4 verified accurate** against code for block order, conditions and labels. Small additions it omits: (a) Napló's inline journal save is today-only and stamps "now"; (b) the "Hozzáírás" sheet picks its own day; (c) Test's Súly tile has no chart/series even though the state carries `series`; (d) Test calendar has no entry dots (Napló's has); (e) Alvás scene eyebrow is static "tegnap éjjel" on a past day; (f) the Test "Egészségfigyelő" is suppressed (connect state) when Health is unavailable even if the scale has data.
2. `VilagosShell.swift:12-13` doc comment ("Napló, Edzés and Test are placeholders until S3–S5: they open today's Napok list, the Edzés room, and the Alvás and Súly rooms") is **stale** — both pages are real (S3 `.288.5`, Test `.288.7`/`.342`/`.349`).
3. `ios/README.md` launch-argument table documents `-previewHome …` (ring-era, "the home has no bottom bar") — the current entry is `-vtab`, undocumented there. `-naploDay/-naploScroll/-naploCalendar/-testDay/-testScroll/-testCalendar/-previewTest` are only in code comments (not in README).
4. `NaploCheckinSummary` (`Naplo/NaploCards.swift:10`) and the whole `NaploCatchUpBlock`/`NaploJournalLines`/`NaploEmptyDayRow`/`NaploGymCover`/`NapokTab`/`NaploDayDetail` family are legacy relative to the Napló page (used by `Boop/Nap/NapRoom.swift`/`MaiView.swift` old home and one DEBUG sheet). Functions only reachable through them and absent from the new page: **gym catch-up ("Edzés pótlása" → `WorkoutAsPlannedSheet`)**, **a day's meal photos**, **the energy curve with tappable dots for a past day**, **closed-day card summary (`ClosedDayCard`)**, server-merged journal lines (`env.journalLines(on:)`). The head-start doc does not list these as Napló functions, consistent with the new page; flag them as "lost vs old day sheet" so the redesign doesn't re-add or silently drop them unintentionally. Also: ShellView still presents `NaploDayDetail` only for `-previewOpen naploDay`.
5. `ios/Rpg/**` (+`RpgKit`, `RpgTests`, `Rpg.xcodeproj`) is an older parallel app target/tree with near-identical `Naplo/NapokTab.swift` — grep for `NaploDayDetail`/`NapokTab` will hit it; the live app is `ios/Boop` (README bundle id `io.mrkuhne.boop`). Edit only `ios/Boop` + `ios/BoopKit`.
6. Docs: `docs/features/boop-ios.md` .349 note and .346 note match the code (Test head, Napló head). I did not diff every section of the 2100-line doc.

## Unverified
- Whether `PreviewTransport` answers `getDayEvaluation` (Boop a napról), the day-markers read/write, `listJournal`/`journalLines`, and the Napló `ServerDay` read (`fetchNaplo`) with fixtures (grep found only `listCheckInsForDay`, `listDayCloses`); the preview ledger may therefore lack journal lines/marks for past days. I did not run the app in a simulator.
- The label of the second button on `TDNudgeCard` ("later") — not read (`TestadatokCards.swift:~84-92`).
- Exact content of `CheckinDone` info cards and `CheckinSummaryModel`, `EsteView` UI text, `SportLogSheet`, Kaja page — covered only at entry/flow level.
- `bodySummary(...)`/`bodySummaryText(...)` copy and thresholds (`BoopKit/.../Vitals/Body.swift`), `SleepReading`/`WeightReading`/`sparseReading` internals — only their outputs as used by the Test page.
- Exact `EdzesFulBuild.dateLine` format (assumed "december 10., csütörtök" from the `.346` doc note).
- Whether each tab's `NaploPage` is recreated (resetting `selected`) when switching tabs: `TabView` keeps tabs mounted (comment at `VilagosShell.swift:70`), so `selected` very likely persists across tab switches, but I did not test it.
- `AHetedStore` internals (`range`, `steps(hasHeti:)`, `done`) and `AHetedPage` content beyond the entry row.
- Szokások internals (S1–S3) — only that Napló/Test do not use them.
