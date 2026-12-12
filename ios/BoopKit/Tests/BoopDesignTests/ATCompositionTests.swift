import Testing
import SwiftUI
@testable import BoopDesign

/// Living Atlas, the composition system (mezo-r36n9.415, owner decision 2026-12-13): the five primitives and the
/// rules the shared pieces carry in code.
struct ATCompositionTests {
    @Test func thereAreFivePrimitivesWithTheOwnersNames() {
        #expect(ATPrimitive.allCases.map(\.name) == ["Floating Instruments", "Narrative Surfaces", "Illustrated Interactive Cards",
                                                     "Organic Bento", "Fluid Canvas"])
    }

    /// Instruments and the canvas stand on the page's ground; the other three bring a surface.
    @Test func onlyThreePrimitivesBringASurface() {
        #expect(ATPrimitive.allCases.filter(\.hasSurface) == [.narrative, .card, .bento])
    }

    /// A tile's corners facing its neighbour are tight, the outer ones generous; a tile on its own is even.
    @Test func aTileLeansTowardItsNeighbour() {
        let l = ATLean.leading.corners, t = ATLean.trailing.corners
        #expect(l.topTrailing < l.topLeading && l.bottomTrailing < l.bottomLeading)
        #expect(t.topLeading < t.topTrailing && t.bottomLeading < t.bottomTrailing)
        #expect(l.topTrailing == t.topLeading)   // the two facing sides match
        let up = ATLean.top.corners, down = ATLean.bottom.corners
        #expect(up.bottomLeading < up.topLeading && down.topLeading < down.bottomLeading)
        let n = ATLean.none.corners
        #expect(n.topLeading == n.topTrailing && n.topLeading == n.bottomLeading && n.topLeading == n.bottomTrailing)
    }

    /// A narrative surface that leans nowhere wears the hero radius, larger than a plain card's.
    @Test func aNarrativeSurfaceWearsTheHeroRadius() {
        #expect(ATLean.narrative.topLeading == 26)
        #expect(ATLean.narrative.topLeading > ATLean.none.corners.topLeading)
    }

    /// The decorative ground under a canvas graph may never be strong enough to compete with the data.
    @Test @MainActor func theCanvasTextureIsCapped() {
        #expect(ATCanvasTexture.ceiling <= 0.6)
    }
}

@Suite("Living Atlas — decorative motion holds still under a moving page")
struct ATMotionClockTests {
    @Test func theClockStandsStillWhilePaused() {
        var clock = ATMotionClock()
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        #expect(clock.time(at: start.addingTimeInterval(50)) == 0)
        clock.set(running: true, at: start)
        #expect(clock.time(at: start.addingTimeInterval(3)) == 3)
        clock.set(running: false, at: start.addingTimeInterval(3))
        #expect(clock.running == false)
        // a pause of any length adds nothing
        #expect(clock.time(at: start.addingTimeInterval(60)) == 3)
    }

    @Test func itCarriesOnFromTheSameMoment() {
        var clock = ATMotionClock()
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        clock.set(running: true, at: start)
        clock.set(running: false, at: start.addingTimeInterval(3))
        clock.set(running: true, at: start.addingTimeInterval(10))
        #expect(clock.time(at: start.addingTimeInterval(10)) == 3)
        #expect(clock.time(at: start.addingTimeInterval(12)) == 5)
        // asking twice to run does not restart it, and a frame stamped before the restart never runs backwards
        clock.set(running: true, at: start.addingTimeInterval(11))
        #expect(clock.time(at: start.addingTimeInterval(12)) == 5)
        #expect(clock.time(at: start.addingTimeInterval(9)) == 3)
    }
}
