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
}
