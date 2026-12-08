import Foundation
import Testing
@testable import BoopCore

/// The uncertain line's swap (mezo-r36n9.303): his pick replaces the line, what he said stays, and the save sends it.
struct DraftSwapTests {
    let rye = DraftAlternative(pantryItemId: UUID(), recipeId: nil, name: "Kovászos rozskenyér", amount: 1, unit: "szelet",
                               per: 1, basisUnit: "szelet", kcal: 95, proteinG: 3, carbsG: 18, fatG: 1, timesLogged: 12)

    private func unsure() -> DraftItem {
        var item = DraftItem(source: .pantry, pantryItemId: UUID(), name: "Bajor rozsos kenyér", amount: 1, unit: "szelet",
                             per: 1, basisUnit: "szelet", kcal: 138, proteinG: 4, carbsG: 25, fatG: 2, confidence: 0.5,
                             needsReview: true)
        item.saidName = "kenyér"
        item.alternatives = [rye]
        return item
    }

    @Test func swap_replacesLineKeepsSaidName() {
        let before = unsure()
        #expect(before.isUnsure)
        let after = before.swapped(to: rye)
        #expect(after.name == "Kovászos rozskenyér")
        #expect(after.pantryItemId == rye.pantryItemId)
        #expect(after.kcal == 95)
        #expect(after.saidName == "kenyér")
        #expect(!after.needsReview)
        #expect(after.alternatives?.first?.name == "Bajor rozsos kenyér")   // he can swap back
    }

    @Test func save_sendsSaidName() {
        let request = FoodClient.itemRequest(unsure().swapped(to: rye))
        #expect(request.saidName == "kenyér")
        #expect(request.pantryItemId == rye.pantryItemId?.wire)
    }

    @Test func oldReadyFile_withoutTheNewFields_stillDecodes() throws {
        let json = #"{"source":"estimate","name":"Leves","amount":1,"unit":"adag","per":1,"basisUnit":"adag","kcal":300,"proteinG":10,"carbsG":30,"fatG":10,"confidence":1,"needsReview":false,"allergens":{}}"#
        let item = try JSONDecoder().decode(DraftItem.self, from: Data(json.utf8))
        #expect(item.saidName == nil && item.alternatives == nil && !item.isUnsure)
    }

    /// An alternative with neither a shelf item nor a recipe is an estimate, never a pantry line without an id.
    @Test func swap_toAnEstimate_staysAnEstimate() {
        let guess = DraftAlternative(pantryItemId: nil, recipeId: nil, name: "Kenyér (becslés)", amount: 1, unit: "szelet",
                                     per: 1, basisUnit: "szelet", kcal: 80, proteinG: 3, carbsG: 15, fatG: 1, timesLogged: 0)
        let after = unsure().swapped(to: guess)
        #expect(after.source == .estimate)
        #expect(after.pantryItemId == nil)
    }
}
