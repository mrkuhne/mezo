import SwiftUI
import BoopCore
import BoopDesign

// MARK: - What the tiles are built from (spec §5.1a, §5.1b)

/// "7ó 12p" — the same shape the hero's Alvás display uses.
func hoursMinutes(_ minutes: Int) -> String { "\(minutes / 60)ó \(minutes % 60)p" }

