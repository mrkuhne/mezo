#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.288.8): the dial ring the owner wants everywhere (2026-12-07) — a knurled bezel, a
// 270° arc of tick marks lit in the hue, the number and one word in the middle, „0" and „100" at the ends. Becomes
// `VKDialRing` in the kit after the OK.

struct KSDialRing: View {
    let value: Int?          // nil = locked / no data
    let word: String?
    let hue: VKHue
    var size: CGFloat = 176
    var locked = false
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let ticks = 64
    private let start = 135.0   // degrees, 0 = 3 o'clock, clockwise
    private let sweep = 270.0

    var body: some View {
        ZStack {
            // bezel: a dark disc with a lit rim and fine knurling
            Circle().fill(RadialGradient(colors: [.white.opacity(0.10), .white.opacity(0.03)], center: .init(x: 0.4, y: 0.3),
                                         startRadius: 4, endRadius: size * 0.7))
            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            Canvas { ctx, sz in
                let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
                let r = sz.width / 2
                // knurl
                for i in 0..<144 {
                    let a = Double(i) / 144 * 2 * .pi
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + cos(a) * (r - 2), y: c.y + sin(a) * (r - 2)))
                    p.addLine(to: CGPoint(x: c.x + cos(a) * (r - 8), y: c.y + sin(a) * (r - 8)))
                    ctx.stroke(p, with: .color(.white.opacity(0.09)), lineWidth: 1)
                }
                // inner face
                let face = Path(ellipseIn: CGRect(x: c.x - r * 0.84, y: c.y - r * 0.84, width: r * 1.68, height: r * 1.68))
                ctx.fill(face, with: .color(Color(red: 0.13, green: 0.14, blue: 0.16)))
                ctx.stroke(face, with: .color(.black.opacity(0.35)), lineWidth: 2)
                // ticks
                let lit = Int((shown * Double(ticks)).rounded())
                var glow = ctx
                glow.addFilter(.shadow(color: hue.strong.opacity(0.9), radius: 5))
                for i in 0..<ticks {
                    let t = Double(i) / Double(ticks - 1)
                    let a = (start + sweep * t) * .pi / 180
                    let long = i % 8 == 0
                    let r0 = r * (long ? 0.62 : 0.65), r1 = r * 0.76
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + cos(a) * r0, y: c.y + sin(a) * r0))
                    p.addLine(to: CGPoint(x: c.x + cos(a) * r1, y: c.y + sin(a) * r1))
                    if i < lit && !locked {
                        let col = hue.light.mix(with: hue.strong, by: t)
                        glow.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                    } else {
                        ctx.stroke(p, with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                }
            }
            // centre
            if locked || value == nil {
                VStack(spacing: 4) {
                    Image(systemName: "lock.fill").font(.system(size: size * 0.16, weight: .semibold)).foregroundStyle(VK.ink)
                    Text("zárva").font(.footnote.weight(.medium)).foregroundStyle(VK.ink3)
                }
            } else if let value {
                VStack(spacing: 0) {
                    Text("\(value)").font(.system(size: size * 0.27, weight: .light)).monospacedDigit().foregroundStyle(VK.ink)
                    if let word { Text(word).font(.subheadline.weight(.medium)).foregroundStyle(hue.light) }
                }
            }
            // ends
            Text("0").font(.caption2).foregroundStyle(VK.ink3).offset(x: -size * 0.22, y: size * 0.30)
            Text("100").font(.caption2).foregroundStyle(VK.ink3).offset(x: size * 0.23, y: size * 0.30)
        }
        .frame(width: size, height: size)
        .onAppear { let v = Double(value ?? 0) / 100; if reduceMotion { shown = v } else { withAnimation(.easeOut(duration: 1.0)) { shown = v } } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(locked || value == nil ? "Kaja-pontszám: zárva" : "Kaja-pontszám: \(value ?? 0) a 100-ból, \(word ?? "")")
    }
}

/// Our own drawn cutlery beside the dial: a fork and a knife in soft graphite glass.
struct KSFork: View {
    var body: some View {
        Canvas { ctx, sz in
            let w = sz.width, h = sz.height
            let shade = GraphicsContext.Shading.linearGradient(Gradient(colors: [.white.opacity(0.42), .white.opacity(0.16)]),
                                                               startPoint: .zero, endPoint: CGPoint(x: w, y: h))
            for i in 0..<4 {
                let x = w * (0.18 + Double(i) * 0.215)
                ctx.fill(Path(roundedRect: CGRect(x: x - 1.5, y: 0, width: 3, height: h * 0.27), cornerRadius: 1.5), with: shade)
            }
            ctx.fill(Path(roundedRect: CGRect(x: w * 0.12, y: h * 0.24, width: w * 0.76, height: h * 0.12), cornerRadius: 6), with: shade)
            ctx.fill(Path(roundedRect: CGRect(x: w * 0.37, y: h * 0.33, width: w * 0.26, height: h * 0.67), cornerRadius: w * 0.13), with: shade)
        }
        .frame(width: 26, height: 112)
        .accessibilityHidden(true)
    }
}

struct KSKnife: View {
    var body: some View {
        Canvas { ctx, sz in
            let w = sz.width, h = sz.height
            let shade = GraphicsContext.Shading.linearGradient(Gradient(colors: [.white.opacity(0.42), .white.opacity(0.16)]),
                                                               startPoint: .zero, endPoint: CGPoint(x: w, y: h))
            var blade = Path()
            blade.move(to: CGPoint(x: w * 0.30, y: h * 0.52))
            blade.addLine(to: CGPoint(x: w * 0.30, y: h * 0.10))
            blade.addQuadCurve(to: CGPoint(x: w * 0.80, y: h * 0.02), control: CGPoint(x: w * 0.45, y: 0))
            blade.addQuadCurve(to: CGPoint(x: w * 0.72, y: h * 0.52), control: CGPoint(x: w * 0.95, y: h * 0.30))
            blade.closeSubpath()
            ctx.fill(blade, with: shade)
            ctx.fill(Path(roundedRect: CGRect(x: w * 0.30, y: h * 0.50, width: w * 0.42, height: h * 0.50), cornerRadius: w * 0.2), with: shade)
        }
        .frame(width: 22, height: 112)
        .accessibilityHidden(true)
    }
}
#endif
