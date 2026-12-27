import SwiftUI
import BoopCore
import BoopDesign

// „Mit tud rólam Boop” (mezo-r36n9.319) — the shelves page: „Így ismerlek”, the „Igaz még?” review entry, fresh / most
// used shelves, one shelf of group tiles per topic, „Még nem kellett” and the people. Look = spike rounds 2–3.

/// Which group the deck shows, and on which fact it opens.
struct TudasDeckTarget: Equatable {
    let groupID: String
    let startFactID: String?
}

struct TudasScreen: View {
    @Environment(\.dismiss) private var dismiss
    var initialDeck: TudasDeckTarget?

    /// The door of the area (Átépítés 6, `mezo-r36n9.421.35`): every entry opens `TudasScreen`, which shows the Porcelán
    /// page.
    var body: some View {
        PTudasScreen(initialDeck: initialDeck)
    }

}

