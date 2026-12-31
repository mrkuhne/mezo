import SwiftUI

// ATLAS · Porcelán — the woven ring as a measure: the band of the app icon and `PCAtlasMark`, grown as far as the value.
// Matt bands with a round head; each head lies on the next band's tail with a soft contact shadow, the centre stays open.

/// One band of a woven ring, as fractions of the whole turn (0 at the top, clockwise).
public struct PCWovenBand: Equatable, Sendable {
    public let from: Double
    public let to: Double
    public let color: Color
    public init(from: Double, to: Double, color: Color) { self.from = from; self.to = to; self.color = color }
}

public enum PCWoven {
    #if DEBUG
    /// How often the bands were painted: the tests watch that filling a ring does not paint them again (`mezo-r36n9.586`).
    /// Counted by the ring's line width: other rings of the app are on screen while a test watches its own.
    nonisolated(unsafe) public static var paintings: [CGFloat: Int] = [:]
    /// The same for the light around them.
    nonisolated(unsafe) public static var glowPaintings: [CGFloat: Int] = [:]
    #endif
    /// The mark's own number of bands.
    public static let whole = 5
    /// More things than this no longer read as separate bands: the ring is cut like the mark instead.
    public static let mostCounted = 10

    /// How many bands a measure has: one for each thing when it counts a few, else the mark's five.
    public static func count(parts: Int?) -> Int {
        guard let parts, (1...mostCounted).contains(parts) else { return whole }
        return parts
    }

    /// Bands of equal length around the whole turn.
    static func bands(_ n: Int, colors: [Color]) -> [PCWovenBand] {
        (0..<n).map { PCWovenBand(from: Double($0) / Double(n), to: Double($0 + 1) / Double(n), color: colors[$0 % colors.count]) }
    }

    /// From here on the measure counts as full and the ring closes.
    static let full = 0.999

    /// The furthest an unfinished ring goes, its round ends included.
    static func mostOpen(line: CGFloat, radius: CGFloat) -> Double {
        radius > 0 ? max(0, 1 - Double(line * 1.25 / (2 * .pi * radius))) : 1
    }

    /// The mark's five area colours, for what belongs to the whole day or to Atlas itself.
    public static let areas = [PC.teal, PC.honey, PC.blue, PC.rose, PC.violet]
    /// A share or a score in one hue, cut like the mark.
    public static func share(_ hue: PCHue) -> [PCWovenBand] { bands(whole, colors: tones(hue, whole)) }
    /// One hue for `n` bands, from light to dark around the turn, so each band parts from the next; a single band is the hue itself.
    static func tones(_ hue: PCHue, _ n: Int) -> [Color] {
        let own = 0.25   // where the hue itself stands between the lightest (0) and the darkest (1): even steps to the eye
        guard n > 1 else { return [hue.strong] }
        return (0..<n).map { i in
            let at = Double(i) * min(0.5, 1 / Double(n - 1))
            return at < own ? hue.strong.mix(with: .white, by: (1 - at / own) * 0.42)
                : hue.strong.mix(with: .black, by: (at - own) / (1 - own) * 0.32)
        }
    }
}

/// The drawing itself; it only fills its frame, the groove and the reading belong to the caller.
///
/// The bands are painted once, as a whole ring; growing only moves the mask over them. Painted again on every frame, a
/// page with several rings stuttered while they filled (`mezo-r36n9.586`).
public struct PCWovenRing: View {
    let bands: [PCWovenBand]
    var shown: Double
    let line: CGFloat
    public init(bands: [PCWovenBand], shown: Double = 1, line: CGFloat) { self.bands = bands; self.shown = shown; self.line = line }

    public var body: some View {
        let drawable = bands.filter { $0.to > $0.from }
        ZStack {
            PCWovenLight(bands: drawable, shown: shown, line: line)
            PCWovenBands(bands: drawable, shown: shown, line: line)
        }
        .accessibilityHidden(true)
    }
}

/// The bands of a ring without the light around them.
private struct PCWovenBands: View {
    let bands: [PCWovenBand]
    let shown: Double
    let line: CGFloat

