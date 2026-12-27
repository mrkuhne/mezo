import SwiftUI
import BoopCore
import BoopDesign

// One dimension of a score in full (mezo-r36n9.199, shared by the recipe's and the meal's page since mezo-r36n9.227):
// the drawer over the blurred page. MIT MÉR (fixed copy) · MIÉRT ENNYI (the AI paragraph, else the engine's sentence) · A SZÁMOK (the
// envelope's own payload) · HONNAN JÖN (per-ingredient, computed on the server) · ÍGY JAVÍTHATÓ (tips for this one).

/// What was scored: it picks the drawer's wording.
enum ScoreSubject {
    case recipe, meal, food

    private var name: String { switch self { case .recipe: "a recept"; case .meal: "az étkezés"; case .food: "az étel" } }
    var weakest: String { "\(name) leggyengébb pontja" }
    var strongest: String { "\(name) legerősebb pontja" }
    /// How much of it the dimension could see, 0…1.
    func seen(_ coverage: Double) -> String {
        "\(self == .recipe ? "az adag" : self == .food ? "az étel adatainak" : "a tányér") \(Int((coverage * 100).rounded()))%-át láttam"
    }
    /// Names, numbers and points go under each other at the accessibility text sizes; the recipe's drawer keeps its rows.
    func stacks(_ size: DynamicTypeSize) -> Bool { self == .meal && size.isAccessibilitySize }
    func measures(_ id: String) -> String { self == .meal ? mealDimensionMeasures(id) : recipeDimensionMeasures(id) }
}

/// Why a dimension got its points: the server's sentence. A degraded one keeps the server's reason on a meal and the
/// fixed line on a recipe; one the score does not have says what is missing.
func scoreDimensionWhy(_ e: DimensionEntry, subject: ScoreSubject) -> String {
    switch (subject, e.dimension) {
    case (.meal, nil):
        "Ennél az étkezésnél még nincs pontszám erre a szempontra — akkor jelenik meg, ha az étkezés pontozása megérkezik."
    case (.meal, let d?): d.detail
    case (.recipe, let d?) where d.points != nil: d.detail
    case (.recipe, _): "Még tanulom: ennél a receptnél nincs elég adat hozzá, a pontszám nélküle számol."
    case (.food, let d?) where d.points != nil:
        d.detail.trimmingCharacters(in: .whitespaces).isEmpty ? "Az étel címkéjének számaiból számoltam." : d.detail
    case (.food, _): "Még tanulom: ennél az ételnél nincs elég adat hozzá, a pontszám nélküle számol."
    }
}

/// A macro's share of the energy. It is a whole percent on the wire (31 = 31%); `fraction` is the bar's 0…1.
func macroShare(_ percent: Double) -> (text: String, fraction: Double) {
    ("\(Int(percent.rounded()))%", percent / 100)
}

/// What each template dimension measures — fixed copy, the same for every recipe.
func recipeDimensionMeasures(_ id: String) -> String {
    switch id {
    case "macro": "Hogyan oszlik meg egy adag energiája fehérje, szénhidrát és zsír között a célarányaidhoz képest. A több fehérje nem jár levonással."
    case "micro": "Mennyi rost jut egy adagba az étkezésre eső keretből."
    case "who": "A WHO ajánlásai szerint: a cukor legfeljebb az energia 10%-a legyen, a só pedig férjen bele az étkezésre jutó keretbe."
    case "fat_quality": "Mennyi a telített zsír: legfeljebb az energia 10%-a legyen, és a zsírnak minél kisebb része legyen telített."
    case "nova": "A kalóriák mekkora része jön alig feldolgozott alapanyagból, és mennyi ultra-feldolgozott tételből."
    case "plant_diversity": "Hány különböző növényi csoport van a receptben — a cél legalább három."
    case "energy_density": "Hány kcal jut 100 grammra: a kisebb sűrűségű étel jobban laktat ugyanannyi kalóriából."
    case "portion": "Egy adag mekkora része az étkezésre jutó keretnek — túl nagy vagy túl kicsi-e."
    default: "Egy szempont a recept pontszámában."
    }
}

/// „0,9 g só" / „300 kcal".
func contributorAmount(_ c: Contributor) -> String {
    let noun = ["salt": " só", "sugar": " cukor", "saturated_fat": " telített zsír", "fiber": " rost"][c.nutrient] ?? ""
    return "\(huNumber((c.amount * 10).rounded() / 10)) \(c.unit)\(noun)"
}

