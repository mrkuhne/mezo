import SwiftUI

// ATLAS · Porcelán — the drawn landscape behind a page's head (owner, 2026-12-31, after the Bevel pages: „oldalakon
// vannak ilyen kis finom halvány háttérképek", then „lehetnek színesebb és gazdagabb képek"). Drawn, not a photo (#219).
// One drawing per page; the numbers are in `PCLandscapeDrawings.swift`.

/// The page whose landscape it is.
public enum PCLandscapeScene: Sendable, Equatable {
    case dusk, peaks, lake, night
    /// The other tabs: Étel, Napló, Edzés, Test.
    case fields, valley, canyon, aurora

    var drawing: PCLandscapeDrawing {
        switch self {
        case .dusk: .dusk
        case .peaks: .peaks
        case .lake: .lake
        case .night: .night
        case .fields: .fields
        case .valley: .valley
        case .canyon: .canyon
        case .aurora: .aurora
        }
    }
}

/// A landscape behind a page's lead. The top melts into the page's ink, the bottom into its ground, so it has no edge.
/// Painted once: it scrolls away with the lead, nothing in it moves.
///
/// It is laid out from the lead's own top edge (`rise` points above it reach behind the header and the status bar), so
/// words that start there always stand on the dark hills, never on the bright sky.
public struct PCLandscape: View, Equatable {
    /// How far it reaches above the lead: past the header and the tallest status bar, and far enough that Ma's farthest
    /// ridge is above the lead's first line at every length of the headline and every text size.
    public static let rise: CGFloat = 186

    let scene: PCLandscapeScene
    /// Without its house: at the largest text sizes the words take the whole width and would run over it.
    let houses: Bool
    public init(_ scene: PCLandscapeScene, houses: Bool = true) { self.scene = scene; self.houses = houses }

    public var body: some View {
        let drawing = scene.drawing
        let height = CGFloat(drawing.height)
        Canvas { ctx, size in drawing.paint(&ctx, size, houses: houses) }
            .frame(height: height)
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 54 / height),
                                       .init(color: .black, location: 1 - 190 / height), .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

public extension View {
    /// The page's landscape behind its lead, from the screen's top edge to under the lead; nil = none. With „Reduce
    /// Transparency" on it stays away, as the ground's coloured lights do.
    func pcLandscape(_ scene: PCLandscapeScene?) -> some View { modifier(PCLandscapeBack(scene: scene)) }
}

public extension EnvironmentValues {
    /// The lead stands in a drawn landscape: a scene card (and whatever else leads there) then draws no pane of its own.
    /// False with „Reduce Transparency" on, where the landscape stays away and the card is a card again.
    @Entry var pcOnLandscape: Bool = false
}

private struct PCLandscapeBack: ViewModifier {
    let scene: PCLandscapeScene?
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.dynamicTypeSize) private var typeSize
    func body(content: Content) -> some View {
        content.environment(\.pcOnLandscape, scene != nil && !solid)
        .background(alignment: .top) {
            if let scene, !solid {
                PCLandscape(scene, houses: !typeSize.isAccessibilitySize).equatable()
                    .padding(.horizontal, -PC.margin)
                    .offset(y: -PCLandscape.rise)
            }
        }
    }
}

// MARK: - What a landscape is made of (x = a share of the width, y = points from the top)

struct PCLandscapeDrawing: Sendable {
    struct Wave: Sendable { let height, turns, from: Double }

    /// One line of hills and what stands on it.
    struct Ridge: Sendable {
        let y: Double
        let waves: [Wave]
        let color: UInt32
        /// The haze lying on it, which parts it from the next one.
        let mist: Double
        /// The line runs the other way round this point.
        var mirrored: Double? = nil
        /// Straight slopes instead of round hills.
        var sharp = false
        /// The evening light on the slopes of a sharp ridge.
        var slope: UInt32? = nil
        /// Snow on what stands above `snowTo`.
        var snow: UInt32? = nil
        var snowTo: Double = 0
        /// The light along the edge, and where it is strongest (nil = towards the right side).
        var rim: UInt32? = nil
        var rimAt: Double? = nil
        /// Place and height.
        var pines: [(x: Double, h: Double)] = []
        var pine: UInt32 = 0
        /// Flat-topped mountains behind the line, and the light on them.
        var tables: [Table] = []
        var face: UInt32 = 0
        /// The rows of a field.
        var furrows: UInt32? = nil
        /// Round trees: place and height.
        var trees: [(x: Double, h: Double)] = []
        var crown: UInt32 = 0
        var house: Double? = nil
        var smoke = false

