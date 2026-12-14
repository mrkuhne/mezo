import Foundation
import os

/// mezo-r36n9.458 Task 11 — the Free tier's AI doors (asking Boop, meal recognition) show their price on the button and
/// pay from credit when tapped. `CreditStore` keeps this in step with the overview; the explicit-tap calls read it.
/// Plus and Pro never pay silently: their over-allowance moments go through the unlock sheet.
public enum CreditPay {
    private struct State { var onTap = false; var balance = 0; var quickPrice = 2 }
    private static let state = OSAllocatedUnfairLock(initialState: State())

    /// True when a tap on a priced AI door should spend credit (Free, with the gates on).
    public static var onTap: Bool { state.withLock { $0.onTap } }

    public static func update(tier: String, gatingEnabled: Bool, balanceTenths: Int = 0, quickPriceTenths: Int = 2) {
        state.withLock { $0 = State(onTap: gatingEnabled && tier == "FREE", balance: balanceTenths, quickPrice: quickPriceTenths) }
    }

    /// The refusal a Free question gets when its credit ran out (the stream answers a bare 402).
    static var quickDenial: CreditDenial {
        state.withLock { CreditDenial(reason: "NOT_ENOUGH_CREDIT", feature: "QUICK_ANSWER", priceTenths: $0.quickPrice, balanceTenths: $0.balance) }
    }

    private static let refresher = OSAllocatedUnfairLock<(@Sendable () async -> Void)?>(initialState: nil)

    /// The app hands in how to reload the credit overview (`CreditStore.refresh`); nil clears it.
    public static func setRefresher(_ hook: (@Sendable () async -> Void)?) { refresher.withLock { $0 = hook } }

    /// Reloads the overview, so a refusal is judged on fresh state.
    public static func refresh() async {
        guard let hook = refresher.withLock({ $0 }) else { return }
        await hook()
    }

    /// mezo-r36n9.476 — what a bare stream 402 means once the overview is fresh: the unlock sheet only when Free really
    /// lacks the credit. A stale tier (the app did not offer to pay) answers nil: asking again now works.
    static func refusal() -> CreditDenial? {
        state.withLock { s in
            guard s.onTap, s.balance < s.quickPrice else { return nil }
            return CreditDenial(reason: "NOT_ENOUGH_CREDIT", feature: "QUICK_ANSWER", priceTenths: s.quickPrice, balanceTenths: s.balance)
        }
    }

    /// `true` or nil — a request field that is left out unless it pays.
    public static var flag: Bool? { onTap ? true : nil }
}

/// The chat question body (`sendMessage` and the stream), with Free's pay flag.
struct ChatSendBody: Encodable {
    let content: String
    let mode: String
    var photoIds: [String]? = nil
    var fileId: String? = nil
    var payWithCredit: Bool? = CreditPay.flag
}

extension CreditOverview {
    /// The price a Free AI door shows on its button (`QUICK_ANSWER`, `BASE_AI`), nil on every other tier.
    public func doorPrice(_ feature: String) -> Int? {
        guard gatingEnabled, tier == "FREE" else { return nil }
        return prices.first { $0.feature == feature }?.priceTenths
    }
}
