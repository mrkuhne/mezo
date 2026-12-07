import Foundation
import Observation

/// The Kaja page's state (mezo-r36n9.288.8): the selected day from the read cache at once, then fresh from the server
/// behind it. A failed read keeps what was cached and marks it stale; with no cache either, it says so — never a zero.
@Observable @MainActor
public final class KajaStore {
    public static let endpoint = "kaja"
    /// A day's aggregate stays usable from cache for a week (past days barely change; today is refreshed behind it).
    public static let maxAge: TimeInterval = 7 * 24 * 3600

    public private(set) var day: KajaDay?
    public private(set) var date: String = ""
    public private(set) var stale = false
    public private(set) var loading = false
    public private(set) var problem: FoodFetchError?

    private let cache: ServerCache?
    private let fetch: @MainActor (String) async throws -> KajaDay

    public init(cache: ServerCache?, fetch: @escaping @MainActor (String) async throws -> KajaDay) {
        self.cache = cache
        self.fetch = fetch
    }

    public func load(date: String) async {
        if date != self.date { day = nil }
        self.date = date
        problem = nil
        if let cached = await cache?.get(KajaDay.self, endpoint: Self.endpoint, date: date, maxAge: Self.maxAge) {
            if self.date == date { day = cached.value; stale = true }
        }
        loading = true
        defer { if self.date == date { loading = false } }
        do {
            let fresh = try await fetch(date)
            guard self.date == date else { return }
            day = fresh
            stale = false
            try? await cache?.put(fresh, endpoint: Self.endpoint, date: date)
        } catch {
            guard self.date == date else { return }
            problem = error as? FoodFetchError ?? .server
            stale = day != nil
        }
    }

    public func select(date: String) async { await load(date: date) }

    public func refresh() async { await load(date: date) }

    /// After a goal change: patch the goal in place, then re-read the day (the score may move with it).
    public func applied(_ goal: KajaGoal) async {
        if let i = day?.goals.firstIndex(where: { $0.key == goal.key }) {
            var g = goal
            g.value = day?.goals[i].value
            day?.goals[i] = g
        }
        await refresh()
    }
}
