import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** in Atlas · Zúzmara (mezo-r36n9.439): the same page as `NaploPage` — the same stores, builders, routes,
/// sheets, covers and day rules — laid out as the frost board. The slate focus tile holds the day's four check-ins as
/// four coins with the next action; „A napod átlaga" is one tile switched by a pill toggle; the manual marks, the
/// journal (under the page's one window tile) and the automatic numbers follow as tiles. The day is the shared `ZMDay`;
/// Napló never looks ahead, and its own `selected` day follows the shared one both ways.
struct ZMNaploPage: View {
    let onTab: (VKTab) -> Void
    /// „A heted" (mezo-r36n9.320): opens the weekly page.
    var onHeted: () -> Void = {}

    @Environment(ZMDay.self) private var zday
    @Environment(\.openAccount) private var openAccount
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduce

    @State private var etel = EtelStore()
    /// The day's Kaja score (mezo-r36n9.288.8) — the same number the Kaja page shows.
    @State private var kaja: KajaDay?
    /// Napló's own day (nil = today), kept in step with the shared `ZMDay`.
    @State private var selected: String?
    @State private var pastBrief: Brief?
    @State private var markNote: String?
    /// „Víz +200 ml" / the water's error, said under the water tile.
    @State private var waterNote: String?
    @State private var calendarOpen = false
    /// A missed moment of the shown day, caught up from the focus tile.
    @State private var catchUpCover: NaploFourCover?
    /// The done check-in whose answers are open under the focus tile (its slot, as `NaploFourScene` keeps it).
    @State private var openSlot: String?
    /// The answer the averages tile shows.
    @State private var average: String?
    /// Every average open under the Energia tile.
    @State private var averagesOpen = false
    /// The journal line open in full under the timeline row (its timeline id).
    @State private var openLine: String?

    private var shownDay: String { env.map(day) ?? zday.day(allowFuture: false) }
    private var isToday: Bool { env.map { day($0) == $0.today } ?? true }

