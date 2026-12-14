import Foundation

// mezo-r36n9.458: the credit overview the counter, Keretem and the unlock sheet read. Enums travel as plain strings
// (the RawJSONClient rule): a feature or reason the server adds later is shown or hidden, never a decoding failure.

/// Credits are integer tenths on the wire; on screen one decimal with a Hungarian comma: 124 → "12,4".
public func creditText(_ tenths: Int) -> String {
    let sign = tenths < 0 ? "−" : ""
    let v = abs(tenths)
    return "\(sign)\(v / 10),\(v % 10)"
}

/// A renewal or reset day (yyyy-MM-dd) as he reads it after „Megújul”: „jan. 14-én”.
public func creditDay(_ iso: String) -> String? {
    let parts = iso.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
    let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
    let suffix = ["", "jén", "án", "án", "én", "én", "án", "én", "án", "én", "én", "én", "én", "án", "én", "én", "án",
                  "én", "án", "én", "án", "én", "én", "án", "én", "én", "án", "én", "án", "én", "án", "én"]
    return "\(months[parts[1] - 1]) \(parts[2])-\(suffix[parts[2]])"
}

public struct CreditAllowance: Codable, Sendable, Equatable {
    public let feature: String
    public let used: Int
    /// -1 = unlimited, 0 = not in this tier.
    public let total: Int
    public let resetsOn: String?
    public init(feature: String, used: Int, total: Int, resetsOn: String?) {
        self.feature = feature; self.used = used; self.total = total; self.resetsOn = resetsOn
    }
    public var unlimited: Bool { total < 0 }
    public var left: Int { total < 0 ? Int.max : max(0, total - used) }
}

public struct CreditPrice: Codable, Sendable, Equatable {
    public let feature: String
    public let priceTenths: Int
}

public struct CreditTierRow: Codable, Sendable, Equatable {
    public let tier: String
    public let priceHuf: Int
    public let grantTenths: Int
    public let ceilingTenths: Int
    public let allowance: [String: Int]
    public let councilDaysPerWeek: Int?
    public let nightSearchDaysPerWeek: Int?
}

public struct CreditOverview: Codable, Sendable, Equatable {
    public let tier: String
    public let comped: Bool
    public let renewsOn: String?
    public let balanceTenths: Int
    public let debtTenths: Int?
    public let nextGrantTenths: Int
    public let ceilingTenths: Int
    public let gatingEnabled: Bool
    public let storeEnabled: Bool
    public let packTenths: Int
    public let allowances: [CreditAllowance]
    public let prices: [CreditPrice]
    public let tiers: [CreditTierRow]

    public func allowance(_ feature: String) -> CreditAllowance? { allowances.first { $0.feature == feature } }
    public func price(_ feature: String) -> Int? { prices.first { $0.feature == feature }?.priceTenths }
}

/// Why a gated action was refused (HTTP 402): `ALLOWANCE_USED`, `NOT_ENOUGH_CREDIT` or `TIER_REQUIRED`.
public struct CreditDenial: Codable, Sendable, Equatable, Error {
    public let reason: String
    public let feature: String?
    public let priceTenths: Int
    public let balanceTenths: Int
    public init(reason: String, feature: String?, priceTenths: Int, balanceTenths: Int) {
        self.reason = reason; self.feature = feature; self.priceTenths = priceTenths; self.balanceTenths = balanceTenths
    }
    public var needsCredit: Bool { reason == "NOT_ENOUGH_CREDIT" }
}

/// A credit call's failure: the server's typed refusal, or the plain fetch failure.
public enum CreditError: Error, Equatable, Sendable {
    case denied(CreditDenial)
    case fetch(PlanFetchError)
}
