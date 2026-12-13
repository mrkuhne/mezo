import SwiftUI

/// One muscle group on the body: its body-map tokens, how used up it is (0…1) and how much of that came from the gym.
public struct CKBodyMark: Sendable, Equatable {
    public let muscles: [String]
    public let level: Double
    public let firstShare: Double
    public init(muscles: [String], level: Double, firstShare: Double) {
        self.muscles = muscles; self.level = max(0, min(1, level)); self.firstShare = max(0, min(1, firstShare))
    }
}

/// **The body as a star chart** (Edzés → Izmok): the same anatomy the app draws everywhere (`NKBodyGeometry`), front and
/// back side by side, the worked muscles lit in their source's hue (gym / sport, whichever carried more) as strongly
/// as they are used up, and a point of light on each lit muscle. The selected group is outlined.
public struct CKBodyMap: View {
    let marks: [CKBodyMark]
    let first: Color
    let second: Color
    let selected: [String]

    public init(marks: [CKBodyMark], first: Color, second: Color, selected: [String] = []) {
        self.marks = marks; self.first = first; self.second = second; self.selected = selected
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(NKBodyView.allCases, id: \.self) { view in
                VStack(spacing: 8) {
                    side(view)
                    Text(view == .front ? "elöl" : "hátul").font(.ckFixed(11)).foregroundStyle(CK.ink3)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// Per shape: the hottest group that lands on it, with its colour.
    private func heat(_ view: NKBodyView) -> [String: (level: Double, color: Color)] {
        var out: [String: (level: Double, color: Color)] = [:]
        for m in marks where m.level > 0 {
            let color = m.firstShare >= 0.5 ? first : second
            for token in m.muscles {
                for (v, slug) in NKBodyMapShapes.shapes(for: token) where v == view {
                    if (out[slug]?.level ?? -1) < m.level { out[slug] = (m.level, color) }
                }
            }
        }
        return out
    }

    private func picked(_ view: NKBodyView) -> Set<String> {
        Set(selected.flatMap { NKBodyMapShapes.shapes(for: $0) }.filter { $0.0 == view }.map(\.1))
    }

    private func side(_ view: NKBodyView) -> some View {
        let box = NKBodyPaths.viewBox(view)
        let lit = heat(view)
        let chosen = picked(view)
        let outline = CK.ink
        return Canvas { context, size in
            let scale = min(size.width / box.width, size.height / box.height)
            let dx = (size.width - box.width * scale) / 2 - box.minX * scale
            let dy = (size.height - box.height * scale) / 2 - box.minY * scale
            let transform = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
            var stars: [(CGPoint, Color, Double)] = []
            for (slug, parsed) in NKBodyPaths.shapes(view) {
                let path = parsed.applying(transform)
                if let h = lit[slug] {
                    context.fill(path, with: .color(h.color.opacity(0.18 + 0.62 * h.level)))
                    let r = path.boundingRect
                    stars.append((CGPoint(x: r.midX, y: r.midY), h.color, h.level))
                } else {
                    context.fill(path, with: .color(outline.opacity(0.07)))
                }
                if chosen.contains(slug) {
                    context.stroke(path, with: .color(outline.opacity(0.9)), lineWidth: 1.2)
                }
            }
            // a point of light on each worked muscle, brighter the more it carries
            for (p, c, level) in stars {
                let r = 2 + 2.5 * level
                context.fill(Path(ellipseIn: CGRect(x: p.x - r * 2.4, y: p.y - r * 2.4, width: r * 4.8, height: r * 4.8)),
                             with: .color(c.opacity(0.18 * level)))
                context.fill(Path(ellipseIn: CGRect(x: p.x - r / 2, y: p.y - r / 2, width: r, height: r)),
                             with: .color(.white.opacity(0.55 + 0.45 * level)))
            }
        }
        .aspectRatio(box.width / box.height, contentMode: .fit)
    }
}
