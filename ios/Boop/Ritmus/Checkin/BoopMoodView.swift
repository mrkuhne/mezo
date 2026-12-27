import SwiftUI
import BoopCore
import BoopDesign

/// Boop's mood after a check-in (mezo-r36n9.340 spec §5.7, from the approved spike): the sun-with-eyes face acting out
/// the state the answers add up to (`CheckinMood.pick`).

extension CheckinMood {

    var tint: (Color, Color) {
        switch self {
        case .fajos: (Color(red: 1, green: 0.78, blue: 0.7), Color(red: 0.93, green: 0.42, blue: 0.36))
        case .feszult: (Color(red: 1, green: 0.72, blue: 0.55), Color(red: 0.95, green: 0.36, blue: 0.22))
        case .kimerult, .almos: (Color(red: 0.92, green: 0.86, blue: 0.75), Color(red: 0.78, green: 0.62, blue: 0.45))
        case .kodos: (Color(red: 0.9, green: 0.9, blue: 0.92), Color(red: 0.66, green: 0.68, blue: 0.78))
        case .lehangolt: (Color(red: 0.82, green: 0.86, blue: 1), Color(red: 0.5, green: 0.58, blue: 0.9))
        default: (Color(red: 1, green: 0.93, blue: 0.76), VK.terheles)
        }
    }

}

// MARK: - small shapes

struct Sparkle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        p.move(to: CGPoint(x: c.x, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: r.maxY), control: c)
        p.addQuadCurve(to: CGPoint(x: r.minX, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: r.minY), control: c)
        return p
    }
}

