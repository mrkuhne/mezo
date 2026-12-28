import Foundation

/// Which picture stands for a training or a sport (`pc-fig-<scene>-<m|f>`): the day's own muscles decide, then its name,
/// and an unknown day shows a plain lift, an unknown sport the one who ties a shoe.
public enum TrainScene {
    public static let anyWorkout = "suly", anySport = "sport"

    /// One exercise of the day: its muscle key („chest-upper", „lats" …) and how many sets it has.
    public struct Load: Equatable, Sendable {
        public let muscle: String, sets: Int
        public init(muscle: String, sets: Int) { self.muscle = muscle; self.sets = sets }
    }

    /// The scene of a gym day. The muscle with the most sets wins when it has at least two sets in five of the day;
    /// otherwise (a full-body or a mixed day) the name may say it, and if not, it is a plain lift.
    public static func workout(_ loads: [Load], name: String?) -> String {
        var sums: [String: Int] = [:]
        for l in loads { if let s = scene(muscle: l.muscle) { sums[s, default: 0] += max(1, l.sets) } }
        let all = sums.values.reduce(0, +)
        // equal sums: the name decides when it names one of them, else a fixed order, so the picture never flickers
        let named = name.flatMap(scene(dayName:))
        if named == "ugras" { return "ugras" }
        if all > 0, let top = sums.values.max(), top * 5 >= all * 2 {
            let best = sums.filter { $0.value == top }.map(\.key).sorted()
            if let named, best.contains(named) { return named }
            return best[0]
        }
        return named ?? anyWorkout
    }

    /// The scene of a sport. „Jóga" has its own kind since 2026-12-18; an older „other" sport's label may still name it.
    public static func sport(_ kind: SportKind, label: String? = nil) -> String {
        if let l = label.map(fold), l.contains("joga") || l.contains("yoga") { return "joga" }
        return switch kind {
        case .volleyball: "roplabda"
        case .running: "futas"
        case .cross: "cross"
        case .trx: "trx"
        case .bike: "bicikli"
        case .swim: "uszas"
        case .football: "foci"
        case .basketball: "kosar"
        case .tennis: "tenisz"
        case .hike: "tura"
        case .walking: "seta"
        case .yoga: "joga"
        case .skiing, .other: anySport   // no ski picture yet (mezo-r36n9.571): the general sport figure, never another sport's
        }
    }

    static func scene(muscle key: String) -> String? {
        let m = fold(key)
        func has(_ words: String...) -> Bool { words.contains { m.contains($0) } }
        if has("chest", "pec", "mell") { return "mell" }
        if has("tricep", "bicep", "forearm", "brach", "kar") { return "kar" }
        if has("shoulder", "delt", "vall") { return "vall" }
        if has("glute", "far", "abduct") { return "far" }
        if has("quad", "ham", "calf", "calv", "leg", "adduct", "comb", "vadli") { return "lab" }
        if has("back", "lat", "trap", "row", "rhomb", "hat") { return "hat" }
        if has("core", "ab", "oblique", "torzs", "has") { return "torzs" }
        return nil
    }

    /// The first word of the name that means a scene („Push", „Láb · far", „Hát + kar").
    static func scene(dayName: String) -> String? {
        let words = fold(dayName).split { !$0.isLetter }.map(String.init)
        for w in words {
            switch w {
            case "plyo", "plio", "ugras", "jump", "robbanekony": return "ugras"
            case "push", "nyomo", "mell", "chest": return "mell"
            case "pull", "huzo", "hat", "back": return "hat"
            case "vall", "shoulder", "shoulders": return "vall"
            case "legs", "leg", "lower", "lab", "alsotest", "comb", "quad", "quads": return "lab"
            case "far", "glute", "glutes": return "far"
            case "kar", "arm", "arms", "bicepsz", "tricepsz": return "kar"
            case "core", "torzs", "has": return "torzs"
            case "upper", "felsotest": return "vall"
            default: continue
            }
        }
        return nil
    }

    private static func fold(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "hu_HU")).lowercased() }
}
