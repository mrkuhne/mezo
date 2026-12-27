import SwiftUI
import BoopDesign

// The ceremony's cards: what is his from now on, and the day's numbers (mezo-r36n9.240.6).

/// „12 340": whole numbers as they are written in Hungarian.
func ceremonyNumber(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
