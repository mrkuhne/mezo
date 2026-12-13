import SwiftUI
import BoopCore
import BoopDesign

// Temporary host until the Zúzmara page is built (mezo-r36n9.439): forwards to the page it replaces.

struct ZMTestPage: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    var onTestadatok: () -> Void = {}
    var body: some View { TestTab(onSleep: onSleep, onWeight: onWeight, onTestadatok: onTestadatok) }
}
