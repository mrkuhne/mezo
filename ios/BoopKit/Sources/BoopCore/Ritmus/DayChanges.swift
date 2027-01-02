import Foundation

/// What a change can touch. A page names the day it shows and, when it must, the kinds it does not show.
public enum DayKind: String, CaseIterable, Sendable {
    case meal, water, supplement, weight, sleep, checkIn, movement
    /// A piece of a workout being written (a set, a skip, a note): the workout itself is `movement` once it is finished.
    case sets
    case plan, journal, habit, dayClose, goal, capacity, money, health
    /// A text Atlas wrote.
    case texts

    /// The kinds a day's version at the server says nothing about: the ledger is not part of the life log.
    static let notVersioned: Set<DayKind> = [.money]
    static let anything = Set(allCases).subtracting(notVersioned)

    /// What the server's name of a kind is here (`GET /api/lifelog/versions`). A name this app does not know, and a
    /// setting that is behind everything (the profile), can be anything: better one reload too many than a stale page.
    static func named(_ name: String) -> Set<DayKind> {
        switch name {
        case "MEAL", "INTAKE_MARK": [.meal]
        case "WATER": [.water]
        case "SUPPLEMENT", "MEDICATION", "standing.PROTOCOL", "standing.MEDICATION": [.supplement]
        case "WEIGHT": [.weight]
        case "SLEEP", "DAYTIME_SLEEP", "standing.SLEEP_GOAL": [.sleep]
        case "CHECK_IN", "NEEDS": [.checkIn]
        case "SPORT", "RUN", "WATCH_WORKOUT": [.movement]
        case "GYM": [.movement, .sets]
        case "DAILY_METRIC": [.health]
        case "CALENDAR_EVENT", "EXPERIMENT_DAY": [.plan]
        case "SPORT_EVENT", "PLANNED_SESSION", "standing.MESOCYCLE", "standing.RUNNING_BLOCK", "standing.TRAINING_TIMES": [.plan, .movement]
        case "SKIP", "RECOVERY": [.plan, .movement, .meal]
        case "JOURNAL", "GRATITUDE", "DECISION", "MENTION", "DAY_MARKER": [.journal]
        case "INTENTION", "DAY_CLOSE", "RITUAL": [.dayClose]
        case "HABIT": [.habit]
        case "DAY_ADJUSTMENT": [.capacity, .plan]
        case "TEXT": [.texts]
        case "standing.TARGETS", "standing.GOAL": [.goal, .meal, .weight]
        case "standing.SEASON": [.plan, .meal]
        case "standing.LIFE_GOALS", "standing.CREED": [.goal]
        default: anything
        }
    }
}

/// The one place that says „this day changed” (`mezo-r36n9.585`): every route of a write reports here, every page reads
/// its day's stamp here, and no page is wired to a kind of log by hand.
///
/// - The phone's own queue tells what it delivered (`changed`), with the kinds.
/// - Whatever was written any other way (an edit, a delete, a chat card, a Health sync) only says that something was
///   written (`wroteElsewhere`); the server answers what moved on which day. The same question is asked when the app
///   comes to the front (`look`), so a text rewritten in the night shows up too.
/// - What is still only on the phone is told at once and apart (`waits`): it changed nothing on the server.
///
/// Reports are gathered for a moment (`settle`), so ten sets are one reload.
@MainActor @Observable
public final class DayChanges {
    /// What of each day has which version at the server, for a range of days.
    public typealias Versions = @Sendable (_ from: String, _ to: String) async throws -> [String: [String: String]]

    /// How far the phone asks: what its pages show, within the 62 days the server answers.
    static let daysBack = 44, daysAhead = 17

    /// How many times the pages were told something.
    public private(set) var rounds = 0
    /// How many changes were reported so far, and up to which one the pages were told. A page that read its day after
    /// a report holds it already: `told` past the number it read at is news to it (`DayWatch`).
    @ObservationIgnored public private(set) var reports = 0
    @ObservationIgnored public private(set) var told = 0

