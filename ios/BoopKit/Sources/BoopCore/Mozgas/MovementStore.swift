import Foundation
import Observation

/// The movements he already answered or waved away, on this phone, per account; two weeks are plenty (only today and
/// yesterday are ever asked about).
public struct MovementAnswers {
    static let keep: TimeInterval = 14 * 86_400
    /// `told`: the ones the phone already spoke about, or he saw on Ma (`MovementNotice`).
    public enum Kind: String { case answered = "answers", told }
    private let store: UserDefaults
    private let key: String
    public init(store: UserDefaults = .standard, userId: UUID, kind: Kind = .answered) {
        self.store = store; key = "mozgas.\(kind.rawValue).\(userId.uuidString.lowercased())"
    }

    public func intervals(now: Date) -> [DateInterval] { read().filter { now.timeIntervalSince($0.end) <= Self.keep } }
    /// The ones that were not in it yet.
    @discardableResult
    public func add(_ movements: [DetectedMovement], now: Date) -> [DetectedMovement] {
        let kept = intervals(now: now), new = movements.filter { !kept.contains($0.interval) }
        if !new.isEmpty { write(kept + new.map(\.interval)) }
        return new
    }
    func add(_ i: DateInterval, now: Date) { write(intervals(now: now) + [i]) }
    public func forget(_ movements: [DetectedMovement]) { let gone = movements.map(\.interval); write(read().filter { !gone.contains($0) }) }
    func remove(_ i: DateInterval) { write(read().filter { $0 != i }) }

    private func read() -> [DateInterval] {
        store.data(forKey: key).flatMap { try? JSONDecoder().decode([DateInterval].self, from: $0) } ?? []
    }
    private func write(_ list: [DateInterval]) { store.set(try? JSONEncoder().encode(list), forKey: key) }
}

/// The open questions on Ma, one shown at a time, the earliest first. It reads Health and the server's day, and asks only when both the page and the rule allow.
@MainActor @Observable
public final class MovementStore {
    /// What the page knows. No context = the page may not ask (kímélő mód, the switch is off, the day is not read yet).
    public struct Context: Equatable, Sendable {
        public var body: MovementDetector.Body
        /// Sessions the server does not know yet: running, just finished, or queued on the phone.
        public var busy: [DateInterval]
        public init(body: MovementDetector.Body, busy: [DateInterval]) { self.body = body; self.busy = busy }

