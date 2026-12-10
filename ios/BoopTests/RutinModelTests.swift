import Testing
import Foundation
@testable import Boop
import BoopCore

/// Final review (mezo-r36n9.317): the Rutin model never overwrites what it could not read.
@MainActor
struct RutinModelTests {
    /// I3: a resumed draft with chips picked, but the current profile failed to load → nothing is sent, so his
    /// allergies, notes and processed-food rule survive.
    @Test func noSensitivityWriteWhenTheProfileDidNotLoad() {
        var d = RutinDraft(); d.excluded = ["milk"]
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.sensitivity == nil)
        #expect(m.sensitivityToWrite == nil)
    }

    /// I1: changing meals in the wizard marks it, so a modify sends it.
    @Test func changingMealsMarksThem() {
        let m = RTModel(client: nil, body: nil, weights: nil, store: nil)
        #expect(!m.draft.mealsTouched)
        m.meals = 5
        #expect(m.draft.mealsTouched && m.draft.meals == 5)
    }

    // MARK: diet style (mezo-r36n9.339)

    @Test func styleStepOpensOnTheRecommendationAndSendsNothingUntilLeft() {
        var d = RutinDraft(); d.goal = .cut; d.gymDays = [0: 1, 2: 1, 4: 1]; d.gym = 3
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.macroStyle == "high_protein" && m.draft.macroStyle == nil)
        m.commitStyle()
        #expect(m.draft.macroStyle == "high_protein" && m.draft.proteinGkgX10 == 27 - 1)
    }

    @Test func pickingCustomKeepsItsOwnNumbersAndClampsTheFat() {
        let m = RTModel(client: nil, body: nil, weights: nil, store: nil)
        m.macroStyle = "custom"
        #expect(m.draft.fatPctX10 == 300 && m.draft.macroTouched == true)
        m.customFat = 0.9
        #expect(m.draft.fatPctX10 == 450)
        m.customProtein = 3.5
        #expect(m.draft.proteinGkgX10 == 26)
    }

    @Test func modifyLeavesTheStyleUntouchedUntilChanged() {
        var d = RutinDraft(); d.seasonId = "s1"; d.macroStyle = "keto"; d.proteinGkgX10 = 22
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        m.commitStyle()
        #expect(m.draft.serverDraft().rutin?.macroStyle == nil)
        m.macroStyle = "balanced"
        #expect(m.draft.serverDraft().rutin?.macroStyle == "balanced")
    }

    @Test func oldLowFatSettingShowsAsCustom() {
        var d = RutinDraft(); d.macroStyle = "low_fat"
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.styleCard == "custom" && rtStyleName("low_fat") == "Egyéni")
    }
}
