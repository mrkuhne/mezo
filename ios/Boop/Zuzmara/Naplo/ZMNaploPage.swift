import SwiftUI
import BoopCore
import BoopDesign

// Temporary host until the Zúzmara page is built (mezo-r36n9.439): forwards to the page it replaces.

struct ZMNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}
    var body: some View { NaploPage(onTab: onTab, onHeted: onHeted) }
}