        func top(_ at: Double) -> Double {
            let x = mirrored.map { $0 - at } ?? at
            var top = y
            for wave in waves {
                let s = sin(x * wave.turns + wave.from)
                top -= wave.height * (sharp ? 2 / Double.pi * asin(s) : s)
            }
            return top
        }
    }

    struct Light: Sendable { let x, y, radius: Double; let color: UInt32; let strength: Double }
    struct Cloud: Sendable { let x, y, width, height, strength: Double }
    struct Water: Sendable { let from, to: Double; let top, bottom: UInt32; let glint: Double }

    let height: Double
    let sky: [(y: Double, color: UInt32)]
    let light: Light
    var sun: Light? = nil
    var moon: (x: Double, y: Double, r: Double)? = nil
    var stars = 0
    var starsTo: Double = 0
    /// No star behind the page's title and dial.
    var starsClear = false
    var clouds: [Cloud] = []
    var cloud: UInt32 = 0
    var birds: [(x: Double, y: Double, r: Double)] = []
    var shooting: (x: Double, y: Double)? = nil
    var milkyWay = false
    var haze: UInt32 = 0xBEC8D6
    /// Northern lights.
    var curtains: [Curtain] = []
    /// From the farthest to the nearest.
    let ridges: [Ridge]
    var water: Water? = nil
    /// The shore in front of the water.
    var near: [Ridge] = []
    var reeds = false
    var fireflies = 0

    /// The same scatter on every phone and at every painting.
    static func scatter(_ i: Int, _ k: Int) -> Double {
        let v = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453
        return v - v.rounded(.down)
    }
}

// MARK: - Painting

extension PCLandscapeDrawing {
    func paint(_ ctx: inout GraphicsContext, _ size: CGSize, houses: Bool) {
        let w = Double(size.width)
        paintSky(&ctx, w)
        for ridge in ridges { paintRidge(&ctx, ridge, w, houses: houses) }
        if let water { paintWater(&ctx, water, w) }
        for ridge in near { paintRidge(&ctx, ridge, w, houses: houses) }
        if reeds, let shore = near.first { paintReeds(&ctx, shore, w) }
        paintFireflies(&ctx, w)
    }

