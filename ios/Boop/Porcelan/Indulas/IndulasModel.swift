import Foundation
import Observation
import BoopCore
import BoopDesign

// MARK: - Az új indulás (Átépítés 30, `mezo-r36n9.421.18`, spec docs/superpowers/specs/2026-12-19-atlas-indulas-design.md)
//
// The first run in the new look is one guided flow of short pages in four chapters. This file is its head: the pages
// and their order, the answers, and the one door to the outside world (`IndulasDriver`). The pages never talk to the
// session, the stores, Health or the system dialogs directly: the live driver does that for a real person, the sample
// driver plays the same flow on invented data (the replay from Settings, the simulator stills, the tests).

/// The pages after sign-in, in order. Pages 1–2 (welcome, registration, sign-in) live in `PIndulasAuth.swift`.
enum IndulasPage: String, CaseIterable, Sendable, Codable {
    case nem, szuletes, magassag, suly, miert
    case cel, tempo, eletmod, alvas, terv, osszerak
    case egeszseg, behuzas, latom, naptar, emlek
    case atlas, beszel, rutin

    static let chapterNames = ["Rólad", "A célod", "Az adataid", "Atlas"]

    var chapter: Int {
        switch self {
        case .nem, .szuletes, .magassag, .suly, .miert: 0
        case .cel, .tempo, .eletmod, .alvas, .terv, .osszerak: 1
        case .egeszseg, .behuzas, .latom, .naptar, .emlek: 2
        case .atlas, .beszel, .rutin: 3
        }
    }

    /// The pages this person walks: no tempo for Tartás, no import and no insights without Health, no insights when
    /// the import found nothing.
    static func path(maintain: Bool, healthSkipped: Bool, importEmpty: Bool) -> [IndulasPage] {
        allCases.filter { p in
            switch p {
            case .tempo: !maintain
            case .behuzas: !healthSkipped
            case .latom: !healthSkipped && !importEmpty
            default: true
            }
        }
    }

    /// Where `page` stands on `path`: its chapter and how far inside it.
    static func mark(of page: IndulasPage, on path: [IndulasPage]) -> PCStepMark {
        let mine = path.filter { $0.chapter == page.chapter }
        let i = mine.firstIndex(of: page) ?? 0
        return PCStepMark(chapter: page.chapter, of: chapterNames.count, fraction: Double(i + 1) / Double(max(mine.count, 1)),
                          name: chapterNames[page.chapter])
    }
}

/// The base plan as the plan page shows it (the server's proposal, read-only).
struct IndulasPlan: Equatable, Sendable {
    var trainDayKcal: Int
    var restDayKcal: Int?
    var sleepNeedMin: Int?
    var bedtime: String?
    var wake: String?
}

/// One tempo as the tempo page offers it.
struct IndulasTempoOffer: Equatable, Identifiable, Sendable {
    let tempo: TDTempo
    let kgPerWeek: Double?
    let kcal: Int?
    /// „y. MMM d." of the target day, when the server gave one.
    let arrives: String?
    /// False = too fast for this person: shown, not choosable.
    let ok: Bool
    var id: TDTempo { tempo }
}

/// The 60-day import as its page draws it.
struct IndulasImport: Equatable, Sendable {
    enum State: Equatable, Sendable { case running, done, empty, failed }
    var state: State = .running
    var fraction: Double = 0
    var nights = 0, days = 0, workouts = 0
}

/// One thing the person's own data already shows: a sentence and the chart that proves it. Never a cause, never advice.
struct IndulasInsight: Identifiable, Equatable, Sendable {
    enum Chart: Equatable, Sendable {
        case columns([PCColumns.Column], marked: Int?, badge: String?)
        case line([Double?], from: String, to: String)
        /// The usual bedtime and the span around it, on the evening's clock.
        case band(fromMinute: Int, toMinute: Int, usual: Int)
        /// Plain averages: two big numbers, nothing to compare.
        case numbers([Number])
    }
    struct Number: Equatable, Sendable { let value: String; let label: String }
    let id: Int
    let sentence: String
    let chart: Chart
    /// What it was counted from („58 éjszaka alapján").
    let basis: String
}

/// What went wrong, in words the page can show.
struct IndulasProblem: Error, Equatable { let text: String }

