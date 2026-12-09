import Foundation

/// The food settings the Rutin approve writes, as pure rules (`mezo-r36n9.317`).
public enum RutinFood {
    /// Words that name a supplement kind in his own pantry names (Hungarian and English, lower-cased).
    static let aliases: [String: [String]] = [
        "creatine": ["kreatin", "creatine"],
        "vitd": ["d-vitamin", "d vitamin", "vitamin d", "d3", "d₃", "kolekalciferol", "cholecalciferol"],
        "omega3": ["omega-3", "omega 3", "omega3", "halolaj", "fish oil", "epa", "dha"],
        "caffeine": ["koffein", "caffeine"],
    ]

    /// He already takes this kind: one of his supplement names carries one of its words (final review C2).
    public static func alreadyTakes(_ key: String, names: [String]) -> Bool {
        guard let words = aliases[key] else { return false }
        return names.contains { name in
            let n = name.lowercased()
            return words.contains { w in
                // short tokens (d3, epa, dha) only as a whole word, so „Kreatin" never matches „epa"
                if w.count <= 3 {
                    return n.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "₃" }).contains { String($0) == w }
                }
                return n.contains(w)
            }
        }
    }

    /// The sensitivities the wizard offers as chips (EU-14 keys), in the order shown.
    public static let offered = ["milk", "gluten", "nuts", "eggs", "fish", "soybeans", "peanuts", "sesame"]

    /// His profile after the step: what he ticked, at the level it already had (a new one is „kerülöm", lactose an
    /// intolerance); an offered key he unticked goes; anything the wizard does not offer stays as it was.
    public static func sensitivity(current: RutinSensitivity?, excluded: [String]) -> RutinSensitivity {
        let now = current?.items ?? []
        var items = now.filter { !offered.contains($0.key.lowercased()) || excluded.contains($0.key.lowercased()) }
        let have = Set(items.map { $0.key.lowercased() })
        for key in offered where excluded.contains(key) && !have.contains(key) {
            items.append(.init(key: key, level: key == "milk" ? "intolerance" : "avoid"))
        }
        return RutinSensitivity(items: items, novaRule: current?.novaRule ?? .init(enabled: false, maxLevel: 4))
    }

    /// Only what differs from the reference is sent; a value put back to the reference clears his own (`value` nil).
    public static func overrides(values: [String: Double], reference: [String: Double], own: Set<String>) -> [RutinGoalOverride] {
        values.keys.sorted().compactMap { key in
            guard let value = values[key], let ref = reference[key] else { return nil }
            if abs(value - ref) > 0.0001 { return RutinGoalOverride(key: key, value: value) }
            return own.contains(key) ? RutinGoalOverride(key: key, value: nil) : nil
        }
    }
}

/// The four supplements Boop offers (spec §5b): the day's amount in the supplement's own unit and the most one dose
/// may hold. `RutinSupplement.gramsPerDay` carries the amount in `unit`.
public struct RutinSupplementKind: Equatable, Sendable {
    public let key: String
    public let unit: String
    public let standard: Double
    public let min: Double
    public let max: Double
    public let step: Double
    /// The most a single dose may hold.
    public let cap: Double
    public let defaultOn: Bool

    public static let all = [
        RutinSupplementKind(key: "creatine", unit: "g", standard: 5, min: 3, max: 20, step: 1, cap: 5, defaultOn: true),
        RutinSupplementKind(key: "vitd", unit: "µg", standard: 25, min: 15, max: 100, step: 5, cap: 100, defaultOn: true),
        RutinSupplementKind(key: "omega3", unit: "mg", standard: 500, min: 250, max: 2000, step: 250, cap: 2000, defaultOn: true),
        RutinSupplementKind(key: "caffeine", unit: "mg", standard: 200, min: 100, max: 400, step: 50, cap: 200, defaultOn: false)]

    /// „2,5 g" · „200 mg".
    public static func doseText(_ amount: Double, unit: String) -> String {
        let n = amount == amount.rounded() ? String(Int(amount)) : String(format: "%.1f", amount).replacingOccurrences(of: ".", with: ",")
        return "\(n) \(unit)"
    }
}
