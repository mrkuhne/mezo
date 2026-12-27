import Foundation
import Observation

/// The movements he already answered or waved away, on this phone, per account; two weeks are plenty (only today and
/// yesterday are ever asked about).
public struct MovementAnswers {
    static let keep: TimeInterval = 14 * 86_400
    private let store: UserDefaults
    private let key: String
    public init(store: UserDefaults = .standard, userId: UUID) {
        self.store = store; key = "mozgas.answers.\(userId.uuidString.lowercased())"
    }

    public func intervals(now: Date) -> [DateInterval] { read().filter { now.timeIntervalSince($0.end) <= Self.keep } }
    func add(_ i: DateInterval, now: Date) { write(intervals(now: now) + [i]) }
    func remove(_ i: DateInterval) { write(read().filter { $0 != i }) }

    private func read() -> [DateInterval] {
        store.data(forKey: key).flatMap { try? JSONDecoder().decode([DateInterval].self, from: $0) } ?? []
    }
    private func write(_ list: [DateInterval]) { store.set(try? JSONEncoder().encode(list), forKey: key) }
}

/// The one open question on Ma. It reads Health and the server's day, and asks only when both the page and the rule allow.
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

    public private(set) var movement: DetectedMovement?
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

    public func refresh(_ context: Context?) async {
        generation += 1
        let mine = generation
        guard let context else { movement = nil; return }
        let now = clock()
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        // Without the server's days he could be asked about a session he already logged: then nothing changes.
        guard let known = try? await serverDays(from: yesterday, to: now) else { return }
        // A few hours earlier, so a stretch over midnight keeps its real start.
        let from = yesterday.addingTimeInterval(-4 * 3600)
        var minutes: [MovementMinute] = [], sleep: [DateInterval] = []
        if let m = try? await health.movementMinutes(from: from, to: now),
           let s = try? await health.sleepSamples(from: from, to: now) {
            minutes = m
            sleep = s.filter { $0.stage != .inBed && $0.stage != .awake && $0.end > $0.start }
                .map { DateInterval(start: $0.start, end: $0.end) }
        }
        guard mine == generation, !Task.isCancelled else { return }   // a cut-off read looks like an empty day
        movement = MovementDetector.open(minutes: minutes, body: context.body, blocks: known.blocks,
                                         busy: context.busy + known.untimed, sleep: sleep,
                                         answered: answers.intervals(now: now), now: now, calendar: calendar)
    }

    /// Answered or waved away: it never comes back.
    public func close(_ m: DetectedMovement) {
        generation += 1
        answers.add(m.interval, now: clock())
        movement = nil
    }

    /// „Visszavonom".
    public func reopen(_ m: DetectedMovement) {
        generation += 1
        answers.remove(m.interval)
        movement = m
    }

    /// How often the rule would have asked in the last `days` days, at several bars. **Counts only**, never a time, a pulse
    /// or a day: it is read out of the phone when the bar is tuned (spec §7, step 5).
    public func calibration(_ context: Context, days: Int = 14) async throws -> String {
        let now = clock(), from = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) ?? now
        let known = try await serverDays(from: from, to: now)
        let minutes = try await health.movementMinutes(from: from, to: now)
        let sleep = try await health.sleepSamples(from: from, to: now).filter { $0.stage != .inBed && $0.stage != .awake && $0.end > $0.start }
            .map { DateInterval(start: $0.start, end: $0.end) }
        func count(_ percent: Int, _ blocks: [MovementBlock]) -> Int {
            MovementDetector.all(minutes: minutes, body: context.body, blocks: blocks, busy: context.busy + known.untimed, sleep: sleep,
                                 answered: [], now: now, from: from, percent: percent).count
        }
        let imported = MovementDetector.all(minutes: [], body: context.body, blocks: known.blocks, busy: context.busy + known.untimed,
                                            sleep: sleep, answered: [], now: now, from: from).count
        let bars = [30, 40, 50, 60].map { "\($0)%=\(count($0, known.blocks) - imported)" }.joined(separator: " ")
        return "days=\(days) body=\(context.body.age != nil && context.body.restingHr != nil) imported=\(imported) "
            + "untimedDays=\(known.untimed.count) stepMinutes=\(minutes.filter { $0.steps >= MovementDetector.minSteps }.count) "
            + "pulseMinutes=\(minutes.filter { $0.hr != nil }.count) detected: \(bars)"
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
