import Testing
import SwiftUI
@testable import BoopDesign

/// The landscape behind Ma's lead: the words stand on the hills, never on the bright sky.
@MainActor struct PCLandscapeTests {
    /// The lead's words begin about 60 points under its top, right of the figure.
    @Test func theHillsReachAboveTheWords() throws {
        let far = try #require(PCLandscape.ridges.first)
        for k in 30...100 { #expect(far.top(Double(k) / 100) < PCLandscape.rise + 60) }
    }

    @Test func theRidgesComeCloserOneByOne() {
        for (a, b) in zip(PCLandscape.ridges, PCLandscape.ridges.dropFirst()) { #expect(a.y < b.y) }
    }
}
