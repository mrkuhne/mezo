import SwiftUI
import BoopCore
import BoopDesign

// The drawn objects of Edzés in Atlas · Zúzmara (mezo-r36n9.439): the mockup's shaded steel-blue dumbbell and running
// shoe, and one drawn object per sport kind in the same hand (balls, racket, bike, goggles …). Path data and paints are
// in `ZMEdzesObjectData.swift`; this paints them. Decorative: hidden from VoiceOver, the card's label says it.

/// What can be drawn.
enum ZMObject: Hashable, CaseIterable, Sendable {
    case dumbbell, shoe, volleyball, football, basketball, tennis, bike, swim, hike, trx, kettlebell, stopwatch

    /// The sport's own object; an unknown kind gets the stopwatch.
    init(sport wire: String?) {
        switch SportKind(wire: wire) {
        case .volleyball: self = .volleyball
        case .running: self = .shoe
        case .cross: self = .kettlebell
        case .trx: self = .trx
        case .bike: self = .bike
        case .swim: self = .swim
        case .football: self = .football
        case .basketball: self = .basketball
        case .tennis: self = .tennis
        case .hike: self = .hike
        case .other: self = .stopwatch
        }
    }
}

enum ZMObjectPaint: Sendable {
    case z, glint, sl, milk, orange, lime, gold, water, rock, lens
    /// A round body's own shadow (a radial dusk toward the lower right).
    case shade
    case hex(UInt32)
}

struct ZMObjectOp: Sendable {
    var d: String
    var fill: ZMObjectPaint? = nil
    var stroke: ZMObjectPaint? = nil
    var width: CGFloat = 1
    var round: Bool = false
    var opacity: Double = 1
    /// Degrees about a point, applied to the path and its clip.
    var rotation: (Double, CGFloat, CGFloat)? = nil
    var inner: (Double, CGFloat, CGFloat)? = nil
    /// Mirrored across the box's middle (the dumbbell's right side).
    var mirror: Bool = false
    var clip: String? = nil
}

struct ZMObjectSpec: Sendable {
    var rotation: (Double, CGFloat, CGFloat)?
    var ops: [ZMObjectOp]
}

/// A parsed op: the paths are read once per run, never in a frame.
private struct ZMParsedOp: @unchecked Sendable {
    let op: ZMObjectOp
    let path: Path
    let clip: Path?
    let transform: CGAffineTransform
}

private enum ZMObjectCache {
    nonisolated(unsafe) static let parsed: [ZMObject: (CGAffineTransform, [ZMParsedOp])] = {
        var out: [ZMObject: (CGAffineTransform, [ZMParsedOp])] = [:]
        for (kind, spec) in ZMObject.data {
            let ops = spec.ops.map { op in
                var t = CGAffineTransform.identity
                if let r = op.inner { t = rotate(r) }
                if op.mirror { t = t.concatenating(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 180, ty: 0)) }
                if let r = op.rotation { t = t.concatenating(rotate(r)) }
                return ZMParsedOp(op: op, path: NKPath.parse(op.d), clip: op.clip.map { NKPath.parse($0) }, transform: t)
            }
            out[kind] = (spec.rotation.map(rotate) ?? .identity, ops)
        }
        return out
    }()

    static func rotate(_ r: (Double, CGFloat, CGFloat)) -> CGAffineTransform {
        CGAffineTransform(translationX: r.1, y: r.2).rotated(by: r.0 * .pi / 180).translatedBy(x: -r.1, y: -r.2)
    }
}

/// One drawn object in the mockup's 180 × 89 box, fitted into the frame it gets.
struct ZMObjectArt: View {
    let object: ZMObject
    /// The soft ground shadow under it.
    var shadow: Bool = true
    init(_ object: ZMObject, shadow: Bool = true) { self.object = object; self.shadow = shadow }

    var body: some View {
        Canvas { ctx, size in
            guard let (frame, ops) = ZMObjectCache.parsed[object] else { return }
            let s = min(size.width / 180, size.height / 89)
            ctx.translateBy(x: (size.width - 180 * s) / 2, y: (size.height - 89 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            if shadow {
                ctx.fill(Path(ellipseIn: CGRect(x: 33, y: 77, width: 118, height: 6)),
                         with: .color(Color(zmHex: 0x163550).opacity(0.16)))
            }
            ctx.concatenate(frame)
            for p in ops { Self.draw(p, in: ctx) }
        }
        .aspectRatio(180 / 89, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private static func draw(_ p: ZMParsedOp, in base: GraphicsContext) {
        var c = base
        c.concatenate(p.transform)
        if let clip = p.clip { c.clip(to: clip) }
        c.opacity = p.op.opacity
        let box = p.path.boundingRect
        if let f = p.op.fill { c.fill(p.path, with: shading(f, box)) }
        if let s = p.op.stroke {
            c.stroke(p.path, with: shading(s, box),
                     style: StrokeStyle(lineWidth: p.op.width, lineCap: p.op.round ? .round : .butt,
                                        lineJoin: p.op.round ? .round : .miter))
        }
    }

    private static func shading(_ paint: ZMObjectPaint, _ box: CGRect) -> GraphicsContext.Shading {
        switch paint {
        case .hex(let v): return .color(Color(zmHex: v))
        case .shade:
            let side = max(box.width, box.height)
            return .radialGradient(Gradient(stops: [.init(color: .clear, location: 0.45),
                                                    .init(color: Color(zmHex: 0x0B2236).opacity(0.38), location: 1)]),
                                   center: CGPoint(x: box.minX + 0.38 * box.width, y: box.minY + 0.30 * box.height),
                                   startRadius: 0, endRadius: side * 0.75)
        default:
            let cs = paint.stops
            let stops = cs.enumerated().map { i, v in
                Gradient.Stop(color: Color(zmHex: v), location: CGFloat(i) / CGFloat(max(cs.count - 1, 1)))
            }
            return .linearGradient(Gradient(stops: stops), startPoint: box.origin,
                                   endPoint: CGPoint(x: box.minX + 0.28 * box.width, y: box.maxY))
        }
    }
}

extension Color {
    init(zmHex v: UInt32) {
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}
