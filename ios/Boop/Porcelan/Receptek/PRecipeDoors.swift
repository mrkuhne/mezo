import SwiftUI
import BoopCore
import BoopDesign

/// **The doors of what he keeps** on the Étel page: his recipes and his pantry, one small raised tile each, the name
/// only. The pantry's tile draws only when its page exists (row 15 hands `onPantry` in).
struct PRecipeDoors: View {
    let onRecipes: () -> Void
    var onPantry: (() -> Void)?

    var body: some View {
        if let onPantry {
            PMealDoorRow(doors: [
                PMealDoor(symbol: PMealDoorRow.recipe, title: "Receptek", action: onRecipes),
                PMealDoor(symbol: PMealDoorRow.pantry, title: "Kamra", action: onPantry),
            ])
        } else {
            Button(action: onRecipes) {
                PCTile(padding: 14) {
                    HStack(spacing: 12) {
                        PCGlyphSeat(PMealDoorRow.recipe, hue: .food, size: 40)
                        Text("Receptek").font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore).accessibilityLabel("Receptek").accessibilityHint("Megnyitja a receptjeidet")
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// The ways a recipe comes in, over the Étel area's pages: the same surfaces, saves and answers as the old recipe tab's
/// (`EtelRoom.saved`, `savedAndLogged`).
struct PRecipeSheets: ViewModifier {
    enum Route: Identifiable, Equatable {
        case link, text, photo, workshop, cooked(CookedStart)
        var id: String {
            switch self {
            case .link: "link"
            case .text: "text"
            case .photo: "photo"
            case .workshop: "workshop"
            case .cooked: "cooked"
            }
        }
    }
    @Binding var route: Route?
    let store: EtelStore
    let food: FoodClient?
    let moment: MealMomentModel
    let onToast: (String) -> Void
    let onReload: () async -> Void

    func body(content: Content) -> some View {
        content.sheet(item: $route, onDismiss: { moment.surfaceClosed() }) { r in
            Group {
                switch r {
                case .link: importer(.link)
                case .text: importer(.text)
                case .photo: importer(.photo)
                case .workshop: RecipeWorkshopSheet(food: food, profile: store.profile) { saved($0) }
                case .cooked(let start):
                    CookedCaptureSheet(food: food, profile: store.profile, start: start,
                                       onSaved: { saved($0) }, onSavedLog: { savedAndLogged($0) })
                }
            }
            .onAppear { moment.opened() }
            .environment(\.pcSkin, .etel)
            .pcSheetStyle([.large])
        }
    }

    private func importer(_ mode: RecipeImportModel.Mode) -> some View {
        RecipeImportHost(mode: mode, food: food, profile: store.profile) { saved($0) }
    }

    private func saved(_ recipe: Recipe, quietly: Bool = false) {
        store.recipeSaved(recipe)
        route = nil
        if !quietly { onToast("\(recipe.name) elmentve") }
        Task { if let food { await store.loadRecipes(food: food) } }
    }

    /// „Mentem, és rögzítem mára": the recipe first, then one serving; the meal sheet or the toast says both.
    private func savedAndLogged(_ recipe: Recipe) {
        moment.willClose()
        saved(recipe, quietly: true)
        Task {
            let logged = await store.logRecipe(recipe, clientRef: UUID())
            moment.arrive(savedAndLoggedResult(recipeName: recipe.name, logged))
            if case .saved = logged { await onReload() }
        }
    }
}
