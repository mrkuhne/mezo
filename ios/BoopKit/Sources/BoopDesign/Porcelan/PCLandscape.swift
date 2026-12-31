import SwiftUI

// ATLAS · Porcelán — the drawn landscape behind a page's head (owner, 2026-12-31, after the Bevel pages: „oldalakon
// vannak ilyen kis finom halvány háttérképek"). Drawn, not a photo (#219), and in the app's own dusk colours: hills in
// the ground's ink, the last light in the rose hue.

/// Hills at dusk. The bottom melts into the page's ground, the top into its ink, so it has no edge. Painted once: put it
/// behind the page's lead, and it scrolls away with it.
///
/// It is laid out from the lead's own top edge (`rise` points above it reach behind the header and the status bar), so
/// words that start there always stand on the dark hills, never on the bright sky.
public struct PCLandscape: View, Equatable {
    /// How far it reaches above the lead: past the header and the tallest status bar, and far enough that the farthest
    /// ridge is above the lead's first line at every length of the headline and every text size.
    public static let rise: CGFloat = 186
    public static let height: CGFloat = 540

    public init() {}

    public var body: some View {
        Canvas { ctx, size in Self.paint(&ctx, size) }
            .frame(height: Self.height)
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.1), .init(color: .black, location: 0.58),
                                       .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - The drawing (x = a share of the width, y = points from the top)

    struct Wave: Sendable { let height, turns, from: Double }
    struct Ridge: Sendable {
        let y: Double
        let waves: [Wave]
        let color: Color
        /// The haze lying on it, which parts it from the next one.
        let mist: Double
        func top(_ x: Double) -> Double {
            var top = y
            for wave in waves { top -= wave.height * sin(x * wave.turns + wave.from) }
            return top
        }
    }

    /// From the farthest to the nearest.
    static let ridges = [
        Ridge(y: 170, waves: [Wave(height: 20, turns: 5.2, from: 0.6), Wave(height: 9, turns: 11.3, from: 2.1), Wave(height: 3, turns: 27, from: 0.4)],
              color: PC.hex(0x334C64), mist: 0.07),
        Ridge(y: 220, waves: [Wave(height: 24, turns: 3.7, from: 2.9), Wave(height: 8, turns: 9.1, from: 0.3), Wave(height: 3, turns: 23, from: 1.8)],
              color: PC.hex(0x2C4A5E), mist: 0.12),
        Ridge(y: 274, waves: [Wave(height: 20, turns: 4.4, from: 4.6), Wave(height: 7, turns: 12.7, from: 1.2)],
              color: PC.hex(0x203C4C), mist: 0.12),
        Ridge(y: 336, waves: [Wave(height: 16, turns: 3.1, from: 1.1), Wave(height: 5, turns: 10.3, from: 3.3)],
              color: PC.hex(0x182E3B), mist: 0.06),
    ]
    /// The pines on the third ridge, at the right edge, clear of the words: place and height.
    private static let pines: [(x: Double, h: Double)] = [(0.845, 15), (0.868, 21), (0.895, 27), (0.925, 20), (0.952, 14)]
    private static let stars: [(x: Double, y: Double, r: Double)] = [
        (0.08, 42, 1.1), (0.19, 78, 0.8), (0.31, 36, 0.9), (0.44, 92, 0.7), (0.52, 50, 1.2), (0.63, 104, 0.8),
        (0.71, 30, 0.8), (0.83, 72, 1.1), (0.93, 46, 0.8), (0.12, 128, 0.7), (0.38, 136, 0.8), (0.90, 124, 0.7)]
    private static let sky = Gradient(stops: [
        .init(color: PC.ground, location: 0), .init(color: PC.hex(0x17293B), location: 0.16), .init(color: PC.hex(0x28465A), location: 0.21),
        .init(color: PC.hex(0x505C6C), location: 0.29), .init(color: PC.hex(0x705C60), location: 0.335),
        .init(color: PC.hex(0x4A5262), location: 0.44), .init(color: PC.hex(0x182E3B), location: 1)])

    private static func paint(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height), whole = Path(CGRect(origin: .zero, size: size))
        ctx.fill(whole, with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        let last = PC.hex(0xF2B08C)
        ctx.fill(whole, with: .radialGradient(Gradient(stops: [.init(color: last.opacity(0.34), location: 0), .init(color: last.opacity(0.15), location: 0.4),
                                                               .init(color: last.opacity(0), location: 1)]),
                                              center: CGPoint(x: w * 0.8, y: 166), startRadius: 0, endRadius: 130))
        for s in stars {
            let dot = CGRect(x: s.x * w - s.r, y: s.y - s.r, width: 2 * s.r, height: 2 * s.r)
            ctx.fill(Path(ellipseIn: dot), with: .color(PC.ink.opacity(0.42)))
        }
        for (i, ridge) in ridges.enumerated() {
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: h))
            for k in 0...96 {
                let x = Double(k) / 96
                hill.addLine(to: CGPoint(x: x * w, y: ridge.top(x)))
            }
            hill.addLine(to: CGPoint(x: w, y: h))
            hill.closeSubpath()
            ctx.fill(hill, with: .color(ridge.color))
            let haze = PC.hex(0xBEC8D6)
            ctx.fill(hill, with: .linearGradient(Gradient(stops: [.init(color: haze.opacity(0), location: 0), .init(color: haze.opacity(ridge.mist * 0.5), location: 0.21),
                                                                  .init(color: haze.opacity(ridge.mist), location: 0.6), .init(color: haze.opacity(0), location: 1)]),
                                                 startPoint: CGPoint(x: 0, y: ridge.y - 34), endPoint: CGPoint(x: 0, y: ridge.y + 130)))
            guard i == 2 else { continue }
            for p in pines {
                let foot = ridge.top(p.x) + 3, x = p.x * w
                var tree = Path()
                tree.move(to: CGPoint(x: x, y: foot - p.h))
                tree.addLine(to: CGPoint(x: x + p.h * 0.24, y: foot))
                tree.addLine(to: CGPoint(x: x - p.h * 0.24, y: foot))
                tree.closeSubpath()
                ctx.fill(tree, with: .color(PC.hex(0x1A3240)))
            }
        }
    }
}

public extension View {
    /// The page's landscape behind its lead, from the screen's top edge to under the lead. With „Reduce Transparency" on
    /// it stays away, as the ground's coloured lights do.
    func pcLandscape() -> some View { modifier(PCLandscapeBack()) }
}

private struct PCLandscapeBack: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var solid
    func body(content: Content) -> some View {
        content.background(alignment: .top) {
            if !solid {
                PCLandscape().equatable()
                    .padding(.horizontal, -PC.margin)
                    .offset(y: -PCLandscape.rise)
            }
        }
    }
}