    private var stamps: [String: [DayKind: Int]] = [:]
    /// Moves with every day at once, when nobody can say which one.
    private var everyDay: [DayKind: Int] = [:]
    private var anyDay: [DayKind: Int] = [:]
    private var onPhone: [DayKind: Int] = [:]

    @ObservationIgnored private let settle: Duration
    @ObservationIgnored private let today: () -> String
    @ObservationIgnored private let ask: Versions?
    @ObservationIgnored private var known: Answer?
    /// The very first answer, when something was written while it was on its way.
    @ObservationIgnored private var overtaken: Answer?
    @ObservationIgnored private var delivered: [String: Set<DayKind>] = [:]
    /// Writes seen since the last round, and how many of them were deliveries of the queue (each is a write too).
    @ObservationIgnored private var writes = 0
    @ObservationIgnored private var deliveries = 0
    @ObservationIgnored private var seenWrites = 0
    @ObservationIgnored private var starting = false
    @ObservationIgnored private var next = 0
    @ObservationIgnored private var round: Task<Void, Never>?
    @ObservationIgnored private var last: Task<Void, Never>?

    /// What the server said, and the days it was asked about.
    private struct Answer { let from: String, to: String, days: [String: [String: String]] }

    public init(settle: Duration = .milliseconds(500), today: @escaping () -> String, ask: Versions?) {
        self.settle = settle; self.today = today; self.ask = ask
    }

    // MARK: Reporting

    /// Reads where the server stands now. Nothing reloads from it: it is what later answers are compared with.
    public func start() async {
        guard known == nil, !starting else { return }
        let seen = seenWrites
        starting = true
        defer { starting = false }
        guard let answer = await versions() else { return }
        // something was written meanwhile: this answer may already hold it, so the round that follows must not trust it
        guard known == nil else { return }
        if seenWrites == seen { known = answer } else { overtaken = answer }
    }

    /// The server took a log of this day.
    public func changed(_ day: String, _ kinds: Set<DayKind>) { changed([day: kinds]) }

    /// The server took one write that touched these days: a log, or the cards of one answer together.
    public func changed(_ days: [String: Set<DayKind>]) {
        let days = days.filter { !$0.value.isEmpty }
        guard !days.isEmpty else { return }
        delivered.merge(days) { $0.union($1) }
        deliveries += 1; reports += 1
        begin()
    }

    /// Something may have been written without the queue: the server is asked which days moved.
    public func wroteElsewhere() {
        writes += 1; seenWrites += 1; reports += 1
        begin()
    }

    /// The app came back to the front, or the net did: the server may know more by now. While the very first answer
    /// is on its way this asks nothing, opening the app is no reload.
    public func look() {
        guard !starting else { return }
        reports += 1
        begin()
    }

    /// Something of these kinds was put away on the phone, or left there unsent.
    public func waits(_ kinds: Set<DayKind>) { for kind in kinds { onPhone[kind, default: 0] += 1 } }

    /// Waits until everything reported so far was told to the pages.
    public func settled() async {
        while let running = round ?? last {
            await running.value
            if round == nil { return }
        }
    }

    // MARK: Reading

    /// Moves when the day changed in anything but the ignored kinds.
    public func stamp(_ day: String, ignoring: Set<DayKind> = []) -> Int {
        DayKind.allCases.reduce(0) { sum, kind in
            ignoring.contains(kind) ? sum : sum + (stamps[day]?[kind] ?? 0) + (everyDay[kind] ?? 0)
        }
    }

    /// Moves when one of these kinds changed on the day.
    public func stamp(_ day: String, only kinds: Set<DayKind>) -> Int {
        stamp(day, ignoring: Set(DayKind.allCases).subtracting(kinds))
    }

