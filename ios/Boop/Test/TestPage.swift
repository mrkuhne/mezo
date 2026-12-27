import SwiftUI
import BoopCore
import BoopDesign

/// The Test tab (spec §5.7, `mezo-r36n9.288.7`): reads Health (VitalsStore), the Súly snapshot and the brief, and
/// hands the page one built state. Reads when the tab appears and when the app comes back, never at launch.
struct TestTab: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    /// Opens the Testadatok és célok page (a shell layer, `mezo-r36n9.288.29`).
    var onTestadatok: () -> Void = {}

    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(\.openPick) private var openPick
    /// Porcelán: the one day the whole app looks at (nil = today).
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.scenePhase) private var scenePhase
    @State private var connecting = false
    /// A past day picked from the calendar (`.288.15`), and its brief once it is here; nil = today.
    @State private var pastDay: String?
    @State private var pastBrief: Brief?
    @State private var calendarOpen = false
    /// The guided setup from the card or the nudge (a page-level cover).
    @State private var wizard = false
    @Environment(RutinHub.self) private var rutin: RutinHub?
    /// The once-only nudge was answered on this phone for this account.
    @State private var nudgeDone = true

    #if DEBUG
    @MainActor private static var testOpened = false
    #endif

    private var showNudge: Bool {
        guard let t = testadatok else { return false }
        return TDNudge.shouldShow(profile: t.profile, hasGoal: t.hasGoal, seasonKnown: t.seasonKnown, loaded: !t.loading && t.profile != nil,
                                  offline: t.offline, done: nudgeDone)
    }

    private func answerNudge() {
        if let id = link?.userId { UserDefaults.standard.set(true, forKey: TDNudge.key(id)) }
        withAnimation(.smooth) { nudgeDone = true }
    }

    var body: some View {
        let selected = pastDay ?? today
        face(selected)
            .task(id: chrome?.day) { followChrome() }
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
            .sheet(isPresented: $calendarOpen) {
                // the strip's weigh-in dots moved here with the day picking
                PCCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .lavender, marks: weighIns, latest: Date()) { picked in
                    calendarOpen = false
                    pick(picked)
                }
                .pcSheetStyle()
            }
            #if DEBUG
            // Simulator review: `-testDay yyyy-MM-dd` opens a past day, `-testCalendar YES` the calendar.
            .task {
                let d = UserDefaults.standard
                if let day = d.string(forKey: "testDay") { pick(testNoon(day)) }
                if d.bool(forKey: "testCalendar") { calendarOpen = true }
                // `-testOpen sleep|weight|testadatok|sleepLog|weightLog|connect|wizard`: the page's own doors, the same
                // closures its cards and buttons call (the review scripts cannot tap the simulator).
                // once per launch: the task runs again whenever the page reappears after a pop or a cover
                if let door = d.string(forKey: "testOpen"), !Self.testOpened {
                    Self.testOpened = true
                    try? await Task.sleep(for: .seconds(1.5))
                    guard !Task.isCancelled else { return }
                    switch door {
                    case "sleep": onSleep()
                    case "weight": onWeight()
                    case "testadatok": onTestadatok()
                    case "sleepLog": openPick(.quick(.sleep))
                    case "weightLog": openPick(.quick(.weight))
                    case "connect": connecting = true
                    case "wizard": wizard = true
                    default: break
                    }
                }
            }
            #endif
    }

    /// The page's face: Porcelán's, or the shipping one (`-porcelan NO`).
    @ViewBuilder private func face(_ selected: String) -> some View {
        PTestPage(state: state, isToday: pastDay == nil,
                  day: pastDay.flatMap(testNoon),
                  onCalendar: { calendarOpen = true },
                  onToday: { pick(nil) },
                  onSleep: onSleep, onSleepLog: { openPick(.quick(.sleep)) },
                  onWeight: onWeight, onWeightLog: { openPick(.quick(.weight)) }, onConnect: { connecting = true },
                  testadatok: testadatok, showNudge: showNudge,
                  onTestadatok: onTestadatok, onWizard: { wizard = true },
                  onNudgeStart: { answerNudge(); wizard = true }, onNudgeLater: answerNudge)
    }

    /// The shared day moved (another page, or this one): follow it.
    private func followChrome() {
        guard let chrome else { return }
        apply(chrome.day)
    }

    private var today: String { vitals?.today.isEmpty == false ? vitals!.today : testDay(Date()) }

    /// The days with a weigh-in — the strip's mark on the Test tab (`.349`).
    private var weighIns: Set<String> { Set((suly?.snapshot?.logs ?? []).map { String($0.date.prefix(10)) }) }

    /// A picked day: today (or later) goes back to the live page; a past day is judged from what is already read.
    private func pick(_ date: Date?) {
        chrome?.pick(date)
        apply(date)
    }

    private func apply(_ date: Date?) {
        let day = date.map { testDay($0) }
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

    private var state: TestState {
        #if DEBUG
        if let mode = UserDefaults.standard.string(forKey: "previewTest") { return .preview(mode) }
        #endif
        let day = pastDay ?? today
        let brief = pastDay == nil ? morning?.brief : pastBrief
        let inputs = bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: day, past: pastDay != nil)
        let load = testLoad(vitals)
        return testState(inputs, load: load, brief: brief, today: day,
                         sulyProblem: suly?.problem != nil, sulyAge: pastDay == nil ? suly?.ageText : nil)
    }
}

