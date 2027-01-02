import Foundation
import Observation

/// One week of „A heted” as the page shows it. Decks only on the reviewed week; earlier weeks are read-only.
public struct AHetedWeek: Codable, Equatable, Sendable {
    public var monday: String
    public var memoir: AHetedMemoir?
    public var review: AHetedReview?
    public var month: String?
    public var numbers: [AHetedNumber]
    public var patterns: [AHetedAsk]
    public var candidates: [AHetedAsk]
    public var kept: [AHetedPattern]
    /// Optional on disk so a week cached before mezo-r36n9.401 still decodes.
    private var watchedStore: [AHetedPattern]?
    private var poolStore: [AHetedAsk]?
    /// „Figyelem”: patterns Boop keeps testing after „Figyeljük”.
    public var watched: [AHetedPattern] { get { watchedStore ?? [] } set { watchedStore = newValue } }
    /// Every pattern still waiting for his word, in deck order — the deck shows the first three of it.
    public var patternPool: [AHetedAsk] { get { poolStore ?? [] } set { poolStore = newValue } }
    public init(monday: String, memoir: AHetedMemoir? = nil, review: AHetedReview? = nil, month: String? = nil,
                numbers: [AHetedNumber] = [], patterns: [AHetedAsk] = [], candidates: [AHetedAsk] = [], kept: [AHetedPattern] = []) {
        self.monday = monday; self.memoir = memoir; self.review = review; self.month = month; self.numbers = numbers
        self.patterns = patterns; self.candidates = candidates; self.kept = kept
    }
    public var asks: [AHetedAsk] { patterns + candidates }
    public var hasLessons: Bool { review?.wentWell != nil || review?.watchOut != nil }
    public var hasContent: Bool { memoir != nil || hasLessons || month != nil || !asks.isEmpty }
}

/// What the phone remembers per account (in the account's own folder): closed weeks, reviewed Heti tanulás weeks,
/// and the verdicts sent per week (so progress and the reward survive a restart after the server moved on).
public struct AHetedFlagSet: Codable, Equatable, Sendable {
    public var done: Set<String> = []
    public var heti: Set<String> = []
    public var answers: [String: [String: AHetedVerdict]] = [:]
    public init() {}
}

@MainActor @Observable
public final class AHetedStore {
    public private(set) var weeks: [String: AHetedWeek] = [:]
    public private(set) var verdicts: [String: AHetedVerdict] = [:]
    public private(set) var pending: Set<String> = []
    public internal(set) var offline = false
    /// True while any load runs: a counter, so Ma and the page loading the same week at once do not turn it off early.
    public var loading: Bool { loadsInFlight > 0 }
    private var loadsInFlight = 0
    public private(set) var flags: AHetedFlagSet
    /// The memoir weeks the server has, newest first — what ‹ › pages through.
    public private(set) var archive: [String] = []