    /// Moves when one of these kinds changed on any day: for what gathers many days (a week, a list, the weight curve).
    public func stamp(anyDay kinds: Set<DayKind>) -> Int { kinds.reduce(0) { $0 + (anyDay[$1] ?? 0) } }

    /// Moves when something of these kinds started or stopped waiting on the phone.
    public func waiting(_ kinds: Set<DayKind>) -> Int { kinds.reduce(0) { $0 + (onPhone[$1] ?? 0) } }

    // MARK: A round

    /// Every new report starts the wait again; a round that already tells its news is not stopped.
    private func begin() {
        round?.cancel()
        next += 1
        let mine = next, settle = settle, before = last
        round = Task { [weak self] in
            try? await Task.sleep(for: settle)
            guard !Task.isCancelled, let self, self.next == mine else { return }
            self.round = nil
            let telling = Task { await before?.value; await self.tell() }
            self.last = telling
            await telling.value
        }
    }

    private func tell() async {
        let news = delivered, upTo = reports
        // more writes than deliveries: something else was written too, maybe on a day the queue delivered to
        let alone = writes <= deliveries
        delivered = [:]; writes = 0; deliveries = 0
        for (day, kinds) in news { bump(day, kinds) }
        if !news.isEmpty { told = upTo; rounds += 1 }
        guard let answer = await versions() else { return }
        // a log of the queue said itself what it touched: only an answer overtaken by something else is no starting point
        let before = known ?? (alone ? overtaken : nil)
        known = answer; overtaken = nil
        guard let before else {
            // nobody knows what moved since the app started without an answer
            for kind in DayKind.anything { everyDay[kind, default: 0] += 1; anyDay[kind, default: 0] += 1 }
            told = upTo; rounds += 1
            return
        }
        // at midnight the asked days move on by one: a day only one of the answers covers did not change
        let from = max(before.from, answer.from), to = min(before.to, answer.to)
        var moved: [String: Set<DayKind>] = [:]
        for day in Set(before.days.keys).union(answer.days.keys) where day >= from && day <= to {
            let was = before.days[day] ?? [:], now = answer.days[day] ?? [:]
            var kinds: Set<DayKind> = []
            for name in Set(was.keys).union(now.keys) where was[name] != now[name] { kinds.formUnion(DayKind.named(name)) }
            // what the queue delivered was told above; what the server added to it (a text, a derived log) was not
            if alone, let told = news[day] { kinds.subtract(told) }
            if !kinds.isEmpty { moved[day] = kinds }
        }
        guard !moved.isEmpty else { return }
        for (day, kinds) in moved { bump(day, kinds) }
        // a text is written in the server's own time, after the log it is about: nobody can have read it yet
        if moved.values.contains(where: { $0.contains(.texts) }) { reports += 1; told = reports } else { told = upTo }
        rounds += 1
    }

    private func bump(_ day: String, _ kinds: Set<DayKind>) {
        for kind in kinds {
            stamps[day, default: [:]][kind, default: 0] += 1
            anyDay[kind, default: 0] += 1
        }
    }

    private func versions() async -> Answer? {
        guard let ask, let from = Self.shift(today(), -Self.daysBack), let to = Self.shift(today(), Self.daysAhead),
              let days = try? await ask(from, to) else { return nil }
        return Answer(from: from, to: to, days: days)
    }

    private static func shift(_ day: String, _ days: Int) -> String? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard parts.count == 3, let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let moved = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        let c = calendar.dateComponents([.year, .month, .day], from: moved)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Whether a page must read its day again: its stamp moved since it last looked. A page that was hidden meanwhile finds
/// out when it is shown again; turning to another day is no news, the page loads that by itself.
public struct DayWatch: Equatable {
    private var day: String?
    private var stamp = 0

    public init() {}

    public mutating func isNew(day: String, stamp: Int) -> Bool {
        defer { self.day = day; self.stamp = stamp }
        return self.day == day && self.stamp != stamp
    }
}
