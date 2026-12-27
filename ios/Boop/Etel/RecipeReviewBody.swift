import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// The review every recipe route ends in (a link, pasted text, a photo, the workshop, „Ezt főztem" — mezo-r36n9.63):
// name and servings, then one tile per ingredient with its three faces — megvan · erősítsd meg · nincs a kamrában —
// and the two exits. The view draws `reviewRowFace`; every decision is the model's.

// MARK: - The pantry form over the review

extension View {
    /// The pantry form a review row can open (a name the quick add may not bind; „Minden adat a kamrában"), presented
    /// at the sheet's own level — the host attaches this to its frame and the flag is read here (boop-ios.md §9).
    func reviewFoodForm(_ model: RecipeImportModel?, profile: SensitivityProfile?) -> some View {
        modifier(ReviewFoodFormSheet(model: model, profile: profile))
    }
}

private struct ReviewFoodFormSheet: ViewModifier {
    let model: RecipeImportModel?
    let profile: SensitivityProfile?

    func body(content: Content) -> some View {
        content.sheet(item: Binding(get: { [form = model?.foodForm] in form }, set: { model?.foodForm = $0 })) { form in
            Group {
                switch form {
                case .add(let line, let name):
                    PantryAddSheet(route: .manual, profile: profile, prefillName: name) { row in model?.formAdded(line, row: row) }
                case .replace(let line, let row):
                    PantryAddSheet(route: .manual, profile: profile, replacing: row) { saved in model?.formReplaced(line, row: saved) }
                }
            }
            .presentationDetents([.large])
            .presentationBackground { EtelGround() }
            .environment(\.nkRoomLook, EtelLook.room)
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
    }
}