    @ObservationIgnored private let client: AHetedClient?
    @ObservationIgnored private let tudas: TudasClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let flagsURL: URL?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let hold: Duration
    @ObservationIgnored private var askedAt: [String: Date] = [:]
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]
    /// Answers still inside their hold, so „Kész a hetem” can send them at once.
    @ObservationIgnored private var held: [String: (ask: AHetedAsk, verdict: AHetedVerdict)] = [:]
    /// The reviewed week `verdicts` belong to — a new week starts from its own saved answers.
    @ObservationIgnored private var verdictWeek: String?

    static let endpoint = "aheted"
    public static let maxAge: TimeInterval = 120 * 86_400
    public static let reaskAfter: TimeInterval = 10 * 60

    public init(client: AHetedClient?, tudas: TudasClient?, cache: ServerCache?, flagsURL: URL?,
                clock: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current, hold: Duration = .seconds(4)) {
        self.client = client; self.tudas = tudas; self.cache = cache; self.flagsURL = flagsURL
        self.clock = clock; self.calendar = calendar; self.hold = hold
        flags = flagsURL.flatMap { try? JSONDecoder().decode(AHetedFlagSet.self, from: Data(contentsOf: $0)) } ?? AHetedFlagSet()
    }

    // MARK: Derived

    public var reviewed: String { aHetedReviewedWeek(today: clock(), calendar: calendar) }
    public var current: AHetedWeek? { weeks[reviewed] }
    public var isDone: Bool { flags.done.contains(reviewed) }
    /// The Monday card shows from Monday until „Kész a hetem”, when the week has something to show.
    public var cardOpen: Bool { !isDone && (current?.hasContent ?? false) }
    public var hetiReviewed: Bool { flags.heti.contains(reviewed) }
    public var answered: Int { (current?.asks ?? []).filter { verdicts[$0.id] != nil }.count }
    public func steps(hasHeti: Bool) -> Int { aHetedSteps(asks: current?.asks.count ?? 0, hasHeti: hasHeti) }
    public func done(hasHeti: Bool) -> Int { answered + (hasHeti && hetiReviewed ? 1 : 0) }
    /// Closed weeks in a row before this one (the card), or including it once closed (the reward).
    public var streak: Int {
        aHetedStreak(done: flags.done, through: isDone ? reviewed : aHetedAddWeeks(reviewed, -1, calendar: calendar),
                     calendar: calendar)
    }
    public var range: String { aHetedRange(reviewed, calendar: calendar) }
    public func range(_ monday: String) -> String { aHetedRange(monday, calendar: calendar) }

    // MARK: Load

    /// Cache first, then the server. `monday` nil = the reviewed week (with its decks); `force` skips the 10-minute
    /// pause (coming back to the app — the review lands on Monday morning after the memoir of Sunday evening).
    public func load(monday: String? = nil, force: Bool = false) async {
        let week = monday ?? reviewed
        let isReviewed = week == reviewed
        let now = clock()
        if !force, let last = askedAt[week], now.timeIntervalSince(last) < Self.reaskAfter { return }
        askedAt[week] = now
        if isReviewed {
            if verdictWeek != week {
                for task in tasks.values { task.cancel() }
                tasks = [:]; held = [:]; pending = []
                verdicts = flags.answers[week] ?? [:]
                verdictWeek = week
            } else {
                verdicts.merge(flags.answers[week] ?? [:]) { current, _ in current }
            }
        }
        if weeks[week] == nil,
           let cached = await cache?.get(AHetedWeek.self, endpoint: Self.endpoint, date: week, maxAge: Self.maxAge) {
            weeks[week] = cached.value
        }
        guard let client else { return }
        let tudas = self.tudas
        loadsInFlight += 1
        defer { loadsInFlight -= 1 }

        async let memoirsR = Self.run { try await client.memoirs() }
        async let reviewR = Self.run { try await client.review(monday: week) }
        async let meWeekR = Self.run { try await client.meWeek(monday: week) }
        let monthStart = aHetedMonthStart(forReviewed: week, calendar: calendar)
        async let monthR = Self.run { () async throws -> String? in
            guard let monthStart else { return nil }
            return try await client.monthSummary(start: monthStart)
        }
        async let patternsR = Self.run { try await client.patterns() }
        async let factsR = Self.run { () async throws -> [FactCandidate] in
            guard isReviewed, let tudas else { return [] }
            return try await tudas.candidates()
        }
        async let eventsR = Self.run { () async throws -> [AHetedLifeEvent] in
            guard isReviewed else { return [] }
            return try await client.lifeEvents()
        }
        let (memoirs, review, meWeek, month, patterns, facts, events) =
            await (memoirsR, reviewR, meWeekR, monthR, patternsR, factsR, eventsR)

        let results: [PlanFetchError?] = [memoirs.error, review.error, meWeek.error, month.error, patterns.error, facts.error, events.error]
        // Only the reads that really went out decide „offline” (the month is asked once a month, the decks only
        // for the reviewed week).
        var attempted: [PlanFetchError?] = [memoirs.error, review.error, meWeek.error, patterns.error]
        if monthStart != nil { attempted.append(month.error) }
        if isReviewed { attempted.append(events.error); if tudas != nil { attempted.append(facts.error) } }
        offline = attempted.allSatisfy { $0 == .offline }
        if offline { askedAt[week] = nil; return }

        var w = weeks[week] ?? AHetedWeek(monday: week)
        if let list = memoirs.value {
            archive = list.map { $0.weekStart }
            w.memoir = list.first { $0.weekStart == week }
        }
        if let r = review.value { w.review = r }
        if let m = meWeek.value { w.numbers = aHetedNumbers(m, calendar: calendar) }
        if let m = month.value { w.month = m }
        if let p = patterns.value {
            w.kept = aHetedKept(p)
            w.watched = aHetedWatched(p)
            if isReviewed {
                w.patternPool = aHetedPatternPool(p, now: now)
                w.patterns = merge(old: w.patterns, fresh: w.patternPool, cap: max(AHetedCaps.patterns, w.patterns.count))
            }
        }
        if isReviewed, let f = facts.value, let e = events.value {
            w.candidates = merge(old: w.candidates, fresh: aHetedCandidateAsks(facts: f, events: e, reviewed: week),
                                 cap: AHetedCaps.candidates)
        }
        if results.contains(where: { $0 != nil }) { askedAt[week] = nil }
        weeks[week] = w
        try? await cache?.put(w, endpoint: Self.endpoint, date: week)
    }

    /// Cards he already answered stay where they were (the server no longer lists them); fresh ones fill the rest.
    private func merge(old: [AHetedAsk], fresh: [AHetedAsk], cap: Int) -> [AHetedAsk] {
        let kept = old.filter { verdicts[$0.id] != nil }
        let keptIDs = Set(kept.map(\.id))
        // answered cards always stay, even past the cap; fresh ones only fill the free places
        return kept + fresh.filter { !keptIDs.contains($0.id) }.prefix(max(0, cap - kept.count))
    }

    /// Patterns still waiting beyond the deck on the reviewed week — what „Mutass még hármat” would bring.
    public var morePatternsWaiting: Int {
        guard let w = current else { return 0 }
        let shown = Set(w.patterns.map(\.id))
        return w.patternPool.filter { !shown.contains($0.id) && verdicts[$0.id] == nil }.count
    }

    /// „Mutass még hármat”: the next three waiting patterns join the deck (only when he asks — never by default).
    public func morePatterns() {
        guard var w = weeks[reviewed] else { return }
        let shown = Set(w.patterns.map(\.id))
        let next = w.patternPool.filter { !shown.contains($0.id) && verdicts[$0.id] == nil }.prefix(AHetedCaps.patterns)
        guard !next.isEmpty else { return }
        w.patterns += next
        weeks[reviewed] = w
        let week = reviewed
        Task { try? await cache?.put(w, endpoint: Self.endpoint, date: week) }
    }

    private struct Outcome<T: Sendable>: Sendable {
        var value: T?; var error: PlanFetchError?
    }

    private static func run<T: Sendable>(_ work: @Sendable () async throws -> T) async -> Outcome<T> {
        do { return Outcome(value: try await work(), error: nil) } catch {
            return Outcome(value: nil, error: (error as? PlanFetchError) ?? .server)
        }
    }

    // MARK: Decisions

    /// Stamps the card at once and sends after the hold, unless „Visszavonom” comes first.
    public func answer(_ ask: AHetedAsk, _ verdict: AHetedVerdict) {
        guard !offline else { return }
        verdicts[ask.id] = verdict
        pending.insert(ask.id)
        held[ask.id] = (ask, verdict)
        tasks[ask.id]?.cancel()
        let hold = self.hold
        tasks[ask.id] = Task { [weak self] in
            try? await Task.sleep(for: hold)
            guard !Task.isCancelled else { return }
            await self?.release(ask.id)
        }
    }

    public func undo(_ id: String) {
        guard pending.contains(id) else { return }
        tasks[id]?.cancel(); tasks[id] = nil; held[id] = nil
        pending.remove(id); verdicts[id] = nil
    }

    /// Sends every answer still inside its hold now (before „Kész a hetem” closes the week).
    public func flush() async {
        for id in Array(held.keys) {
            tasks[id]?.cancel(); tasks[id] = nil
            await release(id)
        }
    }

    /// The hold is over: no more undo, the decision goes out.
    private func release(_ id: String) async {
        guard let (ask, verdict) = held.removeValue(forKey: id) else { return }
        pending.remove(id)
        await send(ask, verdict)
    }

    private func send(_ ask: AHetedAsk, _ verdict: AHetedVerdict) async {
        let week = reviewed
        do {
            switch (ask.kind, verdict) {
            case (.pattern, _):
                let d: AHetedPatternDecision = switch verdict { case .yes, .both, .refined: .confirm; case .watch: .monitor; case .no: .reject }
                try await client?.decide(pattern: ask.id, d)
            case (.fact, .refined(let text)): _ = try await tudas?.refineCandidate(id: ask.id, text: text)
            case (.fact, .both): _ = try await tudas?.keepBothCandidate(id: ask.id)
            case (.fact, .no): _ = try await tudas?.rejectCandidate(id: ask.id)
            case (.fact, _): _ = try await tudas?.acceptCandidate(id: ask.id)
            case (.lifeEvent, .refined(let text)): try await client?.decide(lifeEvent: ask.id, accept: true, refinedTitle: text)
            case (.lifeEvent, .no): try await client?.decide(lifeEvent: ask.id, accept: false, refinedTitle: nil)
            case (.lifeEvent, _): try await client?.decide(lifeEvent: ask.id, accept: true, refinedTitle: nil)
            }
            tasks[ask.id] = nil
            flags.answers[week, default: [:]][ask.id] = verdict
            saveFlags()
        } catch {
            tasks[ask.id] = nil; verdicts[ask.id] = nil
            switch error {
            case .rejected, .notFound, .conflict:
                // Decided elsewhere (or gone): it leaves the deck quietly.
                weeks[week]?.patterns.removeAll { $0.id == ask.id }
                weeks[week]?.candidates.removeAll { $0.id == ask.id }
            case .offline:
                offline = true
                askedAt[week] = nil   // the next look reads again at once, so the decks come back with the net
            default: break
            }
        }
    }

    // MARK: „Mire alapozom”

    static let observationEndpoint = "aheted-observation"

    /// The evidence behind a pattern as it was last read on this phone.
    public func cachedObservation(_ id: String) async -> AHetedObservation? {
        await cache?.get(AHetedObservationWire.self, endpoint: Self.observationEndpoint, date: id, maxAge: Self.maxAge)?.value.model
    }

    /// The evidence behind a pattern, fresh from the server; `nil` when it could not be read. A read that gets
    /// through opens the answers again; one that fails never closes them, because a slow answer is no lost connection.
    public func observation(_ id: String) async -> AHetedObservation? {
        guard let client else { return nil }
        do {
            let wire = try await client.observation(pattern: id)
            offline = false
            try? await cache?.put(wire, endpoint: Self.observationEndpoint, date: id)
            return wire.model
        } catch {
            // the pattern is gone: an old copy must not come back with open answers
            if error == .notFound { await cache?.remove(endpoint: Self.observationEndpoint, date: id) }
            return nil
        }
    }

    // MARK: Heti tanulás and closing

    public func markHetiReviewed() {
        flags.heti.insert(reviewed); saveFlags()
    }

    /// „Kész a hetem”: the week is closed on this phone; the reward reads what he answered.
    @discardableResult
    public func closeWeek() -> AHetedRewardSummary {
        flags.done.insert(reviewed); saveFlags()
        return aHetedReward(asks: current?.asks ?? [], verdicts: verdicts)
    }

    public var reward: AHetedRewardSummary { aHetedReward(asks: current?.asks ?? [], verdicts: verdicts) }

    private func saveFlags() {
        guard let flagsURL, let data = try? JSONEncoder().encode(flags) else { return }
        try? FileManager.default.createDirectory(at: flagsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: flagsURL, options: .atomic)
    }

    #if DEBUG
    /// Review launches: seed a week and flags without a server.
    public func seed(_ week: AHetedWeek, answered: Int = 0, heti: Bool = false, done: Set<String> = [], offline: Bool = false,
                     archive: [String] = []) {
        weeks[week.monday] = week
        verdictWeek = week.monday
        let cycle: [AHetedVerdict] = [.yes, .watch, .yes, .yes, .no, .yes, .refined("Pontosítva"), .yes]
        for (i, ask) in week.asks.prefix(answered).enumerated() {
            verdicts[ask.id] = ask.isPattern ? cycle[i % 3] : (i % 4 == 2 ? .no : .yes)
        }
        self.offline = offline
        self.archive = archive
        if heti { flags.heti.insert(week.monday) }
        flags.done.formUnion(done)
    }
    #endif
}
