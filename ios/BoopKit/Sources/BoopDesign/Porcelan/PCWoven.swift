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

    /// The part of the bands a value has reached.
    static func reached(_ bands: [PCWovenBand], _ shown: Double) -> [PCWovenBand] {
        bands.compactMap { $0.to > $0.from && $0.from < shown - 0.0005 ? PCWovenBand(from: $0.from, to: min($0.to, shown), color: $0.color) : nil }
    }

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
public struct PCWovenRing: View, Animatable {
    let bands: [PCWovenBand]
    var shown: Double
    let line: CGFloat
    public init(bands: [PCWovenBand], shown: Double = 1, line: CGFloat) { self.bands = bands; self.shown = shown; self.line = line }

    public nonisolated var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    public var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2), r = (s - line) / 2
            let closed = shown >= 0.999
            // only a full measure closes the ring: just below it the two round ends keep a sliver of groove between them
            let list = PCWoven.reached(bands, closed ? 1 : min(shown, PCWoven.mostOpen(line: line, radius: r)))
            guard let last = list.last else { return }
            var ring = Path(ellipseIn: CGRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s))
            ring.addEllipse(in: CGRect(x: c.x - s / 2 + line, y: c.y - s / 2 + line, width: s - 2 * line, height: s - 2 * line))
            ctx.clip(to: ring, style: FillStyle(eoFill: true))

            func dot(_ at: Double) -> Path {
                let a = at * 2 * .pi - .pi / 2
                return Path(ellipseIn: CGRect(x: c.x + cos(a) * r - line / 2, y: c.y + sin(a) * r - line / 2, width: line, height: line))
            }
            func draw(_ b: PCWovenBand, in ctx: GraphicsContext) {
                var arc = Path()
                arc.addArc(center: c, radius: r, startAngle: .degrees(b.from * 360 - 90), endAngle: .degrees(b.to * 360 - 90), clockwise: false)
                ctx.drawLayer { layer in
                    layer.addFilter(.shadow(color: PC.shade(0.30), radius: line * 0.16))
                    layer.fill(dot(b.to), with: .color(b.color))
                }
                ctx.stroke(arc, with: .color(b.color), style: StrokeStyle(lineWidth: line, lineCap: .butt))
                ctx.fill(dot(b.to), with: .color(b.color))
            }
            if !closed { ctx.fill(dot(list[0].from), with: .color(list[0].color)) }
            for b in list.reversed() { draw(b, in: ctx) }
            // a full turn: the last head again past 12 o'clock, over the first band, so the overlap runs all the way round
            if closed {
                var past = ctx
                past.clip(to: Path(CGRect(x: c.x, y: c.y - s / 2, width: s / 2, height: s / 2)))
                draw(last, in: past)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A whole cut into three shares (the macros of a day): the cuts glide when the shares change.
public struct PCShareRing: View, Animatable {
    var first: Double
    var second: Double
    let colors: [Color]
    let line: CGFloat
    public init(first: Double, second: Double, colors: [Color], line: CGFloat) {
        self.first = first; self.second = second; self.colors = colors; self.line = line
    }

    public nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(first, second) }
        set { first = newValue.first; second = newValue.second }
    }

    public var body: some View {
        let cut = first + second
        PCWovenRing(bands: [PCWovenBand(from: 0, to: first, color: colors[0]), PCWovenBand(from: first, to: cut, color: colors[1]),
                            PCWovenBand(from: cut, to: 1, color: colors[2])], line: line)
    }
}
