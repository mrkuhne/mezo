import Foundation

/// What a change can touch. A page names the day it shows and, when it must, the kinds it does not show.
public enum DayKind: String, CaseIterable, Sendable {
    case meal, water, supplement, weight, sleep, checkIn, movement
    /// A piece of a workout being written (a set, a skip, a note): the workout itself is `movement` once it is finished.
    case sets
    case plan, journal, habit, dayClose, goal, capacity, money, health
    /// A text Atlas wrote (`GET /api/lifelog/versions` counts them in).
    case texts
}

/// The one place that says „this day changed” (`mezo-r36n9.585`): every route of a write reports here, every page reads
/// its day's stamp here, and no page is wired to a kind of log by hand.
///
/// - The phone's own queue tells what it delivered (`changed`), with the kinds.
/// - Whatever was written any other way (an edit, a delete, a chat card, a Health sync) only says that something was
///   written (`wroteElsewhere`); the server answers which days moved. The same question is asked when the app comes to
///   the front, so a text rewritten in the night shows up too.
/// - What is still only on the phone is told at once and apart (`waits`): it changed nothing on the server.
///
/// Reports are gathered for a moment (`settle`), so ten sets are one reload.
@MainActor @Observable
public final class DayChanges {
    /// The server's version of each day it knows, for a range of days.
    public typealias Versions = @Sendable (_ from: String, _ to: String) async throws -> [String: String]

    /// The kinds a day's version at the server says nothing about: the ledger is not part of the life log.
    static let notVersioned: Set<DayKind> = [.money]
    /// How far the phone asks: what its pages show, within the 62 days the server answers.
    static let daysBack = 44, daysAhead = 17

    /// How many times the pages were told something.
    public private(set) var rounds = 0

    private var stamps: [String: [DayKind: Int]] = [:]
    /// Moves with every day at once, when nobody can say which one.
    private var everyDay: [DayKind: Int] = [:]
    private var anyDay: [DayKind: Int] = [:]
    private var onPhone: [DayKind: Int] = [:]

    @ObservationIgnored private let settle: Duration
    @ObservationIgnored private let today: () -> String
    @ObservationIgnored private let ask: Versions?
    @ObservationIgnored private var known: Answer?
    @ObservationIgnored private var delivered: [String: Set<DayKind>] = [:]
    /// Writes seen since the last round, and how many of them were deliveries of the queue (each is a write too).
    @ObservationIgnored private var writes = 0
    @ObservationIgnored private var deliveries = 0
    @ObservationIgnored private var seenWrites = 0
    @ObservationIgnored private var next = 0
    @ObservationIgnored private var round: Task<Void, Never>?
    @ObservationIgnored private var last: Task<Void, Never>?

    /// What the server said, and the days it was asked about.
    private struct Answer { let from: String, to: String, days: [String: String] }

    public init(settle: Duration = .milliseconds(500), today: @escaping () -> String, ask: Versions?) {
        self.settle = settle; self.today = today; self.ask = ask
    }

    // MARK: Reporting

    /// Reads where the server stands now. Nothing reloads from it: it is what later answers are compared with.
    public func start() async {
        let seen = seenWrites
        guard known == nil, let answer = await versions() else { return }
        // something was written meanwhile: this answer may already hold it, so the round that follows must not trust it
        if known == nil, seenWrites == seen { known = answer }
    }

    /// The server took a log of this day.
    public func changed(_ day: String, _ kinds: Set<DayKind>) {
        guard !kinds.isEmpty else { return }
        delivered[day, default: []].formUnion(kinds)
        deliveries += 1
        begin()
    }

    /// Something may have been written without the queue: the server is asked which days moved.
    public func wroteElsewhere() {
        writes += 1; seenWrites += 1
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
        let news = delivered
        // more writes than deliveries: something else was written too, maybe on a day the queue delivered to
        let alone = writes <= deliveries
        delivered = [:]; writes = 0; deliveries = 0
        for (day, kinds) in news { bump(day, kinds) }
        if !news.isEmpty { rounds += 1 }
        guard let answer = await versions() else { return }
        let before = known
        known = answer
        guard let before else {
            // nobody knows what moved since the app started without an answer
            let kinds = Set(DayKind.allCases).subtracting(Self.notVersioned)
            for kind in kinds { everyDay[kind, default: 0] += 1; anyDay[kind, default: 0] += 1 }
            rounds += 1
            return
        }
        // at midnight the asked days move on by one: a day only one of the answers covers did not change
        let from = max(before.from, answer.from), to = min(before.to, answer.to)
        let moved = Set(before.days.keys).union(answer.days.keys)
            .filter { $0 >= from && $0 <= to && before.days[$0] != answer.days[$0] && !(alone && news[$0] != nil) }
        for day in moved { bump(day, Set(DayKind.allCases).subtracting(Self.notVersioned)) }
        if !moved.isEmpty { rounds += 1 }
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
