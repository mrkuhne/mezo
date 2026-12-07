import SwiftUI
import BoopCore
import BoopDesign

/// A frame with a play triangle, drawn on the kit's 64-unit grid (no SF Symbol but chevrons and arrows).
struct TechniqueVideoGlyph: View {
    var color: Color = .white, size: CGFloat = 22
    var body: some View {
        Canvas { ctx, s in
            let k = s.width / 64
            let st = StrokeStyle(lineWidth: 5 * k, lineCap: .round, lineJoin: .round)
            ctx.stroke(Path(roundedRect: CGRect(x: 6 * k, y: 12 * k, width: 52 * k, height: 40 * k), cornerRadius: 12 * k),
                       with: .color(color), style: st)
            var p = Path()
            p.move(to: CGPoint(x: 27 * k, y: 23 * k)); p.addLine(to: CGPoint(x: 41 * k, y: 32 * k))
            p.addLine(to: CGPoint(x: 27 * k, y: 41 * k)); p.closeSubpath()
            ctx.fill(p, with: .color(color)); ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 2 * k, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct TechniquePlayTriangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.12, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.12, y: r.maxY)); p.closeSubpath()
        return p
    }
}

/// The small white play badge on the exercise photo (card B, #179).
struct TechniquePlayBadge: View {
    var body: some View {
        TechniquePlayTriangle().fill(VK.ground).frame(width: 8, height: 9).padding(.leading, 1.5)
            .frame(width: 24, height: 24).background(Circle().fill(.white))
            .accessibilityHidden(true)
    }
}
