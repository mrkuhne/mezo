import Foundation
import BoopCore

/// mezo-r36n9.421.24 — the Keretem, tier chooser and pack rules both looks read (moved out of `KeretemPage` and
/// `SzintValaszto` unchanged, so the old and the Porcelán screens never disagree about a price, a meter or a name).
@MainActor
enum KeretemRules {
    /// „Pro”, „Plus”, „Free” — the tier as the screens write it.
    static func tierName(_ tier: String) -> String { tier.prefix(1) + tier.dropFirst().lowercased() }

    /// A forint amount with the Hungarian grouping („16 990”).
    static func huf(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }

    /// Keretem's title: the tier and its monthly price („Pro · 16 990 Ft / hó”), the tier alone when it is free, and
    /// „Keretem” before the overview has loaded.
    static func title(_ o: CreditOverview?) -> String {
        guard let o else { return "Keretem" }
        let name = tierName(o.tier)
        guard let price = monthlyPrice(o) else { return name }
        return "\(name) · \(price)"
    }

    /// „16 990 Ft / hó” for a paid tier, nil for Free.
    static func monthlyPrice(_ o: CreditOverview) -> String? {
        guard let row = o.tiers.first(where: { $0.tier == o.tier }), row.priceHuf > 0 else { return nil }
        return "\(huf(row.priceHuf)) Ft / hó"
    }

    /// The meters „Ami még maradt” shows, in `KeretemLabels.order`.
    static func meters(_ o: CreditOverview) -> [CreditAllowance] {
        KeretemLabels.order.compactMap { f in
            guard let a = o.allowance(f), KeretemLabels.label(for: f) != nil else { return nil }
            // a feature the tier has none of and cannot buy is not a meter („Gyors válasz” on Free is in the price list)
            if a.total == 0 && f != "COUNCIL" && f != "NIGHT_SEARCH" { return nil }
            // unlimited everyday items need no meter
            if a.unlimited && (f == "QUICK_ANSWER" || f == "BASE_AI") { return nil }
            return a
        }
    }

    /// The two background features counted in days a week, with a „+1 ma” extra to buy.
    static func isBackground(_ f: String) -> Bool { f == "COUNCIL" || f == "NIGHT_SEARCH" }

    /// The period a meter counts in.
    static func unit(_ a: CreditAllowance, _ o: CreditOverview) -> String {
        if a.feature == "MA_REFRESH" && o.tier == "FREE" { return "e héten" }
        return KeretemLabels.unit(for: a.feature)
    }

    /// What a background meter says instead of a count.
    static func backgroundValue(_ a: CreditAllowance) -> String {
        a.unlimited ? "minden nap" : (a.total == 0 ? "nincs benne" : "hetente \(a.total)")
    }

    /// The price of one extra evening or night today.
    static func extraPrice(_ a: CreditAllowance, _ o: CreditOverview) -> Int {
        o.price(a.feature) ?? (a.feature == "NIGHT_SEARCH" ? 10 : 5)
    }

    /// The pack's size as a whole number when it is one („40”).
    static func packAmount(_ tenths: Int) -> String { tenths % 10 == 0 ? "\(tenths / 10)" : creditText(tenths) }

    /// The 80 % note's condition: a paid tier that used at least 80 % of its monthly deep answers.
    static func deepNearlyUsed(_ o: CreditOverview) -> Bool {
        guard o.tier != "FREE", let deep = o.allowance("DEEP_ANSWER"), deep.total > 0 else { return false }
        return Double(deep.used) / Double(deep.total) >= 0.8
    }

    /// The App Store product of a tier (Free has none).
    static func productId(_ tier: String) -> String? {
        tier == "PLUS" ? StorePurchaser.plus : tier == "PRO" ? StorePurchaser.pro : nil
    }

    /// A tier's price: the App Store's when it is known, else the server's forint price.
    static func tierPrice(_ row: CreditTierRow, purchaser: StorePurchaser) -> String {
        if let id = productId(row.tier), let p = purchaser.product(id) { return p.displayPrice }
        return row.priceHuf == 0 ? "0 Ft" : "\(huf(row.priceHuf)) Ft"
    }

    /// The renewal terms under the tiers (App Store 3.1.2): the Plus price never breaks across lines.
    static func renewalText(purchaser: StorePurchaser) -> String {
        let plus = (purchaser.product(StorePurchaser.plus)?.displayPrice ?? "6 990 Ft")
            .replacingOccurrences(of: " ", with: "\u{00A0}")
        return "Az előfizetés havonta megújul, amíg le nem mondod az App Store-ban, legalább 24 órával a megújulás előtt. A próbahét után a Plus \(plus) / hó."
    }

    /// The pack's App Store price, with the server's fallback.
    static func packPrice(purchaser: StorePurchaser?) -> String {
        purchaser?.product(StorePurchaser.pack)?.displayPrice ?? "1 990 Ft"
    }
}
