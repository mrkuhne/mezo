import Foundation
import Observation
import os
#if canImport(StoreKit)
import StoreKit
#endif

/// One App Store product as the tier chooser shows it (the price is the App Store's localised one).
public struct StoreProduct: Sendable, Equatable, Identifiable {
    public let id: String
    public let displayPrice: String
    /// The 7-day trial (Plus's introductory offer) is still open to this Apple account.
    public let introOffer: Bool

    public init(id: String, displayPrice: String, introOffer: Bool) {
        self.id = id; self.displayPrice = displayPrice; self.introOffer = introOffer
    }
}

/// A verified transaction waiting for the server: its JWS, and the StoreKit `finish()` to call once it is applied.
public struct StorePurchase: Sendable {
    public let jws: String
    public let finish: @Sendable () async -> Void

    public init(jws: String, finish: @escaping @Sendable () async -> Void) { self.jws = jws; self.finish = finish }
}

/// StoreKit behind a seam (mezo-r36n9.458 Task 11), so the purchase flow is testable without the App Store.
public protocol StoreBackend: Sendable {
    func products(_ ids: [String]) async throws -> [StoreProduct]
    /// `nil` = cancelled or waiting for approval (Ask to Buy): nothing to apply.
    func purchase(_ id: String, accountToken: UUID) async throws -> StorePurchase?
    /// Syncs with the App Store and returns the current verified entitlements.
    func restore() async throws -> [StorePurchase]
}

/// Buys tiers and credit packs. Every verified transaction goes to the server first (`post`), is finished only after
/// the server applied it — an unfinished one is redelivered by StoreKit, so nothing paid is ever lost — and then the
/// credit counter re-reads.
@MainActor @Observable
public final class StorePurchaser {
    public static let plus = "boop.plus.monthly"
    public static let pro = "boop.pro.monthly"
    public static let pack = "boop.credit.40"
    public static let all = [plus, pro, pack]

    public private(set) var products: [StoreProduct] = []
    public private(set) var busy: String?
    /// The last purchase reached the App Store but not the server; it is retried on the next launch.
    public private(set) var failed = false

    private let backend: StoreBackend
    private let userId: UUID
    private let post: @Sendable (String) async throws -> Void
    private let refresh: @Sendable () async -> Void
    private let log = Logger(subsystem: "io.mrkuhne.boop", category: "store")

    public init(backend: StoreBackend, userId: UUID,
                post: @escaping @Sendable (String) async throws -> Void,
                refresh: @escaping @Sendable () async -> Void) {
        self.backend = backend; self.userId = userId; self.post = post; self.refresh = refresh
    }

    public func product(_ id: String) -> StoreProduct? { products.first { $0.id == id } }

    public func load() async {
        do { products = try await backend.products(Self.all) } catch {
            log.info("store products failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// True when the purchase is applied on the server.
    @discardableResult
    public func buy(_ id: String) async -> Bool {
        guard busy == nil else { return false }
        busy = id
        defer { busy = nil }
        do {
            guard let purchase = try await backend.purchase(id, accountToken: userId) else { return false }
            return await apply([purchase])
        } catch {
            log.info("store purchase failed: \(String(describing: error), privacy: .public)")
            failed = true
            return false
        }
    }

    public func restore() async {
        do { _ = await apply(try await backend.restore()) } catch {
            log.info("store restore failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Hands transactions StoreKit delivered outside a tap (renewals, Ask to Buy, an earlier unfinished one).
    public func deliver(_ purchase: StorePurchase) async { _ = await apply([purchase]) }

    private func apply(_ purchases: [StorePurchase]) async -> Bool {
        var all = true
        for p in purchases {
            do {
                try await post(p.jws)
                await p.finish()
            } catch {
                all = false
                failed = true
            }
        }
        if all { failed = false }
        await refresh()
        return all
    }
}

#if canImport(StoreKit)
/// StoreKit 2: products, a purchase tied to his account (`appAccountToken` = user id), `AppStore.sync()` for restore.
public struct StoreKitBackend: StoreBackend {
    public init() {}

    public func products(_ ids: [String]) async throws -> [StoreProduct] {
        var out: [StoreProduct] = []
        for p in try await Product.products(for: ids) {
            let trial = await (p.subscription?.isEligibleForIntroOffer ?? false) && p.subscription?.introductoryOffer != nil
            out.append(StoreProduct(id: p.id, displayPrice: p.displayPrice, introOffer: trial))
        }
        return out
    }

    public func purchase(_ id: String, accountToken: UUID) async throws -> StorePurchase? {
        guard let product = try await Product.products(for: [id]).first else { return nil }
        switch try await product.purchase(options: [.appAccountToken(accountToken)]) {
        case .success(let result): return Self.verified(result)
        default: return nil
        }
    }

    public func restore() async throws -> [StorePurchase] {
        try await AppStore.sync()
        var out: [StorePurchase] = []
        for await result in Transaction.currentEntitlements {
            if let p = Self.verified(result) { out.append(p) }
        }
        return out
    }

    /// Transactions that arrive on their own (renewals, Ask to Buy, unfinished ones); call once, off the launch path.
    public static func updates(_ deliver: @escaping @Sendable (StorePurchase) async -> Void) -> Task<Void, Never> {
        Task.detached(priority: .background) {
            for await result in Transaction.updates {
                if let p = verified(result) { await deliver(p) }
            }
        }
    }

    static func verified(_ result: VerificationResult<Transaction>) -> StorePurchase? {
        guard case .verified(let tx) = result else { return nil }
        return StorePurchase(jws: result.jwsRepresentation) { await tx.finish() }
    }
}
#endif