/// The flow's one door to the world.
@MainActor protocol IndulasDriver: AnyObject {
    func saveProfile(sex: String, birth: Date, heightCm: Int) async throws(IndulasProblem)
    func logWeight(_ kg: Double) async throws(IndulasProblem)
    func saveLifestyle(_ activity: TDActivity) async throws(IndulasProblem)
    func offers(trajectory: TDTrajectory, targetKg: Double) async -> [IndulasTempoOffer]
    /// nil = no proposal can be computed yet (no weigh-in).
    func plan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem) -> IndulasPlan?
    func applyPlan(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, wake: Bool, anchor: Date) async throws(IndulasProblem)
    /// The Health sheet. False = Health is not available here.
    func askHealth() async -> Bool
    func runImport(_ report: @escaping @MainActor (IndulasImport) -> Void) async
    func insights() async -> [IndulasInsight]
    func askCalendar() async
    func askNotifications() async
    /// Marks the first run done (the server flag for a real person; nothing in the replay).
    func finish() async throws(IndulasProblem)
}

/// The flow's state: where the person is, what they answered, and every step forward.
/// What the server already has of the person when the run starts without a device memory.
struct IndulasKnown: Equatable {
    var sex: String?
    var heightCm: Double?
    var birth: Date?
    var weightKg: Double?
}

@MainActor @Observable final class IndulasModel {
    let name: String
    let driver: any IndulasDriver
    private let onDone: @MainActor () -> Void

    var page: IndulasPage
    /// Which way the last move went (the page slides in from that side).
    private(set) var forward = true
    private(set) var busy = false
    var problem: String?

    // Rólad
    var sex: String?
    var birth = Calendar.current.date(from: DateComponents(year: 1990, month: 6, day: 15)) ?? .now
    var heightCm = 172.0
    var weightKg = 75.0
    private(set) var weightLogged = false
    private(set) var weightSkipped = false

    // A célod
    var trajectory: TDTrajectory = .cut
    var targetKg = 70.0
    var tempo: TDTempo = .kozepes
    var activity: TDActivity = .mixed
    var wake = true
    var anchor = Calendar.current.date(from: DateComponents(hour: 6, minute: 30)) ?? .now
    private(set) var offers: [IndulasTempoOffer] = []
    private(set) var plan: IndulasPlan?
    private(set) var planLoading = false
    /// The plan page sent the person back to change one answer: forward returns to the plan.
    private(set) var editing = false

    // Az adataid
    private(set) var healthSkipped = false
    private(set) var imp = IndulasImport()
    private(set) var insights: [IndulasInsight] = []

    /// The device memory (a real person's run); nil in the replay, the stills and most tests.
    private let memory: IndulasMemory?
    /// The goal was written in this run (the resume rule checks it against the server).
    private(set) var planApplied = false

    /// `weighed` = the server already has a weigh-in. With a `memory` that holds an unfinished run, its answers come back.
    /// The goal questions were asked in this run (or in the remembered one): only then does the Rutin get them.
    private(set) var goalAnswered = false
    /// Page 18's wizard has been opened: from then on the main button ends the run.
    var rutinOpened = false
    enum RutinAction: Equatable { case build, finish }
    func rutinAction(canBuild: Bool) -> RutinAction { canBuild && !rutinOpened ? .build : .finish }

    /// `weighed` = the server already has a weigh-in; `known` = what the server already has of the person (a reinstall
    /// or another phone). With a `memory` that holds an unfinished run, its answers come back over both.
    init(name: String, driver: any IndulasDriver, start: IndulasPage = .nem, memory: IndulasMemory? = nil, weighed: Bool = false,
         known: IndulasKnown? = nil, onDone: @escaping @MainActor () -> Void) {
        self.name = name; self.driver = driver; self.memory = memory; self.onDone = onDone
        // the findings are counted from a fresh import: reopening on them goes back to the import
        self.page = start == .latom ? .behuzas : start
        weightLogged = weighed
        if let known {
            sex = known.sex ?? sex; heightCm = known.heightCm ?? heightCm; birth = known.birth ?? birth
            if let kg = known.weightKg { weightKg = kg; targetKg = (kg * 0.95 * 2).rounded() / 2 }
        }
        if let s = memory?.saved { restore(s) }
    }

