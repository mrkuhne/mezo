import Foundation
import Testing
import SwiftUI
@testable import BoopDesign

/// The zoom source's clip can never degenerate a card into a diamond (mezo-r36n9.373 → .375).
@Suite struct VKZoomClipTests {
    @Test func radiusIsClampedToHalfTheShorterSide() {
        // The Ma dial cell with the radius that once turned it into a diamond.
        #expect(VKZoomClip.radius(200, for: CGSize(width: 100, height: 150)) == 50)
        #expect(VKZoomClip.radius(200, for: CGSize(width: 300, height: 80)) == 40)
    }

    @Test func aFittingRadiusIsKept() {
        #expect(VKZoomClip.radius(28, for: CGSize(width: 100, height: 150)) == 28)
    }

    @Test func unmeasuredOrNegativeGivesSquareCorners() {
        #expect(VKZoomClip.radius(28, for: .zero) == 0)
        #expect(VKZoomClip.radius(-4, for: CGSize(width: 100, height: 100)) == 0)
    }
}
