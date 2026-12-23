import Testing
import BoopCore
@testable import Boop

/// Étel · többi in Porcelán (Átépítés 16, `mezo-r36n9.421.62`): what the food-setting sheets say.
struct PEtelTobbiTests {
    private let day = DietPreview(kcal: 2650, proteinG: 175, carbsG: 280, fatG: 75, fromGoal: true)

    @Test func theMacrosComeInTheAppsOneOrderWithTheirShares() {
        let m = pDietMacros(day)
        #expect(m.map(\.macro) == [.carbs, .protein, .fat])
        #expect(m.map(\.grams) == [280, 175, 75])
        #expect(m.map(\.percent) == [45, 28, 27])
        #expect(abs(m.map(\.share).reduce(0, +) - 1) < 0.0001)
    }

    @Test func aDayWithoutMacrosHasNoShares() {
        let m = pDietMacros(DietPreview(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0, fromGoal: false))
        #expect(m.allSatisfy { $0.share == 0 && $0.percent == 0 })
    }

    @Test func theStatusSaysLivePreviewOrCounting() {
        #expect(pDietStatus(current: true, dirty: false) == "Ezt a célt adja most a beállításod.")
        #expect(pDietStatus(current: true, dirty: true) == "Előnézet: mentésre válik élessé.")
        #expect(pDietStatus(current: false, dirty: true) == "Számolom az új értékeket…")
    }

    @Test func voiceOverHearsEveryNumber() {
        #expect(pDietSpoken(day, current: true, dirty: true) ==
            "Mai célod 2650 kilokalória: szénhidrát 280 gramm, 45 százalék, fehérje 175 gramm, 28 százalék, zsír 75 gramm, 27 százalék. Előnézet: mentésre válik élessé.")
    }

    @Test func theRutinCardNamesTheProteinOnlyWhenTheRutinHoldsIt() {
        #expect(pDietRutinTitle(preset: "high_carb", proteinGkgX10: 18) == "Sportolói, 1,8 g fehérje a testsúlyod minden kilójára")
        #expect(pDietRutinTitle(preset: nil, proteinGkgX10: nil) == "Kiegyensúlyozott")
        #expect(pDietRutinLine(proteinGkgX10: 18) == "Az arányt és a fehérjét a Rutinban választod: ahhoz igazodik a heti menü és minden napi cél.")
        #expect(pDietRutinLine(proteinGkgX10: nil) == "Az arányt a Rutinban választod: ahhoz igazodik a heti menü és minden napi cél.")
    }

    @Test func waterReadsInLitresWithoutRoundingAway() {
        #expect(pWaterLiters(ml: 2500) == "2,5 liter")
        #expect(pWaterLiters(ml: 3000) == "3 liter")
        #expect(pWaterLiters(ml: 2550) == "2,55 liter")
        #expect(pWaterLiters(ml: 500) == "0,5 liter")
    }
}
