import Foundation
import Testing
import BoopCore
@testable import Boop

/// The logged meal's headline, summary and points (mezo-r36n9.227): the first text that says something wins, and
/// nothing is invented when there is no score.
@MainActor
struct MealScoreLogicTests {
    private func meal(score: Double?, breakdown: MealBreakdown? = nil) -> BoopCore.Meal {
        BoopCore.Meal(id: UUID(), slot: "dinner", loggedAt: Date(), mealDate: "2026-11-29", title: "Étel",
                      macros: Macros(kcal: 500, p: 30, c: 50, f: 15), score: score, breakdown: breakdown)
    }

    private func envelope(tagline: String?, dimensions: [ScoreDimension] = []) -> MealBreakdown {
        MealBreakdown(value: 0.6, confidence: 1, tagline: tagline, summary: "Az étkezésé", dimensions: dimensions)
    }

    private func dimension(_ id: String, _ score: Double, weight: Double = 0.1) -> ScoreDimension {
        ScoreDimension(id: id, label: "Fat quality", weight: weight, score: score, detail: "")
    }

    @Test func verdictAndSummary_takeTheFirstNonBlankText() {
        let m = meal(score: 0.6, breakdown: envelope(tagline: "Az étkezésé"))
        #expect(mealVerdict(m, coach: MealCoach(mealId: m.id, tagline: "Atlasé", summary: " ")) == "Atlasé")
        #expect(mealVerdict(m, coach: MealCoach(mealId: m.id, tagline: "  ")) == "Az étkezésé")
        #expect(mealSummary(m, coach: MealCoach(mealId: m.id, summary: " ")) == "Az étkezésé")
        #expect(mealSummary(meal(score: 0.6), coach: nil) == nil)
    }

    @Test func fallbackVerdicts_followTheBands() {
        #expect(mealVerdict(meal(score: 0.80), coach: nil) == "Erős étkezés.")
        #expect(mealVerdict(meal(score: 0.79), coach: nil) == "Jó alap.")
        #expect(mealVerdict(meal(score: 0.60), coach: nil) == "Jó alap.")
        #expect(mealVerdict(meal(score: 0.59), coach: nil) == "Van rajta mit javítani.")
    }

    @Test func withoutAScore_noVerdictIsInvented_andEightTilesStay() {
        let m = meal(score: nil)
        #expect(mealPagePoints(m) == nil && dimensionRow(m).count == 8)
        #expect(mealVerdict(m, coach: nil) == "Ehhez az étkezéshez még nincs pontszám.")
        #expect(mealPagePoints(meal(score: 0.41)) == 41 && dimensionRow(meal(score: 0.41)).count == 8)
    }

    @Test func theMealsOwnPointsWin_thenTheEnvelopes() {
        #expect(mealPagePoints(meal(score: 0.71, breakdown: envelope(tagline: nil))) == 71)
        #expect(mealPagePoints(meal(score: nil, breakdown: envelope(tagline: nil))) == 60)
    }

    @Test func aDimensionTheMealDoesNotShow_isNeverTheWeakestOrStrongest() {
        let m = meal(score: 0.6, breakdown: envelope(tagline: nil, dimensions: [
            dimension("portion", 0.1), dimension("fat_quality", 0.4), dimension("micro", 0.5),
            dimension("nova", 0, weight: 0), dimension("macro", 0.9), dimension("satiety", 1),
        ]))
        let extremes = mealExtremes(m)
        #expect(extremes.weakest == "fat_quality" && extremes.strongest == "macro")
        #expect(dimensionRow(m).first { $0.id == "fat_quality" }?.name == "Zsírminőség")   // never the server's label
    }

    @Test func theCoachsNoteWins_unlessItIsBlank() {
        let d = ScoreDimension(id: "micro", label: "Rost", weight: 0.1, score: 0.5, detail: "", note: "A tárolt")
        let entry = DimensionEntry(id: "micro", name: "Rost", points: 50, dimension: d)
        let id = UUID()
        #expect(mealDimensionNote(entry, coach: MealCoach(mealId: id, dimensionNotes: ["micro": "Atlasé"])) == "Atlasé")
        #expect(mealDimensionNote(entry, coach: MealCoach(mealId: id, dimensionNotes: ["micro": " "])) == "A tárolt")
        #expect(mealDimensionNote(DimensionEntry(id: "nova", name: "", points: nil, dimension: nil), coach: nil) == nil)
    }
}
