import Foundation
import BoopCore

// ATLAS · Porcelán — Étel · többi (Átépítés 16, `mezo-r36n9.421.62`): what the two food-setting sheets say, as pure
// values. The numbers and the saving stay in `DietSettingsModel` and `RhythmModel`; these only word them.

/// One macro of the previewed day: its grams and its share of the macro calories.
struct PDietMacro: Equatable {
    let macro: DayMacro
    let name: String
    let grams: Int
    let percent: Int
    /// 0…1, for the bar.
    let share: Double
}

/// The macros of a preview in the app's one order (#303: carbohydrate, protein, fat). The shares are of the macros'
/// own calories (4 · 4 · 9), as today's sheet counts them.
func pDietMacros(_ p: DietPreview) -> [PDietMacro] {
    let kcal = Double(p.proteinG * 4 + p.carbsG * 4 + p.fatG * 9)
    func one(_ macro: DayMacro, _ name: String, _ grams: Int, _ perGram: Int) -> PDietMacro {
        let share = kcal > 0 ? Double(grams * perGram) / kcal : 0
        return PDietMacro(macro: macro, name: name, grams: grams, percent: Int((share * 100).rounded()), share: share)
    }
    return [one(.carbs, "szénhidrát", p.carbsG, 4), one(.protein, "fehérje", p.proteinG, 4), one(.fat, "zsír", p.fatG, 9)]
}

/// The one line under the previewed day: is it live, only a preview, or still being counted.
func pDietStatus(current: Bool, dirty: Bool) -> String {
    guard current else { return "Számolom az új értékeket…" }
    return dirty ? "Előnézet: mentésre válik élessé." : "Ezt a célt adja most a beállításod."
}

/// The whole preview for VoiceOver.
func pDietSpoken(_ p: DietPreview, current: Bool, dirty: Bool) -> String {
    "Mai célod \(p.kcal) kilokalória: "
        + pDietMacros(p).map { "\($0.name) \($0.grams) gramm, \($0.percent) százalék" }.joined(separator: ", ")
        + ". " + pDietStatus(current: current, dirty: dirty)
}

/// The Rutin's own split in one line: „Kiegyensúlyozott, 1,8 g fehérje testsúlykilónként".
func pDietRutinTitle(preset: String?, proteinGkgX10: Int?) -> String {
    let style = rtStyleName(preset ?? "balanced")
    guard let g = proteinGkgX10 else { return style }
    return style + ", " + String(format: "%.1f", Double(g) / 10).replacingOccurrences(of: ".", with: ",") + " g fehérje a testsúlyod minden kilójára"
}

/// Why it is not changed here: the protein is named only when the Rutin really holds it.
func pDietRutinLine(proteinGkgX10: Int?) -> String {
    (proteinGkgX10 == nil ? "Az arányt" : "Az arányt és a fehérjét")
        + " a Rutinban választod: ahhoz igazodik a heti menü és minden napi cél."
}

/// 2500 → „2,5 liter", 3000 → „3 liter", 2550 → „2,55 liter": the exact stored value, never rounded away.
func pWaterLiters(ml: Int) -> String {
    var text = String(format: "%.3f", Double(ml) / 1000)
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text.replacingOccurrences(of: ".", with: ",") + " liter"
}
