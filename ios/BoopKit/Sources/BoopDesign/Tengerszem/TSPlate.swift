import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The mist plate: the landscape at the top of every main page. Ridges fading into fog over a still lake, the
/// sun (or the moon at night) where the hour puts it, and the lake dissolving into the page ground.
///
/// It is drawn, not photographed, by default — one seeded drawing per weather, crisp at every size, right in
/// light and dark, and free. When a bundled plate image named `weather.plateAsset` exists it is shown instead
/// (same fades over it), so generated artwork can replace the drawing page by page without touching a screen.
///
/// `profile` lets a page hand its own series to the nearest ridge: the week you lived becomes the skyline.
public struct TSPlate: View {
    private let weather: TSWeather
    private let profile: [Double]?
    private let hour: Double
    @Environment(\.colorScheme) private var scheme

    public init(_ weather: TSWeather, profile: [Double]? = nil, hour: Double = 9) {
        self.weather = weather; self.profile = profile; self.hour = hour
    }

    public var body: some View {
        ZStack {
            if let image = TSPlate.bundled(weather.plateAsset) {
                // layout-neutral: a scaledToFill image reports its filled size, which widened the page past the screen
                Color.clear.overlay { image.resizable().scaledToFill() }
            } else {
                Canvas(rendersAsynchronously: false) { ctx, size in
                    TSPlateArt(weather: weather, dark: scheme == .dark, profile: profile, hour: hour).draw(&ctx, size)
                }
            }
            // the lake dissolves into the ground; the top keeps the header readable
            LinearGradient(stops: [
                .init(color: TS.ground.opacity(scheme == .dark ? 0.35 : 0.20), location: 0),
                .init(color: TS.ground.opacity(0), location: 0.22),
                .init(color: TS.ground.opacity(0), location: 0.62),
                .init(color: TS.ground.opacity(0.80), location: 0.88),
                .init(color: TS.ground, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
        .clipped()
        .accessibilityHidden(true)
    }

    static func bundled(_ name: String) -> Image? {
        #if canImport(UIKit)
        // The plates live in the kit's own catalog (Resources/Tengerszem.xcassets), each with a light and a dark picture.
        if UIImage(named: name, in: .module, compatibleWith: nil) != nil { return Image(name, bundle: .module) }
        #endif
        return nil
    }
}

/// The drawing itself, kept apart so the header's compact strip and the previews can reuse it.
struct TSPlateArt {
    let weather: TSWeather
    let dark: Bool
    let profile: [Double]?
    let hour: Double

    private func rgb(_ hex: UInt32, _ a: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255, opacity: a)
    }

    /// Sky top, sky at the horizon, far → near ridges, water.
    private var palette: (skyTop: Color, skyLow: Color, ridges: [Color], water: Color, mist: Color, glow: Color) {
        let glowLight: Color = switch weather {
        case .ma: rgb(0xFFF3DC)
        case .etel: rgb(0xFFE9C4)
        case .naplo: rgb(0xE6F0FF)
        case .edzes: rgb(0xF2F6F5)
        case .test: rgb(0xFFE3E4)
        }
        if dark {
            let ridges: [Color] = switch weather {
            case .ma: [rgb(0x2B4046), rgb(0x22353B), rgb(0x1A2A30), rgb(0x132026)]
            case .etel: [rgb(0x3A4038), rgb(0x2D3530), rgb(0x212A28), rgb(0x172022)]
            case .naplo: [rgb(0x2C3E52), rgb(0x223245), rgb(0x1A2736), rgb(0x131D29)]
            case .edzes: [rgb(0x333F46), rgb(0x28333A), rgb(0x1E282E), rgb(0x151D22)]
            case .test: [rgb(0x403A44), rgb(0x322E38), rgb(0x25232C), rgb(0x191A21)]
            }
            return (rgb(0x0A1115), rgb(0x1C2A31), ridges, rgb(0x121C21), rgb(0xC7D8DC, 0.10), rgb(0xDCE8F2, 0.55))
        }
        let ridges: [Color] = switch weather {
        case .ma: [rgb(0xC3D3D2), rgb(0xA4BCB9), rgb(0x82A29C), rgb(0x5F867D)]
        case .etel: [rgb(0xD6D6C3), rgb(0xBDC2A7), rgb(0x9FAC8C), rgb(0x7C9274)]
        case .naplo: [rgb(0xC5D4E3), rgb(0xA5BBD2), rgb(0x86A1BE), rgb(0x6585A6)]
        case .edzes: [rgb(0xC4CED1), rgb(0xA3B1B6), rgb(0x7F9198), rgb(0x56696F)]
        case .test: [rgb(0xDCCFD3), rgb(0xC7B5BC), rgb(0xA998A4), rgb(0x86788A)]
        }
        return (rgb(0xC6D6DB), rgb(0xEEF3F1), ridges, rgb(0xDCE6E5), rgb(0xFFFFFF, 0.55), glowLight)
    }

    /// Seeded smooth noise in 0…1: a few sines whose phases come from the seed.
    private func ridge(_ x: Double, layer: Int) -> Double {
        let s = Double(weather.hashSeed) * 1.37 + Double(layer) * 2.11
        let a = sin(x * 2.1 + s) * 0.50
        let b = sin(x * 4.7 + s * 1.9 + 1.3) * 0.28
        let c = sin(x * 9.3 + s * 0.7 + 2.9) * 0.14
        let d = sin(x * 17.0 + s * 2.3) * 0.06
        return (a + b + c + d + 1) / 2
    }

    private func profileAt(_ t: Double) -> Double? {
        guard let p = profile, p.count >= 2 else { return nil }
        let lo = p.min() ?? 0, hi = p.max() ?? 1
        let span = max(hi - lo, 0.0001)
        let f = t * Double(p.count - 1)
        let i = min(Int(f), p.count - 2)
        let u = f - Double(i)
        // smoothstep between neighbours so the skyline has no corners
        let s = u * u * (3 - 2 * u)
        let v = p[i] * (1 - s) + p[i + 1] * s
        return (v - lo) / span
    }

    func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        let pal = palette
        let horizon = h * 0.66

        // sky
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Gradient(colors: [pal.skyTop, pal.skyLow]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))

        // the sun or the moon: the hour puts it on an arc from left to right
        let dayT = min(max((hour - 5) / 16, 0.04), 0.96)
        let sunX = w * (0.12 + 0.76 * dayT)
        let sunY = horizon - h * (0.14 + 0.24 * sin(dayT * .pi))
        let glowR = w * 0.42
        ctx.fill(Path(ellipseIn: CGRect(x: sunX - glowR, y: sunY - glowR, width: glowR * 2, height: glowR * 2)),
                 with: .radialGradient(Gradient(colors: [pal.glow.opacity(dark ? 0.22 : 0.85), pal.glow.opacity(0)]),
                                       center: CGPoint(x: sunX, y: sunY), startRadius: 0, endRadius: glowR))
        let discR = w * (dark ? 0.030 : 0.038)
        ctx.fill(Path(ellipseIn: CGRect(x: sunX - discR, y: sunY - discR, width: discR * 2, height: discR * 2)),
                 with: .color(dark ? rgb(0xE8F0F4, 0.92) : rgb(0xFFFFFF, 0.96)))

        // ridges, far to near, each followed by a band of mist lying in the valley behind the next one
        let count = pal.ridges.count
        var silhouettes: [Path] = []
        for layer in 0..<count {
            let depth = Double(layer) / Double(count - 1)          // 0 far … 1 near
            let base = horizon - h * (0.07 + 0.045 * (1 - depth))  // where the layer meets the water
            let amp = h * (0.30 - 0.15 * depth)
            let stretch = 1.0 + depth * 0.9
            var p = Path()
            p.move(to: CGPoint(x: 0, y: horizon + 2))
            let steps = 64
            for i in 0...steps {
                let t = Double(i) / Double(steps)
                var n = ridge(t * 3.2 * stretch, layer: layer)
                if layer == count - 1, let own = profileAt(t) {
                    // the nearest ridge follows the page's own series, softened by a little of the noise
                    n = own * 0.78 + n * 0.22
                }
                // shoulders: lower toward the edges nearest the viewer, so the lake opens in the middle
                let shoulder = layer == count - 1 ? 0.55 + 0.45 * abs(t - 0.5) * 2 : 1
                let y = base - CGFloat(n) * amp * (0.35 + 0.65 * (1 - depth * 0.55)) * shoulder
                p.addLine(to: CGPoint(x: CGFloat(t) * w, y: y))
            }
            p.addLine(to: CGPoint(x: w, y: horizon + 2))
            p.closeSubpath()
            silhouettes.append(p)
            ctx.fill(p, with: .color(pal.ridges[layer]))
            // mist in front of this layer
            let bandY = base - amp * 0.10
            let band = CGRect(x: 0, y: bandY - h * 0.05, width: w, height: h * 0.12)
            ctx.fill(Path(band), with: .linearGradient(
                Gradient(stops: [.init(color: pal.mist.opacity(0), location: 0),
                                 .init(color: pal.mist.opacity(dark ? 0.9 : 0.75 - 0.25 * depth), location: 0.55),
                                 .init(color: pal.mist.opacity(0), location: 1)]),
                startPoint: CGPoint(x: 0, y: band.minY), endPoint: CGPoint(x: 0, y: band.maxY)))
        }

        // the lake
        ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)),
                 with: .linearGradient(Gradient(colors: [pal.water, pal.skyLow.opacity(dark ? 0.6 : 1)]),
                                       startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: h)))
        // reflections: the ridges mirrored at the waterline, squeezed and faint
        var mirror = ctx
        mirror.translateBy(x: 0, y: horizon * 2)
        mirror.scaleBy(x: 1, y: -1)
        mirror.translateBy(x: 0, y: horizon)
        mirror.scaleBy(x: 1, y: 0.55)
        mirror.translateBy(x: 0, y: -horizon)
        for (i, p) in silhouettes.enumerated() {
            mirror.fill(p, with: .color(pal.ridges[i].opacity(dark ? 0.45 : 0.32)))
        }
        // the sun's path on the water
        let pathW = w * 0.10
        ctx.fill(Path(CGRect(x: sunX - pathW / 2, y: horizon, width: pathW, height: h * 0.20)),
                 with: .linearGradient(Gradient(colors: [pal.glow.opacity(dark ? 0.20 : 0.55), pal.glow.opacity(0)]),
                                       startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: horizon + h * 0.20)))
        // the waterline itself and a few ripples
        var line = Path()
        line.move(to: CGPoint(x: 0, y: horizon)); line.addLine(to: CGPoint(x: w, y: horizon))
        ctx.stroke(line, with: .color(pal.mist.opacity(dark ? 1 : 0.9)), lineWidth: 1)
        for i in 0..<5 {
            let y = horizon + h * (0.035 + 0.035 * CGFloat(i))
            let half = w * (0.10 + 0.05 * CGFloat((i * 7 + weather.hashSeed) % 4))
            let cx = w * (0.22 + 0.15 * CGFloat((i * 5 + weather.hashSeed * 3) % 5))
            var r = Path()
            r.move(to: CGPoint(x: cx - half, y: y)); r.addLine(to: CGPoint(x: cx + half, y: y))
            ctx.stroke(r, with: .color(pal.mist.opacity(dark ? 0.8 : 0.55)), lineWidth: 1)
        }
    }
}

extension TSWeather {
    var hashSeed: Int {
        switch self { case .ma: 1; case .etel: 2; case .naplo: 3; case .edzes: 4; case .test: 5 }
    }
}
