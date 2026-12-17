import Testing
import SwiftUI
#if canImport(UIKit)
import UIKit
@testable import BoopDesign

/// Round 3 (mezo-r36n9.439): the pastels stay readable, the figure's places are on the figure.
@MainActor struct ZMFigureTests {
    private func lum(_ c: Color, dark: Bool) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(c).resolvedColor(with: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)).getRed(&r, green: &g, blue: &b, alpha: &a)
        func lin(_ v: CGFloat) -> Double { v <= 0.04045 ? Double(v) / 12.92 : pow((Double(v) + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }
    private func contrast(_ x: Color, _ y: Color, dark: Bool) -> Double {
        let a = lum(x, dark: dark), b = lum(y, dark: dark)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    @Test(arguments: ZMTopic.allCases, [false, true]) func pastelsAreReadable(_ t: ZMTopic, dark: Bool) {
        for (name, ink) in [("topic", t.ink), ("ink", ZM.ink), ("ink2", ZM.ink2)] {
            #expect(contrast(ink, t.wash, dark: dark) >= 4.5, "\(name) on \(t) wash, dark \(dark)")
        }
        #expect(contrast(t.ink, ZM.milk, dark: dark) >= 4.5, "\(t) ink on milk, dark \(dark)")
    }

    @Test(arguments: [false, true]) func theWarningReadsOnEverySurface(_ dark: Bool) {
        #expect(contrast(ZM.watch, ZM.milk, dark: dark) >= 4.5)
    }

    /// Every place falls on the silhouette (the body layer's alpha), by the generator's canvas.
    @Test(arguments: ZMFigureAnchor.allCases) func placesAreOnTheBody(_ a: ZMFigureAnchor) throws {
        let cg = try #require(UIImage(named: "zm-figure-body", in: Bundle.module, compatibleWith: nil)?.cgImage)
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let x = Int((a.point.x + 2) / 4 * Double(w)), y = Int((a.point.y + 0.2) / 8.4 * Double(h))
        #expect(px[(y * w + x) * 4 + 3] > 200, "\(a)")
    }

    @Test func thePoseMapsHeadUnits() {
        let p = ZMFigurePose(unit: 60, x: 0.5, top: 30)
        #expect(p.point(CGPoint(x: 1, y: 2), width: 300) == CGPoint(x: 210, y: 150))
    }
}
#endif
