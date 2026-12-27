import SwiftUI
import BoopCore
import BoopDesign

// The Edzés deep screens' shared pieces in the Világos look (S6 step 10d, `mezo-r36n9.288.10`): a Dynamic Type font
// that keeps the old call sites' point sizes as a starting point, the card with its quiet title, the empty line and a
// sentence-case label. Nothing here is a new visual idea — it is the kit's tokens in the builder's shape.

extension View {
}

/// The builder's accents in the training hue.
enum PlanInk {
    static let accent = VK.terheles2
    static let fill = VK.terheles
    static let warn = VK.terheles2
    static let good = VK.better
    static let bad = VK.worse
}

