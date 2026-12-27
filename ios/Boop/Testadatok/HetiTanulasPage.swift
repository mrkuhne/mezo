import SwiftUI
import BoopCore
import BoopDesign

// Heti tanulás (`mezo-r36n9.288.29`, spec §6.5): how the learned kcal base moved last week and why — the week's days
// (each markable complete / incomplete when it was logged, in the last 56 days, before today), the reasons, what the
// learning needs, the last 12 weeks and a short explainer. Only the latest week has the server's full explanation; an
// older week shows what its history row carries plus its own day strip.

/// The door every entry goes through (Ma's card, A heted, the Testadatok page in both looks, the `het` start): with the
/// „Új kinézet" switch on the Porcelán page (`PHetiTanulasPage`, row 26), off the classic page below, unchanged.
struct HetiTanulasPage: View {
    let store: TestadatokStore
    let suly: SulyStore?
    let onClose: () -> Void

    var body: some View {
        PHetiTanulasPage(store: store, suly: suly, onClose: onClose)
    }
}

