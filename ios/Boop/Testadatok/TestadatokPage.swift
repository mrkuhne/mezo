import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (`mezo-r36n9.288.29`, spec §6.2): the page, top to bottom — the base and how today's target is
// built, the goal, the learned base, his body data, sleep, the Kaja settings, and the guided setup again.

/// Where the Testadatok layer opens: the page, or straight on the Heti tanulás page (Ma's Monday card).
enum TDLayerStart: String, Identifiable {
    case page, het, wizard
    var id: String { rawValue }
}

