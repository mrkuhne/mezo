import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A page's ground: at night the sky (deep navy, a fixed star field, two quiet washes of the page's hue), by day the
/// printed chart (porcelain paper, a faint coordinate grid, ink dots). It is fixed to the viewport and drawn once per
/// size — nothing here animates, so it costs nothing while the page scrolls.
public struct CKSky: View {
    let hue: Color
    let seed: UInt64
    @Environment(\.colorScheme) private var scheme

    public init(hue: Color = CK.cyan, seed: UInt64 = 7) {
        self.hue = hue; self.seed = seed
    }

    public var body: some View {
        ZStack {
            LinearGradient(colors: [CK.ground0, CK.ground1], startPoint: .top, endPoint: .bottom)
            plate
            GeometryReader { geo in
                let w = geo.size.width
                ZStack {
                    RadialGradient(colors: [hue.opacity(scheme == .dark ? 0.20 : 0.13), .clear],
                                   center: .init(x: 0.88, y: 0.10), startRadius: 0, endRadius: w * 0.95)
                    RadialGradient(colors: [CK.violet.opacity(scheme == .dark ? 0.16 : 0.08), .clear],
                                   center: .init(x: 0.02, y: 0.34), startRadius: 0, endRadius: w * 0.9)
                }
            }
            Canvas(opaque: false, rendersAsynchronously: true) { ctx, size in
                if scheme == .dark { Self.stars(&ctx, size, seed) } else { Self.chart(&ctx, size, seed) }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// The generated plate under the drawn sky (`ck-sky-night` / `ck-sky-chart` in the app's `CsillagArt` catalogue):
    /// night glows through, the chart prints onto the paper. Missing (another app, a test bundle) → nothing; the drawn
    /// sky is complete on its own.
    @ViewBuilder private var plate: some View {
        #if canImport(UIKit)
        if let image = UIImage(named: scheme == .dark ? "ck-sky-night" : "ck-sky-chart") {
            Color.clear
                .overlay {
                    Image(uiImage: image).resizable().scaledToFill()
                        .opacity(scheme == .dark ? 0.42 : 0.5)
                        .blendMode(scheme == .dark ? .screen : .multiply)
                }
                .clipped()
        }
        #endif
    }

    /// The night: ~150 small stars, a handful brighter with a four-point glint.
    private static func stars(_ ctx: inout GraphicsContext, _ size: CGSize, _ seed: UInt64) {
        var rng = CKSeed(seed)
        let ink = Color(ck: 0xDDE6FF)
        for i in 0..<150 {
            let p = CGPoint(x: rng.unit() * size.width, y: pow(rng.unit(), 1.25) * size.height)
            let big = i % 19 == 0
            let r = big ? 1.5 : 0.45 + rng.unit() * 0.75
            let a = big ? 0.9 : 0.18 + rng.unit() * 0.5
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(ink.opacity(a)))
            if big {
                var glint = Path()
                glint.move(to: CGPoint(x: p.x - 5, y: p.y)); glint.addLine(to: CGPoint(x: p.x + 5, y: p.y))
                glint.move(to: CGPoint(x: p.x, y: p.y - 5)); glint.addLine(to: CGPoint(x: p.x, y: p.y + 5))
                ctx.stroke(glint, with: .color(ink.opacity(0.28)), lineWidth: 0.5)
            }
        }
    }

    /// The day: declination arcs and hour lines of an atlas plate, and sparse ink dots where the stars are.
    private static func chart(_ ctx: inout GraphicsContext, _ size: CGSize, _ seed: UInt64) {
        let ink = Color(ck: 0x1B2559)
        let pole = CGPoint(x: size.width * 0.78, y: -size.height * 0.08)
        var grid = Path()
        var r = size.width * 0.35
        while r < size.height * 1.4 {
            grid.addEllipse(in: CGRect(x: pole.x - r, y: pole.y - r, width: r * 2, height: r * 2))
            r += size.width * 0.34
        }
        for k in 0..<12 {
            let a = Double(k) / 12 * .pi * 2
            grid.move(to: pole)
            grid.addLine(to: CGPoint(x: pole.x + cos(a) * size.height * 1.5, y: pole.y + sin(a) * size.height * 1.5))
        }
        ctx.stroke(grid, with: .color(ink.opacity(0.045)), lineWidth: 0.7)
        var rng = CKSeed(seed)
        for i in 0..<70 {
            let p = CGPoint(x: rng.unit() * size.width, y: rng.unit() * size.height)
            let r = i % 11 == 0 ? 1.5 : 0.6 + rng.unit() * 0.5
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .color(ink.opacity(i % 11 == 0 ? 0.26 : 0.13)))
        }
    }
}

/// A small deterministic generator (SplitMix64): the same sky on every launch and in every screenshot.
public struct CKSeed: Sendable {
    private var s: UInt64
    public init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 &+ 0x1234_5678_9ABC_DEF1 }
    public mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    /// 0 ..< 1
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

/// The page's own fade under the bottom bar: content dissolves into the ground instead of reading through chrome.
public struct CKBarFloor: View {
    public init() {}
    public var body: some View {
        LinearGradient(colors: [CK.ground1.opacity(0), CK.ground1.opacity(0.88), CK.ground1],
                       startPoint: .top, endPoint: .init(x: 0.5, y: 0.62))
            .frame(height: 190)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
