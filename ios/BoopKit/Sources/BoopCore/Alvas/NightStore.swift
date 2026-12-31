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
        loading = true
        defer { if mine == generation { loading = false; waiting = false } }
        if page?.date != day { page = nil; pulse = nil; pulseOf = nil }
        await showSaved(day, mine)
        guard await read(day, mine) else { return }
        loading = false
        for wait in Self.waits {
            guard mine == generation, page?.writing == true else { return }
            waiting = true
            do { try await pause(wait) } catch { return }
            guard mine == generation, await read(day, mine) else { return }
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

    /// False when nothing more is worth asking: a failed read, or a newer load took over.
    private func read(_ day: String, _ mine: Int) async -> Bool {
        do {
            switch try await client.getBoopNight(query: .init(date: day)) {
            case .ok(let ok):
                let payload = try ok.body.json
                guard mine == generation else { return false }
                page = NightPage(payload); failed = false
                try? await cache?.put(payload, endpoint: Self.cacheEndpoint, date: day)
                await readPulse(mine)
                return mine == generation
            case .unauthorized:
                if mine == generation { onUnauthorized() }
                return false
            case .badRequest, .undocumented:
                if mine == generation { failed = true }
                return false
            }
        } catch {
            if mine == generation, !Task.isCancelled { failed = true }
            return false
        }
    }

    private func readPulse(_ mine: Int) async {
        guard let night = page?.night, night != pulseOf else { return }
        guard let reader, let span = nightInterval(night, calendar: calendar) else { pulse = nil; pulseOf = night; return }
        let buckets = (try? await reader.heartRateBuckets(from: span.start, to: span.end)) ?? []
        guard mine == generation else { return }
        pulse = NightPulse(buckets, from: span.start, to: span.end)
        pulseOf = night
    }
}
