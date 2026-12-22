import SwiftUI
import BoopDesign

// ATLAS · Porcelán — the closing page's stars (Átépítés 19, `mezo-r36n9.421.42`). Gold is a record's alone
// (`docs/IZLES.md`): the stars are rose.

/// Five drawn stars, filled in the Edzés rose as the pass lights them (`CeremonyClock.workoutLights`); a half star is
/// filled to its middle.
struct PZarasStars: View {
    let stars: Double
    var pass: CeremonyPass?
    var size: CGFloat = 26
    /// Today's arc: the middle star highest and biggest.
    var arc = false

    private static let scale: [CGFloat] = [0.66, 0.82, 1, 0.82, 0.66]
    private static let drop: [CGFloat] = [0.42, 0.14, 0, 0.14, 0.42]

    var body: some View {
        if let pass {
            TimelineView(.animation(paused: pass.paused)) { tl in row(t: pass.time(at: tl.date)) }
        } else {
            row(t: nil)
        }
    }

    private func row(t: Double?) -> some View {
        HStack(alignment: .top, spacing: arc ? size * 0.12 : size * 0.18) {
            ForEach(0..<5, id: \.self) { i in
                let s = arc ? size * Self.scale[i] : size
                let lit: Double = {
                    guard let t else { return 1 }
                    guard let at = CeremonyClock.workoutLights(i, stars: stars) else { return 0 }
                    return CeremonyClock.ramp(t, from: at, length: 0.28)
                }()
                PZarasStar(fill: StarFill.of(stars, at: i), lit: lit, size: s)
                    .padding(.top, arc ? size * Self.drop[i] : 0)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One star: a groove when unlit, the rose gradient (whole or half) once lit; it settles in from a little smaller.
struct PZarasStar: View {
    let fill: StarFill
    let lit: Double
    let size: CGFloat

    var body: some View {
        let shape = PZarasStarShape()
        ZStack {
            shape.fill(PC.shade(0.10))
                .overlay(shape.stroke(PC.shade(0.08), lineWidth: 1))
            if fill != .outline {
                shape.fill(LinearGradient(colors: [PEleje.hue.strong.opacity(0.78), PEleje.hue.strong],
                                          startPoint: .top, endPoint: .bottom))
                    .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 1))
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: fill == .half ? size / 2 : size)
                    }
                    .opacity(lit)
                    .scaleEffect(0.7 + 0.3 * lit)
                    .shadow(color: PEleje.hue.strong.opacity(0.35 * lit), radius: 8, y: 3)
            }
        }
        .frame(width: size, height: size)
    }
}

/// A five-pointed star with softly rounded points.
struct PZarasStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.04)
        let outer = min(rect.width, rect.height) / 2, inner = outer * 0.48
        var pts: [CGPoint] = []
        for k in 0..<10 {
            let r = k.isMultiple(of: 2) ? outer : inner
            let a = -Double.pi / 2 + Double(k) * .pi / 5
            pts.append(CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r))
        }
        var p = Path()
        // Rounded corners: each corner is cut with a short quad curve through the point.
        for k in 0..<10 {
            let prev = pts[(k + 9) % 10], cur = pts[k], next = pts[(k + 1) % 10]
            let t: CGFloat = k.isMultiple(of: 2) ? 0.16 : 0.1
            let a = CGPoint(x: cur.x + (prev.x - cur.x) * t, y: cur.y + (prev.y - cur.y) * t)
            let b = CGPoint(x: cur.x + (next.x - cur.x) * t, y: cur.y + (next.y - cur.y) * t)
            if k == 0 { p.move(to: a) } else { p.addLine(to: a) }
            p.addQuadCurve(to: b, control: cur)
        }
        p.closeSubpath()
        return p
    }
}
