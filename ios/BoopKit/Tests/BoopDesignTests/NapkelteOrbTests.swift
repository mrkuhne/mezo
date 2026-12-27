import Testing
import UIKit
import SwiftUI
@testable import BoopDesign

@Test func orbPaletteAlwaysFour() {
    #expect(orbPalette([.red, .blue, .green]).count == 4)
    #expect(orbPalette([.red]).count == 4)
    #expect(orbPalette([]).count == 4)
    #expect(orbPalette([.red, .blue, .green, .white, .black]).count == 4)
}

@Test @MainActor func stillOrbUnderReducedMotion() {
    #expect(render(LivingOrb(palette: Hue.forma.orb, size: 100, level: 0.7, glow: false, motion: OrbMotion(), animated: false), width: 100, height: 100) != nil)
}

@Test @MainActor func stillOrbRendersWithAShortPalette() {
    #expect(render(StillOrb(palette: [.red, .blue], size: 60, level: 0.5), width: 60, height: 60) != nil)
}
