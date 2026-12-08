import SwiftUI
import BoopDesign

// The Kaja hero's own drawn cutlery beside the dial ring (mezo-r36n9.288.8).

/// Our own drawn cutlery beside the dial: a fork and a knife in soft graphite glass.
struct KVFork: View {
    var body: some View {
        Canvas { ctx, sz in
            let w = sz.width, h = sz.height
            let shade = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color.vk(.white.opacity(0.42), light: Color(red: 0.55, green: 0.57, blue: 0.64).opacity(0.55)), Color.vk(.white.opacity(0.16), light: Color(red: 0.55, green: 0.57, blue: 0.64).opacity(0.22))]),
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

struct KVKnife: View {
    var body: some View {
        Canvas { ctx, sz in
            let w = sz.width, h = sz.height
            let shade = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color.vk(.white.opacity(0.42), light: Color(red: 0.55, green: 0.57, blue: 0.64).opacity(0.55)), Color.vk(.white.opacity(0.16), light: Color(red: 0.55, green: 0.57, blue: 0.64).opacity(0.22))]),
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
