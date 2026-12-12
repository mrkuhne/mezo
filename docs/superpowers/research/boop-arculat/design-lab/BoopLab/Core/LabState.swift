import SwiftUI

// The interactive state every concept shares. A concept only decides how things look and where they sit; what a tap
// does lives here, so all five prototypes behave the same and keep the shipped app's interactions.
// Nothing is stored and nothing leaves the simulator.

enum LabSheet: Identifiable, Equatable {
    case capture, boop, calendar(LabTab), account, score(String), yesterday, experts, checkin(Int), otherDay
    /// A page of the shipped app that is outside the four compared screens (title shown as is).
    case outside(String)

    var id: String {
        switch self {
        case .capture: "capture"
        case .boop: "boop"
        case .calendar(let t): "calendar-\(t.rawValue)"
        case .account: "account"
        case .score(let s): "score-\(s)"
        case .yesterday: "yesterday"
        case .experts: "experts"
        case .checkin(let i): "checkin-\(i)"
        case .otherDay: "otherDay"
        case .outside(let t): "outside-\(t)"
        }
    }
}

/// Briefing → the Ignition clip → the player → the Completion clip → done.
enum WorkoutPhase: Equatable { case idle, briefing, ignition, running, completion, done }

final class LabState: ObservableObject {
    @Published var concept: Concept = .b
    @Published var tab: LabTab = .ma
    @Published var dark = false
    @Published var dataState: LabDataState = .normal
    @Published var showGallery = true
    @Published var sheet: LabSheet?
    @Published var workout: WorkoutPhase = .idle
    @Published var setsDone = 0
    /// The player was closed while the workout runs ("Folytatom" reopens it).
    @Published var playerHidden = false
    /// Selected day of the week strip per tab (0 = Monday … 6 = Sunday).
    @Published var day: [LabTab: Int] = [:]
    @Published var waterMl = Fx.waterStart
    @Published var caffeine = 0
    @Published var alcohol = 0
    @Published var habitsDone: Set<String>
    @Published var journal: [String] = []
    @Published var journalDraft = ""
    /// Check-in slot → the four answers (Energia, Hangulat, Feszültség, Test), 1…10.
    @Published var answers: [Int: [Int]] = [:]
    @Published var learnDismissed = false
    @Published var toast: String?

    /// Lab chrome (the small handle that leads back to the gallery). Off for clean screenshots.
    var chrome = true
    var launchScrollY: CGFloat = 0
    var launchBoop: BoopState?

    init() {
        var done = Set<String>()
        for chain in Fx.chains { for habit in chain.habits where habit.done { done.insert(habit.title) } }
        habitsDone = done
        readLaunchArguments()
    }

    /// A second state for the side-by-side comparison: same place, another concept.
    convenience init(copying other: LabState, concept: Concept) {
        self.init()
        self.concept = concept
        tab = other.tab
        dark = other.dark
        dataState = other.dataState
        showGallery = false
        chrome = false
    }

    // MARK: Days

