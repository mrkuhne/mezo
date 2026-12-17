import SwiftUI
import BoopCore
import BoopDesign

/// **Test** in Atlas · Zúzmara (mezo-r36n9.439): the same page as `TestTab` — same stores (Health vitals and nights,
/// the Súly snapshot, the brief, Testadatok), the same pure builders (`bodyInputs` → `testState`, `testBodyScene`),
/// the same routes, sheets, covers and states — laid out as the frost board: last night in the slate focus tile,
/// Súly and Testadatok as a pair, the Egészségfigyelő in the page's window, the nudge, then every other body value
/// as milk tiles with their hairline lines. The day comes from the shared `ZMDay`; Test never looks ahead.
struct ZMTestPage: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    var onTestadatok: () -> Void = {}

    @Environment(ZMDay.self) private var zday
    @Environment(\.openAccount) private var openAccount
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var connecting = false
    /// Test's own past day (mirrors `ZMDay`, clamped to today), and its brief once it is here; nil = today.
    @State private var pastDay: String?
    @State private var pastBrief: Brief?
    @State private var calendarOpen = false
    /// The guided setup from the Testadatok tile or the nudge (a page-level cover).
    @State private var wizard = false
    /// The once-only nudge was answered on this phone for this account.
    @State private var nudgeDone = true
    /// The Egészségfigyelő page (pushed from the watch tile).
    @State private var vitalsOpen = false
    /// The value whose point opened it; nil = the page's own first pick.
    @State private var vitalsPick: String?

    private var hold: Bool { ReviewSwitch.holdLoading }
    private var today: String { vitals?.today.isEmpty == false ? vitals!.today : testDay(Date()) }
    private var shownDay: String { pastDay ?? today }

    var body: some View {
        let s = state
        let load = loadState
        let sulyFailed = !hold && suly?.problem != nil && s.weight.kg == nil
        ZMPage(refresh: { await reload() }) {
            header
        } content: {
            VStack(spacing: ZM.gap) {
                if sulyFailed, let problem = suly?.problem {
                    ZMErrorTile("A súlyodat most nem érem el.", offline: problem == .offline) {
                        Task { await suly?.load(force: true) }
                    }
                }
                if !ZMLook.classic {
                    ZMTestFigureHero(hero: s.hero, metrics: s.groups.flatMap(\.metrics),
                                     onOpen: { vitalsPick = $0; vitalsOpen = true }, onConnect: { connecting = true })
                        .zmReveal(0)
                }
                ZMTestSleepTile(sleep: s.sleep, loading: load == .loading,
                                onOpen: onSleep, onLog: { openPick(.quick(.sleep)) })
                    .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: ZM.radius)
                    .zmReveal(0)
                ZMPair {
                    ZMTestWeightTile(weight: s.weight, loading: sulyLoading, failed: sulyFailed,
                                     onOpen: onWeight, onLog: { openPick(.quick(.weight)) })
                        .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: ZM.radius)
                } b: {
                    ZMTestBodyTile(store: testadatok, hold: hold, onOpen: onTestadatok, onWizard: { wizard = true })
                        .vkZoomSource(ShellPage.testadatok(.page), radius: ZM.radius)
                }
                .zmReveal(1)
                if ZMLook.classic {
                    ZMTestWatchTile(hero: s.hero, onOpen: { vitalsOpen = true }, onConnect: { connecting = true }).zmReveal(2)
                }
                if showNudge {
                    ZMTestNudge(onStart: { answerNudge(); wizard = true }, onLater: answerNudge)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
                }
                ForEach(Array(s.groups.enumerated()), id: \.element.id) { i, g in
                    ZMTestGroup(group: g, loading: load == .loading).zmReveal(i + 3)
                }
            }
        }
        .animation(reduceMotion ? nil : ZMMotion.component, value: showNudge)
        .task(id: vitals != nil) { await vitals?.load() }
        .task(id: testadatok != nil) {
            if let id = link?.userId { nudgeDone = UserDefaults.standard.bool(forKey: TDNudge.key(id)) }
            #if DEBUG
            if UserDefaults.standard.string(forKey: "previewTestadatok") == "nudge" { nudgeDone = false }
            #endif
            await testadatok?.load()
        }
        .fullScreenCover(isPresented: $wizard) {
            if RutinFeature.enabled, let rutin {
                RutinWizardCover(launch: rutin.startLaunch(), hub: rutin) { Task { await testadatok?.load() } }
            } else if let testadatok {
                TDWizard(store: testadatok, suly: suly, first: 1, onClose: { wizard = false })
            }
        }
        .task(id: suly != nil) { await suly?.load() }
        .onChange(of: ritmus?.weightTick) { Task { await suly?.load(force: true) } }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await vitals?.load() } } }
        .connectCover(link, isPresented: $connecting)
        .navigationDestination(isPresented: $vitalsOpen) {
            ZMTestVitalsPage(state: state, first: vitalsPick, onConnect: { connecting = true })
        }
        .sheet(isPresented: $calendarOpen) {
            VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .regeneracio, latest: Date()) { picked in
                calendarOpen = false
                zday.pick(date: picked)
            }
            .vkSheetStyle()
        }
        // the shared day: any page's pick moves Test too (never past today); Test's own picks go through `zday`
        .onChange(of: zday.selected, initial: true) { _, _ in pick(zday.day(allowFuture: false)) }
        #if DEBUG
        // Simulator review: `-testDay yyyy-MM-dd` opens a past day, `-testCalendar YES` the calendar.
        .task {
            let d = UserDefaults.standard
            if let day = d.string(forKey: "testDay") { zday.pick(day) }
            if d.bool(forKey: "testCalendar") { calendarOpen = true }
        }
        #endif
    }

    // MARK: - header

    private var header: some View {
        ZMHeader(page: "Test", dateLine: ZMDay.dateLine(shownDay), isToday: pastDay == nil,
                 offline: !hold && (suly?.offline == true || testadatok?.offline == true),
                 week: zday.week(allowFuture: false, mark: weekMark, words: weekWords),
                 onToday: { zday.pick(nil) }, onPick: { zday.pick($0) },
                 onWeek: { zday.shift(weeks: $0, allowFuture: false) }) {
            ZMMaDatePill(ymd: shownDay) { calendarOpen = true }
            ZMCoinButton(.settings, label: "Beállítások", hint: "Fiók és beállítások", action: openAccount)
        }
    }

    /// The days with a weigh-in — Test's mark on the shared week (canon §5: the weigh-in tick).
    private var weighIns: Set<String> { Set((suly?.snapshot?.logs ?? []).map { String($0.date.prefix(10)) }) }
    private func weekMark(_ d: String) -> ZMDayMark { weighIns.contains(d) ? .tick : .none }
    private func weekWords(_ d: String) -> String { weighIns.contains(d) ? "Volt mérlegelés." : "Nem volt mérlegelés." }

    // MARK: - state (the same builders as TestTab)

    private var loadState: TestLoad { hold ? .loading : testLoad(vitals) }

    /// The Súly read has not answered yet (nothing cached, no error).
    private var sulyLoading: Bool {
        hold || (suly != nil && suly?.snapshot == nil && suly?.problem == nil)
    }

    private var state: TestState {
        #if DEBUG
        if let mode = UserDefaults.standard.string(forKey: "previewTest") { return .preview(mode) }
        #endif
        let day = shownDay
        let brief = hold ? nil : (pastDay == nil ? morning?.brief : pastBrief)
        let inputs = bodyInputs(vitals: hold ? nil : vitals, suly: hold ? nil : suly?.snapshot, brief: brief, today: day,
                                past: pastDay != nil)
        return testState(inputs, load: loadState, brief: brief, today: day,
                         sulyProblem: suly?.problem != nil, sulyAge: pastDay == nil ? suly?.ageText : nil)
    }

    private var showNudge: Bool {
        guard let t = testadatok, !hold else { return false }
        return TDNudge.shouldShow(profile: t.profile, hasGoal: t.hasGoal, seasonKnown: t.seasonKnown, loaded: !t.loading && t.profile != nil,
                                  offline: t.offline, done: nudgeDone)
    }

    private func answerNudge() {
        if let id = link?.userId { UserDefaults.standard.set(true, forKey: TDNudge.key(id)) }
        withAnimation(ZMMotion.resolve(ZMMotion.component, reduce: reduceMotion)) { nudgeDone = true }
    }

    /// A picked day (from `ZMDay`): today or later goes back to the live page; a past day is judged from what is
    /// already read, plus that day's brief.
    private func pick(_ day: String?) {
        let next = (day == nil || day! >= testDay(Date())) ? nil : day
        guard next != pastDay else { return }
        pastDay = next
        pastBrief = nil
        guard let next, let morning else { return }
        Task {
            let b = try? await morning.brief(for: next)
            if pastDay == next { pastBrief = b }
        }
    }

    /// Pull-to-refresh: the same reads the page does on appear, forced.
    private func reload() async {
        await vitals?.load(force: true)
        await suly?.load(force: true)
        await testadatok?.load()
    }
}