    /// Reopened on a page that loads (the app was closed there): load it as if the person had just arrived.
    func opened() async {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "indulasPage") != nil { await seedForStill(); return }
        #endif
        switch page {
        case .tempo: await loadOffers()
        case .terv: await loadPlan()
        case .behuzas: await startImport()
        default: break
        }
    }

    private func restore(_ s: IndulasSaved) {
        sex = s.sex; birth = s.birth; heightCm = s.heightCm; weightKg = s.weightKg
        weightSkipped = s.weightSkipped && !weightLogged
        trajectory = TDTrajectory(rawValue: s.trajectory) ?? trajectory
        targetKg = s.targetKg
        tempo = TDTempo.allCases.indices.contains(s.tempo) ? TDTempo.allCases[s.tempo] : tempo
        activity = TDActivity(rawValue: s.activity) ?? activity
        wake = s.wake
        anchor = Calendar.current.date(from: DateComponents(hour: s.anchorMinute / 60, minute: s.anchorMinute % 60)) ?? anchor
        healthSkipped = s.healthSkipped; planApplied = s.planApplied
        let order = IndulasPage.allCases
        goalAnswered = s.planApplied || (order.firstIndex(of: s.page) ?? 0) > (order.firstIndex(of: .cel) ?? 0)
    }

    private var anchorMinute: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: anchor)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
    private var tempoIndex: Int { TDTempo.allCases.firstIndex(of: tempo) ?? 1 }

    /// Written after every move, so a closed app reopens on this page with these answers.
    private func remember() {
        guard let memory else { return }
        memory.saved = IndulasSaved(page: page, sex: sex, birth: birth, heightCm: heightCm, weightKg: weightKg,
                                    weightLogged: weightLogged, weightSkipped: weightSkipped, trajectory: trajectory.rawValue,
                                    targetKg: targetKg, tempo: tempoIndex, activity: activity.rawValue, wake: wake,
                                    anchorMinute: anchorMinute, healthSkipped: healthSkipped, planApplied: planApplied)
    }

    var path: [IndulasPage] {
        IndulasPage.path(maintain: trajectory == .maintain, healthSkipped: healthSkipped, importEmpty: imp.state == .empty)
    }
    var mark: PCStepMark { IndulasPage.mark(of: page, on: path) }
    var canGoBack: Bool { page != .nem && !busy }
    var hasWeight: Bool { weightLogged }
    /// As they typed it at registration („A neved"): no guessing which part is the given name.
    var firstName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Moving

    func back() {
        guard canGoBack else { return }
        problem = nil
        if editing { editing = false; go(.terv, forward: false); return }
        guard let i = path.firstIndex(of: page), i > 0 else { return }
        go(path[i - 1], forward: false)
    }

    private func advance() {
        problem = nil
        if page == .cel { goalAnswered = true }
        if editing, page != .terv {
            if page == .cel, trajectory != .maintain { go(.tempo, forward: true); return }
            editing = false
            go(.terv, forward: true); return
        }
        guard let i = path.firstIndex(of: page), i + 1 < path.count else { return }
        go(path[i + 1], forward: true)
    }

    /// What the page that just opened is fetching (the tempo offers, the plan). Tests wait on it.
    private(set) var loading: Task<Void, Never>?

    private func go(_ p: IndulasPage, forward f: Bool) {
        loading?.cancel()      // a fetch for the page left behind must not land on this one
        forward = f
        page = p
        remember()
        switch p {
        case .tempo: loading = Task { await loadOffers() }
        case .terv: loading = Task { await loadPlan() }
        default: break
        }
    }

    /// The plan page's rows: change one answer and come back.
    func edit(_ p: IndulasPage) { editing = true; go(p, forward: false) }

    private func run(_ work: () async throws(IndulasProblem) -> Void) async {
        busy = true; problem = nil
        defer { busy = false }
        do { try await work(); advance() } catch { problem = error.text }
    }

    // MARK: The steps

    /// Plain forward, for pages that write nothing.
    func next() { advance() }

    func pick(sex s: String) { sex = s }

    /// Leaving the height page forward: the profile is written (again, if they came back and changed it).
    func saveProfile() async {
        guard let sex else { return }
        await run { () async throws(IndulasProblem) in
            try await driver.saveProfile(sex: sex, birth: birth, heightCm: Int(heightCm.rounded()))
            if !weightLogged, targetKg == 70 { targetKg = (weightKg * 0.95).rounded() }
        }
    }

    func logWeight() async {
        if weightLogged { advance(); return }
        await run { () async throws(IndulasProblem) in
            try await driver.logWeight(weightKg)
            weightLogged = true; weightSkipped = false
            targetKg = (weightKg * (trajectory == .bulk ? 1.04 : 0.95) * 2).rounded() / 2
        }
    }

    func skipWeight() { weightSkipped = true; advance() }

    func pick(trajectory t: TDTrajectory) {
        guard t != trajectory else { return }
        trajectory = t
        let base = weightLogged ? weightKg : targetKg
        if t == .cut, targetKg >= base { targetKg = (base * 0.95 * 2).rounded() / 2 }
        if t == .bulk, targetKg <= base { targetKg = (base * 1.04 * 2).rounded() / 2 }
    }

    func saveLifestyle() async {
        await run { () async throws(IndulasProblem) in try await driver.saveLifestyle(activity) }
    }

    private func loadOffers() async {
        offers = []
        let got = await driver.offers(trajectory: trajectory, targetKg: targetKg)
        guard !Task.isCancelled else { return }
        offers = got
        if let mine = got.first(where: { $0.tempo == tempo }), !mine.ok, let ok = got.first(where: \.ok) { tempo = ok.tempo }
    }

    private func loadPlan() async {
        planLoading = true; problem = nil
        defer { planLoading = false }
        do {
            let got = try await driver.plan(trajectory: trajectory, targetKg: targetKg, tempo: tempo, wake: wake, anchor: anchor)
            guard !Task.isCancelled else { return }
            plan = got
        } catch {
            guard !Task.isCancelled else { return }
            plan = nil; problem = error.text
        }
    }

    func retryPlan() { Task { await loadPlan() } }

    /// „Így jó": the goal, the tempo and the sleep anchor are saved together. Without a weigh-in they wait on the device.
    func acceptPlan() async {
        guard hasWeight else {
            // No weigh-in, no proposal yet: the goal waits on the device and is applied after the first one.
            memory?.waitingPlan = IndulasWaitingPlan(trajectory: trajectory.rawValue, targetKg: targetKg, tempo: tempoIndex,
                                                     wake: wake, anchorMinute: anchorMinute)
            advance(); return
        }
        await run { () async throws(IndulasProblem) in
            try await driver.applyPlan(trajectory: trajectory, targetKg: targetKg, tempo: tempo, wake: wake, anchor: anchor)
            planApplied = true
            memory?.waitingPlan = nil
        }
    }

    func connectHealth() async {
        busy = true
        let ok = await driver.askHealth()
        busy = false
        healthSkipped = !ok
        advance()
        if ok { await startImport() }
    }

    func skipHealth() { healthSkipped = true; advance() }

    func startImport() async {
        imp = IndulasImport()
        await driver.runImport { [weak self] now in self?.imp = now }
        if imp.state == .done { insights = await driver.insights() }
    }

    /// „Most kihagyom" on a failed import: without Health the import and the findings leave the path, so the next
    /// page is the calendar (advancing on the new path would not find the import page any more).
    func skipImport() { problem = nil; healthSkipped = true; go(.naptar, forward: true) }

    func connectCalendar() async {
        busy = true
        await driver.askCalendar()
        busy = false
        advance()
    }

    func meetAtlas() async {
        busy = true
        await driver.askNotifications()
        busy = false
        advance()
    }

    #if DEBUG
    /// Stills (`-indulasPage <page>`): the page opens as if the ones before it had been answered.
    func seedForStill() async {
        let d = UserDefaults.standard
        guard d.string(forKey: "indulasPage") != nil else { return }
        sex = d.string(forKey: "pcSex") ?? "F"
        let order = IndulasPage.allCases
        let at = order.firstIndex(of: page) ?? 0
        if at > (order.firstIndex(of: .suly) ?? 0) || d.bool(forKey: "indulasWeighed"), !d.bool(forKey: "indulasNoWeight") {
            try? await driver.logWeight(weightKg); weightLogged = true
        }
        if let t = d.string(forKey: "indulasGoal").flatMap(TDTrajectory.init(rawValue:)) { trajectory = t }
        switch page {
        case .tempo: await loadOffers()
        case .terv: await loadPlan()
        case .behuzas, .latom: await startImport()
        default: break
        }
    }
    #endif

    /// The end of the flow, with or without the Rutin.
    /// The end: the server mark, then the shell. A failed mark keeps the person here with the problem line, so the
    /// shell never opens half-way; `onDone` runs once.
    func finish() async {
        guard !finished else { return }
        busy = true; problem = nil
        defer { busy = false }
        do {
            try await driver.finish()
            finished = true
            memory?.finishedAt = .now
            memory?.skippedWeight = weightSkipped && !weightLogged
            memory?.clearFlow()
            onDone()
        } catch { problem = error.text }
    }
    private var finished = false
}
