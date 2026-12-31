import SwiftUI
import BoopCore
import BoopDesign

/// **One door of what he keeps** (his recipes) as a full row under the search on the Étel page; with the pantry beside
/// it the two are a `PMealDoorRow` instead (`PEtelPage.shelfDoor`).
struct PRecipeDoor: View {
    let door: PMealDoor

    var body: some View {
        Button(action: door.action) {
            PCTile(padding: 14) {
                HStack(spacing: 12) {
                    PCGlyphSeat(door.symbol, hue: .food, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(door.title).font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        if let line = door.line {
                            Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    PCQuietChevron()
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore).accessibilityLabel(door.label ?? door.title).accessibilityAddTraits(.isButton)
        .accessibilityHint(door.line ?? "")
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
