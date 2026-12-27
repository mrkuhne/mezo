import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.458 spec §5.2 — Keretem: the tier and its renewal, the balance as a ring against the ceiling with the
/// next grant ghosted in, what is still left, what one credit buys, and the two actions at the bottom. Ported from the
/// approved spike (`FKeretem`), on the live overview.
enum KeretemPage {

    static func why(_ d: CreditDenial) -> String {
        let what = d.feature.flatMap(KeretemLabels.label(for:)) ?? "Ez"
        return d.needsCredit
            ? "\(what): \(creditText(d.priceTenths)) kredit kellene, most \(creditText(d.balanceTenths)) van."
            : "\(what) a mostani keretedben elfogyott."
    }

// MARK: meters

    nonisolated static func today() -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        let d = c.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", d.year ?? 2026, d.month ?? 1, d.day ?? 1)
    }

}

/// `CreditDenial` as a sheet item.
struct DenialBox: Identifiable {
    let denial: CreditDenial
    var id: String { "\(denial.reason)-\(denial.feature ?? "")-\(denial.priceTenths)" }
}