    var body: some View {
        ZStack {
            if let first = bands.first {
                // the round tail, under the bands
                PCWovenReach(shown: shown, line: line, part: .tail).fill(first.color)
                PCWovenPaint(bands: bands, line: line, seam: false).equatable()
                    .mask { PCWovenReach(shown: shown, line: line, part: .bands) }
                // a full turn: the last head again past 12 o'clock, over the first band, so the overlap runs all the way round
                if shown >= PCWoven.full {
                    PCWovenPaint(bands: bands, line: line, seam: true).equatable()
                        .mask { PCWovenReach(shown: shown, line: line, part: .seam) }
                }
            }
        }
    }
}

/// The light a ring's filled part gives off; a new value fades its own light in while the bands glide there.
private struct PCWovenLight: View {
    let bands: [PCWovenBand]
    let shown: Double
    let line: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if shown > 0.0005, !bands.isEmpty, !solid, contrast == .standard {
            PCWovenGlow(bands: bands, shown: shown, line: line).equatable()
                .padding(-PCWovenGlow.reach(line))
                .id([shown] + bands.map(\.to)).transition(.opacity)
        }
    }
}

/// The soft light around the filled part of a ring, each stretch in its own band's colour (owner, 2026-12-31: „subtle glow
/// effekt"). Painted for the value it ends at, never on the frames between: a blur on every frame would stutter
/// (`mezo-r36n9.586`). Its frame is the ring's, `reach` wider on every side.
struct PCWovenGlow: View, Equatable {
    /// How strong the light is: it has to be felt, not seen as an outline.
    static let strength = 0.8
    /// The room the light has past the ring: the blur runs out inside it, or a large ring shows a square edge.
    static func reach(_ line: CGFloat) -> CGFloat { line * 2.2 }

    let bands: [PCWovenBand]
    let shown: Double
    let line: CGFloat

    /// The stretches that shine: the bands cut at the value, a full ring whole.
    static func lit(_ bands: [PCWovenBand], shown: Double) -> [PCWovenBand] {
        let end = shown >= PCWoven.full ? 1 : shown
        return bands.filter { $0.from < end }.map { PCWovenBand(from: $0.from, to: min($0.to, end), color: $0.color) }
    }

