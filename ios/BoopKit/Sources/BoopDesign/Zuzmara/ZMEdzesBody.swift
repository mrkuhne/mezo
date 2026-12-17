import SwiftUI

/// Izomterhelés's body (Atlas · Zúzmara, mezo-r36n9.439): the front and the back side by side, the same upstream
/// artwork and shape table as `NKBodyMap`, each muscle group's shapes filled by its load — from a frost whisper to the
/// full glacier — over a quiet steel body. `focus` outlines one group (the row picked beside it), the rest dim a little.
/// Anything the table cannot place stays unlit, never guessed. Decorative: the rows carry the words.
public struct ZMEdzesBodyMap: View {
    public struct Group: Equatable, Sendable {
        public let tokens: [String]
        public let level: Double
        public init(tokens: [String], level: Double) { self.tokens = tokens; self.level = max(0, min(1, level)) }
    }

    let groups: [Group]
    let focus: Int?

    public init(_ groups: [Group], focus: Int? = nil) { self.groups = groups; self.focus = focus }

    public var body: some View {
        HStack(spacing: 6) {
            side(.front)
            side(.back)
        }
        .accessibilityHidden(true)
    }

    /// Slug → (level, is it the focused group), the hotter group winning a shared shape.
    private func lit(_ view: NKBodyView) -> [String: (Double, Bool)] {
        var out: [String: (Double, Bool)] = [:]
        for (i, g) in groups.enumerated() {
            for token in g.tokens {
                for (v, slug) in NKBodyMapShapes.shapes(for: token) where v == view {
                    let on = focus == i
                    if let have = out[slug], have.0 >= g.level, !on { continue }
                    out[slug] = (g.level, on || (out[slug]?.1 ?? false))
                }
            }
        }
        return out
    }

    private func side(_ view: NKBodyView) -> some View {
        let box = NKBodyPaths.viewBox(view)
        let lit = lit(view)
        let dimOthers = focus != nil
        return Canvas { context, size in
            let scale = min(size.width / box.width, size.height / box.height)
            let dx = (size.width - box.width * scale) / 2 - box.minX * scale
            let dy = (size.height - box.height * scale) / 2 - box.minY * scale
            let t = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
            for (slug, parsed) in NKBodyPaths.shapes(view) {
                let path = parsed.applying(t)
                context.fill(path, with: .color(ZM.steel.opacity(0.30)))
                guard let (level, on) = lit[slug], level > 0.001 else { continue }
                let a = (0.22 + 0.78 * level) * (dimOthers && !on ? 0.55 : 1)
                context.fill(path, with: .color(ZM.glacier.opacity(a)))
                if on { context.stroke(path, with: .color(ZM.ink.opacity(0.7)), lineWidth: 1) }
            }
        }
        .aspectRatio(box.width / box.height, contentMode: .fit)
    }
}
