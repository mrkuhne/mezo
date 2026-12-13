import SwiftUI

/// **The dawn scene** — the system's own landscape: three layered ridges over still water under a low sun, drawn in
/// the palette (no bitmap, so it follows the look and costs nothing to load). It heads Atlas's message the way the
/// reference's landscape card heads its screen, and it changes with the hour of the day.
public struct RZDawnScene: View {
    public enum Hour: Sendable, Equatable {
        case dawn, day, dusk, night
        public init(clock hour: Int) {
            switch hour {
            case 5..<10: self = .dawn
            case 10..<17: self = .day
            case 17..<21: self = .dusk
            default: self = .night
            }
        }
    }
    let hour: Hour
    @Environment(\.colorScheme) private var scheme
    public init(_ hour: Hour = .dawn) { self.hour = hour }

    public var body: some View {
        let p = palette
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: p.sky), startPoint: CGPoint(x: w * 0.25, y: 0), endPoint: CGPoint(x: w * 0.6, y: h * 0.9)))
            let sun = CGPoint(x: w * p.sunX, y: h * p.sunY), r = h * 0.15
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r * 3.4, y: sun.y - r * 3.4, width: r * 6.8, height: r * 6.8)),
                     with: .radialGradient(Gradient(colors: [p.glow.opacity(0.60), p.glow.opacity(0)]), center: sun, startRadius: 0, endRadius: r * 3.4))
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: r * 2, height: r * 2)), with: .color(p.disc))
            for (i, ridge) in Self.ridges.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for s in 0...56 {
                    let x = Double(s) / 56
                    let wave = 0.62 * sin((x * ridge.freq + ridge.phase) * .pi * 2) + 0.38 * sin((x * ridge.freq * 2.3 + ridge.phase * 1.7) * .pi * 2)
                    path.addLine(to: CGPoint(x: w * x, y: h * (ridge.base - ridge.amp * wave)))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                let c = p.ridges[min(i, p.ridges.count - 1)]
                ctx.fill(path, with: .linearGradient(Gradient(colors: [c, c.opacity(0.80)]),
                                                     startPoint: CGPoint(x: 0, y: h * (ridge.base - ridge.amp)), endPoint: CGPoint(x: 0, y: h)))
            }
            // still water under the ridges, with the sun's path on it
            let top = h * 0.87
            ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)),
                     with: .linearGradient(Gradient(colors: [p.water, p.water.opacity(0.70)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r * 1.1, y: top + 2, width: r * 2.2, height: (h - top) * 0.7)), with: .color(p.glow.opacity(0.38)))
        }
        .brightness(scheme == .dark ? -0.10 : 0)
        .saturation(scheme == .dark ? 0.88 : 1)
        .accessibilityHidden(true)
    }

    private struct Ridge { let base, amp, freq, phase: Double }
    private static let ridges = [Ridge(base: 0.58, amp: 0.10, freq: 0.9, phase: 0.12),
                                 Ridge(base: 0.70, amp: 0.085, freq: 1.3, phase: 0.58),
                                 Ridge(base: 0.82, amp: 0.05, freq: 1.9, phase: 0.31)]

    private struct Palette { let sky: [Color]; let sunX, sunY: Double; let disc, glow: Color; let ridges: [Color]; let water: Color }
    private var palette: Palette {
        switch hour {
        case .dawn:
            Palette(sky: [Color(hex: 0xC9CDE8), Color(hex: 0xF3C6C2), Color(hex: 0xFADCC3)], sunX: 0.66, sunY: 0.50,
                    disc: Color(hex: 0xFFF3E2), glow: Color(hex: 0xFFD3A6),
                    ridges: [Color(hex: 0xBBA7CB), Color(hex: 0x8389B4), Color(hex: 0x3F6379)], water: Color(hex: 0xE0BCC4))
        case .day:
            Palette(sky: [Color(hex: 0xB9D2E8), Color(hex: 0xE7E0E6), Color(hex: 0xF7E1D2)], sunX: 0.74, sunY: 0.24,
                    disc: Color(hex: 0xFFFDF6), glow: Color(hex: 0xFFEBC8),
                    ridges: [Color(hex: 0xB7C3D7), Color(hex: 0x86A2B8), Color(hex: 0x3F6F82)], water: Color(hex: 0xCBDAE2))
        case .dusk:
            Palette(sky: [Color(hex: 0x8D86B8), Color(hex: 0xE39F96), Color(hex: 0xF7C28E)], sunX: 0.30, sunY: 0.54,
                    disc: Color(hex: 0xFFE3BD), glow: Color(hex: 0xFFB884),
                    ridges: [Color(hex: 0x9C7191), Color(hex: 0x6B5988), Color(hex: 0x34426A)], water: Color(hex: 0xCB9088))
        case .night:
            Palette(sky: [Color(hex: 0x1D1B31), Color(hex: 0x3B2F4C), Color(hex: 0x6C4B57)], sunX: 0.72, sunY: 0.26,
                    disc: Color(hex: 0xF4E8DB), glow: Color(hex: 0xC8B4E6),
                    ridges: [Color(hex: 0x3D3856), Color(hex: 0x2B2842), Color(hex: 0x181625)], water: Color(hex: 0x2E2639))
        }
    }
}
