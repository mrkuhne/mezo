import SwiftUI
import Testing
import UIKit
@testable import BoopDesign

/// The bevelled icon seat (#301): its edge stays fine at every size, and its cast shadow never makes the disc bigger.
@MainActor struct PCRimTests {
    @Test func theEdgeStaysFineAtEverySize() {
        #expect(PCSeatDisc.edge(40) == 1.4)
        #expect(PCSeatDisc.edge(24) == PCSeatDisc.edge(32))   // never thinner than a small seat's
        #expect(PCSeatDisc.edge(56) == PCSeatDisc.edge(48))   // never a ring on a big one
        #expect(PCSeatDisc.edge(24) < PCSeatDisc.edge(40) && PCSeatDisc.edge(40) < PCSeatDisc.edge(56))
    }

    /// Pure red, so the hue's own reach can be told from the blue-grey shade around it.
    @Test(arguments: [true, false]) func theDiscKeepsItsSize(lift: Bool) throws {
        let image = try draw(PCSeatDisc(fill: .red, size: 40, look: true).environment(\.pcSeatLift, lift))
        let inside = try pixel(image, x: 26, y: 40), outside = try pixel(image, x: 16, y: 40), below = try pixel(image, x: 46, y: 62)
        #expect(inside.r > 200 && inside.a == 255)
        #expect(Int(outside.r) - Int(outside.b) < 20)      // no red past the disc's edge
        #expect(lift ? below.a > 0 : below.a == 0)         // a shadow only where the seat stands off its surface
    }

    /// The surface decides, not the seat: a well turns the shadow off, a tile on top of it back on.
    @Test func theSurfaceDecidesAboutTheShadow() {
        final class Seen { var lift: Bool? }
        struct Reader: View {
            let seen: Seen
            @Environment(\.pcSeatLift) private var lift
            var body: some View { seen.lift = lift; return Color.red.frame(width: 10, height: 10) }
        }
        func lift(_ make: (Reader) -> some View) -> Bool? {
            let seen = Seen()
            _ = ImageRenderer(content: make(Reader(seen: seen)).frame(width: 80)).cgImage
            return seen.lift
        }
        #expect(lift { $0 } == true)
        #expect(lift { r in PCWell { r } } == false)
        #expect(lift { r in PCWell { PCTile { r } } } == true)
        #expect(lift { r in PCWell { PCTray { r } } } == true)
    }

    @Test func withTheNewLookOffItIsTheFlatDisc() throws {
        let image = try draw(PCSeatDisc(fill: .red, size: 40, look: false))
        let light = try pixel(image, x: 30, y: 28), shade = try pixel(image, x: 50, y: 52), below = try pixel(image, x: 46, y: 62)
        #expect(light == shade && light.a == 255)          // no grading from corner to corner
        #expect(below.a == 0)
    }

    /// The disc in the middle of an 80 by 80 picture, one pixel to a point.
    private func draw(_ disc: some View) throws -> CGImage {
        let renderer = ImageRenderer(content: disc.padding(20))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        try #require(image.width == 80 && image.height == 80)
        return image
    }

    private func pixel(_ image: CGImage, x: Int, y: Int) throws -> (r: UInt8, b: UInt8, a: UInt8) {
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = try #require(CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                         space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
        return (px[0], px[2], px[3])
    }
}
