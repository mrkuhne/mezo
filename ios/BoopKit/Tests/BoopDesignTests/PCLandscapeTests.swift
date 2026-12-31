import Testing
import SwiftUI
@testable import BoopDesign

/// The landscape behind Ma's lead: the words stand on the hills, never on the bright sky.
@MainActor struct PCLandscapeTests {
    /// The lead's first line starts 14 points under its top when the headline is long or the text large; the ridge's own
    /// edge may run through the line's empty top.
    @Test func theHillsReachAboveTheWords() throws {
        let line = Double(PCLandscape.rise) + 14
        for drawing in [PCLandscapeDrawing.dusk, .fields, .valley, .canyon, .aurora] {
            let far = try #require(drawing.ridges.first)
            for k in 0...100 { #expect(far.top(Double(k) / 100) <= line) }
        }
    }

    /// The scatter is the drawing's own: the same stars and reeds at every painting, and always inside the picture.
    @Test func theScatterIsFixedAndInside() {
        // the approved drawing's own values
        #expect(abs(PCLandscapeDrawing.scatter(0, 1) - 0.182916) < 0.0001)
        #expect(abs(PCLandscapeDrawing.scatter(13, 14) - 0.100350) < 0.0001)
        for i in 0..<60 {
            for k in 1...18 {
                let v = PCLandscapeDrawing.scatter(i, k)
                #expect(v >= 0 && v < 1)
            }
        }
    }

    /// Ma's house stands left of the figure on the narrowest phone (measured on the six figures' opaque pixels).
    @Test func theHouseIsNotBehindTheFigure() throws {
        let house = try #require(PCLandscapeDrawing.dusk.ridges.compactMap(\.house).first)
        // este, male: the picture that reaches furthest left, unmirrored since mezo-r36n9.610
        let nearestArm = 232.0
        #expect(house * 375 + 9.5 < nearestArm)
    }
}
