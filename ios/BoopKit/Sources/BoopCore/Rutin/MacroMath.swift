import Foundation

/// The diet-style step's numbers on the phone (mezo-r36n9.339): a mirror of the server's goal engine
/// (`GoalEvaluationService.macros`) and `MacroStyleRule`, so the step shows at once and offline. The server's preview
/// replaces these when it answers.
public enum MacroMath {
    public static let styles = ["balanced", "high_protein", "high_carb", "low_carb", "keto", "custom"]
    static let fatFloor = 0.6, proteinFloor = 1.6, ketoCap = 50.0, proteinCap = 2.6

    /// Fat share of kcal per style — the server's preset shares.
    public static func fatShare(_ style: String, fatPctX10: Int?) -> Double {
        switch style {
        case "high_protein": 0.25
        case "high_carb": 0.22
        case "low_carb": 0.40
        case "low_fat": 0.20
        case "custom": Double(fatPctX10 ?? 300) / 1000
        default: 0.275
        }
    }

    /// Protein · carbohydrate · fat grams for a day's kcal; `tight` when the kcal could not carry the style
    /// (carbohydrate squeezed to nothing, or under 1 g/kg outside keto).
    public static func split(style: String, kcal: Double, weightKg w: Double, proteinGkgX10: Int,
                             fatPctX10: Int?) -> (p: Double, c: Double, f: Double, tight: Bool) {
        var p = min(Double(proteinGkgX10) / 10 * w, proteinCap * w)
        let floorF = fatFloor * w, floorP = min(proteinFloor * w, p)
        var f: Double, c: Double
        if style == "keto" {
            c = min(ketoCap, max(0, (kcal - 4 * p - 9 * floorF) / 4))
            f = max((kcal - 4 * p - 4 * c) / 9, floorF)
        } else {
            f = max(kcal * fatShare(style, fatPctX10: fatPctX10) / 9, floorF)
            c = (kcal - 4 * p - 9 * f) / 4
        }
        var squeezed = false
        if c < 0 || 4 * p + 4 * c + 9 * f > kcal + 0.5 {
            squeezed = true; c = 0
            f = max(floorF, (kcal - 4 * p) / 9)
            p = max(floorP, (kcal - 9 * f) / 4)
        }
        let tight = squeezed || (style == "keto" ? c < ketoCap - 0.5 : c < w)
        return (p, c, f, tight)
    }

    /// The recommended style: heavy sport → high_carb; cut with gym, or building on four gym days → high_protein;
    /// else balanced. Keto and low_carb are never recommended.
    public static func recommend(goal: String, gymDays: Int, intenseSportDays: Int, sportDays: Int) -> String {
        if intenseSportDays >= 3 || sportDays >= 5 { return "high_carb" }
        if goal == "cut" && gymDays >= 1 { return "high_protein" }
        if (goal == "lean_bulk" || goal == "bulk") && gymDays >= 4 { return "high_protein" }
        return "balanced"
    }

    /// Protein g/kg ×10: cut 22 · maintain 18 · building 20; +2 with three gym days, −2 with sport and no gym;
    /// high_protein +3; within 16…26.
    public static func proteinGkgX10(goal: String, gymDays: Int, sportDays: Int, style: String) -> Int {
        var base = goal == "cut" ? 22 : goal == "maintain" ? 18 : 20
        if gymDays >= 3 { base += 2 } else if gymDays == 0 && sportDays > 0 { base -= 2 }
        if style == "high_protein" { base += 3 }
        return max(16, min(26, base))
    }
}
