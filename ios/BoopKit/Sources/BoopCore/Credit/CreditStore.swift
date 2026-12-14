import Foundation
import Observation

/// mezo-r36n9.458: the account's credit and tier as the app shows them — the header counter, Keretem and the unlock
/// sheet. The last answer is kept in the per-user `ServerCache`, so the counter shows at once and offline (`stale`).
@MainActor @Observable
public final class CreditStore {
    public private(set) var overview: CreditOverview?
    public private(set) var balanceTenths: Int = 0
    /// True when the shown numbers come from the cache because the server could not be reached.
    public private(set) var stale = false
    public private(set) var fetchedAt: Date?
    /// True when nothing could be shown at all (no answer, nothing cached) — the page offers a retry.
    public private(set) var failed = false
    /// mezo-r36n9.480: Keretem's day card; cached per day, so a day-old answer never shows as today.
    public private(set) var day: CreditDay?
    /// True when the day card has nothing to show (no answer, nothing cached for today).
    public private(set) var dayFailed = false
    /// The refusal waiting for the unlock sheet; the page sets it back to nil when the sheet closes.
    public var denial: CreditDenial?

    @ObservationIgnored let client: CreditClient?
    @ObservationIgnored let cache: ServerCache?
    @ObservationIgnored private var loadedCache = false

    static let endpoint = "credit/me"
    static let key = "current"
    static let dayEndpoint = "credit/day"
    static let maxAge: TimeInterval = 12 * 3600

    public init(client: CreditClient?, cache: ServerCache?) {
        self.client = client
        self.cache = cache
    }

    /// Reads the overview; with no answer the cached one stays (or appears) and `stale` says so.
    public func refresh() async {
        await showCachedOnce()
        guard let client else { return }
        do {
            let value = try await client.overview()
            apply(value, fresh: true)
            try? await cache?.put(value, endpoint: Self.endpoint, date: Self.key)
        } catch {
            stale = overview != nil
            failed = overview == nil
        }
    }

    /// Reads today's planned-day card (`today` = yyyy-MM-dd on the phone); offline the cached one for today stays.
    public func refreshDay(today: String) async {
        if day?.date != today {
            day = await cache?.get(CreditDay.self, endpoint: Self.dayEndpoint, date: today, maxAge: Self.maxAge)?.value
        }
        guard let client else { dayFailed = day == nil; return }
        do {
            let value = try await client.day()
            day = value
            dayFailed = false
            try? await cache?.put(value, endpoint: Self.dayEndpoint, date: value.date)
        } catch {
            dayFailed = day == nil
        }
    }

    /// Buys a background extra; false with `denial` set when the server refused it.
    @discardableResult
    public func buyExtra(feature: String, date: String) async -> Bool {
        guard let client else { return false }
        do {
            let value = try await client.buyExtra(feature, date: date)
            apply(value, fresh: true)
            try? await cache?.put(value, endpoint: Self.endpoint, date: Self.key)
            return true
        } catch .denied(let d) {
            denial = d
            balanceTenths = d.balanceTenths
            return false
        } catch {
            return false
        }
    }

    /// A gated action elsewhere was refused: show the sheet and the balance the server just named.
    public func present(_ d: CreditDenial) {
        denial = d
        balanceTenths = d.balanceTenths
    }

    /// A gated action spent or earned: the counter moves at once, the full overview follows.
    public func didSpend(newBalanceTenths: Int) {
        balanceTenths = newBalanceTenths
    }

    private func showCachedOnce() async {
        guard !loadedCache else { return }
        loadedCache = true
        if overview == nil,
           let hit = await cache?.get(CreditOverview.self, endpoint: Self.endpoint, date: Self.key, maxAge: Self.maxAge) {
            apply(hit.value, fresh: false)
            fetchedAt = hit.fetchedAt
            stale = true
        }
    }

    private func apply(_ value: CreditOverview, fresh: Bool) {
        overview = value
        CreditPay.update(tier: value.tier, gatingEnabled: value.gatingEnabled, balanceTenths: value.balanceTenths,
                         quickPriceTenths: value.prices.first { $0.feature == "QUICK_ANSWER" }?.priceTenths ?? 2)
        balanceTenths = value.balanceTenths
        failed = false
        if fresh {
            stale = false
            fetchedAt = Date()
        }
    }
}
