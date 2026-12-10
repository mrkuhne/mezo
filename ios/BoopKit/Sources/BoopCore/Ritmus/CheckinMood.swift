import Foundation

/// Boop's mood on the check-in summary (mezo-r36n9.340 spec §5.7): the state the answers add up to, picked by priority
/// (first match wins), with a title and one „why" sentence built from the deciding answers. Pure; no model call.
public enum CheckinMood: String, CaseIterable, Sendable {
    case fajos, feszult, kimerult, kodos, lehangolt, ehes, sovargo, izomlazas, almos,
         ragyogo, lenduletes, nyugodt, elegedett, kapcsolodo, kiegyensulyozott

    public var title: String {
        switch self {
        case .fajos: "Fájós nap"
        case .feszult: "Feszült vagy"
        case .kimerult: "Lemerültél"
        case .kodos: "Ködös a fejed"
        case .lehangolt: "Borús hangulat"
        case .ehes: "Korog a gyomrod"
        case .sovargo: "Nasira vágysz"
        case .izomlazas: "Izomlázas vagy"
        case .almos: "Álmos vagy"
        case .ragyogo: "Ragyogó formában"
        case .lenduletes: "Lendületben vagy"
        case .nyugodt: "Nyugodt vagy"
        case .elegedett: "Jó napod volt"
        case .kapcsolodo: "Jó volt emberek közt"
        case .kiegyensulyozott: "Kiegyensúlyozott"
        }
    }

    /// The state for one check-in: `values` by item id (pain's intensity separately), `slot` its slot id. Izomláz and
    /// kipihentség count only in the morning (`06:30`), the day's balance and connection only in the evening (`20:00`).
    public static func pick(values v: [String: Int], painIntensity: Int?, slot: String) -> CheckinMood {
        let morning = slot == "06:30", evening = slot == "20:00"
        if let p = painIntensity, p >= 5 { return .fajos }
        if let s = v["stress"], s >= 7 { return .feszult }
        if let e = v["energy"], let b = v["body"], e <= 3, b <= 4 { return .kimerult }
        if let m = v["mental"], m <= 3 { return .kodos }
        if let m = v["mood"], m <= 3 { return .lehangolt }
        if let h = v["hunger"], h >= 8 { return .ehes }
        if let c = v["craving"], c >= 7 { return .sovargo }
        if morning, let s = v["soreness"], s >= 6 { return .izomlazas }
        if morning, let r = v["rested"], r <= 3 { return .almos }
        if let e = v["energy"], let m = v["mood"], let s = v["stress"], e >= 8, m >= 8, s <= 3 { return .ragyogo }
        if let e = v["energy"], let mo = v["motivation"], e >= 7, mo >= 7 { return .lenduletes }
        if evening, let d = v["day"], d >= 8 { return .elegedett }
        if evening, let c = v["connection"], c >= 8 { return .kapcsolodo }
        if let s = v["stress"], let m = v["mood"], s <= 3, m >= 6 { return .nyugodt }
        return .kiegyensulyozott
    }

    /// The line under the title: the deciding answers, plus how one compares to its week average when that differs by at
    /// least a point. `painRegions` / `cravingKinds` are the wire ids; `weekAverage` by item id (absent = too few days).
    public static func why(mood: CheckinMood, values v: [String: Int], painIntensity: Int?, painRegions: [String] = [],
                           cravingKinds: [String] = [], weekAverage: [String: Double] = [:]) -> String {
        func n(_ key: String) -> String { v[key].map(numbered) ?? "–" }
        func compared(_ key: String) -> String {
            guard let now = v[key], let avg = weekAverage[key], abs(Double(now) - avg) >= 1 else { return "" }
            let word = Double(now) > avg ? "magasabb" : "alacsonyabb"
            return ", \(word) a heti \(numbered(Int(avg.rounded()))) átlagodnál"
        }
        switch mood {
        case .fajos:
            let labels = painRegions.compactMap { id in CheckInQuestions.painRegions.first { $0.id == id }?.label.lowercased() }
            let where_ = labels.isEmpty ? "Fáj valami" : "Fáj: \(labels.joined(separator: ", "))"
            return "\(where_) (\(painIntensity.map(String.init) ?? "–")) — ma ehhez igazítanám a terhelést."
        case .feszult: return "\(n("stress")) feszültség\(compared("stress"))."
        case .kimerult: return "\(n("energy")) energia és fáradt test — ma kíméld magad."
        case .kodos: return "\(n("mental")) fejtisztaság\(compared("mental"))."
        case .lehangolt: return "\(n("mood")) hangulat. Nem kell ma mindent megoldani."
        case .ehes: return "\(n("hunger")) éhség\(compared("hunger"))."
        case .sovargo:
            let kind = cravingKinds.first.flatMap { ["EDES": "Édesre", "SOS": "Sósra", "ZSIROS": "Zsírosra"][$0] }
            return "\(kind ?? "Valamire") vágysz (\(v["craving"].map(String.init) ?? "–"))\(compared("craving"))."
        case .izomlazas: return "\(n("soreness")) izomláz — a mai mozgást ehhez igazítanám."
        case .almos: return "\(n("rested")) kipihentség — rövid lehetett az éjszaka."
        case .ragyogo: return "\(n("energy")) energia, \(n("mood")) hangulat, alig feszültség."
        case .lenduletes: return "\(n("energy")) energia és \(n("motivation")) motiváció — jó pillanat a nehéz dolgokra."
        case .nyugodt: return "\(n("stress")) feszültség és jó hangulat."
        case .elegedett: return "A nap mérlege \(v["day"].map(String.init) ?? "–")\(compared("day"))."
        case .kapcsolodo: return "\(n("connection")) kapcsolódás\(compared("connection"))."
        case .kiegyensulyozott:
            return weekAverage.isEmpty ? "Ma semmi nem lóg ki a válaszaid közül."
                : "Minden válaszod a szokásos sávodban van."
        }
    }

    /// "7-es", "3-as", "5-ös", "6-os" — a 1–10 answer with its Hungarian suffix.
    public static func numbered(_ n: Int) -> String {
        let suffix = switch n {
        case 3, 8: "as"
        case 5: "ös"
        case 6: "os"
        default: "es" // 1, 2, 4, 7, 9, 10
        }
        return "\(n)-\(suffix)"
    }
}