    private static func disc(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    private static func glow(_ color: Color, _ stops: [(Double, Double)], at c: CGPoint, radius: Double) -> GraphicsContext.Shading {
        let gradient = Gradient(stops: stops.map { Gradient.Stop(color: color.opacity($0.1), location: $0.0) })
        return .radialGradient(gradient, center: c, startRadius: 0, endRadius: radius)
    }

    // MARK: Sky

    private func paintSky(_ ctx: inout GraphicsContext, _ w: Double) {
        let whole = Path(CGRect(x: 0, y: 0, width: w, height: height))
        let gradient = Gradient(stops: sky.map { Gradient.Stop(color: PC.hex($0.color), location: $0.y / height) })
        ctx.fill(whole, with: .linearGradient(gradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: height)))
        ctx.fill(whole, with: Self.glow(PC.hex(light.color), [(0, light.strength), (0.4, light.strength * 0.44), (1, 0)],
                                        at: CGPoint(x: light.x * w, y: light.y), radius: light.radius))
        paintStars(&ctx, w)
        for c in curtains { paintCurtain(&ctx, c, w) }
        for c in clouds {
            let shape = Path(ellipseIn: CGRect(x: c.x * w - c.width, y: c.y - c.height, width: 2 * c.width, height: 2 * c.height))
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: 8))
                layer.fill(shape, with: .color(PC.hex(cloud, c.strength)))
            }
        }
        if milkyWay {
            var band = Path()
            band.move(to: CGPoint(x: w * 0.5, y: 20))
            band.addQuadCurve(to: CGPoint(x: w * 1.05, y: 290), control: CGPoint(x: w * 0.86, y: 120))
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: 16))
                layer.stroke(band, with: .color(PC.hex(0xC4AAFF, 0.13)), lineWidth: 34)
            }
        }
        if let shooting {
            let head = CGPoint(x: shooting.x * w, y: shooting.y), tail = CGPoint(x: shooting.x * w + 34, y: shooting.y - 17)
            var line = Path()
            line.move(to: head)
            line.addLine(to: tail)
            let fade = Gradient(colors: [PC.hex(0xF0E8FF, 0.75), PC.hex(0xF0E8FF, 0)])
            ctx.stroke(line, with: .linearGradient(fade, startPoint: head, endPoint: tail), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
        if let sun {
            let shading = Self.glow(PC.hex(sun.color), [(0, sun.strength), (0.86, sun.strength * 0.86), (1, 0)],
                                    at: CGPoint(x: sun.x * w, y: sun.y), radius: sun.radius)
            ctx.fill(Self.disc(sun.x * w, sun.y, sun.radius), with: shading)
        }
        for b in birds { paintBird(&ctx, x: b.x * w, y: b.y, r: b.r) }
        if let moon {
            // a crescent: the disc without a second one laid over it
            let x = moon.x * w
            ctx.drawLayer { layer in
                layer.clip(to: Self.disc(x + moon.r * 0.55, moon.y - moon.r * 0.28, moon.r * 0.92), options: .inverse)
                layer.fill(Self.disc(x, moon.y, moon.r), with: .color(PC.hex(0xEAE2F8, 0.82)))
            }
        }
    }

    private func paintStars(_ ctx: inout GraphicsContext, _ w: Double) {
        for i in 0..<stars {
            let share = Self.scatter(i, 1), y = 60 + Self.scatter(i, 2) * (starsTo - 60)
            if starsClear, abs(share - 0.5) < 0.24, y > 120 { continue }
            if let moon, hypot((share - moon.x) * w, y - moon.y) < 30 { continue }
            let r = 0.6 + 0.6 * Self.scatter(i, 4)
            ctx.fill(Self.disc(share * w, y, r), with: .color(PC.hex(0xEAF0F6, 0.25 + 0.3 * Self.scatter(i, 3))))
        }
    }

    private func paintBird(_ ctx: inout GraphicsContext, x: Double, y: Double, r: Double) {
        var wings = Path()
        wings.move(to: CGPoint(x: x - r, y: y - r * 0.35))
        wings.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - r * 0.4, y: y - r * 0.55))
        wings.addQuadCurve(to: CGPoint(x: x + r, y: y - r * 0.35), control: CGPoint(x: x + r * 0.4, y: y - r * 0.55))
        ctx.stroke(wings, with: .color(PC.hex(0x121A26, 0.62)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
    }

    // MARK: Hills

    private func paintRidge(_ ctx: inout GraphicsContext, _ ridge: Ridge, _ w: Double, houses: Bool) {
        var edge = Path()
        for k in 0...160 {
            let x = Double(k) / 160, p = CGPoint(x: x * w, y: ridge.top(x))
            if k == 0 { edge.move(to: p) } else { edge.addLine(to: p) }
        }
        var hill = edge
        hill.addLine(to: CGPoint(x: w, y: height))
        hill.addLine(to: CGPoint(x: 0, y: height))
        hill.closeSubpath()
        for table in ridge.tables { paintTable(&ctx, table, ridge, w) }
        ctx.fill(hill, with: .color(PC.hex(ridge.color)))
        let mist = PC.hex(haze)
        let veil = Gradient(stops: [.init(color: mist.opacity(0), location: 0), .init(color: mist.opacity(ridge.mist * 0.5), location: 0.21),
                                    .init(color: mist.opacity(ridge.mist), location: 0.6), .init(color: mist.opacity(0), location: 1)])
        ctx.fill(hill, with: .linearGradient(veil, startPoint: CGPoint(x: 0, y: ridge.y - 34), endPoint: CGPoint(x: 0, y: ridge.y + 130)))
        if let furrows = ridge.furrows { paintFurrows(&ctx, ridge, hill, w, furrows) }
        let across = CGPoint(x: w, y: 0)
        if let slope = ridge.slope {
            paintSlopes(&ctx, ridge, PC.hex(slope), hill, w)
            let c = PC.hex(slope)
            let line = Gradient(stops: [.init(color: c.opacity(0.42), location: 0), .init(color: c.opacity(0.2), location: 0.28),
                                        .init(color: c.opacity(0.1), location: 1)])
            ctx.stroke(edge, with: .linearGradient(line, startPoint: .zero, endPoint: across), lineWidth: 0.9)
        }
        if let snow = ridge.snow { paintSnow(&ctx, hill, w, line: ridge.snowTo, snow) }
        if let rim = ridge.rim {
            ctx.stroke(edge, with: .linearGradient(Self.rimLight(PC.hex(rim), at: ridge.rimAt), startPoint: .zero, endPoint: across), lineWidth: 1)
        }
        if houses, let house = ridge.house { paintHouse(&ctx, ridge, x: house * w, foot: ridge.top(house) + 4) }
        for t in ridge.trees { paintTree(&ctx, x: t.x * w, foot: ridge.top(t.x) + 3, h: t.h, ridge.crown, w) }
        for p in ridge.pines { paintPine(&ctx, x: p.x * w, foot: ridge.top(p.x) + 3, h: p.h, PC.hex(ridge.pine)) }
    }

    private static func rimLight(_ c: Color, at: Double?) -> Gradient {
        guard let at else {
            return Gradient(stops: [.init(color: c.opacity(0.05), location: 0), .init(color: c.opacity(0.05), location: 0.5),
                                    .init(color: c.opacity(0.2), location: 1)])
        }
        return Gradient(stops: [.init(color: c.opacity(0.05), location: 0), .init(color: c.opacity(0.15), location: at - 0.2),
                                .init(color: c.opacity(0.6), location: at), .init(color: c.opacity(0.15), location: at + 0.2),
                                .init(color: c.opacity(0.2), location: 1)])
    }

    /// The lit side of every peak: from the top down to the valley on its right, back along a broken edge.
    private func paintSlopes(_ ctx: inout GraphicsContext, _ ridge: Ridge, _ light: Color, _ hill: Path, _ w: Double) {
        let n = 200
        let line = (0...(n + 1)).map { ridge.top(Double($0) / Double(n)) }
        let back: [(Double, Double)] = [(0.62, 1.15), (0.55, 0.95), (0.34, 1.05), (0.30, 0.70), (0.10, 0.62)]
        var lit = ctx
        lit.clip(to: hill)
        var peak: Int?
        for k in 1...n {
            if line[k] <= line[k - 1], line[k] < line[k + 1] { peak = k; continue }
            guard let from = peak, k == n || (line[k] >= line[k - 1] && line[k] > line[k + 1]) else { continue }
            peak = nil
            let drop = line[k] - line[from]
            guard drop > 9 else { continue }
            let left = Double(from) / Double(n) * w, wide = Double(k - from) / Double(n) * w
            var face = Path()
            face.move(to: CGPoint(x: left, y: line[from] - 2))
            for j in from...k { face.addLine(to: CGPoint(x: Double(j) / Double(n) * w, y: line[j] - 2)) }
            for (q, v) in back { face.addLine(to: CGPoint(x: left + wide * q, y: line[from] + drop * v + 8)) }
            face.closeSubpath()
            let strength = 0.17 * max(0.35, 1 - Double(from) / Double(n) * 0.8)
            let fade = Gradient(colors: [light.opacity(strength), light.opacity(0)])
            lit.fill(face, with: .linearGradient(fade, startPoint: CGPoint(x: 0, y: line[from]), endPoint: CGPoint(x: 0, y: line[from] + drop * 1.3 + 14)))
        }
    }

    private func paintPine(_ ctx: inout GraphicsContext, x: Double, foot: Double, h: Double, _ color: Color) {
        // a small one is a plain triangle, a larger one stands in three tiers: top, bottom and half width of each
        let tiers: [(Double, Double, Double)] = h < 18 ? [(1, 0, 0.24)] : [(1, 0.56, 0.15), (0.80, 0.30, 0.21), (0.56, 0, 0.26)]
        for (top, bottom, half) in tiers {
            var tier = Path()
            tier.move(to: CGPoint(x: x, y: foot - h * top))
            tier.addLine(to: CGPoint(x: x + h * half, y: foot - h * bottom))
            tier.addLine(to: CGPoint(x: x - h * half, y: foot - h * bottom))
            tier.closeSubpath()
            ctx.fill(tier, with: .color(color))
        }
    }

    /// A tiny house with lit windows; on Ma its chimney smokes.
    private func paintHouse(_ ctx: inout GraphicsContext, _ ridge: Ridge, x: Double, foot y: Double) {
        if ridge.smoke {
            for i in 0..<11 {
                let t = Double(i) / 10
                let sway: Double = sin(t * 4.4) * 3.2 * t
                let px: Double = x + 5.2 + sway + t * 9
                let py: Double = y - 19 - t * 31
                let r: Double = 1.5 + t * 4.6
                let puff = CGPoint(x: px, y: py)
                ctx.fill(Self.disc(puff.x, puff.y, r), with: Self.glow(PC.hex(0xE8DEEC), [(0, 0.42 * (1 - t * 0.82)), (1, 0)], at: puff, radius: r))
            }
            ctx.fill(Path(CGRect(x: x + 3.6, y: y - 18, width: 3.2, height: 8)), with: .color(PC.hex(0x3A2C48)))
        }
        ctx.fill(Path(CGRect(x: x - 7, y: y - 9, width: 14, height: 10)), with: .color(PC.hex(ridge.smoke ? 0x4A3550 : ridge.pine)))
        var roof = Path()
        roof.move(to: CGPoint(x: x - 9.5, y: y - 8.5))
        roof.addLine(to: CGPoint(x: x, y: y - 16))
        roof.addLine(to: CGPoint(x: x + 9.5, y: y - 8.5))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(PC.hex(ridge.smoke ? 0x2A2140 : ridge.pine)))
        let hearth = CGPoint(x: x, y: y - 3.5)
        ctx.fill(Self.disc(hearth.x, hearth.y, 14), with: Self.glow(PC.hex(0xFFCE82), [(0, 0.42), (1, 0)], at: hearth, radius: 14))
        let lamp = PC.hex(0xFFD896, 0.95)
        if ridge.smoke {
            ctx.fill(Path(CGRect(x: x - 4.4, y: y - 6.4, width: 3, height: 3.4)), with: .color(lamp))
            ctx.fill(Path(CGRect(x: x + 1.4, y: y - 6.4, width: 3, height: 3.4)), with: .color(lamp))
        } else {
            ctx.fill(Path(CGRect(x: x - 1.7, y: y - 5.4, width: 3.4, height: 3.6)), with: .color(lamp))
        }
    }

    // MARK: Water and what is near

    private func paintWater(_ ctx: inout GraphicsContext, _ water: Water, _ w: Double) {
        let gradient = Gradient(colors: [PC.hex(water.top), PC.hex(water.bottom)])
        ctx.fill(Path(CGRect(x: 0, y: water.from, width: w, height: height - water.from)),
                 with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: water.from), endPoint: CGPoint(x: 0, y: water.to)))
        for i in 0..<14 {
            let y: Double = water.from + 4 + Self.scatter(i, 5) * (water.to - water.from - 10)
            let long: Double = 14 + Self.scatter(i, 6) * 40
            let left: Double = Self.scatter(i, 8) * w - long / 2
            let line = CGRect(x: left, y: y, width: long, height: 1.2)
            ctx.fill(Path(roundedRect: line, cornerRadius: 0.6), with: .color(PC.hex(0xD6F0EC, 0.05 + 0.07 * Self.scatter(i, 7))))
        }
        // the sun on the water
        for i in 0..<16 {
            let step = Double(i)
            let long: Double = (5 + step * 1.5) * (0.6 + 0.8 * Self.scatter(i, 12))
            let aside: Double = (Self.scatter(i, 13) - 0.5) * 8
            let left: Double = water.glint * w - long / 2 + aside
            let y: Double = water.from + 3 + step * 4.2
            let line = CGRect(x: left, y: y, width: long, height: 1.4)
            ctx.fill(Path(roundedRect: line, cornerRadius: 0.7), with: .color(PC.hex(0xFFE4BA, 0.34 - 0.014 * step)))
        }
    }

    private func paintReeds(_ ctx: inout GraphicsContext, _ shore: Ridge, _ w: Double) {
        for i in 0..<22 {
            let at = i < 13 ? 0.13 + Self.scatter(i, 14) * 0.09 : 0.86 + Self.scatter(i, 14) * 0.06
            let x = at * w, y = shore.top(at) + 7, h = 15 + Self.scatter(i, 15) * 19, lean = (Self.scatter(i, 16) - 0.5) * 8
            var stem = Path()
            stem.move(to: CGPoint(x: x, y: y))
            stem.addQuadCurve(to: CGPoint(x: x + lean, y: y - h), control: CGPoint(x: x, y: y - h * 0.6))
            ctx.stroke(stem, with: .color(PC.hex(0x143436, 0.95)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            guard i % 3 == 0 else { continue }
            var head = Path()
            head.move(to: CGPoint(x: x + lean * 0.8, y: y - h * 0.86))
            head.addLine(to: CGPoint(x: x + lean, y: y - h - 3))
            ctx.stroke(head, with: .color(PC.hex(0x966848, 0.9)), style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
        }
    }

    private func paintFireflies(_ ctx: inout GraphicsContext, _ w: Double) {
        for i in 0..<fireflies {
            let at = Self.scatter(i, 17)
            if abs(at - 0.44) < 0.27 { continue }   // clear of the dial and the words under it
            let c = CGPoint(x: at * w, y: 398 + Self.scatter(i, 18) * 66)
            ctx.fill(Self.disc(c.x, c.y, 5), with: Self.glow(PC.hex(0xFFE296), [(0, 0.85), (0.3, 0.3), (1, 0)], at: c, radius: 5))
        }
    }
}
