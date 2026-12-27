import SwiftUI
import BoopCore
import BoopDesign

// A shelf or catalog food, opened (a full page from Kaja, a sheet in Étel; laid out like the logged meal's page): what it is per 100 g, its NOVA level, what it says
// about the owner's allergens (a gap reads "nincs adat", never "free of") and where its facts came from. No prices, stock
// or expiry. Two actions: eat some of it (the serving confirmation) and, for a catalog food, put it on the shelf.

struct PantryItemDetailSheet: View {
    let row: PantryRow
    let store: EtelStore
    let onEat: (LookupItem) -> Void
    let onToast: (String) -> Void
    /// „Pontosítom" on an estimated food: the room opens that reader on this same food.
    var onRefine: (PantryAddRoute) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The room look it was opened with (Étel or Kaja); its drawer keeps it.
    @Environment(\.nkRoomLook) private var look
    @State private var adding = false
    @State private var breakdown: MealBreakdown?
    /// The dimension whose explanation is open (a drawer over the blurred page).
    @State private var openDim: DimensionEntry?

    var body: some View {
        PKMItemPage(row: row, store: store, onEat: onEat, onToast: onToast, onRefine: onRefine)   // mezo-r36n9.421.64
    }

}

/// The food's headline: Boop's short line, else the score's band.
func foodVerdict(_ b: MealBreakdown, points: Int) -> String {
    if let t = firstNonBlank(b.tagline), t.count <= 90 { return t }
    return points >= 80 ? "Erős választás." : points >= 60 ? "Jó alap." : "Van rajta mit javítani."
}