    var body: some View {
        ScrollViewReader { proxy in
            ZMPage(refresh: { await refresh(force: true) }) {
                header
            } content: {
                VStack(spacing: ZM.gap) {
                    if let env, !ReviewSwitch.holdLoading {
                        content(env)
                    } else {
                        loadingTiles
                        hetedTile
                    }
                }
                .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: openSlot)
                .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: openLine)
                .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: averagesOpen)
            }
            #if DEBUG
            // Simulator review: `-naploScroll manual|auto` (as NaploPage).
            .task {
                guard let to = UserDefaults.standard.string(forKey: "naploScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
        .task(id: env.map(ObjectIdentifier.init)) {
            #if DEBUG
            if let day = UserDefaults.standard.string(forKey: "naploDay"), env != nil { zday.pick(day) }
            // `-naploSlot 06:30|10:00|14:00|20:00`: the answers of that done check-in open under the focus tile
            if let slot = UserDefaults.standard.string(forKey: "naploSlot"), env != nil { openSlot = slot }
            #endif
            follow()
            await refresh()
            #if DEBUG
            // after the first read: the preview server's day would otherwise replace the seeded check-ins
            if let env { await ZMNaploPage.seedForReviewKeep(env) }
            #endif
        }
        .task(id: "\(selected ?? "")|\(env != nil)|\(dayReviews != nil)") {
            // Not tied to the view's life: the page appears twice while the shell settles, and a read cancelled by the
            // first disappear leaves the store's re-ask pause set — the second visit would then skip the read and the
            // past day would never get Atlas's text (seen in the simulator). The same call, once.
            if let env, let d = selected, d != env.today, let dayReviews { Task { await dayReviews.load(d) } }
        }
        // the shared day: a pick on any page moves Napló too (never past today)
        .onChange(of: zday.selected, initial: true) { _, _ in follow() }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
        .onChange(of: env?.mealDraftsTick) { Task { await loadFood() } }
        .fullScreenCover(item: $catchUpCover) { c in
            if let env {
                if let moment = CheckInMoment.allCases.first(where: { $0.slotId == c.slot }) {
                    CheckinView(env: env, catchUp: .init(date: c.date, moment: moment)) { catchUpCover = nil }
                } else {
                    EsteView(env: env, brief: c.date == env.today ? morning?.brief : pastBrief, date: c.date == env.today ? nil : c.date) {
                        catchUpCover = nil
                    }
                }
            }
        }
        .sheet(isPresented: $calendarOpen) {
            if let env {
                VKCalendarSheet(selected: NaploCatchUpModel.noon(day(env), calendar: env.calendar) ?? BoopClock.now(), hue: .terheles,
                                marks: NaploPage.entryMarks(env), latest: BoopClock.now()) { picked in
                    calendarOpen = false
                    zday.pick(NaploPage.ymd(picked, calendar: env.calendar))
                }
                .vkSheetStyle()
            }
        }
        #if DEBUG
        // Simulator review: `-naploCalendar YES` opens the calendar.
        .task(id: env != nil) { if env != nil, UserDefaults.standard.bool(forKey: "naploCalendar") { calendarOpen = true } }
        #endif
    }

    // MARK: - day

    /// The chosen day; today until the owner picks another.
    private func day(_ env: RitmusEnvironment) -> String { selected ?? env.today }

    /// Napló's day follows the shared one (clamped to today).
    private func follow() {
        guard env != nil else { return }
        pick(zday.day(allowFuture: false))
    }

    private func pick(_ day: String) {
        guard let env else { return }
        let next: String? = day == env.today ? nil : day
        guard next != selected else { return }
        selected = next
        pastBrief = nil
        markNote = nil
        waterNote = nil
        openLine = nil
        kaja = nil   // never the previous day's score under the new date (final review I-2)
        Task { await loadFood(); await loadPastBrief() }
    }

    private func refresh(force: Bool = false) async {
        async let food: Void = loadFood()
        async let naplo: Void = env?.refreshNaplo(force: force) ?? ()
        async let marks: Void = env?.refreshDayMarks() ?? ()
        async let past: Void = loadPastBrief()
        _ = await (food, naplo, marks, past)
    }

    private func loadFood() async {
        guard let food, let env else { return }
        let d = day(env)
        let when = d == env.today ? BoopClock.now() : (NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now())
        async let k = try? food.kajaDay(on: when, week: false)
        await etel.loadDay(food: food, now: when)
        let result = await k
        if day(env) == d { kaja = result }   // a late answer for a day no longer picked is dropped
    }

    private func loadPastBrief() async {
        guard let env, let morning, let d = selected, d != env.today else { return }
        let b = try? await morning.brief(for: d)
        if selected == d { pastBrief = b }
    }

    // MARK: - header

    private var header: some View {
        ZMHeader(page: "Napló", dateLine: ZMDay.dateLine(shownDay), isToday: isToday,
                 offline: env.map { !$0.online } ?? false,
                 week: zday.week(allowFuture: false, mark: weekMark, words: weekWords),
                 onToday: { zday.pick(nil) }, onPick: { zday.pick($0) },
                 onWeek: { zday.shift(weeks: $0, allowFuture: false) }) {
            ZMMaDatePill(ymd: shownDay) { calendarOpen = true }
                .disabled(env == nil)
            ZMCoinButton(.settings, label: "Beállítások", hint: "Fiók és beállítások", action: openAccount)
        }
    }

    private func moments(_ env: RitmusEnvironment, day d: String) -> [DayFour.Moment] {
        let ledger = env.ledger.ledger(for: d)
        return DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                             now: BoopClock.now(), calendar: env.calendar)
    }

    private func doneCount(_ ms: [DayFour.Moment]) -> Int {
        ms.filter { if case .done = $0.state { true } else { false } }.count
    }

    /// Napló's mark on the week: a tick on a day that holds a check-in, the close or a journal line (the old strip's
    /// rule); today a ring of the four check-ins done.
    private func weekMark(_ d: String) -> ZMDayMark {
        guard let env else { return .none }
        if d == env.today { return .ring(Double(doneCount(moments(env, day: d))) / 4) }
        return NaploWeek.hasEntry(env.ledger.ledger(for: d)) ? .tick : .none
    }

    private func weekWords(_ d: String) -> String {
        guard let env else { return "" }
        let entry = NaploWeek.hasEntry(env.ledger.ledger(for: d)) ? "Van bejegyzés." : "Nincs bejegyzés."
        if d == env.today { return "\(doneCount(moments(env, day: d))) a 4 bejelentkezésből kész. " + entry }
        return entry
    }

    // MARK: - the board

    private var loadingTiles: some View {
        VStack(spacing: ZM.gap) {
            ZMSkeletonTile(height: 250, style: .slate)
            ZMSkeletonTile(height: 170)
            ZMPair { ZMSkeletonTile(height: 130) } b: { ZMSkeletonTile(height: 130) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a naplódat")
    }

    @ViewBuilder private var hetedTile: some View {
        if let aHeted { ZMNaploHeted(store: aHeted, onOpen: onHeted).id("heted") }
    }

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let today = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = today ? morning?.brief : pastBrief
        let ms = moments(env, day: d)
        let averages = NaploDayAverages.build(day: ledger.checkIns,
                                              previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns })

        if let problem = foodProblem(env) {
            ZMErrorTile(problem, offline: etel.dayProblem == .offline) { Task { await loadFood() } }
        }
        // „Atlas a napról" (`mezo-r36n9.327`): a past day starts with Atlas's text about it, when there is one.
        if !today, let review = dayReviews?.review(for: d) {
            ZMNaploReview(review: review).zmReveal(0)
        }
        ZMNaploHero(moments: ms, calendar: env.calendar, isToday: today, selected: $openSlot,
                    onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
                    onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
                    onNew: today ? { openPick(.cover(.checkin)) } : nil,
                    weather: Dictionary(ledger.checkIns.sorted { $0.capturedAt < $1.capturedAt }
                        .map { ($0.slot, ZMDayWeather.kind(ZMDayWeather.weather(from: $0.values))) }, uniquingKeysWith: { _, last in last }))
            .zmReveal(1)
        if let slot = openSlot, let c = ledger.checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
            ZMNaploCheckInDetail(heading: "\(CheckinDone.slotName(c.slot)) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                 pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                 snapshot: CheckinDone.figures(c), onClose: { openSlot = nil })
                .transition(reduce ? .opacity : .opacity.combined(with: .move(edge: .top)))
        }
        // the water level and the open book (the reference's pair)
        ZMPair {
            water(env)
        } b: {
            ZMNaploBookTile(lines: ledger.journal.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count,
                            isToday: today) { openPick(.quick(.journal)) }
        }
        .zmReveal(2)
        if let waterNote {
            Text(waterNote).font(.footnote).foregroundStyle(ZM.ink3)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityAddTraits(.updatesFrequently)
        }
        ZMNaploEnergy(items: averages, isToday: today, open: averagesOpen) { averagesOpen.toggle() }
            .zmSilentTitle("A napod átlaga")
            .zmReveal(3)
        if averagesOpen, !averages.isEmpty {
            ZMNaploAverages(items: averages, chosen: $average, today: today)
                .transition(reduce ? .opacity : .opacity.combined(with: .move(edge: .top)))
        }
        // the day as a row of small time cards: check-ins, journal lines, the close
        let timeline = ZMNaploTimeline.items(ledger) { env.showsPending($0, date: d) }
        if !timeline.isEmpty {
            ZMNaploTimelineRow(items: timeline, calendar: env.calendar, openSlot: $openSlot, openLine: $openLine)
                .zmSilentTitle(today ? "Mai idővonal" : "Idővonal")
                .zmReveal(4)
            if let id = openLine, let item = timeline.first(where: { $0.id == id }), case .line(let text) = item.kind {
                ZMNaploLineDetail(time: naploTime(item.at, calendar: env.calendar), text: text, pending: item.pending) { openLine = nil }
                    .transition(reduce ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        hetedTile.zmReveal(5)

        manual(env, day: d, today: today).zmSilentTitle(today ? "Kézi rögzítés" : "Kézi rögzítés ezen a napon")
            .id("manual").zmReveal(6)

        auto(env, day: d, brief: brief?.date == d ? brief : nil).zmSilentTitle("Automatikus").id("auto").zmReveal(7)
    }

    /// The food side (víz, kaja-pontszám) could not be read: said once, with a retry.
    private func foodProblem(_ env: RitmusEnvironment) -> String? {
        guard let p = etel.dayProblem else { return nil }
        if etel.day != nil { return p == .offline ? "A víz nem frissült — nincs net." : "A víz nem frissült." }
        return p == .offline ? "Nincs net — a vizet és a kaja-pontszámot betöltöm, amint visszajön."
                             : "A vizet és a kaja-pontszámot most nem érem el."
    }

    // MARK: - manual marks

    @ViewBuilder private func manual(_ env: RitmusEnvironment, day d: String, today: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let canWrite = NaploPage.markWritable(d, today: env.today)
        VStack(spacing: ZM.gap) {
            ZMPair {
                ZMNaploMark(kind: .caffeine, count: counts[.caffeine], canWrite: canWrite) { delta in
                    Task { await mark(env, .caffeine, delta: delta, day: d) }
                }
            } b: {
                ZMNaploMark(kind: .alcohol, count: counts[.alcohol], canWrite: canWrite) { delta in
                    Task { await mark(env, .alcohol, delta: delta, day: d) }
                }
            }
            if today {
                ZMPair {
                    ZMNaploDoor(glyph: .pill, title: "Kiegészítők", hint: "Megnyitja a mai adagokat", stacked: true) {
                        openPick(.quick(.supplements))
                    }
                } b: {
                    sportDoor(stacked: true)
                }
            } else {
                sportDoor(stacked: false)
            }
            if let markNote {
                Text(markNote).font(.footnote).foregroundStyle(ZM.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    /// The water level: the day's water against the target; „+" adds two decilitres (as „+2 dl").
    private func water(_ env: RitmusEnvironment) -> some View {
        let w = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        return ZMNaploWaterLevel(ml: w?.ml, target: w?.target, unavailable: etel.dayProblem != nil,
                                 onAdd: w == nil ? nil : { Task { waterNote = await etel.addWater(200) } })
    }

    private func sportDoor(stacked: Bool) -> some View {
        ZMNaploDoor(glyph: .run, title: "Sport", hint: "Megnyitja a sport rögzítését", stacked: stacked) {
            openPick(.quick(.sport))
        }
    }

    private func mark(_ env: RitmusEnvironment, _ kind: DayMarkKind, delta: Int, day: String) async {
        do {
            try await env.stepDayMark(kind, by: delta, day: day)
            markNote = nil
        } catch {
            markNote = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    // MARK: - automatic numbers

    @ViewBuilder private func auto(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        let kajaText: String? = n.kaja == nil
            ? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : nil))
            : nil
        VStack(spacing: ZM.gap) {
            ZMPair {
                ZMNaploSteps(steps: n.steps, goal: n.stepsGoal, loading: loading)
            } b: {
                ZMNaploWorkout(minutes: n.edzes, planned: brief?.day.session != nil) { onTab(.edzes) }
            }
            ZMPair {
                ZMNaploFigure(glyph: .heart, title: "Kardió", value: "\(n.kardio ?? 0)", unit: "perc",
                              dim: n.kardio == nil, a11y: "Kardió: \(n.kardio ?? 0) perc")
            } b: {
                ZMNaploStress(stress: n.stress)
            }
            ZMNaploKaja(score: n.kaja, state: kajaText)
        }
    }

    private func numbers(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> NaploNumbers {
        let history = NaploDays.days(from: NaploDays.range(endingOn: d).from, to: d)
            .filter { $0 != d }
            .compactMap { NaploNumbers.latestStress(env.ledger.ledger(for: $0).checkIns) }
        return NaploNumbers(kaja: kaja?.score,
                            stressToday: NaploNumbers.latestStress(env.ledger.ledger(for: d).checkIns),
                            stressHistory: history,
                            gymMinutes: NaploNumbers.gymMinutes(brief?.day.session),
                            sportMinutes: NaploNumbers.sportMinutes(brief?.day.sport ?? []),
                            steps: brief?.day.steps, stepsGoal: brief?.day.stepsGoal ?? 8000)
    }
}
