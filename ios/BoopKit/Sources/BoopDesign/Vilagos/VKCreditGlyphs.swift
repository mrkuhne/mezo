import SwiftUI

// mezo-r36n9.458 — the Boop credit's drawn marks (approved spike `spike/fizetos-szintek`, FSpike.swift).
// No SF Symbols: drawn like the kit's outlined glyphs.


/// The credit's mark: a small coin — a ring with a seed of light in it. Drawn like the kit's outlined glyphs
/// (5/64 stroke, round caps), so it sits with them.
public struct VKCreditGlyph: View {
    var color: Color = VK.fg
    var size: CGFloat = 16
    var glow: Double = 0
    public init(color: Color = VK.fg, size: CGFloat = 16, glow: Double = 0) {
        self.color = color; self.size = size; self.glow = glow
    }
    public var body: some View {
        Canvas { ctx, s in
            let k = s.width / 64
            let st = StrokeStyle(lineWidth: 5.5 * k, lineCap: .round)
            ctx.stroke(Path(ellipseIn: CGRect(x: 8 * k, y: 8 * k, width: 48 * k, height: 48 * k)), with: .color(color), style: st)
            // the seed: a four-pointed spark in the middle
            var p = Path()
            let c = CGPoint(x: 32 * k, y: 32 * k), r = 12 * k, w = 3.2 * k
            p.move(to: CGPoint(x: c.x, y: c.y - r))
            p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + w, y: c.y - w))
            p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + w, y: c.y + w))
            p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - w, y: c.y + w))
            p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - w, y: c.y - w))
            ctx.fill(p, with: .color(color))
        }
        .frame(width: size, height: size)
        .shadow(color: .white.opacity(0.85 * glow), radius: 6 * glow)
        .accessibilityHidden(true)
    }
}

/// The smart model's mark in the chat (D7): a small double spark — the quick model has none.
public struct VKSmartGlyph: View {
    var color: Color = VK.fg
    var size: CGFloat = 12
    public init(color: Color = VK.fg, size: CGFloat = 12) {
        self.color = color; self.size = size
    }
    public var body: some View {
        Canvas { ctx, s in
            let k = s.width / 64
            func spark(_ c: CGPoint, _ r: CGFloat) -> Path {
                var p = Path(); let w = r * 0.22
                p.move(to: CGPoint(x: c.x, y: c.y - r))
                p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + w, y: c.y - w))
                p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + w, y: c.y + w))
                p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - w, y: c.y + w))
                p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - w, y: c.y - w))
                return p
            }
            ctx.fill(spark(CGPoint(x: 26 * k, y: 36 * k), 24 * k), with: .color(color))
            ctx.fill(spark(CGPoint(x: 50 * k, y: 14 * k), 11 * k), with: .color(color.opacity(0.8)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The header counter (D1): icon + number, no text. When credits arrive the number climbs slowly, tenth by tenth,
/// to the new value; the coin glows while it climbs and settles after. Reduced motion: a plain cross-fade.