        /// The sessions waiting in the outbox. A log without a clock time covers its whole day.
        public static func queued(_ items: [OutboxItem], calendar: Calendar = .current) -> [DateInterval] {
            items.compactMap { item in
                switch item.kind {
                case .sportSession:
                    guard let p = TrainPayloadCodec.decode(SportSessionPayload.self, from: item.payload) else { return nil }
                    let d = p.date.split(separator: "-").compactMap { Int($0) }
                    guard d.count == 3, let day = calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2])) else { return nil }
                    let t = (p.time ?? "").split(separator: ":").compactMap { Int($0) }
                    guard t.count >= 2, let start = calendar.date(bySettingHour: t[0], minute: t[1], second: 0, of: day) else {
                        return calendar.dateInterval(of: .day, for: day)
                    }
                    return DateInterval(start: start, duration: Double(max(0, p.durationMinutes)) * 60)
                case .workoutAsPlanned:
                    // booked by its start alone; an hour and a half is an ordinary workout
                    return TrainPayloadCodec.decode(WorkoutAsPlannedPayload.self, from: item.payload)
                        .map { DateInterval(start: $0.startedAt, duration: 90 * 60) }
                default: return nil
                }
            }
        }
    }

    public private(set) var waiting: [DetectedMovement] = []
    /// The one asked now.
    public var movement: DetectedMovement? { waiting.first }
    @ObservationIgnored private let health: any HealthReader
    @ObservationIgnored private let answers: MovementAnswers
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let blocks: (String) async throws -> [MovementBlock]
    @ObservationIgnored private var generation = 0

    /// `blocks`: one server day's movement (`TrainClient.dayMovement`), `yyyy-MM-dd`.
    public init(health: any HealthReader, answers: MovementAnswers, clock: @escaping () -> Date = Date.init,
                calendar: Calendar = .current, blocks: @escaping (String) async throws -> [MovementBlock]) {
        self.health = health; self.answers = answers; self.clock = clock; self.calendar = calendar; self.blocks = blocks
    }

    /// True when `waiting` is a fresh answer; false when the server's day or Health (a locked phone) could not be read, or
    /// another look overtook it.
    @discardableResult
    public func refresh(_ context: Context?) async -> Bool {
        generation += 1
        let mine = generation
        guard let context else { waiting = []; return true }
        let now = clock()
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        // Without the server's days he could be asked about a session he already logged: then nothing changes.
        guard let known = try? await serverDays(from: yesterday, to: now) else { return false }
        // A few hours earlier, so a stretch over midnight keeps its real start.
        let from = yesterday.addingTimeInterval(-4 * 3600)
        var minutes: [MovementMinute] = [], sleep: [DateInterval] = [], read = false
        if let m = try? await health.movementMinutes(from: from, to: now),
           let s = try? await health.sleepSamples(from: from, to: now) {
            minutes = m; read = true
            sleep = s.filter { $0.stage != .inBed && $0.stage != .awake && $0.end > $0.start }
                .map { DateInterval(start: $0.start, end: $0.end) }
        }
        guard mine == generation, !Task.isCancelled else { return false }   // a cut-off read looks like an empty day
        waiting = MovementDetector.waiting(minutes: minutes, body: context.body, blocks: known.blocks,
                                         busy: context.busy + known.untimed, sleep: sleep,
                                         answered: answers.intervals(now: now), now: now, calendar: calendar)
        return read
    }

    /// Answered or waved away: it never comes back, and the next one is asked.
    public func close(_ m: DetectedMovement) {
        generation += 1
        answers.add(m.interval, now: clock())
        waiting.removeAll { $0 == m }
    }

    /// „Visszavonom".
    public func reopen(_ m: DetectedMovement) {
        generation += 1
        answers.remove(m.interval)
        waiting = (waiting.filter { $0 != m } + [m]).sorted { $0.start < $1.start }
    }

    /// How often the rule would have asked in the last `days` days, at several bars. **Counts only**, never a time, a pulse
    /// or a day: it is read out of the phone when the bar is tuned (spec §7, step 5).
    public func calibration(_ context: Context, days: Int = 14) async throws -> String {
        let now = clock(), from = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) ?? now
        let known = try await serverDays(from: from, to: now)
        let minutes = try await health.movementMinutes(from: from, to: now)
        let sleep = try await health.sleepSamples(from: from, to: now).filter { $0.stage != .inBed && $0.stage != .awake && $0.end > $0.start }
            .map { DateInterval(start: $0.start, end: $0.end) }
        func count(_ percent: Int, _ minutes: [MovementMinute]) -> Int {
            MovementDetector.all(minutes: minutes, body: context.body, blocks: known.blocks, busy: context.busy + known.untimed, sleep: sleep,
                                 answered: [], now: now, from: from, percent: percent).count
        }
        let bars = [30, 40, 50, 60].map { p in
            let imported = count(p, [])
            return "\(p)%=\(imported)+\(count(p, minutes) - imported)"
        }.joined(separator: " ")
        return "days=\(days) body=\(context.body.age != nil && context.body.restingHr != nil) "
            + "untimedDays=\(known.untimed.count) stepMinutes=\(minutes.filter { $0.steps >= MovementDetector.minSteps }.count) "
            + "pulseMinutes=\(minutes.filter { $0.hr != nil }.count) imported+detected: \(bars)"
    }

    /// The server cuts its days in Budapest, whatever the phone's own zone says. A logged session without a clock time
    /// could be any movement of its day, so that whole day stays silent.
    private func serverDays(from: Date, to now: Date) async throws -> (blocks: [MovementBlock], untimed: [DateInterval]) {
        var server = Calendar(identifier: .gregorian)
        server.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        var all: [MovementBlock] = [], untimed: [DateInterval] = []
        var day = server.startOfDay(for: from)
        while day <= now {
            guard let next = server.date(byAdding: .day, value: 1, to: day) else { break }
            let list = try await blocks(dayString(day, server))
            all += list
            if list.contains(where: { $0.kind != .health && $0.startAt == nil }) { untimed.append(DateInterval(start: day, end: next)) }
            day = next
        }
        return (all, untimed)
    }
}
