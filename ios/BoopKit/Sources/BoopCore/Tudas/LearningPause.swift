import Foundation
import Observation

// „Most ne tanulj” (mezo-r36n9.319 release 2, mezo-rrjxe): the learning pause. While it runs the server learns
// nothing on its own from what the owner says or writes — not now and not later. The app only shows and switches it.

public enum LearningPauseDuration: String, CaseIterable, Sendable, Identifiable {
    case today = "TODAY", untilMorning = "UNTIL_MORNING", untilResumed = "UNTIL_RESUMED"
    public var id: String { rawValue }
    public var title: String {
        switch self { case .today: "ma estig"; case .untilMorning: "holnap reggelig"; case .untilResumed: "amíg vissza nem kapcsolom" }
    }
}

public struct LearningPauseState: Codable, Equatable, Sendable {
    public let paused: Bool
    public let plannedEndAt: Date?
    public let startedAt: Date?

    public init(paused: Bool, plannedEndAt: Date? = nil, startedAt: Date? = nil) {
        self.paused = paused; self.plannedEndAt = plannedEndAt; self.startedAt = startedAt
    }

    public static let off = LearningPauseState(paused: false)

    enum Keys: String, CodingKey { case paused, plannedEndAt, startedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        paused = ((try? c.decodeIfPresent(Bool.self, forKey: .paused)) ?? nil) ?? false
        plannedEndAt = TudasDate.parse((try? c.decodeIfPresent(String.self, forKey: .plannedEndAt)) ?? nil)
        startedAt = TudasDate.parse((try? c.decodeIfPresent(String.self, forKey: .startedAt)) ?? nil)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(paused, forKey: .paused)
        try c.encodeIfPresent(TudasDate.format(plannedEndAt), forKey: .plannedEndAt)
        try c.encodeIfPresent(TudasDate.format(startedAt), forKey: .startedAt)
    }

    /// A planned end in the past reads as not paused — the server's sweep may simply not have run yet.
    public func isPaused(now: Date) -> Bool {
        guard paused else { return false }
        if let end = plannedEndAt, end <= now { return false }
        return true
    }

    /// „eddig: ma 24:00” · „eddig: holnap 7:00” · „amíg vissza nem kapcsolod”.
    public func label(now: Date, calendar: Calendar = .current) -> String {
        guard let end = plannedEndAt else { return "amíg vissza nem kapcsolod" }
        let start = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: start) ?? now
        let dayAfter = calendar.date(byAdding: .day, value: 2, to: start) ?? now
        let c = calendar.dateComponents([.hour, .minute], from: end)
        let time = "\(c.hour ?? 0):" + String(format: "%02d", c.minute ?? 0)
        if end == tomorrow { return "eddig: ma 24:00" }
        if end < tomorrow { return "eddig: ma \(time)" }
        if end < dayAfter { return "eddig: holnap \(time)" }
        return "eddig: \(TudasShelves.shortDate(end, calendar: calendar) ?? "") \(time)"
    }

    public static let promise = "Amíg szünetel a tanulás, magamtól semmit nem jegyzek meg — és abból, amit közben mondasz vagy írsz, később sem tanulok."
}

public struct LearningPauseClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    private static let path = "/api/auth/learning-pause"
    private struct Start: Encodable { let duration: String }

    public func get() async throws(PlanFetchError) -> LearningPauseState {
        try await raw.get(Self.path, operationID: "getLearningPause")
    }

    public func start(_ duration: LearningPauseDuration) async throws(PlanFetchError) -> LearningPauseState {
        try await raw.send(.put, Self.path, operationID: "startLearningPause", body: Start(duration: duration.rawValue))
    }

    public func resume() async throws(PlanFetchError) -> LearningPauseState {
        let data = try await raw.sendRaw(.delete, Self.path, operationID: "endLearningPause")
        return data.isEmpty ? .off : try raw.decodeBody(data)
    }
}

/// The pause state the page row and both strips read. Cache-free on purpose: a stale „paused” is worse than none.
@MainActor @Observable
public final class LearningPauseStore {
    public private(set) var state: LearningPauseState = .off {
        didSet { scheduleExpiry() }
    }
    /// Bumped when a timed pause runs out, so views reading `isPaused` re-render (the clock alone is not observed).
    public private(set) var expiredTick = 0
    /// The pending wait for a timed pause's end; readable inside the module so a test can await the expiry handling.
    @ObservationIgnored private(set) var expiryTask: Task<Void, Never>?
    public private(set) var busy = false
    public private(set) var error: String?
    @ObservationIgnored private let client: LearningPauseClient?
    @ObservationIgnored private let clock: @Sendable () -> Date

    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void

    public init(client: LearningPauseClient?, clock: @escaping @Sendable () -> Date = { Date() },
                sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.client = client; self.clock = clock; self.sleep = sleep
    }

    public var isPaused: Bool { _ = expiredTick; return state.isPaused(now: clock()) }
    public var label: String { state.label(now: clock()) }

    private func scheduleExpiry() {
        expiryTask?.cancel(); expiryTask = nil
        guard state.paused, let end = state.plannedEndAt else { return }
        let wait = end.timeIntervalSince(clock())
        guard wait > 0 else { return }
        expiryTask = Task { [weak self, sleep] in
            try? await sleep(.seconds(wait + 1))
            guard !Task.isCancelled, let self else { return }
            self.expiredTick += 1
            await self.load()
        }
    }

    public func load() async {
        guard let client else { return }
        if let s = try? await client.get() { state = s }
    }

    public func start(_ d: LearningPauseDuration) async {
        await run { c throws(PlanFetchError) in try await c.start(d) }
    }

    public func resume() async {
        await run { c throws(PlanFetchError) in try await c.resume() }
    }

    public func clear() { state = .off; error = nil; expiryTask?.cancel() }

    private func run(_ op: @escaping @Sendable (LearningPauseClient) async throws(PlanFetchError) -> LearningPauseState) async {
        guard let client else { return }
        busy = true; error = nil
        do { state = try await op(client) } catch {
            self.error = error == .offline ? "Most nincs kapcsolat, később próbáld újra." : "Nem sikerült, próbáld újra."
        }
        busy = false
    }
}