    func selectedDay(_ tab: LabTab) -> Int { day[tab] ?? Fx.todayIndex }
    func isToday(_ tab: LabTab) -> Bool { selectedDay(tab) == Fx.todayIndex }
    func select(day index: Int, on tab: LabTab) {
        guard index <= Fx.todayIndex || tab == .edzes else { return }
        withAnimation(.snappy(duration: 0.25)) { day[tab] = index }
    }
    static let dayNames = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]
    func dateLine(_ tab: LabTab) -> String {
        let i = selectedDay(tab)
        return "december \(Fx.weekNumbers[i])., \(Self.dayNames[i])"
    }

    // MARK: Ma

    func open(_ sheet: LabSheet) { self.sheet = sheet }
    func isHabitDone(_ title: String) -> Bool { habitsDone.contains(title) }
    func toggleHabit(_ title: String) {
        withAnimation(.snappy(duration: 0.25)) {
            if habitsDone.contains(title) { habitsDone.remove(title) } else { habitsDone.insert(title) }
        }
    }
    func doneCount(_ chain: Fx.Chain) -> Int { chain.habits.filter { habitsDone.contains($0.title) }.count }
    func nextHabit(_ chain: Fx.Chain) -> String? { chain.habits.first { !habitsDone.contains($0.title) }?.title }

    // MARK: Napló

    var waterText: String { "\(waterMl) ml / \(Fx.waterTarget)" }
    var waterFraction: Double { min(1, Double(waterMl) / 2500) }
    func addWater() { withAnimation(.snappy(duration: 0.25)) { waterMl = min(waterMl + 200, 4000) } }
    func step(_ keyPath: ReferenceWritableKeyPath<LabState, Int>, by delta: Int) {
        self[keyPath: keyPath] = max(0, min(12, self[keyPath: keyPath] + delta))
    }
    func countText(_ n: Int, _ unit: String) -> String { n == 0 ? "– \(unit)" : "\(n) \(unit)" }
    func saveJournal() {
        let text = journalDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        withAnimation(.snappy(duration: 0.25)) { journal.append(text) }
        journalDraft = ""
    }
    func slotState(_ slot: Fx.Slot) -> Fx.SlotState { answers[slot.id] != nil ? .done : slot.state }
    func slotSub(_ slot: Fx.Slot) -> String { answers[slot.id] != nil ? "kész" : slot.sub }
    var checkinsDone: Int { answers.count }
    func saveCheckin(_ slot: Int, _ values: [Int]) {
        withAnimation(.snappy(duration: 0.25)) { answers[slot] = values }
        sheet = nil
    }
    /// Day average of one question (index 0…3) over the check-ins filled today; nil = nothing yet.
    func average(_ question: Int) -> Double? {
        let values = answers.values.map { Double($0[question]) }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
    func averageText(_ question: Int) -> String {
        guard let a = average(question) else { return "–" }
        return String(format: "%.1f", a).replacingOccurrences(of: ".", with: ",")
    }

    // MARK: Edzés

    var workoutProgress: Double { Double(setsDone) / Double(Fx.totalSets) }
    var workoutButton: String {
        switch workout {
        case .done: Fx.seeResult
        case .running: Fx.resume
        default: Fx.start
        }
    }
    func startWorkout() {
        switch workout {
        case .idle: workout = .briefing
        case .done: sheet = .outside(Fx.seeResult)
        default: playerHidden = false
        }
    }
    var workoutOnScreen: Bool { workout != .idle && workout != .done && !playerHidden }
    func tickSet() {
        guard setsDone < Fx.totalSets else { return }
        withAnimation(.snappy(duration: 0.2)) { setsDone += 1 }
    }

    // MARK: Lab

    func say(_ text: String) {
        withAnimation(.easeOut(duration: 0.2)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            withAnimation(.easeIn(duration: 0.25)) { if self?.toast == text { self?.toast = nil } }
        }
    }

    /// `-concept A…E -tab ma|naplo|edzes|test -appearance light|dark -state normal|loading|empty|offline|error
    ///  -scrollY <points> -gallery YES|NO -chrome YES|NO -sheet capture|boop|calendar|account|score|yesterday|experts|checkin
    ///  -workout briefing|running|done -day <0…6> -boop <state>`
    private func readLaunchArguments() {
        let d = UserDefaults.standard
        if let c = d.string(forKey: "concept"), let concept = Concept(rawValue: c.uppercased()) {
            self.concept = concept
            showGallery = false
        }
        if let t = d.string(forKey: "tab"), let tab = LabTab(rawValue: t) { self.tab = tab }
        if let a = d.string(forKey: "appearance") { dark = a == "dark" }
        if let s = d.string(forKey: "state"), let state = LabDataState(rawValue: s) { dataState = state }
        if d.object(forKey: "gallery") != nil { showGallery = d.bool(forKey: "gallery") }
        if d.object(forKey: "chrome") != nil { chrome = d.bool(forKey: "chrome") }
        launchScrollY = CGFloat(d.double(forKey: "scrollY"))
        if d.object(forKey: "day") != nil { day[tab] = max(0, min(6, d.integer(forKey: "day"))) }
        if let b = d.string(forKey: "boop") { launchBoop = BoopState(rawValue: b) }
        switch d.string(forKey: "sheet") {
        case "capture": sheet = .capture
        case "boop": sheet = .boop
        case "calendar": sheet = .calendar(tab)
        case "account": sheet = .account
        case "score": sheet = .score("terheles")
        case "yesterday": sheet = .yesterday
        case "experts": sheet = .experts
        case "checkin": sheet = .checkin(1)
        default: break
        }
        switch d.string(forKey: "workout") {
        case "briefing": workout = .briefing
        case "running": workout = .running; setsDone = 6
        case "completion": workout = .completion; setsDone = Fx.totalSets
        case "done": workout = .done; setsDone = Fx.totalSets
        default: break
        }
    }
}
