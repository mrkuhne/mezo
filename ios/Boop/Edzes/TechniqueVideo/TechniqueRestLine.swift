import SwiftUI
import BoopCore
import BoopDesign

/// The rest line's clock: the sheet feeds it once a second, and only the line reads it.
@MainActor @Observable
final class TechniqueRestClock {
    private(set) var display: TechniqueRestLine.Display = .hidden
    @ObservationIgnored private var line = TechniqueRestLine()
    func tick(ends: Date?, now: Date) {
        line.observe(ends: ends, now: now)
        let d = line.display(now: now)
        if d != display { display = d }
    }
}

