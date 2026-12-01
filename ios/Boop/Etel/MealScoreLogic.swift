import Foundation
import BoopCore

// What the logged meal's page says about its score (mezo-r36n9.227, spec §4). Nothing here invents a verdict: a meal
// without a score says so.

/// The first text that is more than white space.
private func firstNonBlank(_ texts: String?...) -> String? {
    texts.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
}

/// 0…100: the meal's own score, else its envelope's; nil = not scored.
func mealPagePoints(_ meal: BoopCore.Meal) -> Int? {
    mealPoints(meal) ?? meal.breakdown.map { Int(($0.value * 100).rounded()) }
}

/// The headline: Boop's, else the envelope's, else the score's band.
func mealVerdict(_ meal: BoopCore.Meal, coach: MealCoach?) -> String {
    if let text = firstNonBlank(coach?.tagline, meal.breakdown?.tagline) { return text }
    guard let points = mealPagePoints(meal) else { return "Ehhez az étkezéshez még nincs pontszám." }
    return points >= 80 ? "Erős étkezés." : points >= 60 ? "Jó alap." : "Van rajta mit javítani."
}

/// The sentences under the headline; nil = there are none.
func mealSummary(_ meal: BoopCore.Meal, coach: MealCoach?) -> String? {
    firstNonBlank(coach?.summary, meal.breakdown?.summary)
}

/// The weakest and the strongest of the dimensions the page shows.
func mealExtremes(_ meal: BoopCore.Meal) -> (weakest: String?, strongest: String?) {
    dimensionExtremes(dimensionRow(meal).compactMap(\.dimension))
}

/// Boop's note on a dimension, else the envelope's.
func mealDimensionNote(_ entry: DimensionEntry, coach: MealCoach?) -> String? {
    firstNonBlank(coach?.dimensionNotes[entry.id], entry.dimension?.note)
}

/// The VoiceOver text of the rosette.
func mealRosetteLabel(_ points: Int?) -> String {
    points.map { "Az étkezés pontszáma \($0)" } ?? "Az étkezésnek még nincs pontszáma"
}

/// The drawer open over the meal's page.
enum MealDrawer: Identifiable {
    case dimension(DimensionEntry), glucose

    var id: String {
        switch self {
        case .dimension(let entry): entry.id
        case .glucose: "glucose"
        }
    }
}
