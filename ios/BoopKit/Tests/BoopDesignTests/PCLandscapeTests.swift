import Testing
import SwiftUI
@testable import BoopDesign

/// The landscape behind Ma's lead: the words stand on the hills, never on the bright sky.
@MainActor struct PCLandscapeTests {
    /// The lead's first line starts 14 points under its top when the headline is long or the text large; the ridge's own
    /// edge may run through the line's empty top.
    @Test func theHillsReachAboveTheWords() throws {
        let far = try #require(PCLandscape.ridges.first)
        let line = Double(PCLandscape.rise) + 14
        for k in 0...100 { #expect(far.top(Double(k) / 100) <= line) }
    }
}
