import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (`mezo-r36n9.288.29`): the small editor sheets of the page, the goal editor, and the goal /
// tempo / sleep pickers the guided setup shares. Writes need the net and never half-apply: a failed save keeps the
// sheet open with the reason, and the page keeps showing the last values.

enum TDEditor: String, Identifiable {
    case sex, birth, height, bodyFat, activity, anchor
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sex: "Nem"
        case .birth: "Születési dátum"
        case .height: "Magasság"
        case .bodyFat: "Testzsír"
        case .activity: "Életmód"
        case .anchor: "Alvás"
        }
    }
}

