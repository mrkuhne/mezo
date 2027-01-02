import Foundation
import Observation
import OpenAPIRuntime
import BoopAPI

/// The sleep page (`mezo-r36n9.595`): the last month's nights, Atlas's evaluation, and last night's pulse from Health.
/// The day's saved answer shows at once, the fresh one loads behind it. While the server is still writing the long
/// evaluation the store asks again a few times; after that the short words stay.
@MainActor @Observable
public final class NightStore {
    public private(set) var page: NightPage?
    /// The pulse of `page.night`; nil when Health has none for it.
    public private(set) var pulse: NightPulse?
    /// The last read failed. What was shown before it stays.
    public private(set) var failed = false
    public private(set) var loading = false
    /// The long evaluation is on its way and still asked for.
    public private(set) var waiting = false
    /// Atlas is writing the page's evaluation and the server is still being asked for it (`mezo-r36n9.634`). False when
    /// the last asking failed: offline nothing is being written that he could wait for, and what there is is shown.
    public var beingWritten: Bool { Self.beingWritten(writing: page?.writing == true, asking: waiting || loading, failed: failed) }
    static func beingWritten(writing: Bool, asking: Bool, failed: Bool) -> Bool { writing && asking && !failed }
    /// Nothing is known of the day yet and the first answer is on its way: it brings the evaluation or says it is written.
    public var firstAnswerComing: Bool { page == nil && loading && !failed }

    @ObservationIgnored private let client: Client
    @ObservationIgnored private let reader: HealthReader?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let pause: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private let onUnauthorized: @MainActor () -> Void
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var pulseOf: Night?
    static let cacheEndpoint = "night"
    /// The model needs 5–20 seconds for a night.
    static let waits: [Duration] = [.seconds(6), .seconds(8), .seconds(12), .seconds(20)]

    public init(client: Client, reader: HealthReader?, cache: ServerCache? = nil, calendar: Calendar = .current,
                pause: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
                onUnauthorized: @escaping @MainActor () -> Void) {
        self.client = client; self.reader = reader; self.cache = cache; self.calendar = calendar
        self.pause = pause; self.onUnauthorized = onUnauthorized
    }

    /// Loads the page of `day` and stays until the evaluation is there or the asking ends. Leaving the page cancels it.
    public func load(day: String) async {
        generation += 1; let mine = generation
        loading = true; failed = false
        defer { if mine == generation { loading = false; waiting = false } }
        if page?.date != day { page = nil; pulse = nil; pulseOf = nil }
        await showSaved(day, mine)
        guard await read(day, mine) != .stop else { return }
        loading = false
        for wait in Self.waits {
            guard mine == generation, page?.writing == true else { return }
            waiting = true
            do { try await pause(wait) } catch { return }
            // one request lost on the way does not end the asking
            guard mine == generation, await read(day, mine) != .stop else { return }
        }
    }

    private func showSaved(_ day: String, _ mine: Int) async {
        guard page == nil, let cache,
              let saved = await cache.get(Components.Schemas.BoopNight.self, endpoint: Self.cacheEndpoint, date: day,
                                          maxAge: 24 * 3600) else { return }
        guard mine == generation, page == nil else { return }
        page = NightPage(saved.value)
        await readPulse(mine)
    }

    /// `stop`: nothing more is worth asking, he is signed out or a newer load took over.
    private enum Answer { case came, missed, stop }

    private func read(_ day: String, _ mine: Int) async -> Answer {
        do {
            switch try await client.getBoopNight(query: .init(date: day)) {
            case .ok(let ok):
                let payload = try ok.body.json
                guard mine == generation else { return .stop }
                page = NightPage(payload); failed = false
                try? await cache?.put(payload, endpoint: Self.cacheEndpoint, date: day)
                await readPulse(mine)
                return mine == generation ? .came : .stop
            case .unauthorized:
                if mine == generation { onUnauthorized() }
                return .stop
            case .badRequest, .undocumented:
                if mine == generation { failed = true }
                return .missed
            }
        } catch {
            guard mine == generation, !Task.isCancelled else { return .stop }
            // an expired sign-in can answer without a body, which the generated client reports as a decoding error
            if (error as? ClientError)?.response?.status.code == 401 { onUnauthorized(); return .stop }
            failed = true
            return .missed
        }
    }

    /// The pulse of any night on its own axis; nil without both clock times or without readings.
    public func pulse(of night: Night) async -> NightPulse? {
        if night == pulseOf { return pulse }
        guard let reader, let span = nightInterval(night, calendar: calendar) else { return nil }
        let buckets = (try? await reader.heartRateBuckets(from: span.start, to: span.end)) ?? []
        return NightPulse(buckets, from: span.start, to: span.end)
    }

    private func readPulse(_ mine: Int) async {
        guard let night = page?.night, night != pulseOf else { return }
        let found = await pulse(of: night)
        guard mine == generation else { return }
        pulse = found
        // a read that brought nothing (Health was locked, the page was left) is tried again the next time
        pulseOf = found == nil ? nil : night
    }
}