    var body: some View {
        Canvas { ctx, size in
            #if DEBUG
            PCWoven.glowPaintings[line, default: 0] += 1
            #endif
            let s = min(size.width, size.height) - 2 * Self.reach(line), r = (s - line) / 2
            guard r > 0 else { return }
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let lit = Self.lit(bands, shown: min(shown, shown >= PCWoven.full ? 1 : PCWoven.mostOpen(line: line, radius: r)))
            // around the ring only: on the empty groove it would close a ring that is nearly full
            let groove = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                .strokedPath(StrokeStyle(lineWidth: line - 1))
            ctx.clip(to: groove, options: .inverse)
            ctx.opacity = Self.strength
            ctx.addFilter(.blur(radius: line * 0.62))
            ctx.drawLayer { layer in
                // from the last to the first, as the bands lie
                for (i, b) in lit.enumerated().reversed() {
                    var arc = Path()
                    arc.addArc(center: c, radius: r, startAngle: .degrees(b.from * 360 - 90), endAngle: .degrees(b.to * 360 - 90), clockwise: false)
                    let end = shown < PCWoven.full && (i == 0 || i == lit.count - 1)
                    layer.stroke(arc, with: .color(b.color), style: StrokeStyle(lineWidth: line * 1.15, lineCap: end ? .round : .butt))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// All the bands of a ring, painted: it knows nothing of the value, so filling the ring never repaints it.
private struct PCWovenPaint: View, Equatable {
    let bands: [PCWovenBand]
    let line: CGFloat
    /// Only the last band's head, where it lies over the first one.
    let seam: Bool

    var body: some View {
        Canvas { ctx, size in
            #if DEBUG
            PCWoven.paintings[line, default: 0] += 1
            #endif
            let s = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2), r = (s - line) / 2
            var ring = Path(ellipseIn: CGRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s))
            ring.addEllipse(in: CGRect(x: c.x - s / 2 + line, y: c.y - s / 2 + line, width: s - 2 * line, height: s - 2 * line))
            ctx.clip(to: ring, style: FillStyle(eoFill: true))

            func draw(_ b: PCWovenBand) {
                let a = b.to * 2 * .pi - .pi / 2
                let head = Path(ellipseIn: CGRect(x: c.x + cos(a) * r - line / 2, y: c.y + sin(a) * r - line / 2, width: line, height: line))
                var arc = Path()
                arc.addArc(center: c, radius: r, startAngle: .degrees(b.from * 360 - 90), endAngle: .degrees(b.to * 360 - 90), clockwise: false)
                ctx.drawLayer { layer in
                    layer.addFilter(.shadow(color: PC.shade(0.30), radius: line * 0.16))
                    layer.fill(head, with: .color(b.color))
                }
                ctx.stroke(arc, with: .color(b.color), style: StrokeStyle(lineWidth: line, lineCap: .butt))
                ctx.fill(head, with: .color(b.color))
            }
            if seam {
                ctx.clip(to: Path(CGRect(x: c.x, y: c.y - s / 2, width: s / 2, height: s / 2)))
                if let last = bands.last { draw(last) }
            } else {
                for b in bands.reversed() { draw(b) }
            }
        }
    }
}

/// How far the ring is uncovered, with a round head.
struct PCWovenReach: Shape {
    enum Part { case tail, bands, seam }
    var shown: Double
    let line: CGFloat
    let part: Part

    var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height), c = CGPoint(x: rect.midX, y: rect.midY), r = (s - line) / 2
        guard shown > 0.0005, r > 0 else { return Path() }
        let closed = shown >= PCWoven.full
        if part == .seam { return closed ? Path(rect) : Path() }
        // only a full measure closes the ring: just below it the two round ends keep a sliver of groove between them
        let end = closed ? 1 : min(shown, PCWoven.mostOpen(line: line, radius: r))
        func dot(_ at: Double, in p: inout Path) {
            let a = at * 2 * .pi - .pi / 2, m = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            p.move(to: CGPoint(x: m.x + line / 2, y: m.y))
            p.addArc(center: m, radius: line / 2, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
            p.closeSubpath()
        }
        var p = Path()
        if part == .tail { dot(0, in: &p); return p }
        // a hair wider than the bands, so their own edge is the one that shows
        let from = Angle.degrees(-90), to = Angle.degrees(end * 360 - 90)
        p.addArc(center: c, radius: r + line / 2 + 1, startAngle: from, endAngle: to, clockwise: false)
        p.addArc(center: c, radius: max(0, r - line / 2 - 1), startAngle: to, endAngle: from, clockwise: true)
        p.closeSubpath()
        dot(end, in: &p)
        return p
    }
}

/// A whole cut into three shares (the macros of a day): the cuts glide when the shares change.
public struct PCShareRing: View {
    let first: Double
    let second: Double
    let colors: [Color]
    let line: CGFloat
    public init(first: Double, second: Double, colors: [Color], line: CGFloat) {
        self.first = first; self.second = second; self.colors = colors; self.line = line
    }

    static func bands(_ first: Double, _ second: Double, _ colors: [Color]) -> [PCWovenBand] {
        let cut = first + second
        return [PCWovenBand(from: 0, to: first, color: colors[0]), PCWovenBand(from: first, to: cut, color: colors[1]),
                PCWovenBand(from: cut, to: 1, color: colors[2])]
    }

    public var body: some View {
        ZStack {
            // the light belongs to where the cuts end up: blurred again on every frame of the glide it would stutter
            PCWovenLight(bands: Self.bands(first, second, colors).filter { $0.to > $0.from }, shown: 1, line: line)
            PCShareBands(first: first, second: second, colors: colors, line: line)
        }
        .accessibilityHidden(true)
    }
}

/// The three gliding shares themselves.
struct PCShareBands: View, Animatable {
    var first: Double
    var second: Double
    let colors: [Color]
    let line: CGFloat

    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(first, second) }
        set { first = newValue.first; second = newValue.second }
    }

    var body: some View {
        PCWovenBands(bands: PCShareRing.bands(first, second, colors).filter { $0.to > $0.from }, shown: 1, line: line)
    }
}
